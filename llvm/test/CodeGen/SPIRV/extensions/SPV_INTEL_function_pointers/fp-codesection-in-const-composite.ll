; Function pointers in the CodeSectionINTEL address space used in a constant
; aggregate must be used as constituents directly, without being cast to a
; pointer of another storage class.

; RUN: llc -verify-machineinstrs -O0 -mtriple=spirv64-unknown-unknown --spirv-ext=+SPV_INTEL_function_pointers %s -o - | FileCheck %s
; RUN: %if spirv-tools %{ llc -O0 -mtriple=spirv64-unknown-unknown --spirv-ext=+SPV_INTEL_function_pointers %s -o - -filetype=obj | spirv-val %}

; CHECK-DAG: %[[#Int8:]] = OpTypeInt 8 0
; CHECK-DAG: %[[#Int64:]] = OpTypeInt 64 0
; CHECK-DAG: %[[#FnTy:]] = OpTypeFunction %[[#Int64]] %[[#Int64]]
; CHECK-DAG: %[[#FnPtrTy:]] = OpTypePointer CodeSectionINTEL %[[#FnTy]]
; CHECK-DAG: %[[#TableTy:]] = OpTypeStruct %[[#FnPtrTy]] %[[#FnPtrTy]]
; CHECK-DAG: %[[#ArrTy:]] = OpTypeArray %[[#FnPtrTy]] %[[#]]
; CHECK-DAG: %[[#BytesTy:]] = OpTypeArray %[[#Int8]] %[[#]]
; CHECK-DAG: %[[#VTableTy:]] = OpTypeStruct %[[#FnPtrTy]] %[[#BytesTy]] %[[#FnPtrTy]]
; CHECK-DAG: %[[#Fp1:]] = OpConstantFunctionPointerINTEL %[[#FnPtrTy]] %[[#Add1:]]
; CHECK-DAG: %[[#Fp2:]] = OpConstantFunctionPointerINTEL %[[#FnPtrTy]] %[[#Add2:]]
; CHECK-NOT: OpSpecConstantOp
; CHECK-DAG: %[[#TableInit:]] = OpSpecConstantComposite %[[#TableTy]] %[[#Fp1]] %[[#Fp2]]
; CHECK-DAG: %[[#ArrInit:]] = OpSpecConstantComposite %[[#ArrTy]] %[[#Fp1]] %[[#Fp2]]
; CHECK-DAG: %[[#VTableInit:]] = OpSpecConstantComposite %[[#VTableTy]] %[[#Fp1]] %[[#]] %[[#Fp2]]
; CHECK-DAG: OpVariable %[[#]] CrossWorkgroup %[[#TableInit]]
; CHECK-DAG: OpVariable %[[#]] CrossWorkgroup %[[#ArrInit]]
; CHECK-DAG: OpVariable %[[#]] CrossWorkgroup %[[#VTableInit]]
; CHECK-DAG: OpVariable %[[#]] CrossWorkgroup %[[#Fp2]]
; CHECK: %[[#Add1]] = OpFunction %[[#Int64]] None %[[#FnTy]]
; CHECK: %[[#Add2]] = OpFunction %[[#Int64]] None %[[#FnTy]]

@table = addrspace(1) constant <{ ptr addrspace(9), ptr addrspace(9) }> <{ ptr addrspace(9) @add1, ptr addrspace(9) @add2 }>, align 8
@arr = addrspace(1) constant [2 x ptr addrspace(9)] [ptr addrspace(9) @add1, ptr addrspace(9) @add2], align 8
@vtable = addrspace(1) constant <{ ptr addrspace(9), [16 x i8], ptr addrspace(9) }> <{ ptr addrspace(9) @add1, [16 x i8] c"\08\00\00\00\00\00\00\00\08\00\00\00\00\00\00\00", ptr addrspace(9) @add2 }>, align 8
@single = addrspace(1) constant ptr addrspace(9) @add2, align 8

define spir_func i64 @add1(i64 %x) addrspace(9) {
  %r = add i64 %x, 1
  ret i64 %r
}

define spir_func i64 @add2(i64 %x) addrspace(9) {
  %r = add i64 %x, 2
  ret i64 %r
}

define spir_kernel void @k(ptr addrspace(1) %out, i64 %i) addrspace(9) {
  %p1 = getelementptr ptr addrspace(9), ptr addrspace(1) @table, i64 %i
  %f1 = load ptr addrspace(9), ptr addrspace(1) %p1
  %v1 = call spir_func addrspace(9) i64 %f1(i64 40)
  %p2 = getelementptr ptr addrspace(9), ptr addrspace(1) @arr, i64 %i
  %f2 = load ptr addrspace(9), ptr addrspace(1) %p2
  %v2 = call spir_func addrspace(9) i64 %f2(i64 %v1)
  %p3 = getelementptr inbounds i8, ptr addrspace(1) @vtable, i64 24
  %f3 = load ptr addrspace(9), ptr addrspace(1) %p3
  %v3 = call spir_func addrspace(9) i64 %f3(i64 %v2)
  %f4 = load ptr addrspace(9), ptr addrspace(1) @single
  %v4 = call spir_func addrspace(9) i64 %f4(i64 %v3)
  store i64 %v4, ptr addrspace(1) %out
  ret void
}
