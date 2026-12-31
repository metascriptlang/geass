import { AccountRole, getAddressDecoder, lamports } from "@solana/kit";
import { LiteSVM } from "litesvm";
import { check, finish, keypair, sendTransaction } from "./svm.mjs";

const [limitedPath, defaultPath] = process.argv.slice(2);
if (!limitedPath || !defaultPath) {
	console.error("usage: node accountLimit.mjs <limit2.so> <default.so>   (msc build tools/solana/accountLimitProbe.ms --os=bare --cpu=sbf --release [-d:MS_SOL_MAX_ACCOUNTS=2] --output=…)");
	process.exit(2);
}

const svm = new LiteSVM();
const limited = (await keypair(9)).address;
const unlimited = (await keypair(8)).address;
svm.addProgramFromFile(limited, limitedPath);
svm.addProgramFromFile(unlimited, defaultPath);
const payer = await keypair(1);
svm.airdrop(payer.address, lamports(10_000_000_000n));

const keyOf = (index) => {
	const bytes = new Uint8Array(32).fill(3);
	bytes[0] = 10 + index;
	return getAddressDecoder().decode(bytes);
};

async function run(program, order) {
	const accounts = order.map((index) => ({ address: keyOf(index), role: AccountRole.READONLY }));
	const { failed, meta } = await sendTransaction(svm, payer, { programAddress: program, accounts, data: new Uint8Array([42]) });
	svm.expireBlockhash();
	const logged = meta.logs().filter((l) => l.startsWith("Program log: ")).map((l) => BigInt(l.split(", ").pop()));
	return { ok: !failed, logged, logs: meta.logs() };
}

for (const [what, program, order, kept] of [
	["limit 2, five accounts", limited, [0, 1, 2, 3, 4], 2],
	["limit 2, repeats past the limit", limited, [0, 1, 0, 2, 1], 2],
	["limit 2, one account", limited, [0], 1],
	["limit 255, five accounts", unlimited, [0, 1, 2, 3, 4], 5],
]) {
	const outcome = await run(program, order);
	const want = [kept, 10 + order[kept - 1], 0, 1, 42].map(BigInt);
	check(`${what}: runs`, outcome.ok && !outcome.logs.some((l) => /Access violation/.test(l)));
	check(`${what}: sees ${kept} accounts, the last kept one, none past it, and the instruction data`,
		outcome.logged.join() === want.join());
}

finish("all ok");
