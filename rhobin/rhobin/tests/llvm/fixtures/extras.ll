; Global-value extras and module asm properties: ifuncs (named and unnamed,
; with partitions and metadata), partitions of every kind of global value,
; prefix data, prologue data, and preferred alignments of functions, and
; sanitizer metadata, code models, and attributes of global variables.
target triple = "aarch64-unknown-linux-gnu"

module asm "  .text"
module asm(target_cpu: "cortex-a57", target_features: "+crc")
    "  crc32b w0, w0, w1"
    "  crc32h w0, w0, w1"
module asm(target_features: "+sve")
    "  ptrue p0.b"
module asm "  nop"

%pair = type { i32, ptr }

@g = global i32 0, partition "part1"
@sanitized = global [4 x i8] zeroinitializer, no_sanitize_address, no_sanitize_hwaddress
@tagged = global i32 1, sanitize_memtag, sanitize_address_dyninit
@small = global i32 2, code_model "small"
@large = internal global i32 3, partition "part2", code_model "large"
@attrs = global i32 4, align 4 #0
@all = global i64 5, section "data.all", partition "p", align 8, code_model "medium", no_sanitize_address #1
@0 = global i32 6, code_model "tiny"
@kernel = global i32 7, code_model "kernel"

@alias = alias i32, ptr @g, partition "part1"

@f.ifunc = ifunc void (), ptr @resolver
@local.ifunc = internal ifunc i32 (i32), ptr @resolver, !custom !0
@part.ifunc = weak_odr hidden ifunc void (), ptr @resolver, partition "part3"
@1 = protected ifunc void (), ptr @resolver

define ptr @resolver() personality ptr @g {
  ret ptr @prefixed
}

define void @prefixed() prefix i32 123 {
  ret void
}

define void @prologued() prologue %pair { i32 7, ptr @g } {
  ret void
}

define void @both() partition "part1" align 16 prefalign(32) prefix [2 x i8] c"ab" prologue i8 144 {
  ret void
}

declare void @decl() partition "part4" prefix i64 1

attributes #0 = { "bss-section"="my_bss" "data-section"="my_data" }
attributes #1 = { "rodata-section"="ro" }

!0 = !{!"ifunc"}
