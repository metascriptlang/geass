import { check, finish, openProgram, sendTransaction } from "./svm.mjs";

const [programPath] = process.argv.slice(2);
if (!programPath) {
	console.error("usage: node logText.mjs <logTextProbe.so>   (msc build tools/solana/logTextProbe.ms --os=bare --cpu=sbf --release --output=logTextProbe.so)");
	process.exit(2);
}

const { svm, program, payer } = await openProgram(programPath);

async function run(bytes) {
	const { failed, error, meta } = await sendTransaction(svm, payer, { programAddress: program, accounts: [], data: Uint8Array.from(bytes) });
	svm.expireBlockhash();
	const logs = meta.logs().filter((l) => l.startsWith("Program log:") || l.startsWith("Program data:"));
	return { ok: !failed, error, logs };
}

const text = (s) => [...Buffer.from(s)];
const wellFormed = [
	["ascii", text("hi")],
	["two bytes", text("é")],
	["three bytes", text("€")],
	["four bytes", text("😀")],
	["empty", []],
];
for (const [name, body] of wellFormed) {
	const outcome = await run([2, ...body]);
	check(`[${name}] well-formed text is logged as a Program log line`, outcome.ok && outcome.logs.length === 1 && outcome.logs[0] === `Program log: ${Buffer.from(body).toString()}`);
}

const malformed = [
	["stray lead byte", [0xff, 0xff]],
	["cut sequence", [0xe0, 0xa0]],
	["overlong two bytes", [0xc0, 0x80]],
	["surrogate", [0xed, 0xa0, 0x80]],
	["above U+10FFFF", [0xf4, 0x90, 0x80, 0x80]],
	["valid text then a stray continuation", [...text("ok"), 0x80]],
];
for (const [name, body] of malformed) {
	const outcome = await run([2, ...body]);
	check(`[${name}] the instruction still succeeds`, outcome.ok);
	check(`[${name}] the bytes are logged as a Program data line`, outcome.logs.length === 1 && outcome.logs[0] === `Program data: ${Buffer.from(body).toString("base64")}`);
}

finish("all ok");
