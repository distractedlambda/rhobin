# Generates EVEX table entries (in rhobin/x86's notation) from LLVM's
# decoding of genevex.py's enumeration (as llvmdis.py prints it): for each
# map, pp, and opcode, the forms by ModRM (register or memory, and ModRM.reg
# where it selects the instruction), L'L, and W, with operand kinds from
# which field each register's number comes from, sizes generalized over
# the vector length where they can be, and EVEX's flags from the masked,
# zeroing, and EVEX.b variants. Prints warnings on stderr.
# usage: python3 genevex_tables.py evex.tsv > entries.txt
import sys, re, collections
rows = [l.rstrip('\n').split('\t') for l in open(sys.argv[1])]
VAR = {(0, 0, 0): 'base', (1, 0, 0): 'k', (1, 1, 0): 'kz', (0, 0, 1): 'b'}
D = collections.defaultdict(dict)   # (mm,pp,op) -> {(isreg, reg, LL, W, var): (att, intel)}
for hx, n, att, intel in rows:
    if n == '0': continue
    b = bytes.fromhex(hx)
    p0, p1, p2, op, modrm = b[1], b[2], b[3], b[4], b[5]
    mm = p0 & 7; W = p1 >> 7; pp = p1 & 3
    z = p2 >> 7; LL = (p2 >> 5) & 3; bb = (p2 >> 4) & 1; aaa = p2 & 7
    isreg = (modrm >> 6) == 3; reg = (modrm >> 3) & 7
    D[(mm, pp, op)][(isreg, reg, LL, W, VAR[(1 if aaa else 0, z, bb)])] = (att, intel)

GPR = {}
for size, names in ((64, 'rax rcx rdx rbx rsp rbp rsi rdi'), (32, 'eax ecx edx ebx esp ebp esi edi'),
                    (16, 'ax cx dx bx sp bp si di'), (8, 'al cl dl bl spl bpl sil dil')):
    for i, nm in enumerate(names.split()): GPR[nm] = (size, i)
PTR = {'byte': 8, 'word': 16, 'dword': 32, 'qword': 64, 'xmmword': 128, 'ymmword': 256, 'zmmword': 512, 'tbyte': 80}
SZ = {8: 'b', 16: 'w', 32: 'd', 64: 'q', 128: 'x', 256: 'qq', 512: 'zz', 0: ''}
VEC = {'xmm': 128, 'ymm': 256, 'zmm': 512}

def split_ops(t):
    t = t.strip()
    pfx = ''
    if t.startswith('{'):
        pfx, t = t.split(' ', 1)
    parts = t.split(' ', 1)
    mn = parts[0]; ops = [o.strip() for o in parts[1].split(', ')] if len(parts) > 1 else []
    return pfx, mn, ops

def parse_op(o, isreg, regval):
    """-> (kind, size, field) or None if unknown. size: bits (vector reg size for regs)."""
    o = re.sub(r' \{k1\}( \{z\})?$', '', o)
    m = re.match(r'^(xmm|ymm|zmm)(\d+)$', o)
    if m:
        return ('vec', VEC[m.group(1)], int(m.group(2)))
    m = re.match(r'^k(\d)$', o)
    if m:
        return ('mask', 0, int(m.group(1)))
    if o in GPR:
        return ('gpr', GPR[o][0], GPR[o][1])
    m = re.match(r'^(?:(\w+) ptr )?\[rax\](\{1to\d+\})?$', o)
    if m:
        return ('mem', PTR[m.group(1)] if m.group(1) else 0, None)
    if re.match(r'^0x45$', o):
        return ('imm', 8, None)
    if re.match(r'^\{(rn|rd|ru|rz)?-?sae\}$', o):
        return ('rc', 0, o)
    return None

def field_of(kind, num, isreg, regval):
    if kind == 'mem': return 'rm'
    if num == 2 and isreg: return 'rm'
    if num == regval and regval not in (0, 2): return 'reg'
    if num == 0: return 'vvvv'
    return None

KIND = {('vec', 'reg'): 'V', ('vec', 'vvvv'): 'H', ('vec', 'rm'): 'U',
        ('mask', 'reg'): 'KG', ('mask', 'vvvv'): 'KH', ('mask', 'rm'): 'KR',
        ('gpr', 'reg'): 'G', ('gpr', 'vvvv'): 'B', ('gpr', 'rm'): 'R', ('mem', 'rm'): 'M'}

warnings = []
def form(recs, isreg, regval, LL, W, key):
    """Concrete form: (pfx, intel, att, [(kindletters, size, isvec)], flags, rc_pos, rc_kind) or None."""
    base = recs.get((isreg, regval, LL, W, 'base'))
    if not base: return None
    att, intel = base
    pfx, mn, ops = split_ops(intel)
    apfx, amn, aops = split_ops(att)
    specs = []
    anyvec = False
    for o in ops:
        p = parse_op(o, isreg, regval)
        if p is None:
            warnings.append(f'{key} {isreg} {regval} {LL} {W}: unknown operand {o!r} in {intel!r}'); return None
        kind, size, num = p
        if kind == 'imm':
            specs.append(('I', 8, False)); continue
        f = field_of(kind, num, isreg, regval)
        if f is None:
            warnings.append(f'{key} {isreg} {regval} {LL} {W}: unknown field {o!r} in {intel!r}'); return None
        if kind == 'vec' or (kind == 'mem' and size >= 128): anyvec = True
        specs.append((KIND[(kind, f)], size, kind in ('vec', 'mem')))
    flags = []
    if (isreg, regval, LL, W, 'k') in recs: flags.append('k')
    if (isreg, regval, LL, W, 'kz') in recs: flags.append('kz')
    rc = None
    # (With b = 1, a register form's L'L is the rounding mode, so any LL's
    # b = 1 form says whether rounding applies.)
    b = recs.get((isreg, regval, LL, W, 'b'))
    if isreg:
        for LL2 in range(3):
            b = b or recs.get((isreg, regval, LL2, W, 'b'))
    if b:
        _, _, bops = split_ops(b[1])
        if isreg:
            for i, o in enumerate(bops):
                if re.match(r'^\{r.-sae\}$', o): rc = (i, 'RC')
                elif o == '{sae}': rc = (i, 'SAE')
            if rc is None: warnings.append(f'{key}: b=1 reg form without rounding: {b[1]!r}')
        else:
            for o in bops:
                m = re.match(r'^(\w+) ptr \[rax\]\{1to(\d+)\}$', o)
                if m: flags.append('b%d' % (PTR[m.group(1)] // 8))
            if not any(f.startswith('b') for f in flags): warnings.append(f'{key}: b=1 mem form without broadcast: {b[1]!r}')
    if is_noexact(key, isreg, W): flags.append('noexact')
    return dict(pfx=pfx, intel=mn, att=amn, specs=specs, flags=flags, rc=rc, anyvec=anyvec)

def conc_spec(f):
    ops = []
    for k, size, vec in f['specs']:
        ops.append(k + (SZ[size] if k not in ('KG', 'KH', 'KR') else ''))
    return ops

def vreg(s): return 128 if s <= 128 else s

def abstract(fs):
    """fs: {LL: form}; try to express with l/h/u/e sizes. -> list of op strings or None"""
    lls = sorted(fs)
    f0 = fs[lls[0]]
    for LL in lls:
        f = fs[LL]
        if (f['intel'], f['pfx'], f['flags'], f['rc'], len(f['specs'])) != (f0['intel'], f0['pfx'], f0['flags'], f0['rc'], len(f0['specs'])):
            return None
        if [s[0] for s in f['specs']] != [s[0] for s in f0['specs']]: return None
    att_suffix = None
    if any(fs[LL]['att'] != f0['intel'] for LL in lls):
        # AT&T names differing by x/y/z suffix by LL on memory forms
        if all(fs[LL]['att'] == f0['intel'] + ['x', 'y', ''][LL] for LL in lls):
            att_suffix = 'vlsuffix'
        elif all(fs[LL]['att'] == f0['intel'] + 'xyz'[LL] for LL in lls):
            att_suffix = 'vlsuffixz'
        elif all(fs[LL]['att'] == f0['att'] for LL in lls):
            att_suffix = None
        else:
            return None
    ops = []
    for i, (k, size, vec) in enumerate(f0['specs']):
        sizes = {LL: fs[LL]['specs'][i][1] for LL in lls}
        if len(set(sizes.values())) == 1 or not vec:
            if len(set(sizes.values())) != 1: return None
            ops.append(k + (SZ[sizes[lls[0]]] if k not in ('KG', 'KH', 'KR') else '')); continue
        code = None
        for c, div in (('l', 1), ('h', 2), ('u', 4), ('e', 8)):
            if all((vreg((128 << LL) // div) if k != 'M' else (128 << LL) // div) == sizes[LL] for LL in lls):
                code = c; break
        if code is None: return None
        ops.append(k + code)
    return ops, att_suffix

# Register forms that are the reverse of the ones that LLVM assembles by
# default (selected with a `.s` suffix).
REV = {(1, 0, 0x11), (1, 1, 0x11), (1, 2, 0x11), (1, 3, 0x11), (1, 0, 0x29), (1, 1, 0x29),
       (1, 1, 0x7F), (1, 2, 0x7F), (1, 3, 0x7F), (5, 2, 0x11), (1, 1, 0xD6)}
# Forms (key, register form?, W) that LLVM decodes but assembles otherwise
# (aliases of other encodings); None for either.
NOEXACT = {((1, 1, 0xD6), False, 0), ((1, 1, 0x5B), None, 1), ((1, 1, 0x6E), False, 1),
           ((1, 1, 0x7E), False, 1), ((1, 2, 0x7E), False, 0), ((3, 1, 0x15), True, None),
           ((5, 1, 0x5B), None, 1), ((5, 2, 0x6E), False, None), ((5, 2, 0x7E), None, None)}
def is_noexact(key, isreg, W):
    return any(k == key and r in (None, isreg) and w in (None, W) for k, r, w in NOEXACT)
CUR = {}
def entry_str(f, ops, att_suffix=None):
    name = f['intel']
    if f['att'] != f['intel'] and att_suffix is None:
        if f['att'][:-1] == f['intel'] and f['att'][-1] in 'xy':
            att_suffix = 'vlsuffix'
        elif f['att'] == f['intel'] + 'z':
            att_suffix = 'vlsuffixz'
        else:
            name += '/' + f['att']
    ops = list(ops)
    if f['rc']:
        ops.insert(f['rc'][0], f['rc'][1])
    s = name + (' ' + ','.join(ops) if ops else '')
    flags = list(f['flags'])
    if att_suffix: flags.append(att_suffix)
    if f['pfx'] == '{evex}': flags.append('evexpfx')
    if CUR.get('rev'): flags.append('rev')
    # Compressing and expanding scale an 8-bit displacement by the element.
    m = re.match(r'^v(p?)(compress|expand)(b|w|d|q|ps|pd)$', f['intel'])
    if m: flags.append('e' + str({'b': 1, 'w': 2, 'd': 4, 'q': 8, 'ps': 4, 'pd': 8}[m.group(3)]))
    r = '"' + s + (' ' + ' '.join(flags) if flags else '') + '"'
    # (MOVRS exists only in 64-bit mode.)
    return f'modes({r}, #false)' if f['intel'].startswith('vmovrs') else r

# Outside 64-bit mode, W is ignored by `vmovd`, and by the conversions of an
# integer in memory (whose AT&T name has its size as a suffix), so that
# their 64-bit forms are 32-bit there. (The conversions to or from a 64-bit
# register, on the other hand, are left as they are, for the decoder to
# reject.)
W_IGNORED_32 = {(1, 1, 0x6E), (1, 1, 0x7E)}
def w_ignored_32(f1, ops1):
    return CUR['key'] in W_IGNORED_32 or (f1['att'] == f1['intel'] + 'q' and 'Mq' in ops1)

def wnode(f0, f1, ops0, ops1, sfx0, sfx1):
    e0 = f0 and entry_str(f0, ops0, sfx0)
    e1 = f1 and entry_str(f1, ops1, sfx1)
    if e0 == e1: return e0
    if e0 and e1 and w_ignored_32(f1, ops1):
        e1 = f'modes({e1}, {e0[:-1]} noexact")'
    return f'wsplit({e0 or "#false"}, {e1 or "#false"})'

def key_has_vec(recs, key):
    for (isreg, reg, LL, W, var), (att, intel) in recs.items():
        if var == 'base' and re.search(r'\b[xyz]mm\d', intel): return True
    return False

def lw_node(recs, isreg, regval, key):
    fs = {}
    if not key_has_vec(recs, key): return None
    for LL in range(3):
        for W in range(2):
            f = form(recs, isreg, regval, LL, W, key)
            if f: fs[(LL, W)] = f
    if not fs: return None
    lls = sorted(set(LL for LL, W in fs))
    # try to abstract across LL for each W
    byW = {W: {LL: fs[(LL, W)] for LL in lls if (LL, W) in fs} for W in (0, 1)}
    # require same LL presence for both W (if both present)
    absW = {}
    ok = True
    for W in (0, 1):
        if byW[W]:
            a = abstract(byW[W])
            if a is None: ok = False
            absW[W] = a
    presence = {W: tuple(sorted(byW[W])) for W in (0, 1) if byW[W]}
    if ok and len(set(presence.values())) == 1:
        pres = list(presence.values())[0]
        f0 = byW[0] and byW[0][pres[0]]; f1 = byW[1] and byW[1][pres[0]]
        n = wnode(f0, f1, absW[0][0] if f0 else None, absW[1][0] if f1 else None,
                  absW[0][1] if f0 else None, absW[1][1] if f1 else None)
        if pres == (0, 1, 2): return n
        return 'vl(' + ', '.join(n if LL in pres else '#false' for LL in range(3)) + ')'
    # per-LL concrete
    parts = []
    for LL in range(3):
        f0 = fs.get((LL, 0)); f1 = fs.get((LL, 1))
        if not f0 and not f1: parts.append('#false'); continue
        parts.append(wnode(f0, f1, f0 and conc_spec(f0), f1 and conc_spec(f1), None, None))
    return 'vl(' + ', '.join(parts) + ')'

def is_group(recs, isreg):
    sig = {}
    for reg in range(8):
        s = []
        for LL in range(3):
            for W in range(2):
                b = recs.get((isreg, reg, LL, W, 'base'))
                s.append(b and split_ops(b[1])[1])
        sig[reg] = tuple(s)
    return len(set(sig.values())) > 1, sig

out = []
# vp2intersect, whose destination is a pair of mask registers, and the
# AVX512-BMM instructions, whose displacements LLVM scales oddly.
SKIP = {(2, 3, 0x68), (6, 0, 0x80)}
for key in sorted(D):
    if key in SKIP: continue
    recs = D[key]
    mm, pp, op = key
    CUR['key'] = key
    nodes = {}
    for isreg in (False, True):
        CUR['rev'] = isreg and key in REV
        grp, sig = is_group(recs, isreg)
        if grp:
            sub = [lw_node(recs, isreg, r, key) for r in range(8)]
            nodes[isreg] = None if all(s is None for s in sub) else 'grp(' + ', '.join(s or '#false' for s in sub) + ')'
        else:
            nodes[isreg] = lw_node(recs, isreg, 1, key)
    m, r = nodes[False], nodes[True]
    if not m and not r: continue
    if m == r: n = m
    else: n = f'mod({m or "#false"}, {r or "#false"})'
    out.append(f'  put({mm}, {["p_none", "p_66", "p_f3", "p_f2"][pp]}, 0x{op:02X}, {n})')
print('\n'.join(out))
for w in warnings[:50]: print('//WARN', w, file=sys.stderr)
print(len(warnings), 'warnings', file=sys.stderr)
