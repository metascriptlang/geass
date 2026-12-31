import { AccountRole, lamports } from "@solana/kit";
import { SYSTEM, check, finish, keypair, openProgram, sendTransaction } from "./svm.mjs";

const [programPath] = process.argv.slice(2);
if (!programPath) {
	console.error("usage: node createAccountPrefund.mjs <createAccountPrefundProbe.so>   (msc build tools/solana/createAccountPrefundProbe.ms --os=bare --cpu=sbf --release --output=createAccountPrefundProbe.so)");
	process.exit(2);
}

const { svm, program, payer } = await openProgram(programPath);
const rent = svm.minimumBalanceForRentExemption(16n);

let seed = 40;
async function create(prefund) {
	const target = await keypair(seed++);
	if (prefund > 0n) {
		svm.setAccount({ address: target.address, lamports: lamports(prefund), data: new Uint8Array(0), executable: false, programAddress: SYSTEM, space: 0n });
	}
	const { failed, error } = await sendTransaction(svm, payer, {
		programAddress: program,
		accounts: [
			{ address: payer.address, role: AccountRole.WRITABLE_SIGNER, signer: payer },
			{ address: target.address, role: AccountRole.WRITABLE_SIGNER, signer: target },
			{ address: SYSTEM, role: AccountRole.READONLY },
		],
		data: new Uint8Array([0]),
	});
	svm.expireBlockhash();
	const made = svm.getAccount(target.address);
	return {
		ok: !failed,
		error,
		lamports: made.exists ? BigInt(made.lamports) : 0n,
		length: made.exists ? made.data.length : -1,
		owned: made.exists && made.programAddress === program,
	};
}

for (const [what, prefund, expected] of [
	["an empty address", 0n, rent],
	["an address that received one lamport first", 1n, rent],
	["an address that received half the rent first", rent / 2n, rent],
	["an address that received more than the rent first", rent * 3n, rent * 3n],
]) {
	const outcome = await create(prefund);
	check(`[${what}] createAccount succeeds`, outcome.ok);
	check(`[${what}] the account is 16 bytes, owned by the program and holds ${expected} lamports`, outcome.length === 16 && outcome.owned && outcome.lamports === expected);
}

finish("all ok");
