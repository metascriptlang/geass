import {
	address,
	appendTransactionMessageInstruction,
	createKeyPairSignerFromPrivateKeyBytes,
	createTransactionMessage,
	lamports,
	pipe,
	setTransactionMessageFeePayerSigner,
	setTransactionMessageLifetimeUsingBlockhash,
	signTransactionMessageWithSigners,
} from "@solana/kit";
import { LiteSVM } from "litesvm";

export const SYSTEM = address("11111111111111111111111111111111");
export const TOKEN = address("TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA");
export const ASSOCIATED = address("ATokenGPvbdGVxr1b2hvZbsiqW5xWH25efTNsLJA8knL");

export const keypair = (seed) => createKeyPairSignerFromPrivateKeyBytes(new Uint8Array(32).fill(seed));

export async function openProgram(programPath) {
	const svm = new LiteSVM();
	const program = (await keypair(9)).address;
	svm.addProgramFromFile(program, programPath);
	const payer = await keypair(1);
	svm.airdrop(payer.address, lamports(10_000_000_000n));
	return { svm, program, payer };
}

export function signedTransaction(svm, payer, ...instructions) {
	const message = pipe(
		createTransactionMessage({ version: 0 }),
		(m) => setTransactionMessageFeePayerSigner(payer, m),
		(m) => setTransactionMessageLifetimeUsingBlockhash({ blockhash: svm.latestBlockhash(), lastValidBlockHeight: 1000n }, m),
		(m) => instructions.reduce((built, instruction) => appendTransactionMessageInstruction(instruction, built), m),
	);
	return signTransactionMessageWithSigners(message);
}

export function outcome(result) {
	const failed = result.constructor.name === "FailedTransactionMetadata";
	return { failed, error: failed ? result.err().toString() : "", meta: failed ? result.meta() : result };
}

export async function sendTransaction(svm, payer, ...instructions) {
	return outcome(svm.sendTransaction(await signedTransaction(svm, payer, ...instructions)));
}

let failures = 0;

export function check(what, condition) {
	console.log(`${what}: ${condition ? "ok" : "FAILED"}`);
	if (!condition) failures++;
}

export function finish(passed) {
	if (failures > 0) {
		console.error(`${failures} check(s) FAILED`);
		process.exit(1);
	}
	console.log(passed);
}

export function u64(value) {
	const bytes = new Uint8Array(8);
	new DataView(bytes.buffer).setBigUint64(0, BigInt(value), true);
	return bytes;
}

export function concat(...parts) {
	const out = new Uint8Array(parts.reduce((total, part) => total + part.length, 0));
	let offset = 0;
	for (const part of parts) {
		out.set(part, offset);
		offset += part.length;
	}
	return out;
}
