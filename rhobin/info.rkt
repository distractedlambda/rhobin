#lang info

(define collection 'multi)

(define license 'MIT)

;; The benchmarks are ordinary modules, so what they use is a runtime
;; dependency.
(define deps
  '("base"
    "profile-lib"
    "rhobin-aarch64-lib"
    "rhobin-common-lib"
    "rhobin-disasm-lib"
    "rhobin-elf-lib"
    "rhobin-jitlink-lib"
    "rhobin-llvm-builder-lib"
    "rhobin-llvm-common-lib"
    "rhobin-llvm-decode-lib"
    "rhobin-llvm-lib"
    "rhobin-llvm-text-lib"
    "rhobin-macho-lib"
    "rhobin-x86-lib"
    "rhombus-lib"))

(define build-deps
  '("rhombus"
    "rhombus-ffi"
    "rhombus-scribble-lib"))
