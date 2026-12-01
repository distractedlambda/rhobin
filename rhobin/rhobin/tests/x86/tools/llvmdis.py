# Disassembles byte strings with LLVM, each on its own (after its own
# label, so that the disassembler starts afresh), in AT&T and Intel syntax.
# in.hex has one byte string in hex per line; out.tsv gets, per line, the
# hex, the length of the first instruction (0 if LLVM can't decode it), and
# its AT&T and Intel text (`?` if LLVM can't decode it).
# usage: python3 llvmdis.py [--triple T] in.hex out.tsv
import sys, subprocess, re, os, tempfile
args = sys.argv[1:]
triple = 'x86_64'
if args[0] == '--triple':
    triple = args[1]; args = args[2:]
inp, outp = args
cases = [l.strip() for l in open(inp) if l.strip()]
tmp = tempfile.mkdtemp()
import atexit, shutil
atexit.register(shutil.rmtree, tmp)
s = os.path.join(tmp, 'o.s'); o = os.path.join(tmp, 'o.o')
with open(s, 'w') as f:
    for i, hx in enumerate(cases):
        f.write(f'c{i}:\n.byte ' + ','.join('0x' + hx[j:j+2] for j in range(0, len(hx), 2)) + '\n')
subprocess.run(['llvm-mc', '-triple=' + triple, '-filetype=obj', '-o', o, s], check=True)
def parse(extra):
    out = subprocess.run(['llvm-objdump', '-d', '--no-show-raw-insn', '--no-leading-addr'] + extra + [o],
                         capture_output=True, text=True).stdout
    res = {}
    cur = None
    for line in out.split('\n'):
        m = re.match(r'^<c(\d+)>:', line)
        if m:
            cur = int(m.group(1)); continue
        if cur is not None and line.strip():
            res[cur] = line.strip()
            cur = None
    return res
def lengths():
    out = subprocess.run(['llvm-objdump', '-d', o], capture_output=True, text=True).stdout
    res = {}; cur = None; pend = None
    for line in out.split('\n'):
        m = re.match(r'^[0-9a-f]+ <c(\d+)>:', line)
        if m:
            cur = int(m.group(1)); pend = None; continue
        m2 = re.match(r'^\s+[0-9a-f]+:\s*((?:[0-9a-f]{2}(?: |\t|$))+)\s*(.*)$', line)
        if m2:
            n = len(m2.group(1).split())
            if cur is not None:
                res[cur] = n; pend = cur; cur = None
            elif pend is not None and m2.group(2).strip() == '':
                res[pend] += n
            else:
                pend = None
    return res
att = parse([]); intel = parse(['-M', 'intel']); lens = lengths()
def clean(t):
    if t.startswith('<unknown>'): return '?'
    t = re.sub(r'\s*#.*$', '', t); t = re.sub(r'\s*<[^>]*>', '', t)
    return re.sub(r'\s+', ' ', t).strip()
with open(outp, 'w') as f:
    for i, hx in enumerate(cases):
        a = clean(att.get(i, '?')); n = lens.get(i, 0) if a != '?' else 0
        f.write(f'{hx}\t{n}\t{a}\t{clean(intel.get(i, "?"))}\n')
