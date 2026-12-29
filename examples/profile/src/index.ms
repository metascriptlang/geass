import {
	Discriminator, Mutable, Program, ProgramError, Pubkey, Signer, System, Writable, WritableSigner,
	accountDiscriminator, accounts, args, bump, close, createPda, failWith, hasOne, instruction,
	isUtf8, putPrefix, seeds,
} from "geass/solana";

export const MAX_NAME: uint8 = 32;

export struct Profile {
	owner: Pubkey;
	nameLength: uint8;
	name: uint8[32];
	bump: uint8;
	pad: uint8[6];
}

export function discriminator(this typeof Profile): Discriminator {
	return @comptime { return accountDiscriminator("Profile"); };
}

export enum ProfileError {
	BadName,
}

export converter profileError(error: ProfileError): ProgramError {
	return ProgramError.userError(error as uint32);
}

export struct NameArgs {
	nameLength: uint8;
	name: uint8[32];
}

export struct CreateAccounts {
	owner: WritableSigner;
	profile: Writable;
	systemProgram: Program<System>;
}

export struct RenameAccounts {
	owner: Signer;
	@seeds("profile", owner) @bump(profile.bump) @hasOne(owner) profile: Mutable<Profile>;
}

export struct DeleteAccounts {
	owner: WritableSigner;
	@seeds("profile", owner) @bump(profile.bump) @hasOne(owner) profile: Mutable<Profile>;
}

function validName(a: NameArgs): boolean {
	return a.nameLength > 0 && a.nameLength <= MAX_NAME && isUtf8(a.name, a.nameLength as int32);
}

function setName(account: Mutable<Profile>, a: NameArgs): void {
	const profile = account.data();
	profile.name = [];
	profile.nameLength = a.nameLength;
	const _copied = profile.name.putPrefix(0, a.name, a.nameLength as uint64);
}

function create(): Result<uint64, ProgramError> {
	const a = try args<NameArgs>();
	if (!validName(a)) { return Result.err(ProfileError.BadName); }
	const x = try accounts<CreateAccounts>();
	const made = try createPda<Profile>(x.owner, x.profile, ["profile", x.owner]);
	const profile = made.asMutable().data();
	profile.owner = x.owner.key();
	profile.bump = made.foundBump();
	setName(made.asMutable(), a);
	return Result.ok(0);
}

function rename(): Result<uint64, ProgramError> {
	const a = try args<NameArgs>();
	if (!validName(a)) { return Result.err(ProfileError.BadName); }
	const x = try accounts<RenameAccounts>();
	setName(x.profile, a);
	return Result.ok(0);
}

function remove(): Result<uint64, ProgramError> {
	const x = try accounts<DeleteAccounts>();
	return close(x.profile, x.owner.asWritable());
}

export enum ProfileOp {
	Create,
	Rename,
	Delete,
}

export function dispatch(): Result<uint64, ProgramError> {
	return match (try instruction<ProfileOp>()) {
		ProfileOp.Create => create(),
		ProfileOp.Rename => rename(),
		ProfileOp.Delete => remove(),
	};
}

export function entry(): void {
	const result = dispatch();
	if (!result.ok) { failWith(result.error); }
}

when (!testBuild) {
	entry();
}
