# Rhobin: Native Binaries in Rhombus
Rhobin is a collection of [Rhombus][1] libraries for working with native binaries.

## Status
Rhobin is a work-in-progress, and APIs will change without notice.

## Installation
1. Install Racket from Git, or from a recent snapshot release. Consider [rackup][2] for managing simultaneous Racket installations.
2. Install the Racket packages in this repository (they are not yet on the package index):
   ```sh
   raco pkg install rhobin-*-lib/ rhobin/
   ```

## Repository Structure
The code is organized into subdirectories that are each Racket packages:

- `rhobin`: Umbrella package with tests and Scribble documentation for all of the libraries.

- `rhobin-<name>-lib`: The individual libraries. Each only reexports the packages that it's made of, which can also be used separately:
  - `rhobin-aarch64-lib`: Decoding and printing AArch64 (A64) machine code (`rhobin/aarch64`).
    - `rhobin-aarch64-common-lib`: The visitor interface, and operands (`rhobin/aarch64/visitor`, `rhobin/aarch64/operand`, and others).
    - `rhobin-aarch64-decode-lib`: Decoding instructions (`rhobin/aarch64/decode`).
    - `rhobin-aarch64-text-lib`: Printing instructions (`rhobin/aarch64/text`).
  - `rhobin-disasm-lib`: Disassembling ELF and Mach-O objects, like `objdump`, with custom demangling and reassemblable output (`rhobin/disasm`). It also has a command-line program.
    - `rhobin-disasm-common-lib`: The visitor interface, and the data that it uses (`rhobin/disasm/visitor` and others).
    - `rhobin-disasm-decode-lib`: Disassembling objects and raw machine code (`rhobin/disasm/decode`).
    - `rhobin-disasm-text-lib`: Printing listings (`rhobin/disasm/text`), and demangling names with a filter program (`rhobin/disasm/demangle`).
    - `rhobin-disasm-assembly-lib`: Printing assembly that can be assembled again (`rhobin/disasm/assembly`).
  - `rhobin-elf-lib`: Reading and writing ELF relocatable object files (`rhobin/elf`).
    - `rhobin-elf-common-lib`: The visitor interface, and enumerations (`rhobin/elf/visitor`, `rhobin/elf/section`, and others).
    - `rhobin-elf-decode-lib`: Decoding objects (`rhobin/elf/decode`).
    - `rhobin-elf-builder-lib`: Building objects and writing them (`rhobin/elf/builder`).
  - `rhobin-jitlink-lib`: Linking ELF and Mach-O objects into the running process, for JIT compilers (`rhobin/jitlink`).
    - `rhobin-jitlink-core-lib`: The linker itself, which is independent of object formats (`rhobin/jitlink/linker`).
    - `rhobin-jitlink-elf-lib`: Linking ELF objects (`rhobin/jitlink/elf`).
    - `rhobin-jitlink-macho-lib`: Linking Mach-O objects (`rhobin/jitlink/macho`).
  - `rhobin-llvm-lib`: Reading LLVM bitcode with visitors, and writing it with builders or printing it as textual IR (`rhobin/llvm`).
    - `rhobin-llvm-common-lib`: The visitor interface, and the types, attributes, and enumerations of LLVM IR (`rhobin/llvm/module_visitor`, `rhobin/llvm/type`, and others).
    - `rhobin-llvm-decode-lib`: Decoding bitcode (`rhobin/llvm/decode`).
    - `rhobin-llvm-builder-lib`: Building modules and writing them as bitcode (`rhobin/llvm/builder`).
    - `rhobin-llvm-text-lib`: Printing textual IR (`rhobin/llvm/text`).
  - `rhobin-macho-lib`: Reading and writing Mach-O relocatable object files (`rhobin/macho`).
    - `rhobin-macho-common-lib`: The visitor interface, enumerations, and versions (`rhobin/macho/visitor`, `rhobin/macho/section`, and others).
    - `rhobin-macho-decode-lib`: Decoding objects (`rhobin/macho/decode`).
    - `rhobin-macho-builder-lib`: Building objects and writing them (`rhobin/macho/builder`).
  - `rhobin-x86-lib`: Decoding and printing x86 and x86-64 machine code, in AT&T or Intel syntax (`rhobin/x86`).
    - `rhobin-x86-common-lib`: The visitor interface, operands, and encodings (`rhobin/x86/visitor`, `rhobin/x86/operand`, and others).
    - `rhobin-x86-decode-lib`: Decoding instructions (`rhobin/x86/decode`).
    - `rhobin-x86-text-lib`: Printing instructions (`rhobin/x86/text`).

- `rhobin-common-lib`: Internal helpers that the libraries share (`rhobin/common/*`); not a public API.

## License
Rhobin is distributed under the MIT license; see [LICENSE](LICENSE).

A few modules are derived from the LLVM Project's sources, and so are also under LLVM's license (the Apache License v2.0 with LLVM Exceptions; see [LICENSE-LLVM.txt](LICENSE-LLVM.txt)). Each says so in its header comment (with `SPDX-License-Identifier: MIT AND Apache-2.0 WITH LLVM-exception`). They are:

- the decoding tables generated from LLVM: AArch64's SVE and SME tables (`rhobin-aarch64-decode-lib/rhobin/aarch64/private/{sve,sme}_table.rhm`), from its TableGen records, and most of x86's EVEX tables (`rhobin-x86-decode-lib/rhobin/x86/private/evex_generated.rhm`), from what its disassembler decodes;
- the codes and names taken from LLVM's headers: those of bitcode and IR attributes (`rhobin-llvm-common-lib/rhobin/llvm/private/codes.rhm`), of DWARF (`rhobin-llvm-common-lib/rhobin/llvm/private/dwarf.rhm`), and of relocation types (`rhobin-disasm-decode-lib/rhobin/disasm/private/reloc_names.rhm`).

Each package carries its own copy of the licenses that apply to it, and declares them in its `info.rkt`: `rhobin-aarch64-decode-lib`, `rhobin-disasm-decode-lib`, `rhobin-llvm-common-lib`, and `rhobin-x86-decode-lib` are under `MIT AND (Apache-2.0 WITH LLVM-exception)`, and the others under `MIT`.

[1]: https://rhombus-lang.org
[2]: https://samth.github.io/rackup
