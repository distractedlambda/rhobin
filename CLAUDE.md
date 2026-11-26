# Rhobin

A monorepo of Rhombus libraries for working with native binaries. Each top-level directory is a
Racket package:

- `rhobin/`: umbrella package. Holds the Scribble docs and tests for **all** the libraries, and
  depends on every `rhobin-*-lib` package.
- `rhobin-<name>-lib/`: one library per package. Implementation only: no docs, no tests.

## Package layout

Every package uses `(define collection 'multi)`, so its subdirectories are collections, and every
package contributes to the shared `rhobin` collection:

```
rhobin/
  info.rkt                     ; package deps
  rhobin/
    info.rkt
    scribblings/
      info.rkt                 ; registers rhobin.scrbl (multi-page)
      rhobin.scrbl             ; top-level manual; one included section per library
    tests/                     ; *.rhm test modules (raco test)
rhobin-<name>-lib/
  info.rkt                     ; package deps
  rhobin/
    <name>.rhm                 ; public module: `import: rhobin/<name>`
    <name>/                    ; submodules and private implementation
```

### Adding a library

1. Create `rhobin-<name>-lib/info.rkt` with `(define collection 'multi)` and its runtime `deps`.
2. Put its modules under `rhobin-<name>-lib/rhobin/`.
3. Add `"rhobin-<name>-lib"` to `deps` in `rhobin/info.rkt`.
4. Document it in a section under `rhobin/rhobin/scribblings/`, included from `rhobin.scrbl`.
5. Test it in `rhobin/rhobin/tests/` (a subdirectory per library once there's more than a file).
6. Install it alongside the others (`raco pkg install --auto rhobin-<name>-lib/`) and add it to
   the install command in `README.md`.

## Building and testing

- Install (once per new package), linked so edits are live: `raco pkg install --auto rhobin/`
  (list `rhobin-*-lib/` packages before `rhobin/`).
- Rebuild after edits, including docs: `raco setup --pkgs rhobin`
- Tests: `raco test -j 8 rhobin/rhobin/tests` from the repo root.
- Dependency check: `raco setup --check-pkg-deps --unused-pkg-deps --pkgs rhobin` (plus each
  `rhobin-*-lib`). Act only on reports about this repo's packages. Docs and tests are compiled at
  build time, so what only they use goes in `build-deps`, not `deps`.
  - Because every package shares the `rhobin` collection, the checker attributes `rhobin/<name>`
    modules to the `rhobin` package itself. It therefore reports `rhobin`'s dependencies on the
    `rhobin-*-lib` packages as unused, and wouldn't notice them missing; keep them in `deps`.

## Conventions

- Write Rhombus, preferring `#lang rhombus/static`. Docs use `#lang rhombus/scribble/manual`.
- Test fixtures (e.g., object files) live beside the tests that use them, with the sources and a
  script that regenerates them; tests check properties that survive regeneration, not exact bytes.
- Licensed MIT (`LICENSE`).
