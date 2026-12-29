import {
	Pubkey, SYSTEM_PROGRAM_ID, declaredProgramId, decode, findProgramAddressOf,
	instructionDiscriminator, leBytes,
} from "geass/solana";
import { HostAccount, run } from "geass/solana/host";
import { Poll, entry } from "./index";

const POLL_ID: uint64 = 7;

function wallet(id: uint8): HostAccount {
	let key = Pubkey.zero();
	key.bytes[0] = id;
	return {
		key: key, owner: SYSTEM_PROGRAM_ID, lamports: 1000000000, data: [],
		signer: true, writable: true, executable: false,
	};
}

function blank(key: Pubkey): HostAccount {
	return {
		key: key, owner: SYSTEM_PROGRAM_ID, lamports: 0, data: [],
		signer: false, writable: true, executable: false,
	};
}

function pollOf(creator: HostAccount): HostAccount {
	const found = findProgramAddressOf(declaredProgramId(), ["poll", creator.key, leBytes(POLL_ID)]);
	return blank(found.ok ? found.value.key : Pubkey.zero());
}

function ballotOf(poll: HostAccount, voter: HostAccount): HostAccount {
	const found = findProgramAddressOf(declaredProgramId(), ["ballot", poll.key, voter.key]);
	return blank(found.ok ? found.value.key : Pubkey.zero());
}

function systemProgram(): HostAccount {
	return {
		key: SYSTEM_PROGRAM_ID, owner: Pubkey.zero(), lamports: 1, data: [],
		signer: false, writable: false, executable: true,
	};
}

function call(name: string, extra: uint8[]): uint8[] {
	const tag = instructionDiscriminator(name);
	const bytes: uint8[] = [];
	for (let i = 0; i < 8; i++) { bytes.push(tag.bytes[i]); }
	for (const byte of extra) { bytes.push(byte); }
	return bytes;
}

function createCall(options: uint8): uint8[] {
	const id = leBytes(POLL_ID);
	const extra: uint8[] = [];
	for (let i = 0; i < 8; i++) { extra.push(id[i]); }
	extra.push(options);
	return call("Create", extra);
}

function send(accounts: HostAccount[], data: uint8[]): uint64 {
	return run(declaredProgramId(), accounts, data, entry).result;
}

function pollAccounts(creator: HostAccount): HostAccount[] {
	return [creator, pollOf(creator), systemProgram()];
}

function vote(made: HostAccount[], voter: HostAccount, option: uint8): uint64 {
	const sent = [voter, made[1], ballotOf(made[1], voter), systemProgram()];
	const result = send(sent, call("Vote", [option]));
	made[1] = sent[1];
	return result;
}

function closeBy(made: HostAccount[], signer: HostAccount): uint64 {
	const sent = [signer, made[1]];
	const result = send(sent, call("Close", []));
	made[1] = sent[1];
	return result;
}

function votesOf(poll: HostAccount, option: int32): uint64 {
	const read = decode<Poll>(poll.data);
	return read.ok ? read.value.votes[option] : 999;
}

test "two voters vote on a three-option poll" {
	const made = pollAccounts(wallet(1));
	assert send(made, createCall(3)) == 0;
	assert vote(made, wallet(2), 0) == 0;
	assert vote(made, wallet(3), 2) == 0;
	assert votesOf(made[1], 0) == 1;
	assert votesOf(made[1], 1) == 0;
	assert votesOf(made[1], 2) == 1;
}

test "a voter votes only once" {
	const made = pollAccounts(wallet(1));
	assert send(made, createCall(2)) == 0;
	const bob = wallet(2);
	const sent = [bob, made[1], ballotOf(made[1], bob), systemProgram()];
	assert send(sent, call("Vote", [0])) == 0;
	assert send(sent, call("Vote", [1])) != 0;
	assert votesOf(sent[1], 0) == 1;
	assert votesOf(sent[1], 1) == 0;
}

test "a poll needs two to four options" {
	const creator = wallet(1);
	assert send(pollAccounts(creator), createCall(1)) == 6000;
	assert send(pollAccounts(creator), createCall(5)) == 6000;
}

test "a vote for an option the poll does not have is refused" {
	const made = pollAccounts(wallet(1));
	assert send(made, createCall(2)) == 0;
	assert vote(made, wallet(2), 2) == 6001;
	assert votesOf(made[1], 0) == 0;
}

test "only the creator closes the poll, and a closed poll takes no votes" {
	const made = pollAccounts(wallet(1));
	assert send(made, createCall(2)) == 0;
	assert closeBy(made, wallet(2)) == 2001;
	assert closeBy(made, made[0]) == 0;
	assert vote(made, wallet(3), 0) == 6002;
	assert votesOf(made[1], 0) == 0;
}
