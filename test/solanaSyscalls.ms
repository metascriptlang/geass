// The Solana syscalls a program calls are geass/solana/syscalls.cms, which reaches each by its murmur hash:
// the program's C carries the hash addresses.

import { execFileResult, cwd, env } from "std/process";
import { ensureDir, removeAll, readFile, readDir } from "std/fs";
import { succeeded } from "./succeeded";

function programC(mode: string): string {
	const root = cwd();
	const mscEnv = env.get("MSC");
	const msc = mscEnv != "" ? mscEnv : "msc";
	const at = `${root}/out/solanaSyscalls${mode == "" ? "Debug" : "Release"}`;
	removeAll(at);
	ensureDir(at);
	const args = ["build", `${root}/examples/escrow/program.ms`, "--os=bare", "--cpu=sbf", "--emit=c", "--output=p"];
	if (mode != "") args.push(mode);
	const r = execFileResult(msc, args, at);
	if (!succeeded(r)) return "error: " + r.errorOutput;
	let all = "";
	for (const dir of readDir(`${at}/out`)) {
		for (const file of readDir(`${at}/out/${dir}`)) {
			if (!file.endsWith(".c")) continue;
			const text = readFile(`${at}/out/${dir}/${file}`);
			if (text.ok) all += text.value;
		}
	}
	return all == "" ? "error: no C emitted" : all;
}

const SHA256 = "301243782ULL";
const INVOKE_SIGNED = "2720767109ULL";

function syscallProblem(c: string): string {
	if (c.startsWith("error:")) return c;
	if (!c.contains(SHA256)) return "the program's C does not reach sol_sha256 by its hash";
	if (!c.contains(INVOKE_SIGNED)) return "the program's C does not reach sol_invoke_signed by its hash";
	for (const gone of ["msSolSha256(", "msSolInvokeSigned(", "msSolCopy(", "msSolCompare("]) {
		if (c.contains(` ${gone}`) || c.contains(`(${gone}`) || c.contains(`=${gone}`)) return `the program still calls the header's ${gone}`;
	}
	return "";
}

test "solanaSyscalls: a program built --release reaches the syscalls through the SDK" {
	assert syscallProblem(programC("--release")) == "";
}

test "solanaSyscalls: a program built with the default mode reaches the syscalls through the SDK" {
	assert syscallProblem(programC("")) == "";
}
