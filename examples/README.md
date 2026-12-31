# Examples

## Starters

Four Solana programs to copy and grow. Each is a project as `msc init` makes it: `build.ms`, the program in
`src/index.ms`, its tests in `src/index.test.ms`.

| starter | what it shows |
|---|---|
| `counter` | state in a PDA, a check on who calls (the program of the site's first-program page) |
| `vault` | instruction arguments, moving SOL into a PDA and out of it with the PDA's signature |
| `poll` | seeds built from account data, one vote per wallet through a ballot PDA, `@hasOne` |
| `profile` | create, rename and delete an account; UTF-8 text in a fixed buffer; `close` refunds rent |

In a starter's directory:

```sh
msc test src/index.test.ms              # in the host simulator: no validator, wallet or SOL
msc build --os=bare --cpu=sbf --release         # to sBPF
```

To make a copy yours:

- Its `build.ms` takes Geass from this repository (`file:../..`). In the copy, run
  `msc add geass@git:github.com/metascriptlang/geass@main`, which replaces that line and writes the lockfile.
- Its `programId` is a placeholder. Make a keypair, put its address there and name the file as `programKeypair`; the
  build then stops when the two disagree.

A `HostAccount` is a struct, so an account put into a new array is a copy: read the result from the array the program
ran on, as the tests' `sendAs`, `vote` and `closeBy` do.

`msc build` at the root of the repository tests the starters and replays them on LiteSVM as signed transactions
(`tools/solana/starters.mjs`), which prints the compute units of each instruction.

## The others

- `escrow`: Anchor's escrow, with its client layout and its IDL; the worked example of `docs/SOLANA.md`.
- `anchorBench`: Anchor's benchmark programs, compared with Anchor's own by `tools/solana/anchorBench.mjs`.
- `onchainCounter`: one set of rules built for Solana and for Arbitrum.
