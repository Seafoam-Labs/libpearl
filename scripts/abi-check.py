#!/usr/bin/env python3
"""ABI gate: exported core symbols must match the frozen list (add-only).

Usage: abi-check.py <libpearl-1.so> [--update]
Removals or changes fail; additions fail too unless --update records them
(reviewed deliberately, per the add-only-with-review rule).
"""
import subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
LIST = ROOT / 'abi' / 'pearl-1.symbols'

def exported(lib):
    out = subprocess.run(['nm', '-D', '--defined-only', lib], check=True, capture_output=True, text=True).stdout
    return sorted({line.split()[-1] for line in out.splitlines() if line.split() and line.split()[-1].startswith('pearl_')})

def main():
    lib = sys.argv[1]
    update = '--update' in sys.argv[2:]
    current = exported(lib)
    if update or not LIST.exists():
        LIST.write_text('\n'.join(current) + '\n')
        print(f'abi-check: recorded {len(current)} symbols')
        return
    expected = [l for l in LIST.read_text().splitlines() if l]
    missing = [s for s in expected if s not in current]
    added = [s for s in current if s not in expected]
    if missing or added:
        print('abi-check: DRIFT', file=sys.stderr)
        for s in missing: print(f'  removed: {s}', file=sys.stderr)
        for s in added: print(f'  added (review + --update): {s}', file=sys.stderr)
        sys.exit(1)
    print(f'abi-check: {len(current)} symbols match frozen list')

if __name__ == '__main__':
    main()
