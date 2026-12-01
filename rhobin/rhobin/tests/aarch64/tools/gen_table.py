# Drafts the rows of rhobin-aarch64-lib's SVE or SME encoding table from
# LLVM's TableGen records (see gen_common.py), in the notation of
# rhobin/aarch64/private/decode_table.rhm. Prints the rows to stdout, and a
# count of them and of skipped records to stderr. Usually run through
# regen-tables.sh, which wraps the rows in their module.
# Usage: python3 gen_table.py sve|sme <records.json>
import sys, re, collections
from gen_common import *

which = sys.argv[1]
D = load(sys.argv[2])

SZ = {'8': 'b', '16': 'h', '32': 's', '64': 'd', '128': 'q'}
unhandled = collections.Counter()

def cls_kind(c):
    """LLVM operand class -> (kind, size) in rhobin's notation, or None."""
    m = re.fullmatch(r'MatrixOp(8|16|32|64|128)?', c)
    if m: return ('ZA', SZ[m.group(1)] if m.group(1) else '')
    m = re.fullmatch(r'TileOp(8|16|32|64|128)', c)
    if m: return ('TL', SZ[m.group(1)])
    m = re.fullmatch(r'TileVectorOp([HV])(8|16|32|64|128)', c)
    if m: return ('T' + m.group(1), SZ[m.group(2)])
    m = re.fullmatch(r'uimm(\d+)s(\d+)range', c)
    if m: return ('R:%s' % m.group(2), '')
    m = re.fullmatch(r'ZPR(8|16|32|64)Mul2_(Lo|Hi)', c)
    if m: return ('ZM:2:%d' % (0 if m.group(2) == 'Lo' else 16), SZ[m.group(1)])
    m = re.fullmatch(r'(ZZ|ZZZZ)_([bhsdq])_mul_r_(Lo|Hi)', c)
    if m:
        n = len(m.group(1))
        return ('L:%d:%d:%d' % (n, n, 0 if m.group(3) == 'Lo' else 16), m.group(2))
    m = re.fullmatch(r'(ZZ|ZZZZ)_([bhsdq])_strided', c)
    if m:
        n = len(m.group(1))
        return ('LS:%d:%d' % (n, 16 // n), m.group(2))
    if c == 'ZZ_mul_r': return ('L:2:2', '')
    if c == 'ZZ_Any': return ('L:2:1', '')
    if c == 'ZZZ_Any_3b': return ('L:3:1', '')
    if c == 'ZTR': return ('ZT0', '')
    if c == 'ZK': return ('ZK', '')
    if c == 'MatrixTileList': return ('ML', '')
    m = re.fullmatch(r'ZPR(\d+)', c) or re.fullmatch(r'ZPR[34]b(\d+)', c)
    if m: return ('Z', SZ[m.group(1)])
    if c == 'ZPRAny': return ('Z', '')
    m = re.fullmatch(r'(Z|ZZ|ZZZ|ZZZZ)_([bhsdq])(_mul_r)?', c)
    if m:
        n = len(m.group(1))
        return ('L:%d:%d' % (n, n if m.group(3) else 1), m.group(2))
    m = re.fullmatch(r'PPR(8|16|32|64)', c) or re.fullmatch(r'PPRorPNR(8|16|32|64)', c)
    if m: return ('P', SZ[m.group(1)])
    if c in ('PPRAny', 'PPR3bAny', 'PPRorPNRAny'): return ('P', '')
    m = re.fullmatch(r'PNR(8|16|32|64)(_p8to15)?', c)
    if m: return ('PN:%d' % (8 if m.group(2) else 0), SZ[m.group(1)])
    if c == 'PNRAny_p8to15': return ('PN:8', '')
    if c == 'PNRAny': return ('PN:0', '')
    m = re.fullmatch(r'PP_([bhsd])(_mul_r)?', c)
    if m: return ('PL:2:%d' % (2 if m.group(2) else 1), m.group(1))
    if c == 'GPR64sp': return ('Xsp', '')
    if c in ('GPR64', 'GPR64z'): return ('X', '')
    if c in ('GPR32', 'GPR32z', 'GPR64as32'): return ('W', '')
    if c == 'GPR32sp': return ('Wsp', '')
    m = re.fullmatch(r'GPR64(NoXZR)?shifted(\d+)', c)
    if m: return ('XS:%d%s' % ({8: 0, 16: 1, 32: 2, 64: 3, 128: 4}[int(m.group(2))], ':n' if m.group(1) else ''), '')
    m = re.fullmatch(r'ZPR(32|64)Ext(LSL|SXTW|UXTW)(\d+)(Only)?', c)
    if m:
        k = {8: 0, 16: 1, 32: 2, 64: 3}[int(m.group(3))]
        return ('ZX:%s:%d' % (m.group(2).lower(), k), SZ[m.group(1)])
    m = re.fullmatch(r'FPR(8|16|32|64)(asZPR)?', c)
    if m: return ('F', SZ[m.group(1)])
    if c == 'V128': return ('V', '')
    if re.fullmatch(r'VectorIndex[BHSD]?(32b)?(_timm)?|VectorIndex0(32b)?', c): return ('I', '')
    if re.fullmatch(r'sve_elm_idx_extdup_[bhsdq]|sme_elm_idx0_\d+', c): return ('I', '')
    if c == 'sve_pred_enum': return ('PAT', '')
    if c == 'sve_vec_len_specifier_enum': return ('VLX', '')
    if c == 'sve_prfop': return ('PRF', '')
    if c == 'sve_incdec_imm': return ('MUL', '')
    m = re.fullmatch(r'simm(\d+)s(\d+)', c)
    if m: return ('S:%s' % m.group(2), '')
    if re.fullmatch(r'simm\d+(_\d+b)?', c): return ('S:1', '')
    m = re.fullmatch(r'uimm(\d+)s(\d+)', c)
    if m: return ('U:%s' % m.group(2), '')
    if re.fullmatch(r't?imm(32_)?0_\d+(_64b)?|imm32_0_\d+', c): return ('U:1', '')
    m = re.fullmatch(r'vecshift([RL])(8|16|32|64)', c)
    if m: return (('SHR:%s' if m.group(1) == 'R' else 'SHL:%s') % m.group(2), '')
    if c == 'complexrotateop': return ('ROT:90:0', '')
    if c == 'complexrotateopodd': return ('ROT:180:90', '')
    if c == 'sve_fpimm_zero_one': return ('FC:0:1', '')
    if c == 'sve_fpimm_half_one': return ('FC:0.5:1', '')
    if c == 'sve_fpimm_half_two': return ('FC:0.5:2', '')
    m = re.fullmatch(r'addsub_imm8_opt_lsl_i(\d+)', c)
    if m: return ('AI:%s' % m.group(1), '')
    m = re.fullmatch(r'cpy_imm8_opt_lsl_i(\d+)', c)
    if m: return ('CI:%s' % m.group(1), '')
    if c == 'logical_imm64': return ('LI', '')
    if re.fullmatch(r'fpimm(16|32|64)', c): return ('F8', '')
    m = re.fullmatch(r'MatrixIndexGPR32Op(\d+)_\d+', c)
    if m: return ('WI:%s' % m.group(1), '')
    return None

def bits_str(b):
    return layout(b).replace(',', '+')

def tokens_of(r):
    """The printed operands of a record, as rhobin operand tokens."""
    asm = r['asm']
    m = re.fullmatch(r'(\w+)\{\t(.*)\}', asm, re.S)
    if m: asm = m.group(1) + '\t' + m.group(2)   # a single asm variant
    parts = re.split(r'\s+', asm, maxsplit=1)
    mn = parts[0]
    rest = parts[1] if len(parts) > 1 else ''
    ops = {nm: c for c, nm in r['outs'] + r['ins']}
    ties = {}
    for con in r['cons'].split(','):
        m = re.fullmatch(r'\s*\$(\w+)\s*=\s*\$(\w+)\s*', con)
        if m:
            ties[m.group(2)] = m.group(1)
            ties[m.group(1)] = m.group(1)
    def field(nm):
        f = r['fields'].get(nm)
        if f is None and nm in ties: f = r['fields'].get(ties[nm])
        return f
    def tok(nm):
        c = ops.get(nm)
        if c is None: raise KeyError('no operand ' + nm)
        k = cls_kind(c)
        if k is None:
            unhandled[c] += 1
            raise KeyError('class ' + c)
        kind, size = k
        f = field(nm)
        if f is None and nm == 'offset' and 'imm4' in r['fields']:
            f = r['fields']['imm4']  # (`ldr za[...]` and `str` repeat the offset)
        if f is None:
            if kind in ('I', 'R', 'ZA', 'TL', 'TH', 'TV', 'ZT0') or kind.startswith('R:') or kind.startswith('TL'):
                return kind + '@-' + ('.' + size if size else '')
            if kind.startswith('TL') or kind.startswith('T'):
                return kind + '@-' + ('.' + size if size else '')
            raise KeyError('no field ' + nm)
        return kind + '@' + bits_str(f) + ('.' + size if size else '')
    # split at top-level commas
    items = []
    depth = 0; cur = ''
    for ch in rest:
        if ch in '[{': depth += 1
        if ch in ']}': depth -= 1
        if ch == ',' and depth == 0:
            items.append(cur.strip()); cur = ''
        else: cur += ch
    if cur.strip(): items.append(cur.strip())
    out = []
    for it in items:
        out.append(conv(it, tok))
    return mn, out

def conv(it, tok):
    m = re.fullmatch(r'\$\{?(\w+)\}?(/[mz])?', it)
    if m: return tok(m.group(1)) + (m.group(2) or '')
    m = re.fullmatch(r'\$(\w+)\$(\w+)', it)
    if m: return tok(m.group(1)) + '[' + tok(m.group(2)) + ']'
    m = re.fullmatch(r'\$(\w+)\.(\d+[bhsdq])', it)
    if m: return tok(m.group(1)) + '.' + m.group(2)
    m = re.fullmatch(r'mul \$(\w+)', it)
    if m: return tok(m.group(1))
    m = re.fullmatch(r'\$(\w+)\[\$(\w+), \$(\w+)\]', it)
    if m: return tok(m.group(1)) + '[' + tok(m.group(2)) + ';' + tok(m.group(3)) + ']'
    m = re.fullmatch(r'\$(\w+)\[\$(\w+), \$(\w+),\s*(vgx\d)\]', it)
    if m: return tok(m.group(1)) + '[' + tok(m.group(2)) + ';' + tok(m.group(3)) + ';=' + m.group(4) + ']'
    m = re.fullmatch(r'\$(\w+)\[\$(\w+), mul vl\]', it)
    if m: return tok(m.group(1)) + '[' + tok(m.group(2)) + ';=mul vl]'
    m = re.fullmatch(r'\$(\w+)\[\$(\w+)\]', it)
    if m: return tok(m.group(1)) + '[' + tok(m.group(2)) + ']'
    m = re.fullmatch(r'\\?\{\s*(.*?)\s*\\?\}', it)
    if m:
        inner = conv(m.group(1), tok)
        return inner if inner.startswith('L') else '{' + inner + '}'
    if it.startswith('[') and it.endswith(']'):
        inner = [x.strip() for x in it[1:-1].split(',')]
        res = []
        for x in inner:
            if x == 'mul vl': res.append('=mul vl')
            else: res.append(conv(x, tok))
        return '[' + ', '.join(res) + ']'
    if re.fullmatch(r'#[-0-9.]+|[a-z][a-z0-9]*', it):
        return '=' + it
    raise KeyError('operand ' + it)

rows = []
skipped = collections.Counter()
for n, r in D.items():
    if group(r['pat']) != which: continue
    try:
        mn, toks = tokens_of(r)
    except KeyError as e:
        skipped[str(e)] += 1
        continue
    rows.append((r['pat'], mn, toks, r['unp'], n))

# Collapse the variants of an instruction that differ only in bits 23-22
# (the usual element size), whose tokens' sizes then depend on those bits.
SIZE_RX = re.compile(r'\.([bhsdq])(?=[/\[\],+ ]|$)')
def abstract(t):
    return SIZE_RX.sub('.?', t)
groups = collections.OrderedDict()
for pat, mn, toks, unp, n in rows:
    key = (pat[:8] + '..' + pat[10:], mn, tuple(abstract(t) for t in toks), unp)
    groups.setdefault(key, []).append((pat, toks, n))
out = []
for (kp, mn, atoks, unp), lst in groups.items():
    vals = [p[8:10] for p, _, _ in lst]
    if len(lst) == 1 or 'x' in ''.join(vals) or len(set(vals)) != len(vals):
        for p, toks, n in lst:
            out.append((p, mn, toks, unp, n))
        continue
    by = {int(p[8:10], 2): toks for p, toks, _ in lst}
    newtoks = []
    for i, at in enumerate(atoks):
        sizes = [SIZE_RX.findall(by[v][i]) if v in by else None for v in range(4)]
        present = [s for s in sizes if s is not None]
        if all(s == present[0] for s in present):
            newtoks.append(by[min(by)][i]); continue
        # replace each size occurrence by a 4-char string
        parts = SIZE_RX.split(at.replace('.?', '.Q'))
        cnt = len(present[0])
        res = at
        for j in range(cnt):
            s4 = ''.join(sizes[v][j] if sizes[v] is not None else '-' for v in range(4))
            res = res.replace('.?', '.' + s4, 1)
        newtoks.append(res)
    pat = kp[:8] + ('SS' if len(by) == 4 else 'ZZ') + kp[10:]
    allowed = ''.join(str(v) for v in range(4) if v in by)
    out.append((pat, mn, newtoks, unp, '/'.join(n for _, _, n in lst) + ('' if len(by) == 4 else ' sizes ' + allowed)))

for pat, mn, toks, unp, n in sorted(out):
    pat2 = pat
    if 'ZZ' in pat[8:10]:
        pass
    allowed = ''
    if 'ZZ' == pat[8:10]:
        allowed = ' ^' + n.split(' sizes ')[1]
    print('    "%s %s%s%s%s",' % (pat2, mn, (' ' + ', '.join(toks)) if toks else '', (' !%x' % unp) if unp else '', allowed))
print(len(out), 'rows;', sum(skipped.values()), 'skipped', file=sys.stderr)
for k, v in skipped.most_common(40): print('  ', v, k, file=sys.stderr)
