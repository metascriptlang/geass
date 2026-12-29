import {
	Program, ProgramError, System, Writable, WritablePda, WritableSigner, accounts, args, bump,
	failWith, instruction, seeds, signed, transfer,
} from "geass/solana";

export enum VaultError {
	ZeroAmount,
}

export converter vaultError(error: VaultError): ProgramError {
	return ProgramError.userError(error as uint32);
}

export struct AmountArgs {
	amount: uint64;
}

export struct DepositAccounts {
	user: WritableSigner;
	@seeds("vault", user) @bump vault: Writable;
	systemProgram: Program<System>;
}

export struct WithdrawAccounts {
	user: WritableSigner;
	@seeds("vault", user) @bump vault: WritablePda;
	systemProgram: Program<System>;
}

function deposit(): Result<uint64, ProgramError> {
	const given = try args<AmountArgs>();
	if (given.amount == 0) { return Result.err(VaultError.ZeroAmount); }
	const x = try accounts<DepositAccounts>();
	return transfer(x.user.asAccount(), x.vault.asAccount(), given.amount);
}

function withdraw(): Result<uint64, ProgramError> {
	const given = try args<AmountArgs>();
	if (given.amount == 0) { return Result.err(VaultError.ZeroAmount); }
	const x = try accounts<WithdrawAccounts>();
	return signed(
		transfer(x.vault.asAccount(), x.user.asAccount(), given.amount),
		["vault", x.user, [x.vault.foundBump()]],
	);
}

export enum VaultOp {
	Deposit,
	Withdraw,
}

export function dispatch(): Result<uint64, ProgramError> {
	return match (try instruction<VaultOp>()) {
		VaultOp.Deposit => deposit(),
		VaultOp.Withdraw => withdraw(),
	};
}

export function entry(): void {
	const result = dispatch();
	if (!result.ok) { failWith(result.error); }
}

when (!testBuild) {
	entry();
}
