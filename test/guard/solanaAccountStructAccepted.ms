// GUARD-OS bare --cpu=sbf
import {
	Delegated, Discriminator, Mutable, Owned, ProgramError, Pubkey, Signer, Writable, WritableSigner, accountDiscriminator,
	accounts, bump, create, createPda, failWith, hasOne, mutable, seeds,
} from "geass/solana";
import { FarKeptChild } from "./fixtures/solanaFarBase";
import { KeptChild } from "./fixtures/solanaShadowedBase";

export struct OwnedStruct { owner: Pubkey; }
export struct MutableStruct { owner: Pubkey; }
export struct DelegatedStruct { owner: Pubkey; }
export struct HasOneStruct { owner: Pubkey; }
export struct BumpStruct { owner: Pubkey; bump: uint8; }
export struct PdaStruct { owner: Pubkey; }
export struct CreatedStruct { owner: Pubkey; }
export struct LoadedStruct { owner: Pubkey; }
export struct Box<T> { owner: T; }
export struct Boxed extends Box<Pubkey> { limit: uint64; }
export struct KeptBase { owner: uint64; }
export struct AliasedBase { owner: Pubkey; }
export struct AliasedStruct extends AliasedBase { bump: uint8; limit: uint64; }
export type AliasOfStruct = AliasedStruct;
export type AliasOfAlias = AliasOfStruct;

export function discriminator(this typeof OwnedStruct): Discriminator {
	return @comptime { return accountDiscriminator("OwnedStruct"); };
}

export function discriminator(this typeof MutableStruct): Discriminator {
	return @comptime { return accountDiscriminator("MutableStruct"); };
}

export function discriminator(this typeof DelegatedStruct): Discriminator {
	return @comptime { return accountDiscriminator("DelegatedStruct"); };
}

export function discriminator(this typeof HasOneStruct): Discriminator {
	return @comptime { return accountDiscriminator("HasOneStruct"); };
}

export function discriminator(this typeof BumpStruct): Discriminator {
	return @comptime { return accountDiscriminator("BumpStruct"); };
}

export function discriminator(this typeof PdaStruct): Discriminator {
	return @comptime { return accountDiscriminator("PdaStruct"); };
}

export function discriminator(this typeof CreatedStruct): Discriminator {
	return @comptime { return accountDiscriminator("CreatedStruct"); };
}

export function discriminator(this typeof LoadedStruct): Discriminator {
	return @comptime { return accountDiscriminator("LoadedStruct"); };
}

export function discriminator(this typeof Boxed): Discriminator {
	return @comptime { return accountDiscriminator("Boxed"); };
}

export function discriminator(this typeof AliasedStruct): Discriminator {
	return @comptime { return accountDiscriminator("AliasedStruct"); };
}

export struct OwnedAccounts { owner: Signer; vault: Owned<OwnedStruct>; }
export struct MutableAccounts { owner: Signer; vault: Mutable<MutableStruct>; }
export struct DelegatedAccounts { owner: Signer; @seeds("d") @bump vault: Delegated<DelegatedStruct>; }
export struct HasOneAccounts { owner: Signer; @hasOne(owner) vault: Owned<HasOneStruct>; }
export struct BumpAccounts { @seeds("b") @bump(vault.bump) vault: Mutable<BumpStruct>; }
export struct AliasOwnedAccounts { owner: Signer; @hasOne(owner) vault: Owned<AliasOfStruct>; }
export struct AliasMutableAccounts { owner: Signer; @hasOne(owner) vault: Mutable<AliasOfAlias>; }
export struct AliasBumpAccounts { @seeds("a") @bump(vault.bump) vault: Delegated<AliasOfAlias>; }
export struct GenericBaseAccounts { owner: Signer; @hasOne(owner) vault: Owned<Boxed>; }
export struct FarBaseAccounts { owner: Signer; @hasOne(owner) vault: Owned<FarKeptChild>; }
export struct NamesakeBaseAccounts { owner: Signer; @hasOne(owner) vault: Owned<KeptChild>; }
export struct PayAccounts { payer: WritableSigner; target: Writable; }

function run(): Result<uint64, ProgramError> {
	const owned = try accounts<OwnedAccounts>();
	const mutated = try accounts<MutableAccounts>();
	const delegated = try accounts<DelegatedAccounts>();
	const hasOne = try accounts<HasOneAccounts>();
	const bumped = try accounts<BumpAccounts>();
	const aliasOwned = try accounts<AliasOwnedAccounts>();
	const aliasMutable = try accounts<AliasMutableAccounts>();
	const aliasBumped = try accounts<AliasBumpAccounts>();
	const genericBase = try accounts<GenericBaseAccounts>();
	const farBase = try accounts<FarBaseAccounts>();
	const namesakeBase = try accounts<NamesakeBaseAccounts>();
	const pay = try accounts<PayAccounts>();
	const pda = try createPda<PdaStruct>(pay.payer, pay.target, ["pda"]);
	const created = try create<CreatedStruct>(pay.payer, pay.target);
	const loaded = try mutable<LoadedStruct>(1);
	return Result.ok(owned.owner.lamports() + bumped.vault.lamports() + aliasOwned.vault.data().limit +
		genericBase.vault.data().limit + farBase.vault.data().limit + namesakeBase.vault.data().limit);
}

function main(): void {
	const result = run();
	if (!result.ok) { failWith(result.error); }
}

main();
