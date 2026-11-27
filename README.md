# Rhobin: Native Binaries in Rhombus
Rhobin is a collection of [Rhombus][1] libraries for working with native binaries.

## Status
Rhobin is a work-in-progress, and APIs will change without notice.

## Installation
1. Install Racket from Git, or from a recent snapshot release. Consider [rackup][2] for managing simultaneous Racket installations.
2. Install the Racket packages in this repository (they are not yet on the package index):
   ```sh
   raco pkg install rhobin-common-lib/ rhobin-elf-lib/ rhobin-jitlink-lib/ rhobin-llvm-lib/ rhobin-macho-lib/ rhobin/
   ```

## Repository Structure
The code is organized into subdirectories that are each Racket packages:

- `rhobin`: Umbrella package with tests and Scribble documentation for all of the libraries.

- `rhobin-*-lib`: The individual libraries:
  - `rhobin-elf-lib`: Reading and writing ELF relocatable object files (`rhobin/elf`).
  - `rhobin-jitlink-lib`: Linking ELF and Mach-O objects into the running process, for JIT compilers (`rhobin/jitlink`).
  - `rhobin-llvm-lib`: Reading and writing LLVM IR as bitcode (`rhobin/llvm`).
  - `rhobin-macho-lib`: Reading and writing Mach-O relocatable object files (`rhobin/macho`).
  - `rhobin-common-lib`: Internal helpers that the other libraries share (`rhobin/common/*`); not a public API.

## License
Rhobin is distributed under the MIT license; see [LICENSE](LICENSE).

[1]: https://rhombus-lang.org
[2]: https://samth.github.io/rackup
