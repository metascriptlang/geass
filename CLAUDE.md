# geass

The Solana and Arbitrum SDKs (`solana/`, `arbitrum/`), imported as `geass/solana` and `geass/arbitrum`, and
the Geass site (`landing/`, `mech3d/`). Workspace instructions in `../CLAUDE.md` apply.

`--os=bare --cpu=sbf`, the bare wasm32 target and the Solana context and heap (`std/core/system/solanaContext.cms`,
`std/core/system/heap/manual.cms`) belong to the compiler: a change they need is a session in `../recompiler`.

## Gate

Every land that touches an SDK runs `msc build`: `test` (the host tests on C and JS), `guard` (what the
SDKs refuse and must build) and `svm` (programs replayed on LiteSVM). `msc build <step>` runs one.

`guard` and `svm` need the SBF toolchain (`cargo-build-sbf --install-only`, found in `~/.cache/solana`)
and Node 22 or later. Without the toolchain they fail; nothing is skipped.

Builds and tests run through `build.ms` only, never a shell or Python script: `landing/build.ms` builds the
site and runs its tests, `mech3d/build.ms` builds the 3D view. A file that holds tests and that no test node
runs turns `test` red.
