# SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
"""Print c10's complete program and launch-rule classification (no vendor input)."""
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parent

if __name__ == '__main__':
    lock = json.loads((ROOT/'program-lock.json').read_text())
    for pid, row in lock['programs'].items():
        print(pid, row['category'], ','.join(row['entries']), row['cubin_sha256'], sep='\t')
    for row in json.loads((ROOT/'rule-inventory.json').read_text()):
        print('rule-'+str(row['rule']), row['classification'], 'program-'+row['program'],
              ','.join(map(str, row['production_descriptors'])), sep='\t')
