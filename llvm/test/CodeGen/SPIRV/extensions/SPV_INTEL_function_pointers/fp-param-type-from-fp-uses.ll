; Functions that are only reachable through function pointers stored in
; constant aggregates (a vtable) and in a global variable.
;
; 1) Using a function as an operand of a call (e.g. of a service intrinsic such
;    as spv_const_composite or spv_init_global) must not be mistaken for a
;    call of that function: the call's other operands must not be used to
;    deduce the function's parameter types. Otherwise data pointer parameters
;    get a function type (or a pointer to a function pointer) as their pointee.
; 2) The type of OpConstantFunctionPointerINTEL fixed by the vtable must be the
;    one of the function's OpFunction.

; RUN: llc -verify-machineinstrs -O0 -mtriple=spirv64-unknown-unknown --spirv-ext=+SPV_INTEL_function_pointers %s -o - | FileCheck %s
; RUN: llc -verify-machineinstrs -O2 -mtriple=spirv64-unknown-unknown --spirv-ext=+SPV_INTEL_function_pointers %s -o - | FileCheck %s

; CHECK-DAG: OpName %[[#Other:]] "other"
; CHECK-DAG: OpName %[[#Write:]] "write"
; CHECK-DAG: OpName %[[#UsePlain:]] "use_plain"

; A function type may only be the pointee of a CodeSectionINTEL pointer.
; CHECK: %[[#Int8:]] = OpTypeInt 8 0
; CHECK: %[[#Ptr:]] = OpTypePointer Generic %[[#Int8]]
; CHECK: %[[#OtherTy:]] = OpTypeFunction %[[#Int8]] %[[#Ptr]] %[[#Ptr]]{{$}}
; CHECK-NOT: OpTypePointer {{Generic|CrossWorkgroup|Function}} %[[#OtherTy]]{{$}}
; CHECK: %[[#WriteTy:]] = OpTypeFunction %[[#Int8]] %[[#Ptr]] %[[#Ptr]] %[[#Int64:]]{{$}}
; CHECK-NOT: OpTypePointer {{Generic|CrossWorkgroup|Function}} %[[#OtherTy]]{{$}}
; CHECK-NOT: OpTypePointer {{Generic|CrossWorkgroup|Function}} %[[#WriteTy]]{{$}}
; CHECK: %[[#UsePlainTy:]] = OpTypeFunction %[[#Int8]] %[[#Ptr]]{{$}}
; CHECK-NOT: OpTypePointer {{Generic|CrossWorkgroup|Function}} %[[#OtherTy]]{{$}}
; CHECK-NOT: OpTypePointer {{Generic|CrossWorkgroup|Function}} %[[#WriteTy]]{{$}}
; CHECK-NOT: OpTypePointer {{Generic|CrossWorkgroup|Function}} %[[#UsePlainTy]]{{$}}
; CHECK-DAG: %[[#WriteFpTy:]] = OpTypePointer CodeSectionINTEL %[[#WriteTy]]{{$}}
; CHECK-DAG: %[[#OtherFpTy:]] = OpTypePointer CodeSectionINTEL %[[#OtherTy]]{{$}}
; CHECK-DAG: %[[#UsePlainFpTy:]] = OpTypePointer CodeSectionINTEL %[[#UsePlainTy]]{{$}}
; CHECK-DAG: OpConstantFunctionPointerINTEL %[[#WriteFpTy]] %[[#Write]]
; CHECK-DAG: OpConstantFunctionPointerINTEL %[[#OtherFpTy]] %[[#Other]]
; CHECK-DAG: OpConstantFunctionPointerINTEL %[[#UsePlainFpTy]] %[[#UsePlain]]
; CHECK-NOT: OpTypePointer {{Generic|CrossWorkgroup|Function}} %[[#OtherTy]]{{$}}
; CHECK-NOT: OpTypePointer {{Generic|CrossWorkgroup|Function}} %[[#WriteTy]]{{$}}
; CHECK-NOT: OpTypePointer {{Generic|CrossWorkgroup|Function}} %[[#UsePlainTy]]{{$}}

; CHECK: %[[#Other]] = OpFunction %[[#Int8]] None %[[#OtherTy]]
; CHECK-NEXT: OpFunctionParameter %[[#Ptr]]
; CHECK-NEXT: OpFunctionParameter %[[#Ptr]]
; CHECK: %[[#Write]] = OpFunction %[[#Int8]] None %[[#WriteTy]]
; CHECK-NEXT: OpFunctionParameter %[[#Ptr]]
; CHECK-NEXT: OpFunctionParameter %[[#Ptr]]
; CHECK-NEXT: OpFunctionParameter %[[#Int64]]
; CHECK: %[[#UsePlain]] = OpFunction %[[#Int8]] None %[[#UsePlainTy]]
; CHECK-NEXT: OpFunctionParameter %[[#Ptr]]

@fp = internal addrspace(1) constant ptr addrspace(9) @use_plain, align 8
@vt = internal addrspace(1) constant <{ [8 x i8], ptr addrspace(9), ptr addrspace(9) }> <{ [8 x i8] zeroinitializer, ptr addrspace(9) @write, ptr addrspace(9) @other }>, align 8

define internal spir_func i8 @other(ptr addrspace(4) %p, ptr addrspace(4) %q) addrspace(9) {
  ret i8 1
}

define internal spir_func i8 @write(ptr addrspace(4) %p, ptr addrspace(4) %q, i64 %n) addrspace(9) {
  %v = load i64, ptr addrspace(4) %p, align 8
  %a = add i64 %v, %n
  store i64 %a, ptr addrspace(4) %p, align 8
  ret i8 0
}

define internal spir_func i8 @use_plain(ptr addrspace(4) %obj) addrspace(9) {
  %data = load ptr addrspace(4), ptr addrspace(4) %obj, align 8
  %vtp = getelementptr inbounds i8, ptr addrspace(4) %obj, i64 8
  %vt = load ptr addrspace(4), ptr addrspace(4) %vtp, align 8
  %slot = getelementptr inbounds i8, ptr addrspace(4) %vt, i64 8
  %f = load ptr addrspace(9), ptr addrspace(4) %slot, align 8
  %r = call spir_func addrspace(9) i8 %f(ptr addrspace(4) %data, ptr addrspace(4) null, i64 2)
  ret i8 %r
}

define internal spir_func i8 @frame(ptr addrspace(4) %data, ptr addrspace(9) %cb) addrspace(9) {
  %obj = alloca [16 x i8], align 8
  %objg = addrspacecast ptr %obj to ptr addrspace(4)
  store ptr addrspace(4) %data, ptr addrspace(4) %objg, align 8
  %vtp = getelementptr inbounds i8, ptr addrspace(4) %objg, i64 8
  store ptr addrspace(4) addrspacecast (ptr addrspace(1) @vt to ptr addrspace(4)), ptr addrspace(4) %vtp, align 8
  %r = call spir_func addrspace(9) i8 %cb(ptr addrspace(4) %objg)
  ret i8 %r
}

define spir_kernel void @k(ptr byval({ [16 x i8] }) align 8 %arg) addrspace(9) {
  %ag = addrspacecast ptr %arg to ptr addrspace(4)
  %out = load ptr addrspace(4), ptr addrspace(4) %ag, align 8
  store i64 40, ptr addrspace(4) %out, align 8
  %cb = load volatile ptr addrspace(9), ptr addrspace(1) @fp, align 8
  %r = call spir_func addrspace(9) i8 @frame(ptr addrspace(4) %out, ptr addrspace(9) %cb)
  ret void
}
