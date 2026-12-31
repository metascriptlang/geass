import { readFileSync } from "node:fs";
import { AccountRole, lamports } from "@solana/kit";
import { SYSTEM, check, finish, keypair, openProgram, sendTransaction } from "./svm.mjs";

const [programPath] = process.argv.slice(2);
if (!programPath) {
	console.error("usage: node resizeAfterCpi.mjs <resizeProbe.so>   (msc build tools/solana/resizeProbe.ms --os=bare --cpu=sbf --output=resizeProbe.so)");
	process.exit(2);
}

const LOGGED = /^Program log: 0x[0-9a-f]+, 0x[0-9a-f]+, 0x[0-9a-f]+, 0x[0-9a-f]+, 0x([0-9a-f]+)$/;
const { svm, program, payer } = await openProgram(programPath);
const neighbour = (await keypair(7)).address;
svm.setAccount({ address: neighbour, lamports: lamports(5_000_000n), data: new Uint8Array(64).fill(0x5a), executable: false, programAddress: program, space: 64n });

let seed = 20;
async function growAfterCreate(space, target, order) {
	const fresh = await keypair(seed++);
	const roles = {
		payer: { address: payer.address, role: AccountRole.WRITABLE_SIGNER, signer: payer },
		fresh: { address: fresh.address, role: AccountRole.WRITABLE_SIGNER, signer: fresh },
		neighbour: { address: neighbour, role: AccountRole.READONLY },
		system: { address: SYSTEM, role: AccountRole.READONLY },
	};
	const data = new Uint8Array(6);
	const view = new DataView(data.buffer);
	view.setUint16(0, space, true);
	view.setUint16(2, target, true);
	data[4] = order.indexOf("fresh");
	data[5] = order.indexOf("neighbour");
	const { failed, error, meta } = await sendTransaction(svm, payer, { programAddress: program, accounts: order.map((name) => roles[name]), data });
	svm.expireBlockhash();
	const logs = meta.logs();
	const values = logs.map((line) => LOGGED.exec(line)).filter((entry) => entry !== null).map((entry) => BigInt(`0x${entry[1]}`));
	return { ok: !failed, error, values, logs };
}

const ORDERS = {
	"a record follows": ["payer", "fresh", "neighbour", "system"],
	"a duplicate, then a record follow": ["payer", "fresh", "payer", "neighbour", "system"],
	"the instruction data follows": ["payer", "neighbour", "system", "fresh"],
};
const CASES = [
	{ space: 48, target: 10240, accepted: true },
	{ space: 48, target: 10248, accepted: false },
	{ space: 48, target: 10288, accepted: false },
	{ space: 10240, target: 20480, accepted: false },
];
for (const [layout, order] of Object.entries(ORDERS)) {
	for (const { space, target, accepted } of CASES) {
		const outcome = await growAfterCreate(space, target, order);
		if (process.env.RESIZE_LOGS) console.log(outcome.ok, outcome.error, outcome.values, outcome.logs);
		const [keyBefore, lamportsBefore, grown, keyAfter, lamportsAfter] = outcome.values;
		const label = `${layout}, created with ${space} bytes, grown to ${target}`;
		check(`${label}: ${accepted ? "accepted" : "refused"}`, grown === (accepted ? 1n : 0n) && outcome.ok);
		check(`${label}: the other account's key and lamports are intact`,
			keyBefore !== undefined && keyAfter === keyBefore && lamportsBefore === 5_000_000n && lamportsAfter === lamportsBefore);
	}
}
finish("resize after a CPI: every check passed");
