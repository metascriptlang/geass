// GUARD-OS bare --cpu=sbf
// GUARD-CHECK-FAIL 'OwnedClass' is a class, and an account type is a struct, a fixed wire layout: declare it with 'struct' instead of 'class'
// GUARD-CHECK-FAIL 'MutableClass' is a class, and an account type is a struct, a fixed wire layout: declare it with 'struct' instead of 'class'
// GUARD-CHECK-FAIL 'DelegatedClass' is a class, and an account type is a struct, a fixed wire layout: declare it with 'struct' instead of 'class'
// GUARD-CHECK-FAIL 'HasOneClass' is a class, and an account type is a struct, a fixed wire layout: declare it with 'struct' instead of 'class'
// GUARD-CHECK-FAIL 'BumpClass' is a class, and an account type is a struct, a fixed wire layout: declare it with 'struct' instead of 'class'
// GUARD-CHECK-FAIL in instantiation of 'createPdaOf<PdaClass>': in instantiation of 'zeroAccountFieldsValid<PdaClass>': Macro 'rawZeroAccountFieldsValid' failed: unhandled exception: SOLANA_ACCOUNT_CLASS: 'PdaClass' is a class, and an account type is a struct, a fixed wire layout
// GUARD-CHECK-FAIL SOLANA_ACCOUNT_CLASS: 'CreatedClass' is a class, and an account type is a struct, a fixed wire layout
// GUARD-CHECK-FAIL SOLANA_ACCOUNT_CLASS: 'LoadedClass' is a class, and an account type is a struct, a fixed wire layout
// GUARD-CHECK-FAIL 'AliasedOwnedClass' is a class, and an account type is a struct, a fixed wire layout: declare it with 'struct' instead of 'class'
// GUARD-CHECK-FAIL 'AliasedDeepClass' is a class, and an account type is a struct, a fixed wire layout: declare it with 'struct' instead of 'class'
// GUARD-CHECK-FAIL accounts<EnumDataAccounts>(): field 'vault' holds 'Owned<Mode>', and its data is not a struct, so a field of it cannot be named
// GUARD-CHECK-FAIL accounts<AliasedEnumDataAccounts>(): field 'vault' holds 'Owned<AliasOfMode>', and its data is not a struct, so a field of it cannot be named
import {
	Delegated, Discriminator, Mutable, Owned, ProgramError, Pubkey, Signer, Writable, WritableSigner, accountDiscriminator,
	accounts, bump, create, createPda, failWith, hasOne, mutable, seeds,
} from "geass/solana";

export class OwnedClass { owner: Pubkey; } // GUARD-REFUSED
export class MutableClass { owner: Pubkey; } // GUARD-REFUSED
export class DelegatedClass { owner: Pubkey; } // GUARD-REFUSED
export class HasOneClass { owner: Pubkey; } // GUARD-REFUSED
export class BumpClass { owner: Pubkey; bump: uint8; } // GUARD-REFUSED
export class PdaClass { owner: Pubkey; }
export class CreatedClass { owner: Pubkey; }
export class LoadedClass { owner: Pubkey; }
export class AliasedOwnedClass { owner: Pubkey; }
export class AliasedDeepClass { owner: Pubkey; }
export type AliasOfOwnedClass = AliasedOwnedClass; // GUARD-REFUSED
export type AliasOfDeepClassOnce = AliasedDeepClass;
export type AliasOfDeepClass = AliasOfDeepClassOnce; // GUARD-REFUSED
export enum Mode { Idle, Busy }
export type AliasOfMode = Mode;

export function discriminator(this typeof CreatedClass): Discriminator {
	return @comptime { return accountDiscriminator("CreatedClass"); };
}

export function discriminator(this typeof LoadedClass): Discriminator {
	return @comptime { return accountDiscriminator("LoadedClass"); };
}

export struct OwnedAccounts { owner: Signer; vault: Owned<OwnedClass>; }
export struct MutableAccounts { owner: Signer; vault: Mutable<MutableClass>; }
export struct DelegatedAccounts { owner: Signer; @seeds("d") @bump vault: Delegated<DelegatedClass>; }
export struct HasOneAccounts { owner: Signer; @hasOne(owner) vault: Owned<HasOneClass>; }
export struct BumpAccounts { @seeds("b") @bump(vault.bump) vault: Mutable<BumpClass>; }
export struct AliasedOwnedAccounts { owner: Signer; vault: Owned<AliasOfOwnedClass>; }
export struct AliasedDeepAccounts { owner: Signer; @hasOne(owner) vault: Mutable<AliasOfDeepClass>; }
export struct EnumDataAccounts { owner: Signer; @hasOne(owner) vault: Owned<Mode>; } // GUARD-REFUSED
export struct AliasedEnumDataAccounts { owner: Signer; @hasOne(owner) vault: Owned<AliasOfMode>; } // GUARD-REFUSED
export struct PayAccounts { payer: WritableSigner; target: Writable; }

function run(): Result<uint64, ProgramError> {
	const owned = try accounts<OwnedAccounts>();
	const mutated = try accounts<MutableAccounts>();
	const delegated = try accounts<DelegatedAccounts>();
	const hasOne = try accounts<HasOneAccounts>();
	const bumped = try accounts<BumpAccounts>();
	const aliasedOwned = try accounts<AliasedOwnedAccounts>();
	const aliasedDeep = try accounts<AliasedDeepAccounts>();
	const enumData = try accounts<EnumDataAccounts>();
	const aliasedEnumData = try accounts<AliasedEnumDataAccounts>();
	const pay = try accounts<PayAccounts>();
	const pda = try createPda<PdaClass>(pay.payer, pay.target, ["pda"]); // GUARD-REFUSED
	const created = try create<CreatedClass>(pay.payer, pay.target); // GUARD-REFUSED
	const loaded = try mutable<LoadedClass>(1); // GUARD-REFUSED
	return Result.ok(0);
}

function main(): void {
	const result = run();
	if (!result.ok) { failWith(result.error); }
}

main();
