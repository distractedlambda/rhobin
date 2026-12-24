#lang info

(define collection 'multi)

(define license 'MIT)

;; The benchmarks are ordinary modules, so what they use is a runtime
;; dependency.
(define deps
  '("base"
    "profile-lib"
    "rhobin-aarch64-common-lib"
    "rhobin-aarch64-decode-lib"
    "rhobin-aarch64-lib"
    "rhobin-aarch64-text-lib"
    "rhobin-common-lib"
    "rhobin-disasm-assembly-lib"
    "rhobin-disasm-common-lib"
    "rhobin-disasm-decode-lib"
    "rhobin-disasm-lib"
    "rhobin-disasm-text-lib"
    "rhobin-elf-builder-lib"
    "rhobin-elf-common-lib"
    "rhobin-elf-decode-lib"
    "rhobin-elf-lib"
    "rhobin-jitlink-core-lib"
    "rhobin-jitlink-elf-lib"
    "rhobin-jitlink-lib"
    "rhobin-jitlink-macho-lib"
    "rhobin-llvm-builder-lib"
    "rhobin-llvm-common-lib"
    "rhobin-llvm-decode-lib"
    "rhobin-llvm-lib"
    "rhobin-llvm-text-lib"
    "rhobin-macho-builder-lib"
    "rhobin-macho-common-lib"
    "rhobin-macho-decode-lib"
    "rhobin-macho-lib"
    "rhobin-x86-common-lib"
    "rhobin-x86-decode-lib"
    "rhobin-x86-lib"
    "rhobin-x86-text-lib"
    "rhombus-lib"))

(define build-deps
  '("rhombus"
    "rhombus-ffi"
    "rhombus-scribble-lib"))
