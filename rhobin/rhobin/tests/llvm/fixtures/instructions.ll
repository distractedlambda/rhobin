; Every supported instruction, with each of its flags, plus unnamed values
; (parameters, blocks, and instructions numbered together), forward
; references (from phis), sync scopes, and operand bundles.
source_filename = "instructions.ll"
target datalayout = "e-m:e-i8:8:32-i16:16:32-i64:64-i128:128-n32:64-S128-Fn32"
target triple = "aarch64-unknown-linux-gnu"

%pair = type { i32, ptr }

@g = global i32 0

declare void @use(...)
declare i32 @callee(i32, ptr)
declare float @fcallee(float)
declare void @llvm.assume(i1)
declare i32 @__gxx_personality_v0(...)

define i32 @arith(i32 %a, i32 %b, float %x, float %y, <4 x i32> %v) {
entry:
  %add = add i32 %a, %b
  %add.nuw = add nuw i32 %a, %b
  %add.nsw = add nsw i32 %a, %b
  %sub = sub nuw nsw i32 %a, %b
  %mul = mul nsw i32 %a, %b
  %shl = shl nuw i32 %a, 3
  %udiv = udiv exact i32 %a, %b
  %sdiv = sdiv i32 %a, %b
  %urem = urem i32 %a, %b
  %srem = srem i32 %a, %b
  %lshr = lshr exact i32 %a, 1
  %ashr = ashr i32 %a, 2
  %and = and i32 %a, %b
  %or = or disjoint i32 %a, %b
  %or2 = or i32 %a, 7
  %xor = xor i32 %a, -1
  %vadd = add <4 x i32> %v, splat (i32 1)
  %fadd = fadd fast float %x, %y
  %fsub = fsub nnan ninf float %x, %y
  %fmul = fmul nsz arcp float %x, %y
  %fdiv = fdiv contract afn float %x, %y
  %frem = frem reassoc float %x, %y
  %fneg = fneg nnan float %x
  %fneg2 = fneg float %y
  ret i32 %add
}

define void @casts(i64 %i, i32 %j, ptr %p, float %f, double %d, <2 x i32> %v) {
  %1 = trunc i64 %i to i32
  %2 = trunc nuw nsw i64 %i to i16
  %3 = zext i32 %j to i64
  %4 = zext nneg i32 %j to i64
  %5 = sext i32 %j to i64
  %6 = fptoui float %f to i32
  %7 = fptosi double %d to i64
  %8 = uitofp nneg i32 %j to float
  %9 = uitofp i32 %j to double
  %10 = sitofp ninf i32 %j to float
  %11 = fptrunc nnan double %d to float
  %12 = fpext float %f to double
  %13 = ptrtoint ptr %p to i64
  %14 = inttoptr i64 %i to ptr
  %15 = bitcast <2 x i32> %v to i64
  %16 = addrspacecast ptr %p to ptr addrspace(1)
  %17 = ptrtoaddr ptr %p to i64
  %18 = uitofp ninf nneg i32 %j to float
  ret void
}

define i1 @compares(i32 %a, i32 %b, float %x, float %y, <4 x float> %v) {
  %eq = icmp eq i32 %a, %b
  %ne = icmp ne i32 %a, %b
  %ugt = icmp samesign ugt i32 %a, %b
  %uge = icmp uge i32 %a, %b
  %ult = icmp ult i32 %a, %b
  %ule = icmp ule i32 %a, %b
  %sgt = icmp sgt i32 %a, %b
  %sge = icmp sge i32 %a, %b
  %slt = icmp slt i32 %a, %b
  %sle = icmp sle i32 %a, %b
  %f0 = fcmp false float %x, %y
  %f1 = fcmp oeq float %x, %y
  %f2 = fcmp nnan ogt float %x, %y
  %f3 = fcmp oge float %x, %y
  %f4 = fcmp olt float %x, %y
  %f5 = fcmp ole float %x, %y
  %f6 = fcmp one float %x, %y
  %f7 = fcmp ord float %x, %y
  %f8 = fcmp uno float %x, %y
  %f9 = fcmp ueq float %x, %y
  %f10 = fcmp ugt float %x, %y
  %f11 = fcmp uge float %x, %y
  %f12 = fcmp ult float %x, %y
  %f13 = fcmp ule float %x, %y
  %f14 = fcmp une float %x, %y
  %f15 = fcmp true float %x, %y
  %vc = fcmp fast olt <4 x float> %v, zeroinitializer
  %sel = select i1 %eq, i32 %a, i32 %b
  %fsel = select nnan i1 %ne, float %x, float %y
  %vsel = select <4 x i1> %vc, <4 x float> %v, <4 x float> zeroinitializer
  ret i1 %eq
}

define i32 @control(i32 %n, ptr %addr) {
entry:
  switch i32 %n, label %default [
    i32 0, label %zero
    i32 1, label %one
    i32 -7, label %one
  ]

zero:
  br label %loop

one:
  indirectbr ptr %addr, [label %zero, label %default]

loop:
  %i = phi i32 [ 0, %zero ], [ %next, %loop ]
  %next = add i32 %i, 1
  %done = icmp eq i32 %next, %n
  br i1 %done, label %default, label %loop

default:
  %r = phi i32 [ 0, %entry ], [ %next, %loop ], [ 1, %one ]
  ret i32 %r
}

define float @fphi(i1 %c, float %x) {
entry:
  br i1 %c, label %a, label %b
a:
  br label %b
b:
  %p = phi nnan float [ %x, %entry ], [ 1.0, %a ]
  ret float %p
}

define void @unnamed(i32, ptr) {
  %3 = add i32 %0, 1
  br label %4

4:
  store i32 %3, ptr %1
  %5 = load i32, ptr %1
  call void (...) @use(i32 %5)
  br label %named

named:
  %6 = add i32 %5, %3
  unreachable
}

define void @memory(ptr %p, i32 %v, i64 %n) {
  %a1 = alloca i32
  %a2 = alloca i32, align 16
  %a3 = alloca i8, i64 %n, align 8
  %a4 = alloca i32, i32 4, addrspace(5)
  %a5 = alloca inalloca i32
  %a6 = alloca swifterror ptr, align 8
  %l1 = load i32, ptr %p
  %l2 = load volatile i32, ptr %p, align 4
  %l3 = load atomic i32, ptr %p unordered, align 4
  %l4 = load atomic volatile i32, ptr %p syncscope("singlethread") acquire, align 4
  %l5 = load atomic i32, ptr %p syncscope("agent") seq_cst, align 4
  store i32 %v, ptr %p
  store volatile i32 %v, ptr %p, align 2
  store atomic i32 %v, ptr %p monotonic, align 4
  store atomic volatile i32 %v, ptr %p syncscope("agent") release, align 4
  fence acquire
  fence syncscope("singlethread") release
  fence acq_rel
  fence syncscope("agent") seq_cst
  %x1 = cmpxchg ptr %p, i32 0, i32 %v seq_cst seq_cst
  %x2 = cmpxchg weak volatile ptr %p, i32 0, i32 %v syncscope("singlethread") acq_rel monotonic, align 8
  %r0 = atomicrmw xchg ptr %p, i32 %v seq_cst
  %r1 = atomicrmw add ptr %p, i32 %v monotonic
  %r2 = atomicrmw sub ptr %p, i32 %v acquire
  %r3 = atomicrmw and ptr %p, i32 %v release
  %r4 = atomicrmw nand ptr %p, i32 %v acq_rel
  %r5 = atomicrmw or ptr %p, i32 %v seq_cst
  %r6 = atomicrmw xor ptr %p, i32 %v seq_cst
  %r7 = atomicrmw max ptr %p, i32 %v seq_cst
  %r8 = atomicrmw min ptr %p, i32 %v seq_cst
  %r9 = atomicrmw umax ptr %p, i32 %v seq_cst
  %r10 = atomicrmw umin ptr %p, i32 %v seq_cst
  %r11 = atomicrmw volatile uinc_wrap ptr %p, i32 %v syncscope("agent") seq_cst, align 8
  %r12 = atomicrmw udec_wrap ptr %p, i32 %v seq_cst
  %r13 = atomicrmw usub_cond ptr %p, i32 %v seq_cst
  %r14 = atomicrmw usub_sat ptr %p, i32 %v seq_cst
  %f0 = atomicrmw fadd ptr %p, float 1.0 seq_cst
  %f1 = atomicrmw fsub ptr %p, float 1.0 seq_cst
  %f2 = atomicrmw fmax ptr %p, float 1.0 seq_cst
  %f3 = atomicrmw fmin ptr %p, float 1.0 seq_cst
  %f4 = atomicrmw fmaximum ptr %p, float 1.0 seq_cst
  %f5 = atomicrmw fminimum ptr %p, float 1.0 seq_cst
  %f6 = atomicrmw fmaximumnum ptr %p, float 1.0 seq_cst
  %f7 = atomicrmw fminimumnum ptr %p, float 1.0 seq_cst
  ret void
}

define ptr @geps(ptr %p, i64 %i, <2 x ptr> %vp, <2 x i64> %vi) {
  %g1 = getelementptr i32, ptr %p, i64 %i
  %g2 = getelementptr inbounds %pair, ptr %p, i64 %i, i32 1
  %g3 = getelementptr nusw nuw [4 x i32], ptr %p, i64 0, i64 %i
  %g4 = getelementptr inbounds nuw i8, ptr %p, i64 4
  %g5 = getelementptr i32, ptr %p, <2 x i64> %vi
  %g6 = getelementptr i32, <2 x ptr> %vp, i64 1
  %g7 = getelementptr i8, ptr %p
  ret ptr %g1
}

define void @aggregates(%pair %s, [3 x i32] %a, <4 x i32> %v, <vscale x 4 x i32> %sv) {
  %e1 = extractvalue %pair %s, 1
  %e2 = extractvalue [3 x i32] %a, 2
  %i1 = insertvalue %pair %s, i32 7, 0
  %i2 = insertvalue { i32, { i8, i64 } } poison, i64 3, 1, 1
  %e3 = extractvalue { i32, { i8, i64 } } %i2, 1, 0
  %x1 = extractelement <4 x i32> %v, i32 3
  %x2 = insertelement <4 x i32> %v, i32 9, i64 0
  %s1 = shufflevector <4 x i32> %v, <4 x i32> poison, <2 x i32> <i32 3, i32 poison>
  %s2 = shufflevector <4 x i32> %v, <4 x i32> %x2, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %s3 = shufflevector <4 x i32> %v, <4 x i32> %v, <4 x i32> zeroinitializer
  %s4 = shufflevector <vscale x 4 x i32> %sv, <vscale x 4 x i32> poison, <vscale x 4 x i32> zeroinitializer
  %s5 = shufflevector <4 x i32> %v, <4 x i32> %v, <3 x i32> poison
  %fr = freeze i32 %e2
  ret void
}

define i32 @calls(i32 %a, ptr %p, ptr %ap) {
entry:
  %c1 = call i32 @callee(i32 %a, ptr %p)
  %c2 = tail call fastcc i32 @callee(i32 1, ptr null)
  %c3 = notail call i32 @callee(i32 %a, ptr %p) #0
  call void (...) @use(i32 %a, ptr %p, float 1.0)
  %c4 = call nnan float @fcallee(float 2.0)
  %c5 = call i32 %p(i32 %a, ptr %p)
  %c6 = call i32 asm sideeffect "mov $0, $1", "=r,r"(i32 %a)
  %c7 = call i32 asm alignstack inteldialect "nop", "=r"()
  call void @llvm.assume(i1 true) [ "align"(ptr %p, i64 8), "nonnull"(ptr %p) ]
  %c8 = call i32 @callee(i32 %a, ptr %p) [ "deopt"(i32 %a, i32 7), "custom"() ]
  %va = va_arg ptr %ap, i32
  br label %next

next:
  ret i32 %c8
}

define i32 @forward(i32 %a, ptr %p) {
  %r = musttail call i32 @callee(i32 %a, ptr %p)
  ret i32 %r
}

define void @exceptions(ptr %p) personality ptr @__gxx_personality_v0 {
entry:
  %r = invoke i32 @callee(i32 1, ptr %p) [ "deopt"(i32 1) ]
          to label %ok unwind label %bad

ok:
  invoke void (...) @use() to label %done unwind label %bad2

bad:
  %lp = landingpad { ptr, i32 }
          cleanup
          catch ptr @g
          filter [1 x ptr] [ptr @g]
  resume { ptr, i32 } %lp

bad2:
  %lp2 = landingpad { ptr, i32 } catch ptr null
  resume { ptr, i32 } %lp2

done:
  %r2 = invoke coldcc i32 asm "nop", "=r"() to label %done2 unwind label %bad2

done2:
  ret void
}

attributes #0 = { nounwind }
