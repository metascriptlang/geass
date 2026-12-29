import {
	Discriminator, Mutable, Program, ProgramError, Pubkey, Signer, System, Writable, WritableSigner,
	accountDiscriminator, accounts, args, bump, createPda, failWith, hasOne, instruction, leBytes,
	seeds,
} from "geass/solana";

export const MAX_OPTIONS: uint8 = 4;

export struct Poll {
	creator: Pubkey;
	id: uint64;
	votes: uint64[4];
	options: uint8;
	closed: uint8;
	bump: uint8;
	pad: uint8[5];
}

export function discriminator(this typeof Poll): Discriminator {
	return @comptime { return accountDiscriminator("Poll"); };
}

export struct Ballot {
	poll: Pubkey;
	voter: Pubkey;
	option: uint8;
	bump: uint8;
	pad: uint8[6];
}

export function discriminator(this typeof Ballot): Discriminator {
	return @comptime { return accountDiscriminator("Ballot"); };
}

export enum PollError {
	BadOptionCount,
	NoSuchOption,
	PollClosed,
}

export converter pollError(error: PollError): ProgramError {
	return ProgramError.userError(error as uint32);
}

export struct CreateArgs {
	id: uint64;
	options: uint8;
}

export struct VoteArgs {
	option: uint8;
}

export struct CreateAccounts {
	creator: WritableSigner;
	poll: Writable;
	systemProgram: Program<System>;
}

export struct VoteAccounts {
	voter: WritableSigner;
	@seeds("poll", poll.creator, leBytes(poll.id)) @bump(poll.bump) poll: Mutable<Poll>;
	ballot: Writable;
	systemProgram: Program<System>;
}

export struct CloseAccounts {
	creator: Signer;
	@hasOne(creator) poll: Mutable<Poll>;
}

function create(): Result<uint64, ProgramError> {
	const a = try args<CreateArgs>();
	if (a.options < 2 || a.options > MAX_OPTIONS) { return Result.err(PollError.BadOptionCount); }
	const x = try accounts<CreateAccounts>();
	const made = try createPda<Poll>(x.creator, x.poll, ["poll", x.creator, leBytes(a.id)]);
	const poll = made.asMutable().data();
	poll.creator = x.creator.key();
	poll.id = a.id;
	poll.options = a.options;
	poll.closed = 0;
	poll.bump = made.foundBump();
	return Result.ok(0);
}

function vote(): Result<uint64, ProgramError> {
	const a = try args<VoteArgs>();
	const x = try accounts<VoteAccounts>();
	const poll = x.poll.data();
	if (poll.closed != 0) { return Result.err(PollError.PollClosed); }
	if (a.option >= poll.options) { return Result.err(PollError.NoSuchOption); }
	const made = try createPda<Ballot>(x.voter, x.ballot, ["ballot", x.poll.key(), x.voter.key()]);
	const ballot = made.asMutable().data();
	ballot.poll = x.poll.key();
	ballot.voter = x.voter.key();
	ballot.option = a.option;
	ballot.bump = made.foundBump();
	poll.votes[a.option] += 1;
	return Result.ok(0);
}

function close(): Result<uint64, ProgramError> {
	const x = try accounts<CloseAccounts>();
	x.poll.data().closed = 1;
	return Result.ok(0);
}

export enum PollOp {
	Create,
	Vote,
	Close,
}

export function dispatch(): Result<uint64, ProgramError> {
	return match (try instruction<PollOp>()) {
		PollOp.Create => create(),
		PollOp.Vote => vote(),
		PollOp.Close => close(),
	};
}

export function entry(): void {
	const result = dispatch();
	if (!result.ok) { failWith(result.error); }
}

when (!testBuild) {
	entry();
}
