import { check, finish, openProgram, sendTransaction } from "./svm.mjs";

const [programPath] = process.argv.slice(2);
if (!programPath) {
	console.error("usage: node failFirst.mjs <failFirstProbe.so>   (msc build tools/solana/failFirstProbe.ms --os=bare --cpu=sbf --release --output=failFirstProbe.so)");
	process.exit(2);
}

const { svm, program, payer } = await openProgram(programPath);

async function run(op) {
	const { error } = await sendTransaction(svm, payer, { programAddress: program, accounts: [], data: new Uint8Array([op]) });
	svm.expireBlockhash();
	return error === "" ? "ok" : error;
}

check("two failWith calls: the instruction ends with the first error", (await run(0)).includes("code: 5 }"));
check("one failWith call: the instruction ends with that error", (await run(1)).includes("code: 6 }"));
check("no failWith call: the instruction succeeds", (await run(2)) === "ok");

finish("all ok");
