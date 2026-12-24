# Rhobin: Native Binaries in Rhombus
Rhobin is a collection of [Rhombus][1] libraries for working with native binaries.

## Status
Rhobin is a work-in-progress, and APIs will change without notice.

## Installation
1. Install Racket from Git, or from a recent snapshot release. Consider [rackup][2] for managing simultaneous Racket installations.
2. Install the Racket packages in this repository (they are not yet on the package index):
   ```sh
   raco pkg install rhobin-common-lib/ rhobin-aarch64-lib/ rhobin-x86-lib/ rhobin-elf-lib/ rhobin-macho-lib/ rhobin-disasm-lib/ rhobin-jitlink-lib/ rhobin-llvm-common-lib/ rhobin-llvm-decode-lib/ rhobin-llvm-builder-lib/ rhobin-llvm-text-lib/ rhobin-llvm-lib/ rhobin/
   ```

## Repository Structure
The code is organized into subdirectories that are each Racket packages:

- `rhobin`: Umbrella package with tests and Scribble documentation for all of the libraries.

- `rhobin-*-lib`: The individual libraries:
  - `rhobin-aarch64-lib`: Decoding and printing AArch64 (A64) machine code (`rhobin/aarch64`).
  - `rhobin-disasm-lib`: Disassembling ELF and Mach-O objects, like `objdump`, with custom demangling and reassemblable output (`rhobin/disasm`).
  - `rhobin-elf-lib`: Reading and writing ELF relocatable object files (`rhobin/elf`).
  - `rhobin-jitlink-lib`: Linking ELF and Mach-O objects into the running process, for JIT compilers (`rhobin/jitlink`).
  - `rhobin-llvm-lib`: Reading LLVM bitcode with visitors, and writing it with builders or printing it as textual IR (`rhobin/llvm`). It only reexports the libraries that it's made of, which can also be used separately:
    - `rhobin-llvm-common-lib`: The visitor interface, and the types, attributes, and enumerations of LLVM IR (`rhobin/llvm/module_visitor`, `rhobin/llvm/type`, and others).
    - `rhobin-llvm-decode-lib`: Decoding bitcode (`rhobin/llvm/decode`).
    - `rhobin-llvm-builder-lib`: Building modules and writing them as bitcode (`rhobin/llvm/builder`).
    - `rhobin-llvm-text-lib`: Printing textual IR (`rhobin/llvm/text`).
  - `rhobin-macho-lib`: Reading and writing Mach-O relocatable object files (`rhobin/macho`).
  - `rhobin-x86-lib`: Decoding and printing x86 and x86-64 machine code, in AT&T or Intel syntax (`rhobin/x86`).
  - `rhobin-common-lib`: Internal helpers that the other libraries share (`rhobin/common/*`); not a public API.

## License
Rhobin is distributed under the MIT license; see [LICENSE](LICENSE).

A few modules are derived from the LLVM Project's sources, and so are also under LLVM's license (the Apache License v2.0 with LLVM Exceptions; see [LICENSE-LLVM.txt](LICENSE-LLVM.txt)). Each says so in its header comment (with `SPDX-License-Identifier: MIT AND Apache-2.0 WITH LLVM-exception`). They are:

- the decoding tables generated from LLVM: AArch64's SVE and SME tables (`rhobin-aarch64-lib/rhobin/aarch64/private/{sve,sme}_table.rhm`), from its TableGen records, and most of x86's EVEX tables (`rhobin-x86-lib/rhobin/x86/private/evex_generated.rhm`), from what its disassembler decodes;
- the codes and names taken from LLVM's headers: those of bitcode and IR attributes (`rhobin-llvm-common-lib/rhobin/llvm/private/codes.rhm`), of DWARF (`rhobin-llvm-common-lib/rhobin/llvm/private/dwarf.rhm`), and of relocation types (`rhobin-disasm-lib/rhobin/disasm/private/reloc_names.rhm`).

Each package carries its own copy of the licenses that apply to it, and declares them in its `info.rkt`: `rhobin-aarch64-lib`, `rhobin-disasm-lib`, `rhobin-llvm-common-lib`, and `rhobin-x86-lib` are under `MIT AND (Apache-2.0 WITH LLVM-exception)`, and the others under `MIT`.

[1]: https://rhombus-lang.org
[2]: https://samth.github.io/rackup
