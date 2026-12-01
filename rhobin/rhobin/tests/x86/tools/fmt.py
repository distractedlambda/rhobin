# Wraps genevex_tables.py's put(...) lines at 100 columns, in the style of
# the rest of the tables: break after an opener, and indent 2 past the start
# of the call. usage: python3 fmt.py < entries.txt
import sys, re
def parse(s, i=0):
    # returns (node, i): node = str atom or (name, [args])
    m = re.match(r'\s*("[^"]*"|#false|0x[0-9A-F]+|\d+|[a-z0-9_]+)', s[i:])
    tok = m.group(1); i += m.end()
    if i < len(s) and s[i] == '(':
        i += 1; args = []
        while True:
            a, i = parse(s, i)
            args.append(a)
            while s[i] == ' ': i += 1
            if s[i] == ',': i += 1; continue
            if s[i] == ')': i += 1; break
        return (tok, args), i
    return tok, i
def flat(n):
    if isinstance(n, str): return n
    return n[0] + '(' + ', '.join(flat(a) for a in n[1]) + ')'
def render(n, col, width=100, tail=0):
    """Lines for node n starting at column col; tail = chars that follow on the last line."""
    f = flat(n)
    if col + len(f) + tail <= width or isinstance(n, str):
        return [f]
    name, args = n
    inner = col + 2
    lines = [name + '(']
    # pack short atoms on shared lines where they fit
    cur = None
    for k, a in enumerate(args):
        last = k == len(args) - 1
        t = (1 if last else 1) + (tail if last else 0)
        sub = render(a, inner, width, t)
        if len(sub) == 1 and cur is not None and inner + len(cur) + 2 + len(sub[0]) + t <= width:
            cur = cur + ', ' + sub[0]
            continue
        if cur is not None: lines.append(' ' * inner + cur + ',')
        if len(sub) == 1:
            cur = sub[0]
        else:
            for j, l in enumerate(sub):
                lines.append((' ' * inner if j == 0 else '') + l + (',' if j == len(sub) - 1 and not last else ''))
            cur = None
    if cur is not None: lines.append(' ' * inner + cur)
    lines[-1] = lines[-1] + ')'
    return lines
out = []
for line in sys.stdin:
    line = line.rstrip('\n')
    if not line.strip().startswith('put('): out.append(line); continue
    n, _ = parse(line.strip())
    out.extend('  ' + l if j == 0 else l for j, l in enumerate(render(n, 2)))
print('\n'.join(out))
