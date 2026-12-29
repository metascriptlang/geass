import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { FeatureSet, LiteSVM } from "litesvm";
import {
	AccountRole, address, appendTransactionMessageInstruction, createKeyPairSignerFromPrivateKeyBytes,
	createTransactionMessage, getAddressEncoder, getBase58Encoder, getProgramDerivedAddress, lamports, pipe,
	setTransactionMessageFeePayerSigner, setTransactionMessageLifetimeUsingBlockhash,
	signTransactionMessageWithSigners,
} from "@solana/kit";

const SOL = 1_000_000_000n;
const SYSTEM = address("11111111111111111111111111111111");
const addressBytes = getAddressEncoder();

function mainnetFeatures() {
	const { inactive } = JSON.parse(readFileSync(new URL("./mainnetInactiveFeatures.json", import.meta.url), "utf8"));
	const set = FeatureSet.allEnabled();
	for (const id of inactive) set.deactivate(new Uint8Array(getBase58Encoder().encode(id)));
	return set;
}

function programIdOf(starter) {
	const config = readFileSync(new URL(`../../examples/${starter}/build.ms`, import.meta.url), "utf8");
	const found = /programId:\s*"([1-9A-HJ-NP-Za-km-z]{32,44})"/.exec(config);
	if (!found) throw new Error(`${starter}/build.ms names no programId`);
	return address(found[1]);
}

const discriminator = (preimage) => createHash("sha256").update(preimage).digest().subarray(0, 8);
const call = (snakeName, ...args) => Buffer.concat([discriminator(`global:${snakeName}`), ...args]);
const u8 = (value) => Buffer.of(value);
const u64 = (value) => {
	const bytes = Buffer.alloc(8);
	bytes.writeBigUInt64LE(BigInt(value));
	return bytes;
};
const key = (account) => addressBytes.encode(account);

const signs = (signer) => ({ address: signer.address, role: AccountRole.READONLY_SIGNER, signer });
const signsWritable = (signer) => ({ address: signer.address, role: AccountRole.WRITABLE_SIGNER, signer });
const writable = (account) => ({ address: account, role: AccountRole.WRITABLE });
const writableUnsigned = (signer) => writable(signer.address);
const system = { address: SYSTEM, role: AccountRole.READONLY };

class Chain {
	static async open(programId, programFile) {
		const svm = new LiteSVM().withFeatureSet(mainnetFeatures()).withBuiltins().withSysvars().withDefaultPrograms();
		svm.addProgramFromFile(programId, programFile);
		const payer = await createKeyPairSignerFromPrivateKeyBytes(new Uint8Array(32).fill(255));
		svm.airdrop(payer.address, lamports(10n * SOL));
		return new Chain(svm, programId, payer);
	}

	constructor(svm, programId, payer) {
		this.svm = svm;
		this.programId = programId;
		this.payer = payer;
		this.notes = [];
		this.last = null;
	}

	async wallet(seed, balance = SOL) {
		const signer = await createKeyPairSignerFromPrivateKeyBytes(new Uint8Array(32).fill(seed));
		this.svm.airdrop(signer.address, lamports(balance));
		return signer;
	}

	async pda(...seeds) {
		const [found] = await getProgramDerivedAddress({ programAddress: this.programId, seeds });
		return found;
	}

	async send(label, accounts, data) {
		const message = pipe(
			createTransactionMessage({ version: 0 }),
			(m) => setTransactionMessageFeePayerSigner(this.payer, m),
			(m) => setTransactionMessageLifetimeUsingBlockhash({ blockhash: this.svm.latestBlockhash(), lastValidBlockHeight: 1000n }, m),
			(m) => appendTransactionMessageInstruction({ programAddress: this.programId, accounts, data: new Uint8Array(data) }, m),
		);
		const result = this.svm.sendTransaction(await signTransactionMessageWithSigners(message));
		this.svm.expireBlockhash();
		const failed = result.constructor.name === "FailedTransactionMetadata";
		const meta = failed ? result.meta() : result;
		const error = failed ? result.err().toString() : "";
		this.last = { label, logs: meta.logs() };
		return {
			failed, error, units: Number(meta.computeUnitsConsumed()),
			code: /InstructionErrorCustom \{ code: (\d+) \}/.exec(error)?.[1] ?? null,
		};
	}

	async ok(label, accounts, data) {
		const outcome = await this.send(label, accounts, data);
		if (outcome.failed) throw new Error(`${label}: refused with ${outcome.error}`);
		this.notes.push(`${label} ${outcome.units} CU`);
	}

	async refused(label, accounts, data, code = null) {
		const outcome = await this.send(label, accounts, data);
		if (!outcome.failed) throw new Error(`${label}: accepted, expected ${code ?? "a refusal"}`);
		if (code !== null && outcome.code !== String(code)) {
			throw new Error(`${label}: refused with ${outcome.error}, expected custom error ${code}`);
		}
		this.notes.push(`${label} refused ${outcome.code === null ? outcome.error : `custom ${outcome.code}`}`);
	}

	lamportsOf(account) {
		const stored = this.svm.getAccount(account);
		return stored?.exists ? BigInt(stored.lamports) : 0n;
	}

	dataOf(account, typeName) {
		const stored = this.svm.getAccount(account);
		if (!stored?.exists) throw new Error(`${typeName} ${account} does not exist`);
		const bytes = Buffer.from(stored.data);
		if (!bytes.subarray(0, 8).equals(discriminator(`account:${typeName}`))) {
			throw new Error(`${account} does not start with the ${typeName} discriminator`);
		}
		return bytes;
	}
}

function expectEqual(actual, wanted, what) {
	if (actual !== wanted) throw new Error(`${what}: ${actual}, expected ${wanted}`);
}

const countOf = (c, counter) => c.dataOf(counter, "Counter").readBigUInt64LE(8 + 32);

const vaultOf = (c, user) => c.pda("vault", key(user.address));

const POLL_ID = 7n;
const pollOf = (c, creator) => c.pda("poll", key(creator.address), u64(POLL_ID));
const ballotOf = (c, poll, voter) => c.pda("ballot", key(poll), key(voter.address));
const createPoll = (options) => call("create", u64(POLL_ID), u8(options));
const votesOf = (c, poll, option) => c.dataOf(poll, "Poll").readBigUInt64LE(8 + 40 + 8 * option);
const vote = async (c, poll, voter) => [signsWritable(voter), writable(poll), writable(await ballotOf(c, poll, voter)), system];

const profileOf = (c, owner) => c.pda("profile", key(owner.address));
const named = (snakeName, text) => {
	const bytes = typeof text === "string" ? Buffer.from(text, "utf8") : Buffer.from(text);
	const name = Buffer.alloc(32);
	bytes.copy(name);
	return call(snakeName, u8(bytes.length), name);
};
const nameOf = (c, profile) => {
	const bytes = c.dataOf(profile, "Profile");
	return bytes.subarray(8 + 33, 8 + 33 + bytes[8 + 32]).toString("utf8");
};

const STARTERS = {
	counter: {
		"create, then increment twice": async (c) => {
			const alice = await c.wallet(1);
			const counter = await c.pda("counter");
			await c.ok("create", [signsWritable(alice), writable(counter), system], call("create"));
			await c.ok("increment", [signs(alice), writable(counter)], call("increment"));
			await c.ok("increment", [signs(alice), writable(counter)], call("increment"));
			expectEqual(countOf(c, counter), 2n, "count");
		},
		"a stranger cannot increment": async (c) => {
			const alice = await c.wallet(1);
			const counter = await c.pda("counter");
			await c.ok("create", [signsWritable(alice), writable(counter), system], call("create"));
			await c.refused("increment", [signs(await c.wallet(2)), writable(counter)], call("increment"), 6000);
			expectEqual(countOf(c, counter), 0n, "count");
		},
		"the counter is created only once": async (c) => {
			const alice = await c.wallet(1);
			const counter = await c.pda("counter");
			await c.ok("create", [signsWritable(alice), writable(counter), system], call("create"));
			await c.refused("create", [signsWritable(await c.wallet(2)), writable(counter), system], call("create"));
			expectEqual(countOf(c, counter), 0n, "count");
		},
	},
	vault: {
		"deposit, then withdraw part of it": async (c) => {
			const alice = await c.wallet(1, 10n * SOL);
			const vault = await vaultOf(c, alice);
			await c.ok("deposit", [signsWritable(alice), writable(vault), system], call("deposit", u64(SOL)));
			expectEqual(c.lamportsOf(vault), SOL, "vault lamports");
			await c.ok("withdraw", [signsWritable(alice), writable(vault), system], call("withdraw", u64(SOL / 4n)));
			expectEqual(c.lamportsOf(vault), SOL - SOL / 4n, "vault lamports");
			expectEqual(c.lamportsOf(alice.address), 10n * SOL - SOL + SOL / 4n, "user lamports");
		},
		"a zero amount is refused": async (c) => {
			const alice = await c.wallet(1, 10n * SOL);
			const vault = await vaultOf(c, alice);
			await c.refused("deposit", [signsWritable(alice), writable(vault), system], call("deposit", u64(0)), 6000);
			expectEqual(c.lamportsOf(vault), 0n, "vault lamports");
		},
		"withdrawing needs the owner's signature": async (c) => {
			const alice = await c.wallet(1, 10n * SOL);
			const vault = await vaultOf(c, alice);
			await c.ok("deposit", [signsWritable(alice), writable(vault), system], call("deposit", u64(SOL)));
			await c.refused("withdraw", [writableUnsigned(alice), writable(vault), system], call("withdraw", u64(SOL)));
			expectEqual(c.lamportsOf(vault), SOL, "vault lamports");
		},
		"a stranger cannot withdraw from someone else's vault": async (c) => {
			const alice = await c.wallet(1, 10n * SOL);
			const vault = await vaultOf(c, alice);
			await c.ok("deposit", [signsWritable(alice), writable(vault), system], call("deposit", u64(SOL)));
			const mallory = await c.wallet(2, 10n * SOL);
			await c.refused("withdraw", [signsWritable(mallory), writable(vault), system], call("withdraw", u64(SOL)), 2006);
			expectEqual(c.lamportsOf(vault), SOL, "vault lamports");
		},
		"withdrawing more than the vault holds is refused": async (c) => {
			const alice = await c.wallet(1, 10n * SOL);
			const vault = await vaultOf(c, alice);
			await c.ok("deposit", [signsWritable(alice), writable(vault), system], call("deposit", u64(SOL)));
			await c.refused("withdraw", [signsWritable(alice), writable(vault), system], call("withdraw", u64(2n * SOL)));
			expectEqual(c.lamportsOf(vault), SOL, "vault lamports");
		},
	},
	poll: {
		"two voters vote on a three-option poll": async (c) => {
			const creator = await c.wallet(1);
			const poll = await pollOf(c, creator);
			await c.ok("create", [signsWritable(creator), writable(poll), system], createPoll(3));
			await c.ok("vote", await vote(c, poll, await c.wallet(2)), call("vote", u8(0)));
			await c.ok("vote", await vote(c, poll, await c.wallet(3)), call("vote", u8(2)));
			expectEqual(votesOf(c, poll, 0), 1n, "votes for 0");
			expectEqual(votesOf(c, poll, 1), 0n, "votes for 1");
			expectEqual(votesOf(c, poll, 2), 1n, "votes for 2");
		},
		"a voter votes only once": async (c) => {
			const creator = await c.wallet(1);
			const poll = await pollOf(c, creator);
			await c.ok("create", [signsWritable(creator), writable(poll), system], createPoll(2));
			const bob = await c.wallet(2);
			await c.ok("vote", await vote(c, poll, bob), call("vote", u8(0)));
			await c.refused("vote", await vote(c, poll, bob), call("vote", u8(1)));
			expectEqual(votesOf(c, poll, 0), 1n, "votes for 0");
			expectEqual(votesOf(c, poll, 1), 0n, "votes for 1");
		},
		"a poll needs two to four options": async (c) => {
			const creator = await c.wallet(1);
			const poll = await pollOf(c, creator);
			await c.refused("create", [signsWritable(creator), writable(poll), system], createPoll(1), 6000);
			await c.refused("create", [signsWritable(creator), writable(poll), system], createPoll(5), 6000);
		},
		"a vote for an option the poll does not have is refused": async (c) => {
			const creator = await c.wallet(1);
			const poll = await pollOf(c, creator);
			await c.ok("create", [signsWritable(creator), writable(poll), system], createPoll(2));
			await c.refused("vote", await vote(c, poll, await c.wallet(2)), call("vote", u8(2)), 6001);
			expectEqual(votesOf(c, poll, 0), 0n, "votes for 0");
		},
		"only the creator closes the poll, and a closed poll takes no votes": async (c) => {
			const creator = await c.wallet(1);
			const poll = await pollOf(c, creator);
			await c.ok("create", [signsWritable(creator), writable(poll), system], createPoll(2));
			await c.refused("close", [signs(await c.wallet(2)), writable(poll)], call("close"), 2001);
			await c.ok("close", [signs(creator), writable(poll)], call("close"));
			await c.refused("vote", await vote(c, poll, await c.wallet(3)), call("vote", u8(0)), 6002);
			expectEqual(votesOf(c, poll, 0), 0n, "votes for 0");
		},
	},
	profile: {
		"create a profile, then rename it": async (c) => {
			const alice = await c.wallet(1);
			const profile = await profileOf(c, alice);
			await c.ok("create", [signsWritable(alice), writable(profile), system], named("create", "alice"));
			expectEqual(nameOf(c, profile), "alice", "name");
			await c.ok("rename", [signs(alice), writable(profile)], named("rename", "alice.sol"));
			expectEqual(nameOf(c, profile), "alice.sol", "name");
		},
		"an empty name or bytes that are not UTF-8 are refused": async (c) => {
			const alice = await c.wallet(1);
			const profile = await profileOf(c, alice);
			await c.refused("create", [signsWritable(alice), writable(profile), system], named("create", []), 6000);
			await c.refused("create", [signsWritable(alice), writable(profile), system], named("create", [0xff]), 6000);
		},
		"a stranger cannot rename someone else's profile": async (c) => {
			const alice = await c.wallet(1);
			const profile = await profileOf(c, alice);
			await c.ok("create", [signsWritable(alice), writable(profile), system], named("create", "alice"));
			await c.refused("rename", [signs(await c.wallet(2)), writable(profile)], named("rename", "mallory"), 2006);
			expectEqual(nameOf(c, profile), "alice", "name");
		},
		"deleting the profile gives its rent back to the owner": async (c) => {
			const alice = await c.wallet(1);
			const profile = await profileOf(c, alice);
			await c.ok("create", [signsWritable(alice), writable(profile), system], named("create", "alice"));
			const rent = c.lamportsOf(profile);
			const before = c.lamportsOf(alice.address);
			if (rent === 0n) throw new Error("the profile holds no rent");
			await c.ok("delete", [signsWritable(alice), writable(profile)], call("delete"));
			expectEqual(c.lamportsOf(profile), 0n, "profile lamports");
			expectEqual(c.lamportsOf(alice.address), before + rent, "owner lamports");
		},
	},
};

const programs = process.argv.slice(2).map((given) => given.split("="));
if (programs.length === 0) {
	console.error(`usage: node starters.mjs <starter>=<program.so> ...; starters: ${Object.keys(STARTERS).join(", ")}`);
	process.exit(2);
}

let failures = 0;
for (const [starter, programFile] of programs) {
	const cases = STARTERS[starter];
	if (!cases) {
		console.log(`FAIL ${starter}: not one of ${Object.keys(STARTERS).join(", ")}`);
		failures++;
		continue;
	}
	const programId = programIdOf(starter);
	for (const [name, body] of Object.entries(cases)) {
		let c = null;
		try {
			c = await Chain.open(programId, programFile);
			await body(c);
			console.log(`ok   ${starter}: ${name}  [${c.notes.join(", ")}]`);
		} catch (error) {
			failures++;
			console.log(`FAIL ${starter}: ${name}: ${error.message}`);
			if (c?.last) console.log(c.last.logs.map((line) => `    ${line}`).join("\n"));
		}
	}
}
process.exitCode = failures === 0 ? 0 : 1;
