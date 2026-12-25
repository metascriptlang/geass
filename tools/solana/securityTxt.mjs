import { readFileSync } from "node:fs";
import { check, finish, openProgram, sendTransaction } from "./svm.mjs";

const [withPath, withoutPath] = process.argv.slice(2);
if (!withoutPath) {
	console.error("usage: node securityTxt.mjs <with-securityTxt.so> <without.so>   (a program whose entry takes no accounts and no data)");
	process.exit(2);
}

const BEGIN = Buffer.from("=======BEGIN SECURITY.TXT V1=======\0");
const END = Buffer.from("=======END SECURITY.TXT V1=======\0");

async function units(path) {
	const { svm, program, payer } = await openProgram(path);
	const { failed, meta } = await sendTransaction(svm, payer, { programAddress: program, accounts: [], data: new Uint8Array(0) });
	return { ok: !failed, units: Number(meta.computeUnitsConsumed()), bytes: readFileSync(path) };
}

const withBlock = await units(withPath);
const without = await units(withoutPath);
check("both programs run", withBlock.ok && without.ok);
check(`the compute units are equal (${withBlock.units} and ${without.units})`, withBlock.units === without.units);
check("the ELF with the block holds one block, the other none",
	withBlock.bytes.indexOf(BEGIN) >= 0 && withBlock.bytes.indexOf(BEGIN) === withBlock.bytes.lastIndexOf(BEGIN)
		&& withBlock.bytes.indexOf(END) > withBlock.bytes.indexOf(BEGIN) && without.bytes.indexOf(BEGIN) < 0);
finish("all ok");
