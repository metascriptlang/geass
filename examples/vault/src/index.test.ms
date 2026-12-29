import {
	Pubkey, SYSTEM_PROGRAM_ID, declaredProgramId, findProgramAddressOf, instructionDiscriminator,
	leBytes,
} from "geass/solana";
import { HostAccount, run } from "geass/solana/host";
import { entry } from "./index";

const SOL: uint64 = 1000000000;

function wallet(id: uint8): HostAccount {
	let key = Pubkey.zero();
	key.bytes[0] = id;
	return {
		key: key, owner: SYSTEM_PROGRAM_ID, lamports: 10 * SOL, data: [],
		signer: true, writable: true, executable: false,
	};
}

function vaultOf(user: HostAccount): HostAccount {
	const found = findProgramAddressOf(declaredProgramId(), ["vault", user.key]);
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

function call(name: string, amount: uint64): uint8[] {
	const tag = instructionDiscriminator(name);
	const bytes: uint8[] = [];
	for (let i = 0; i < 8; i++) { bytes.push(tag.bytes[i]); }
	const encoded = leBytes(amount);
	for (let i = 0; i < 8; i++) { bytes.push(encoded[i]); }
	return bytes;
}

function send(accounts: HostAccount[], name: string, amount: uint64): uint64 {
	return run(declaredProgramId(), accounts, call(name, amount), entry).result;
}

test "deposit, then withdraw part of it" {
	const alice = wallet(1);
	const held = [alice, vaultOf(alice), systemProgram()];
	assert send(held, "Deposit", SOL) == 0;
	assert held[1].lamports == SOL;
	assert send(held, "Withdraw", SOL / 4) == 0;
	assert held[1].lamports == SOL - SOL / 4;
	assert held[0].lamports == 10 * SOL - SOL + SOL / 4;
}

test "a zero amount is refused" {
	const alice = wallet(1);
	const held = [alice, vaultOf(alice), systemProgram()];
	assert send(held, "Deposit", 0) == 6000;
	assert held[1].lamports == 0;
}

test "withdrawing needs the owner's signature" {
	const alice = wallet(1);
	const held = [alice, vaultOf(alice), systemProgram()];
	assert send(held, "Deposit", SOL) == 0;
	held[0].signer = false;
	assert send(held, "Withdraw", SOL) != 0;
	assert held[1].lamports == SOL;
}

test "a stranger cannot withdraw from someone else's vault" {
	const alice = wallet(1);
	const held = [alice, vaultOf(alice), systemProgram()];
	assert send(held, "Deposit", SOL) == 0;
	const stolen = [wallet(2), held[1], systemProgram()];
	assert send(stolen, "Withdraw", SOL) == 2006;
	assert stolen[1].lamports == SOL;
}

test "withdrawing more than the vault holds is refused" {
	const alice = wallet(1);
	const held = [alice, vaultOf(alice), systemProgram()];
	assert send(held, "Deposit", SOL) == 0;
	assert send(held, "Withdraw", 2 * SOL) != 0;
	assert held[1].lamports == SOL;
}
