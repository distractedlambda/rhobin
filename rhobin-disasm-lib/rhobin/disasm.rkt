#lang racket/base

;; Lets `racket -l- rhobin/disasm` run the command line of `disasm.rhm`
;; (whose `main` submodule is a small objdump). Rhombus modules import
;; `rhobin/disasm` as `disasm.rhm` itself.

(module main racket/base
  (require (submod "disasm.rhm" main)))
