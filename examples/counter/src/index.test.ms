import {
	Pubkey, SYSTEM_PROGRAM_ID, declaredProgramId, decode, findProgramAddressOf,
	instructionDiscriminator,
} from "geass/solana";
import { HostAccount, run } from "geass/solana/host";
import { Counter, entry } from "./index";

function wallet(id: uint8): HostAccount {
	let key = Pubkey.zero();
	key.bytes[0] = id;
	return {
		key: key, owner: SYSTEM_PROGRAM_ID, lamports: 1000000000, data: [],
		signer: true, writable: true, executable: false,
	};
}

function counterAccount(): HostAccount {
	const found = findProgramAddressOf(declaredProgramId(), ["counter"]);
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

function call(name: string): uint8[] {
	const tag = instructionDiscriminator(name);
	const bytes: uint8[] = [];
	for (let i = 0; i < 8; i++) { bytes.push(tag.bytes[i]); }
	return bytes;
}

function countOf(account: HostAccount): uint64 {
	const counter = decode<Counter>(account.data);
	return counter.ok ? counter.value.count : 999;
}

test "create, then increment twice" {
	const created = [wallet(1), counterAccount(), systemProgram()];
	assert run(declaredProgramId(), created, call("Create"), entry).result == 0;
	const incremented = [created[0], created[1]];
	assert run(declaredProgramId(), incremented, call("Increment"), entry).result == 0;
	assert run(declaredProgramId(), incremented, call("Increment"), entry).result == 0;
	assert countOf(incremented[1]) == 2;
}

test "a stranger cannot increment" {
	const created = [wallet(1), counterAccount(), systemProgram()];
	assert run(declaredProgramId(), created, call("Create"), entry).result == 0;
	const stranger = [wallet(2), created[1]];
	assert run(declaredProgramId(), stranger, call("Increment"), entry).result == 6000;
	assert countOf(stranger[1]) == 0;
}

test "the counter is created only once" {
	const created = [wallet(1), counterAccount(), systemProgram()];
	assert run(declaredProgramId(), created, call("Create"), entry).result == 0;
	const again = [wallet(2), created[1], systemProgram()];
	assert run(declaredProgramId(), again, call("Create"), entry).result != 0;
	assert countOf(again[1]) == 0;
}
