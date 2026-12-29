import {
	Pubkey, SYSTEM_PROGRAM_ID, declaredProgramId, decode, findProgramAddressOf,
	instructionDiscriminator,
} from "geass/solana";
import { HostAccount, run } from "geass/solana/host";
import { Profile, entry } from "./index";

function wallet(id: uint8): HostAccount {
	let key = Pubkey.zero();
	key.bytes[0] = id;
	return {
		key: key, owner: SYSTEM_PROGRAM_ID, lamports: 1000000000, data: [],
		signer: true, writable: true, executable: false,
	};
}

function profileOf(owner: HostAccount): HostAccount {
	const found = findProgramAddressOf(declaredProgramId(), ["profile", owner.key]);
	return {
		key: found.ok ? found.value.key : Pubkey.zero(), owner: SYSTEM_PROGRAM_ID, lamports: 0,
		data: [], signer: false, writable: true, executable: false,
	};
}

function systemProgram(): HostAccount {
	return {
		key: SYSTEM_PROGRAM_ID, owner: Pubkey.zero(), lamports: 1, data: [],
		signer: false, writable: false, executable: true,
	};
}

function ascii(text: string): uint8[] {
	const bytes: uint8[] = [];
	for (let i = 0; i < text.length; i++) { bytes.push(text.charCodeAt(i) as uint8); }
	return bytes;
}

function call(name: string, text: uint8[]): uint8[] {
	const tag = instructionDiscriminator(name);
	const bytes: uint8[] = [];
	for (let i = 0; i < 8; i++) { bytes.push(tag.bytes[i]); }
	if (name == "Delete") { return bytes; }
	bytes.push(text.length as uint8);
	for (let i = 0; i < 32; i++) { bytes.push(i < text.length ? text[i] : 0); }
	return bytes;
}

function send(accounts: HostAccount[], data: uint8[]): uint64 {
	return run(declaredProgramId(), accounts, data, entry).result;
}

function sendAs(made: HostAccount[], signer: HostAccount, data: uint8[]): uint64 {
	const sent = [signer, made[1]];
	const result = send(sent, data);
	made[0] = sent[0];
	made[1] = sent[1];
	return result;
}

function nameOf(account: HostAccount): string {
	const read = decode<Profile>(account.data);
	if (!read.ok) { return "<no profile>"; }
	let name = "";
	for (let i = 0; i < (read.value.nameLength as int32); i++) {
		name += String.fromCharCode(read.value.name[i] as int32);
	}
	return name;
}

test "create a profile, then rename it" {
	const alice = wallet(1);
	const accounts = [alice, profileOf(alice), systemProgram()];
	assert send(accounts, call("Create", ascii("alice"))) == 0;
	assert nameOf(accounts[1]) == "alice";
	assert sendAs(accounts, alice, call("Rename", ascii("alice.sol"))) == 0;
	assert nameOf(accounts[1]) == "alice.sol";
}

test "an empty name or bytes that are not UTF-8 are refused" {
	const alice = wallet(1);
	assert send([alice, profileOf(alice), systemProgram()], call("Create", [])) == 6000;
	assert send([alice, profileOf(alice), systemProgram()], call("Create", [0xff])) == 6000;
}

test "a stranger cannot rename someone else's profile" {
	const alice = wallet(1);
	const accounts = [alice, profileOf(alice), systemProgram()];
	assert send(accounts, call("Create", ascii("alice"))) == 0;
	const stranger = [wallet(2), accounts[1]];
	assert send(stranger, call("Rename", ascii("mallory"))) == 2006;
	assert nameOf(stranger[1]) == "alice";
}

test "deleting the profile gives its rent back to the owner" {
	const alice = wallet(1);
	const accounts = [alice, profileOf(alice), systemProgram()];
	assert send(accounts, call("Create", ascii("alice"))) == 0;
	const rent = accounts[1].lamports;
	const before = accounts[0].lamports;
	assert rent > 0;
	assert sendAs(accounts, accounts[0], call("Delete", [])) == 0;
	assert accounts[1].lamports == 0;
	assert accounts[0].lamports == before + rent;
}
