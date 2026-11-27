#lang info

(define collection 'multi)

;; The benchmarks are ordinary modules, so what they use is a runtime
;; dependency.
(define deps
  '("base"
    "profile-lib"
    "rhobin-common-lib"
    "rhobin-elf-lib"
    "rhobin-jitlink-lib"
    "rhobin-llvm-lib"
    "rhobin-macho-lib"
    "rhombus-lib"))

(define build-deps
  '("rhombus"
    "rhombus-ffi"
    "rhombus-scribble-lib"))
