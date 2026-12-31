# Geass

Solana programs in TypeScript syntax. [MetaScript](https://metascriptlang.org) compiles them through C to sBPF, with no
Rust; accounts, instructions, errors, events and the IDL are laid out as Anchor's, so Anchor clients and explorers read
them. The package also holds an SDK for Arbitrum Stylus contracts.

Guide and playground: [geass.metascriptlang.org](https://geass.metascriptlang.org).

Geass has not been audited.

## Install

Geass needs an `msc` newer than 0.5.0. In a project made by `msc init`:

```sh
msc add geass@git:github.com/metascriptlang/geass@main
```

Building for the chain also needs a clang with the `sbf` target: `cargo-build-sbf --install-only` puts one in
`~/.cache/solana`, where `msc` finds it, and `MSC_SBF_CLANG` names another. Tests need neither it nor a validator.

## One instruction

```ts
export struct IncrementAccounts {
	authority: Signer;
	@seeds("counter") @bump(counter.bump) counter: Mutable<Counter>;
}

function increment(): Result<uint64, ProgramError> {
	const x = try accounts<IncrementAccounts>();
	const counter = x.counter.data();
	if (counter.authority != x.authority.key()) {
		return Result.err(CounterError.NotYourCounter);
	}
	counter.count += 1;
	return Result.ok(0);
}
```

Each field's type is a check that passes before the handler reads the account. The whole program is
[`examples/counter`](examples/counter/src/index.ms), one of four [starters](examples/README.md) to copy.

```sh
msc test src/index.test.ms                     # in the host simulator
msc build --os=bare --cpu=sbf --release                # the .so to deploy
```

## Where things are

| | |
|---|---|
| [`solana/`](solana) | `geass/solana`: accounts, PDAs, CPIs, tokens, IDL, the host simulator, MagicBlock, Hydra |
| [`arbitrum/`](arbitrum) | `geass/arbitrum`, used by [`examples/onchainCounter/arbitrum.ms`](examples/onchainCounter/arbitrum.ms); builds with `--os=bare --cpu=wasm32 --mm=manual` |
| [`examples/`](examples) | the starters, Anchor's escrow, and Anchor's benchmark programs |
| [`docs/SOLANA.md`](docs/SOLANA.md) | the design, its measurements, and what was tried and rejected |
| [`landing/`](landing), [`mech3d/`](mech3d) | the site |

`msc build` runs the host tests, what the SDKs must refuse, and programs replayed on LiteSVM (Node 22 or later).

MIT licence.
