#lang info

(define collection 'multi)

(define license '(MIT AND (Apache-2.0 WITH LLVM-exception)))

(define deps
  '("base"
    "rhobin-aarch64-common-lib"
    "rhobin-aarch64-decode-lib"
    "rhobin-common-lib"
    "rhobin-disasm-common-lib"
    "rhobin-elf-common-lib"
    "rhobin-elf-decode-lib"
    "rhobin-macho-common-lib"
    "rhobin-macho-decode-lib"
    "rhobin-x86-common-lib"
    "rhobin-x86-decode-lib"
    "rhombus-lib"))
