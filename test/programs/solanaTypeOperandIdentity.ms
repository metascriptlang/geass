// @stdout: one account through an alias: 41
// @stdout: one owned account through an alias: 41
// @stdout: an account whose data type has a namesake here: 41
// @stdout: scratch of a renamed import beside a namesake: 16 bytes apart, attack 9
import {
	Discriminator, Mutable, Owned, ProgramError, Pubkey, accountDiscriminator, accounts, failWith, scratch,
} from "geass/solana";
import { HostAccount, run } from "geass/solana/host";
import { EarlyTake } from "../guard/fixtures/solanaShadowedData";
import { Mon as Fighter } from "../guard/fixtures/solanaScratchElement";

struct Mon { hp: uint64; }

struct EarlyVault { limit: uint64; owner: Pubkey; }

struct Counter { value: uint64; }

function discriminator(this typeof Counter): Discriminator {
	return @comptime { return accountDiscriminator("Counter"); };
}

type Held = Counter;

struct WrittenAccounts { counter: Mutable<Held>; }

struct ReadAccounts { counter: Owned<Held>; }

let seen: uint64 = 0;
let apart: uint64 = 0;

function written(): Result<uint64, ProgramError> {
	const x = try accounts<WrittenAccounts>();
	return Result.ok(x.counter.data().value);
}

function read(): Result<uint64, ProgramError> {
	const x = try accounts<ReadAccounts>();
	return Result.ok(x.counter.data().value);
}

function shadowed(): Result<uint64, ProgramError> {
	const x = try accounts<EarlyTake>();
	return Result.ok(x.vault.data().limit);
}

function fighters(): Result<uint64, ProgramError> {
	const count: uint64 = 2;
	const held = scratch<Fighter>(count);
	held[1].attack = 9;
	const local: Mon = { hp: 1 };
	apart = (sizeof(held[0]) as uint64) * local.hp;
	return Result.ok(held[1].attack);
}

function answering(handler: () => Result<uint64, ProgramError>): () => void {
	return (): void => {
		const r = handler();
		if (r.ok) seen = r.value;
		else failWith(r.error);
	};
}

function key(first: uint8): Pubkey {
	let made = Pubkey.zero();
	made.bytes[0] = first;
	return made;
}

function word(value: uint8): uint8[] { return [value, 0, 0, 0, 0, 0, 0, 0]; }

function holding(name: string, body: uint8[]): HostAccount {
	const data: uint8[] = [];
	for (const b of accountDiscriminator(name).bytes) data.push(b);
	for (const b of body) data.push(b);
	return { key: key(2), owner: key(7), lamports: 1, data: data, signer: false, writable: true, executable: false };
}

function shown(list: HostAccount[], handler: () => Result<uint64, ProgramError>): string {
	seen = 0;
	const outcome = run(key(7), list, [], answering(handler));
	return outcome.result == 0 ? `${seen}` : `refused ${outcome.result} ${outcome.fault}`;
}

const signer: HostAccount = { key: key(9), owner: Pubkey.zero(), lamports: 1, data: [], signer: true, writable: false, executable: false };
const vault: uint8[] = [];
for (const b of key(9).bytes) vault.push(b);
for (const b of word(41)) vault.push(b);

console.log(`one account through an alias: ${shown([holding("Counter", word(41))], written)}`);
console.log(`one owned account through an alias: ${shown([holding("Counter", word(41))], read)}`);
console.log(`an account whose data type has a namesake here: ${shown([signer, holding("EarlyVault", vault)], shadowed)}`);
const attack = shown([signer], fighters);
console.log(`scratch of a renamed import beside a namesake: ${apart} bytes apart, attack ${attack}`);
const here: EarlyVault = { limit: 1, owner: key(1) };
console.log(`the namesake here holds ${here.limit}`);
