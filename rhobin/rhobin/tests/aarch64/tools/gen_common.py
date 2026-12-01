# Reads the instruction records of LLVM's AArch64 target from the JSON that
# `llvm-tblgen --dump-json` writes for AArch64.td: for each real (non-pseudo)
# 32-bit instruction, its bit pattern, where its operand fields lie, its
# operand classes, assembly string, constraints, and Unpredictable mask.
import json, collections
D=None
def load(path):
    global D
    if D is None:
        d=json.load(open(path))
        insts=d['!instanceof']['Instruction']
        out={}
        for n in insts:
            r=d[n]
            if r.get('isPseudo') or r.get('isCodeGenOnly'): continue
            inst=r.get('Inst')
            if not inst or len(inst)!=32: continue
            pat=[];fields=collections.OrderedDict()
            for pos in range(31,-1,-1):
                b=inst[pos]
                if isinstance(b,int): pat.append(str(b)); continue
                if b is None: pat.append('x'); continue
                if isinstance(b,dict) and b.get('kind')=='varbit': v=b['var']; i=b['index']
                elif isinstance(b,dict) and b.get('kind')=='var': v=b['var']; i=0
                else: pat.append('x'); continue
                pat.append('x')
                fields.setdefault(v,{})[i]=pos
            def ops(lst):
                res=[]
                for a in lst['args']:
                    x=a[0]
                    res.append((x.get('def') or x.get('printable'), a[1]))
                return res
            unp=r.get('Unpredictable')
            um=0
            if unp:
                for i,b in enumerate(unp):
                    if b==1: um|=1<<i
            preds=[p['def'] for p in r.get('Predicates',[])]
            out[n]=dict(pat=''.join(pat),fields={k:dict(v) for k,v in fields.items()},outs=ops(r['OutOperandList']),ins=ops(r['InOperandList']),asm=r.get('AsmString',''),cons=r.get('Constraints',''),ns=r.get('DecoderNamespace',''),unp=um,preds=preds,size=r.get('Size'))
        D=out
    return D
def group(p):
    op0=p[3:7]
    if all(a in 'x'+b for a,b in zip(op0,'0010')): return 'sve'
    if op0=='0000' and p[0]=='1': return 'sme'
    return 'other'
def layout(bits):
    # bits: {fieldbit: instbit} -> compact string "hi:lo,..." from field msb
    items=sorted(bits.items(), reverse=True)
    segs=[]
    for fb,ib in items:
        if segs and segs[-1][1]==ib+1 and segs[-1][3]==fb+1:
            segs[-1][1]=ib; segs[-1][3]=fb
        else: segs.append([ib,ib,fb,fb])
    return ','.join('%d'%s[0] if s[0]==s[1] else '%d:%d'%(s[0],s[1]) for s in segs)
