# Rhobin

A monorepo of Rhombus libraries for working with native binaries. Each top-level directory is a
Racket package:

- `rhobin/`: umbrella package. Holds the Scribble docs and tests for **all** the libraries, and
  depends on every `rhobin-*-lib` package.
- `rhobin-<name>-lib/`: a library, as a whole. It holds only `rhobin/<name>`, a module that
  reexports all of the library's public modules (and for `disasm`, the command-line program too).
- `rhobin-<name>-<part>-lib/`: the parts of a library, which hold its implementation: no docs, no
  tests.
  - `common`: the visitors, and the enumerations and other plain data that they take (one public
    module for each topic), along with private modules that the other parts share, such as codes.
  - `decode` (all but `jitlink`), and `builder` (`elf`, `macho`, `llvm`), `text` (`aarch64`, `x86`,
    `disasm`, `llvm`), or `assembly` (`disasm`), each with a public module of the same name. They
    depend on `common`, but not on each other. Keep it that way, as well as what follows.
  - `jitlink` has `core` (`rhobin/jitlink/linker`), which knows nothing of object formats, and
    `elf` and `macho`, which make its link graphs from objects, and depend on `core` but not on each
    other.
- All the public modules are `rhobin/<name>/<module>`, documented as imported with `open`, each on a
  page of its own (`scribblings/<name>/<module>.scrbl`). When adding one, add it to
  `rhobin/<name>.rhm` and to the list in `tests/modules.rhm` (which checks that nothing is missing,
  and that no two modules of a library export the same name), and to `<name>.scrbl` (or
  `<name>/reference.scrbl`, if there is one). In a page's
  `meta_label` imports, list the modules that it refers to rather than `rhobin/<name>`, since
  references such as `ModuleVisitor.int` have no link through a reexport.
- `rhobin-common-lib/`: internal helpers shared by the libraries (`rhobin/common/*`), such as
  integer access in byte strings and the string-table builder. It isn't a public API, so it's
  undocumented, but it's tested in `rhobin/rhobin/tests/common/`. Put code here once a second
  library needs it, rather than copying it.

## Package layout

Every package uses `(define collection 'multi)`, so its subdirectories are collections, and every
package contributes to the shared `rhobin` collection. No two packages can have a module of the same
name, therefore, not even a private one (`raco pkg install` rejects them, but linked packages that
are already installed aren't checked):

```
rhobin/
  info.rkt                     ; package deps
  rhobin/
    info.rkt
    scribblings/
      info.rkt                 ; registers rhobin.scrbl (multi-page)
      rhobin.scrbl             ; top-level manual; one included section per library
    tests/                     ; *.rhm test modules (raco test)
    bench/                     ; benchmark suites, one per library, and their harness
rhobin-<name>-lib/
  info.rkt                     ; package deps
  rhobin/
    <name>.rhm                 ; reexports the public modules: `import: rhobin/<name>`
rhobin-<name>-<part>-lib/
  info.rkt                     ; package deps
  rhobin/
    <name>/
      <module>.rhm             ; public module: `import: rhobin/<name>/<module>`
      private/                 ; private modules
```

### Visitors

The libraries have no data model of an object, a module, or an instruction. Instead, whatever reads
one calls the methods of a visitor, and whatever writes one is a visitor, so that a compiler can
call it directly. Follow these rules in a new visitor:

- Every method does nothing and returns `#false` by default. What a method returns stands for the
  thing that it visited, and is passed back wherever something refers to that. Each visitor chooses
  that representation; for a builder, it's an opaque *handle*, from the library's `handle` module.
- Things are visited before whatever refers to them. If they can refer to each other in any order,
  as sections can, visit all of them first, and what they refer to by other methods, later.
- A part with many parts of its own (such as a function, or a section's relocations) gets a visitor
  of its own, which a method returns, or `#false` to skip it.
  - A `FunctionVisitor` takes the `ModuleVisitor` that it belongs to, as its `module`, so that its
    caller can add declarations to the module during a body. A builder refines the property's static
    information to its own class, with a `static_info` clause.
- `finish` comes last. For an object or module, the decoder returns its result; for one
  instruction, `decode` returns what the visitor's method did.
- Enumerations and leaf data (types, operands, versions) stay plain, immutable data.
- Decoding with a builder must reproduce everything that's visited.
- The `ObjectBuilder`s of `elf` and `macho` are `nonfinal`, since editing an object is a subclass of
  one that overrides methods. LLVM's `ModuleBuilder` and `TextPrinter` are final.

### Adding a library

1. Create a package for each of its parts, and `rhobin-<name>-lib` to reexport them. Each has an
   `info.rkt` with `(define collection 'multi)`, `(define license 'MIT)`, and its runtime `deps`,
   and a copy of `LICENSE` (see the licensing convention below).
2. Put their modules under `rhobin/<name>/` in the package.
3. Add the packages to `deps` in `rhobin/info.rkt`.
4. Document it in a section under `rhobin/rhobin/scribblings/`, included from `rhobin.scrbl`, with a
   page for each public module.
5. Test it in `rhobin/rhobin/tests/<name>/`, and add it to `tests/modules.rhm`.
6. Install the packages alongside the others (`raco pkg install --auto rhobin-<name>-<part>-lib/ ...
   rhobin-<name>-lib/`) and list them in `README.md`.

### Writing docs

All the libraries' sections follow these conventions; `llvm.scrbl` and `llvm/` are the fullest example.

- Keep the guide and the reference apart: `<name>.scrbl` is a short overview that includes
  `<name>/guide.scrbl` (one page of worked examples) and `<name>/reference.scrbl` (a table of the
  modules and their packages, then a page for each module). Explain how to use something in the
  guide, and what it does in the reference, where examples only show a result.
- Order the reference from what everything shares (a page on the visitors' conventions), to the
  visitors, what reads and writes, and plain data. Within a page, define things before what refers
  to them, and group entries into sections by topic.
- Give each method its own `@doc` entry, except for a few that are best described together (such as
  `load` and `store`), and don't describe several with "respectively".
- Start an entry with one sentence that says what it is, with its textual form in parentheses. Then
  use short paragraphs, a list for requirements on several arguments, and a `@table` (from
  `scribblings/table.rhm`) for what maps one thing to another. Say what's common to many entries
  once, in the section's introduction.
- Show every entry's signature in full, with all of its arguments and their annotations and
  defaults, however many entries share them. A section's introduction can explain what shared
  arguments mean, but never stands in for showing them, unless the user says so for a specific case.
- Write a command-line flag as `@tt{-@""-flag}`: a plain `--` is rendered as an en dash, and
  `@literal` inside `@tt` loses the monospace font.
- Avoid `@margin_note`, which floats into the next entry or heading, and don't rely on comments in
  `@examples`, which aren't rendered.

## Building and testing

- Install (once per new package), linked so edits are live: `raco pkg install --auto rhobin/`
  (list `rhobin-*-lib/` packages before `rhobin/`).
- Rebuild after edits, including docs: `raco setup --pkgs rhobin`
- Tests: `raco test -j 8 rhobin/rhobin/tests` from the repo root.
  - Give `raco test` one file or directory, or pass `--configure-runtime`: with several, it
    otherwise skips Rhombus's runtime configuration, and tests that match how an error message
    prints a value (such as `#'trunc`) fail.
  - The llvm tests also check the builders' bitcode against LLVM itself (`opt -passes=verify`
    and `llvm-dis`), and the text printer's IR too (reassembling its text with `llvm-as` and
    comparing what `llvm-dis` prints), and data layouts against `llvm-as` and `opt` (which show
    the sizes and alignments of random types), when those tools are on `PATH`, and silently skip
    those checks otherwise.
    The LLVM libraries follow the bitcode of one LLVM release (currently 23, whose
    `LLVMBitCodes.h` the `codes.rhm` of `rhobin-llvm-common-lib` mirrors), so use tools of that
    release.
  - The aarch64, x86, and disasm tests are round trips through an assembler: they print
    instructions (or whole objects as assembly), reassemble them with `llvm-mc`, and require the
    original bytes (and relocations) back. They skip those checks without `llvm-mc` on `PATH`.
    `tests/x86/disassembler.rhm` also compares the x86 decoder with `llvm-objdump`, over every
    opcode; the differences that it allows for are listed there, with their reasons.
    The printers follow LLVM 23's syntax, so use that release's tools. Randomized tests
    take `RHOBIN_TEST_SEED` and `RHOBIN_TEST_TRIALS`, as those of the other libraries do.
  - Other tests compare results with LLVM's tools too, and also skip that without them: the elf
    tests use `llvm-readelf`, the macho ones `obj2yaml`, the disasm ones `llvm-objdump`, and the
    jitlink ones `ld.lld`.
- CI (`.github/workflows/ci.yml`) builds the packages and the docs, and runs the tests, on x86-64 and
  AArch64 Linux, with the Rhombus release (and its Racket) that `scripts/ci/install-racket.sh` pins, so
  don't depend on unreleased changes to either. `scripts/ci/install-llvm.sh` installs LLVM's tools,
  and fails if one is missing, since the tests wouldn't: when a test starts using another tool, add
  it to the list there. Likewise, add a new dependency from outside the repository to the list in
  `install-racket.sh`, which CI caches.
- Dependency check: `raco setup --check-pkg-deps --unused-pkg-deps --pkgs rhobin` (plus each
  `rhobin-*-lib`). Act only on reports about this repo's packages. Docs and tests are compiled at
  build time, so what only they use goes in `build-deps`, not `deps`.
  - Because every package shares the `rhobin` collection, the checker can't tell which package a
    `rhobin/...` module comes from. It therefore reports the packages' dependencies on each other as
    unused, and wouldn't notice a missing one, so keep those in line with the imports by hand.

## Benchmarking

`rhobin/rhobin/bench/` holds a benchmark suite per library (`<name>.rhm`, exporting `benchmarks`
and running them from its `main` submodule), `main.rhm` to run them all, and `harness.rhm`, which
times them. Pass `--help` for the flags; the usual loop around an optimization is:

```
raco make -v rhobin/rhobin/bench/main.rhm
racket rhobin/rhobin/bench/main.rhm --save before.tsv
# edit, then rebuild with raco make
racket rhobin/rhobin/bench/main.rhm --compare before.tsv
```

`--compare` reports time and allocation ratios. `--filter <regexp>` selects benchmarks, `--time
<secs>` sets the time spent on each, and `--runs <n>` keeps the best of several measurements, which
helps on a busy machine. `--profile` runs them under the sampling profiler instead, listing the
functions with the most self time (`--profile-graph` for the full call graph). Benchmarks build
their inputs synthetically (or take them from test fixtures), so they need no external files. Keep
result files out of the repository: timings are particular to a machine.

## Conventions

- No unsafe operations (`racket/unsafe/ops`, `rhombus/unsafe`, `unsafe-*` functions) and no Chez
  Scheme primitives (`ffi/unsafe/vm`), even where a check proves them safe. `rhombus/fixnum`'s
  checked operations are fine.
  - The exception is `rhobin-jitlink-core-lib`, which can't work without `ffi`. Keep its foreign calls
    and memory access in `rhobin/jitlink/private/native.rhm`, and everything else (parsing,
    layout, relocation) on plain byte strings, so the rest stays safe.
- Write Rhombus, preferring `#lang rhombus/static`. Docs use `#lang rhombus/scribble/manual`.
- Test fixtures (e.g., object files) live beside the tests that use them, with the sources and a
  script that regenerates them; tests check properties that survive regeneration, not exact bytes.
- Some decoding tables are generated from LLVM, with their generators kept in a `gen/`
  directory beside them: AArch64's SVE and SME tables (`rhobin-aarch64-decode-lib/
  rhobin/aarch64/private/gen/regen-tables.sh`, from LLVM's TableGen records) and most of x86's EVEX tables
  (`rhobin-x86-decode-lib/rhobin/x86/private/gen/regen-evex.sh`, from what LLVM's disassembler decodes,
  in a module of their own that the hand-written `evex_tables.rhm` adds to).
  Fix their rows by changing the generator and regenerating, not by hand, and regenerate them
  when moving to a new LLVM release.
- Licensed MIT (`LICENSE`), except the modules derived from LLVM's sources (the generated tables,
  and codes or names taken from its headers), which are also under LLVM's license
  (`LICENSE-LLVM.txt`). Each of those ends its header comment with the paragraph that says so
  (`Derived from the LLVM Project, ...` and its `SPDX-License-Identifier` line), and the README
  lists them. A new module derived from LLVM gets the same paragraph (in its generator's template,
  if it's generated) and a place in that list.
  - Packages are distributed separately, so each one holds copies of the license files that apply
    to it (`LICENSE`, and `LICENSE-LLVM.txt` if it has a module derived from LLVM), identical to
    those at the repository's root, and declares them in `info.rkt`: `(define license 'MIT)`, or
    `(define license '(MIT AND (Apache-2.0 WITH LLVM-exception)))`. A package's first module
    derived from LLVM changes both, and the README's list of packages under each.
  - Code written by reading LLVM, or tested against it, isn't derived in this sense, but don't
    copy LLVM's comments, docs, or tests into it.
