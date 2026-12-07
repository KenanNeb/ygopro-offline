"""Compare our constant.lua with EDOPro's constants.

Usage: python3 compare_constants.py <our constant.lua> <edopro CardScripts dir> <out file>
Writes: only-in-edopro names and same-name-different-value conflicts.
"""
import re, sys, os

ASSIGN = re.compile(r'^\s*([A-Z][A-Z0-9_]*)\s*=\s*([^\n-]+)', re.M)

def evaluate(path, env):
    text = open(path, encoding='utf-8', errors='replace').read()
    out = {}
    for name, expr in ASSIGN.findall(text):
        expr = expr.strip().rstrip(',')
        py = expr.replace('~', '^')  # lua xor is not used in constants; bitwise ops match python
        py = re.sub(r'\b0x([0-9a-fA-F]+)\b', lambda m: str(int(m.group(1), 16)), py)
        try:
            val = eval(py, {}, {**env, **out})
        except Exception:
            continue
        if isinstance(val, int):
            out[name] = val
    return out

ours = evaluate(sys.argv[1], {})
ed_dir = sys.argv[2]
edo = {}
for f in ('constant.lua', 'archetype_setcode_constants.lua', 'card_counter_constants.lua'):
    edo.update(evaluate(os.path.join(ed_dir, f), edo))

only = sorted(k for k in edo if k not in ours)
conf = sorted((k, ours[k], edo[k]) for k in edo if k in ours and ours[k] != edo[k])
with open(sys.argv[3], 'w') as fp:
    fp.write(f'# ours={len(ours)} edopro={len(edo)} only_edopro={len(only)} conflicts={len(conf)}\n')
    fp.write('## conflicts: name ours edopro\n')
    for k, a, b in conf:
        fp.write(f'{k} {a:#x} {b:#x}\n')
    fp.write('## only in edopro\n')
    fp.write('\n'.join(only) + '\n')
print(f'ours={len(ours)} edopro={len(edo)} only_edopro={len(only)} conflicts={len(conf)}')
