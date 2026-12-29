import {
	Discriminator, Mutable, Program, ProgramError, Pubkey, Signer, System, Writable, WritableSigner,
	accountDiscriminator, accounts, bump, createPda, failWith, instruction, seeds,
} from "geass/solana";

export struct Counter {
	authority: Pubkey;
	count: uint64;
	bump: uint8;
	pad: uint8[7];
}

export function discriminator(this typeof Counter): Discriminator {
	return @comptime { return accountDiscriminator("Counter"); };
}

export enum CounterError {
	NotYourCounter,
}

export converter counterError(error: CounterError): ProgramError {
	return ProgramError.userError(error as uint32);
}

export struct CreateAccounts {
	payer: WritableSigner;
	counter: Writable;
	systemProgram: Program<System>;
}

export struct IncrementAccounts {
	authority: Signer;
	@seeds("counter") @bump(counter.bump) counter: Mutable<Counter>;
}

function create(): Result<uint64, ProgramError> {
	const x = try accounts<CreateAccounts>();
	const made = try createPda<Counter>(x.payer, x.counter, ["counter"]);
	const counter = made.asMutable().data();
	counter.authority = x.payer.key();
	counter.count = 0;
	counter.bump = made.foundBump();
	return Result.ok(0);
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

export enum CounterOp {
	Create,
	Increment,
}

export function dispatch(): Result<uint64, ProgramError> {
	return match (try instruction<CounterOp>()) {
		CounterOp.Create => create(),
		CounterOp.Increment => increment(),
	};
}

export function entry(): void {
	const result = dispatch();
	if (!result.ok) { failWith(result.error); }
}

when (!testBuild) {
	entry();
}
