// GUARD-OS bare --cpu=sbf
// accounts<T>() verifies an account as the type its field was declared with, whatever that type's name
// means where it is called. Each call below is given a struct of another module while this module
// declares the argument's name: ahead of the import with the same fields at other offsets, after
// the call, under a field no decorator
// reads, with the same fields beside the real struct imported under another name, under
// Delegated<T>, under a field a base declares, and as a program.
// RED MEANS: accounts<T>() looked the type up again by its name, and verified the account as another type.
struct EarlyVault { limit: uint64; owner: Pubkey; }

import { ProgramError, Pubkey, accounts, failWith } from "geass/solana";
import {
	EarlyTake, Feed, HeldTake, HolderBase, HolderChild, LateTake, PlainTake, TwinTake, TwinVault as RealTwin,
} from "./fixtures/solanaShadowedData";

struct PlainVault { small: uint8; }
struct TwinVault { owner: Pubkey; limit: uint64; }
struct HeldVault { owner: Pubkey; }
struct BaseVault { owner: uint64; }
struct Oracle {}

function twinSize(): uint64 { return sizeof(RealTwin) as uint64; }

function run(): Result<uint64, ProgramError> {
	const early = try accounts<EarlyTake>();
	const late = try accounts<LateTake>();
	const plain = try accounts<PlainTake>();
	const twin = try accounts<TwinTake>();
	const held = try accounts<HeldTake>();
	const child = try accounts<HolderChild>();
	const feed = try accounts<Feed>();
	return Result.ok(early.owner.lamports() + late.owner.lamports() + plain.owner.lamports() +
		twinSize() + twin.owner.lamports() + held.owner.lamports() + child.owner.lamports() + feed.owner.lamports());
}

struct LateVault { limit: uint8; }

function main(): void {
	const result = run();
	if (!result.ok) { failWith(result.error); }
}

main();
