# SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
"""Rebuild c10 or c15 from authored source, the user's 310.9.1 DLL and pinned CUDA tools.

Generated NVIDIA material belongs outside this repository. No downloads, runtime
loading, installation or GPU dispatch are performed by this command.
"""
from pathlib import Path
import argparse
import hashlib
import json
import os
import re
import shutil
import struct
import subprocess
import sys

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
from extend_lowering import extend
from transform import apply_recipe


def sha(data):
    return hashlib.sha256(data).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def outside_repo(path):
    path = path.resolve()
    require(not path.is_relative_to(ROOT.parent), 'generated material must be outside the repository')
    return path


def fatbin_at(data, rva, length):
    pe = struct.unpack_from('<I', data, 60)[0]
    require(data[:2] == b'MZ' and data[pe:pe+4] == b'PE\0\0', 'not a PE image')
    count = struct.unpack_from('<H', data, pe+6)[0]
    sections = pe+24+struct.unpack_from('<H', data, pe+20)[0]
    for i in range(count):
        va, size, raw = struct.unpack_from('<III', data, sections+40*i+12)
        if va <= rva and rva+length <= va+size:
            start = raw+rva-va
            require(start+length <= len(data), 'fatbin outside file')
            return data[start:start+length]
    raise ValueError('fatbin RVA outside image')


def extract(data, row, cuda13, folder):
    folder.mkdir(parents=True, exist_ok=True)
    source = folder/'input.fatbin'
    source.write_bytes(fatbin_at(data, row['rva'], row['bytes']))
    result = subprocess.run([str(cuda13/'bin/cuobjdump.exe'), '--extract-ptx', 'all', str(source)],
                            cwd=folder, capture_output=True, text=True, check=True)
    (folder/'extract.log').write_text(result.stdout+result.stderr)
    matches = [p for p in folder.glob('*.ptx') if re.search(r'^\.target sm_89\s*$', p.read_text(), re.M)]
    require(len(matches) == 1, 'expected one SM89 PTX program')
    return matches[0].read_text()


def compiler_environment(vcvars, folder):
    require(not any(c in str(vcvars) for c in '&|<>^%!\r\n"'), 'unsupported batch metacharacter in vcvars path')
    batch = folder/'compiler-environment.cmd'
    batch.write_text('@echo off\ncall "'+str(vcvars)+'" >nul 2>nul\nif errorlevel 1 exit /b 1\nset\n')
    result = subprocess.run(['cmd', '/d', '/c', str(batch)], capture_output=True, text=True, check=True)
    return dict(line.split('=', 1) for line in result.stdout.splitlines() if '=' in line and not line.startswith('='))


def compile_cuda(source, output, cuda12, env, flags=()):
    command = [str(cuda12/'bin/nvcc.exe'), '--use-local-env', '-ptx', '-arch=sm_61', '-O3',
               str(source), '-o', str(output), *flags]
    result = subprocess.run(command, cwd=output.parent, env=env, capture_output=True, text=True)
    output.with_suffix('.nvcc.log').write_text(result.stdout+result.stderr)
    require(result.returncode == 0, 'nvcc failed; see '+str(output.with_suffix('.nvcc.log')))


def assemble(text, folder, cuda12):
    folder.mkdir(parents=True, exist_ok=True)
    source = folder/'program.ptx'
    source.write_text(text, encoding='ascii', newline='\r\n')
    output = folder/'program.cubin'
    result = subprocess.run([str(cuda12/'bin/ptxas.exe'), '-arch=sm_61', '-O3', str(source), '-o', str(output)],
                            capture_output=True, text=True)
    (folder/'ptxas.log').write_text(result.stdout+result.stderr)
    require(result.returncode == 0, 'ptxas failed; see '+str(folder/'ptxas.log'))
    return output.read_bytes()


def container(blobs, rules, provider):
    require(len(blobs) == 71 and 0 < len(rules) <= 4096, 'container inventory')
    chunks = [struct.pack('<I', len(b))+bytes.fromhex(sha(b))+b for b in blobs]
    return b'TRPDG2\0\0'+struct.pack('<II', 71, len(rules))+bytes.fromhex(provider)+b''.join(chunks)+b''.join(struct.pack('<20I', *r) for r in rules)


def target_inputs(target):
    lock = json.loads((ROOT/'program-lock.json').read_text())
    metadata = ROOT
    recipes = {pid: [f'transforms/{pid}.json'] for pid in ('46', '60')}
    if target == 'c15':
        metadata = ROOT/'c15'
        changes = json.loads((metadata/'overrides.json').read_text())
        lock['pack'] = {'sha256': changes['pack_sha256']}
        lock['manifest_ptx'] = []
        lock['manifest_sha256'] = changes['manifest_sha256']
        lock['rules_sha256'] = changes['rules_sha256']
        for pid, override in changes['programs'].items():
            lock['programs'][pid].update(override)
            if 'recipe' in override:
                recipes.setdefault(pid, []).append(override['recipe'])
    return lock, recipes, metadata


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('official', 'cuda12', 'cuda13', 'vcvars', 'output'):
        parser.add_argument('--'+name, type=Path, required=True)
    parser.add_argument('--target', choices=('c10', 'c15'), default='c10')
    args = parser.parse_args()
    lock, recipes, metadata = target_inputs(args.target)
    data = args.official.read_bytes()
    require(len(data) == lock['provider']['bytes'] and sha(data) == lock['provider']['sha256'], 'original provider identity differs')
    for root, name, version in [(args.cuda12, 'nvcc', 'V12.9.86'), (args.cuda12, 'ptxas', 'V12.9.86'),
                                (args.cuda12, 'fatbinary', 'V12.9.86'), (args.cuda13, 'cuobjdump', 'V13.4.92')]:
        result = subprocess.run([str(root/'bin'/(name+'.exe')), '--version'], capture_output=True, text=True, check=True)
        require(version in result.stdout, name+' version differs from '+version)
    output = outside_repo(args.output)
    output.mkdir(parents=True, exist_ok=False)
    env = compiler_environment(args.vcvars, output)
    compiler = shutil.which('cl.exe', path=next(v for k, v in env.items() if k.upper() == 'PATH'))
    require(compiler is not None, 'vcvars did not select MSVC')
    version = subprocess.run([compiler], env=env, capture_output=True, text=True)
    require('19.44.35215' in version.stderr, 'expected MSVC 19.44.35215')
    emu_dir = output/'emulation'
    shutil.copytree(ROOT/'sources/emu', emu_dir)
    emu_ptx = emu_dir/'emulation.ptx'
    compile_cuda(emu_dir/'pascal_emulation.cu', emu_ptx, args.cuda12, env, ['-rdc=true'])
    emulation = emu_ptx.read_text()
    blobs = []
    hc1 = dict(format='TRPDLSSG-HC1', provider_sha256=lock['provider']['sha256'], arch=61, programs={},
               launch_rules=json.loads((metadata/'launch-rules.json').read_text()))
    hc1dir = output/'hc1'
    hc1dir.mkdir()
    results = []
    original46 = None
    for pid, row in lock['programs'].items():
        folder = output/('program-'+pid)
        folder.mkdir()
        if row['category'] == 'native-cuda':
            source = ROOT.parent/row['source']
            shutil.copytree(source.parent, folder/'source')
            ptx = folder/'native.ptx'
            compile_cuda(folder/'source'/source.name, ptx, args.cuda12, env, row['flags'])
            ptx_hash = sha(ptx.read_bytes())
            require(ptx_hash == row['ptx_sha256'], 'native PTX identity differs: '+pid)
            text = ptx.read_text()
        else:
            if pid == 'temporal-final':
                require(original46 is not None, 'temporal transform requires program 46')
                text = apply_recipe(original46, json.loads((ROOT/'transforms/temporal.json').read_text()))
            else:
                text = extract(data, row, args.cuda13, folder/'extracted')
                if pid == '46':
                    original46 = text
            text, _ = extend(text, emulation)
            for recipe in recipes.get(pid, []):
                text = apply_recipe(text, json.loads((ROOT/recipe).read_text()))
        blob = assemble(text, folder, args.cuda12)
        actual = sha(blob)
        matched = actual == row['cubin_sha256']
        results.append(dict(program=pid, category=row['category'], expected=row['cubin_sha256'], actual=actual, matched=matched))
        if row['category'] == 'native-cuda':
            results[-1]['native_ptx_sha256'] = ptx_hash
        (output/'program-results.json').write_text(json.dumps(results, indent=2)+'\n')
        blobs.append(blob)
        cubin_name = pid+'.cubin'
        (hc1dir/cubin_name).write_bytes(blob)
        abi = {name: re.sub(r'\s+', ' ', params).strip() for name, params in re.findall(r'\.entry\s+(\w+)\s*\((.*?)\)', text, re.S)}
        require(set(abi) == set(row['entries']), 'generated entry inventory differs: '+pid)
        entry = dict(entries=row['entries'], abi=abi)
        if pid in lock['manifest_ptx']:
            ptx_name = pid+'.ptx'
            shutil.copyfile(ptx, hc1dir/ptx_name)
            entry.update(ptx=ptx_name, ptx_sha256=ptx_hash)
        entry.update(file=cubin_name, sha256=actual)
        hc1['programs'][pid] = entry
        print(pid+' '+row['category']+' '+('MATCH' if matched else 'MISMATCH '+actual), flush=True)
    manifest = hc1dir/'pack.json'
    if args.target == 'c15':
        rules_text = json.dumps(hc1['launch_rules'], indent=2)
        rules_file = output/'c15-rules.json'
        rules_file.write_text(rules_text, encoding='ascii', newline='\r\n')
        require(sha(rules_file.read_bytes()) == lock['rules_sha256'], 'c15 rules identity differs')
    manifest.write_text(json.dumps(hc1, indent=2), encoding='ascii', newline='\r\n')
    manifest_hash = sha(manifest.read_bytes())
    require(manifest_hash == lock['manifest_sha256'], 'HC1 manifest identity differs')
    packed = container(blobs, json.loads((metadata/'descriptors.json').read_text()), lock['provider']['sha256'])
    pack = output/(args.target+'.trpk')
    pack.write_bytes(packed)
    actual = sha(packed)
    complete = all(row['matched'] for row in results) and actual == lock['pack']['sha256']
    (output/'acceptance.json').write_text(json.dumps(dict(complete=complete, externalInputs=lock['externalInputs'],
        manifest_sha256=manifest_hash, nativePtxMatched=sum('native_ptx_sha256' in row for row in results),
        programsMatched=sum(row['matched'] for row in results), programs=71, produced=actual,
        shipped=lock['pack']['sha256'], matched=actual == lock['pack']['sha256']), indent=2)+'\n')
    require(complete, 'pack differs; inspect program-results.json')
    print('byte-identical '+args.target+' '+actual, flush=True)


if __name__ == '__main__':
    main()
