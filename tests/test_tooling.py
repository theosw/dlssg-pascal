# SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
"""CPU-only checks for regeneration contracts and launch metadata."""
from pathlib import Path
import hashlib
import importlib.util
import json
import struct
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT/'tools'))
import build_pack
from transform import apply_recipe, digest


class RegenerationTests(unittest.TestCase):
    def setUp(self):
        self.lock = json.loads((ROOT/'tools/program-lock.json').read_text())

    def test_complete_classification_and_sources(self):
        programs = self.lock['programs']
        self.assertEqual(set(programs), set(map(str, range(70))) | {'temporal-final'})
        counts = {}
        for pid, row in programs.items():
            counts[row['category']] = counts.get(row['category'], 0)+1
            self.assertEqual(len(bytes.fromhex(row['cubin_sha256'])), 32)
            if row['category'] == 'native-cuda':
                source = ROOT/row['source']
                self.assertTrue(source.is_file(), pid)
                self.assertTrue(all(flag.startswith('-D') for flag in row['flags']))
        self.assertEqual(counts, {'native-cuda': 32, 'lowered-nvidia': 37, 'lowered-nvidia-transform': 2})
        self.assertEqual(self.lock['externalInputs'], [])

    def test_c15_program_sources_and_recipes(self):
        lock, recipes, _ = build_pack.target_inputs('c15')
        native = [r for r in lock['programs'].values() if r['category'] == 'native-cuda']
        self.assertEqual(len(native), 38)
        for row in native:
            self.assertTrue((ROOT/row['source']).is_file())
            self.assertEqual(len(bytes.fromhex(row['ptx_sha256'])), 32)
        self.assertEqual(lock['programs']['39'], self.lock['programs']['39'])
        self.assertEqual(lock['externalInputs'], [])
        for pid in ('60', '62', '63', 'temporal-final'):
            chain = [json.loads((ROOT/'tools'/path).read_text()) for path in recipes[pid]]
            for before, after in zip(chain, chain[1:]):
                self.assertEqual(before['result_sha256'], after['base_sha256'])
            self.assertTrue(all(set(op) in ({'copy'}, {'add'}) for op in chain[-1]['ops']))

    def test_all_hillclimb_rules_match_exact_descriptors(self):
        for target, rule_count, descriptor_count in [('c10', 84, 128), ('c15', 100, 130)]:
            with self.subTest(target=target):
                _, _, metadata = build_pack.target_inputs(target)
                rules = json.loads((metadata/'launch-rules.json').read_text())
                descriptors = json.loads((metadata/'descriptors.json').read_text())
                self.assertEqual(len(rules), rule_count)
                self.assertEqual(len(descriptors), descriptor_count)
                self.assertEqual(len({tuple(d[:9]+[d[15]]) for d in descriptors}), descriptor_count)
                overrides = {}
                for rule in rules:
                    pid = int(rule['program'])
                    self.assertEqual(rule['network'], 'DL2' if pid < 14 else 'DL1' if pid < 39 else 'utility')
                    key = (pid, *rule['output'], *rule['original_grid'], *rule['original_block'])
                    self.assertNotIn(key, overrides)
                    overrides[key] = rule
                pooling = []
                temporal = []
                for d in descriptors:
                    rule = overrides.pop(tuple(d[:9]), {})
                    self.assertEqual(d[9:15], rule.get('grid', d[3:6])+rule.get('block', d[6:9]))
                    self.assertEqual(d[16], rule.get('shared', d[15]))
                    if d[0] == 22:
                        self.assertEqual(d[6:9], [4, 4, 16])
                        self.assertTrue(rule)
                        pooling.append(d[2])
                    if d[0] == 70:
                        temporal.append(d)
                self.assertCountEqual(pooling, [1080]*5 + [1440]*5)
                self.assertEqual(len(overrides), 8)
                self.assertTrue(all(k[0] == 22 and k[6:] == (4, 4, 32) for k in overrides))
                expected = []
                if target == 'c15':
                    for w, h, gx, gy in [(1920, 1080, 60, 34), (2560, 1440, 80, 45)]:
                        geometry = [gx, gy, 1, 324, 1, 1]
                        expected.append([70, w, h, *geometry, *geometry, 0, 0, 144, 0, 0])
                self.assertCountEqual(temporal, expected)

    def test_transform_refuses_changed_base_and_result(self):
        recipe = dict(base_sha256=digest('abcd'), result_sha256=digest('abXd'),
                      ops=[{'copy': [0, 2]}, {'add': 'X'}, {'copy': [3, 1]}])
        self.assertEqual(apply_recipe('abcd', recipe), 'abXd')
        with self.assertRaisesRegex(ValueError, 'base differs'):
            apply_recipe('abce', recipe)
        recipe['result_sha256'] = digest('wrong')
        with self.assertRaisesRegex(ValueError, 'result differs'):
            apply_recipe('abcd', recipe)

    def test_transform_bounds_and_unknown_operations(self):
        for op in [{'copy': [-1, 1]}, {'copy': [4, 1]}, {'copy': [0, -1]}, {'copy': [1, 100]}, {'other': ''}]:
            recipe = dict(base_sha256=digest('abcd'), result_sha256=digest(''), ops=[op])
            with self.assertRaises(ValueError):
                apply_recipe('abcd', recipe)

    def test_generated_outputs_cannot_enter_repo(self):
        for path in [ROOT, ROOT/'out', ROOT/'src/../output']:
            with self.assertRaisesRegex(ValueError, 'outside'):
                build_pack.outside_repo(path)
        self.assertEqual(build_pack.outside_repo(ROOT.parent/'build'), (ROOT.parent/'build').resolve())

    def test_container_layout(self):
        blobs = [bytes([i])*(i+1) for i in range(71)]
        rule = [0]*20
        packed = build_pack.container(blobs, [rule], self.lock['provider']['sha256'])
        self.assertEqual(packed[:8], b'TRPDG2\0\0')
        self.assertEqual(struct.unpack_from('<II', packed, 8), (71, 1))
        cursor = 48
        for blob in blobs:
            size = struct.unpack_from('<I', packed, cursor)[0]
            self.assertEqual(size, len(blob))
            self.assertEqual(packed[cursor+4:cursor+36], hashlib.sha256(blob).digest())
            self.assertEqual(packed[cursor+36:cursor+36+size], blob)
            cursor += 36+size
        self.assertEqual(packed[cursor:], bytes(80))

    def test_pe_section_mapping_and_truncation(self):
        data = bytearray(512)
        data[:2] = b'MZ'; struct.pack_into('<I', data, 60, 64)
        data[64:68] = b'PE\0\0'; struct.pack_into('<H', data, 70, 1)
        struct.pack_into('<III', data, 88+12, 4096, 64, 256)
        data[256:260] = b'TEST'
        self.assertEqual(build_pack.fatbin_at(data, 4096, 4), b'TEST')
        with self.assertRaisesRegex(ValueError, 'outside image'):
            build_pack.fatbin_at(data, 4096, 65)
        struct.pack_into('<III', data, 88+12, 4096, 128, 500)
        with self.assertRaisesRegex(ValueError, 'outside file'):
            build_pack.fatbin_at(data, 4096, 128)


if __name__ == '__main__':
    unittest.main()
