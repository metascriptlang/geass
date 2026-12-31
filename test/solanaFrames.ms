// The CPI and seed-walk frames of a Solana program are geass/solana/kernel.cms and simulatorSeeds.ms: the
// program's C defines them and calls them by their names.

import { execFileResult, cwd, env } from "std/process";
import { writeFile, ensureDir, removeAll, readFile, readDir } from "std/fs";
import { succeeded } from "./succeeded";

function programC(mode: string): string {
	const root = cwd();
	const mscEnv = env.get("MSC");
	const msc = mscEnv != "" ? mscEnv : "msc";
	const at = `${root}/out/solanaFrames${mode == "" ? "Debug" : "Release"}`;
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

function count(text: string, part: string): int32 {
	return text.split(part).length - 1;
}

function framesProblem(c: string): string {
	if (c.startsWith("error:")) return c;
	if (!c.contains("msSolInvokeMetas__") || !c.contains("findCanonicalStaged__")) return "the program's C does not define the SDK's frames";
	for (const gone of ["msSolInvokeMetas(", "msSolFindCanonicalStaged(", "msSolHashIsStaged(", "msSolSeedStageInPlace(", "msSolDeriveAddress(", "msSolFindAddress("]) {
		if (count(c, ` ${gone}`) + count(c, `(${gone}`) != 0) return `the program still calls the header's ${gone}`;
	}
	if (count(c, "words_1_;") + count(c, "infoWords_1_;") == 0) return "no frame is declared without a zero store";
	return "";
}

test "solanaFrames: a program built --release calls the SDK's frames" {
	assert framesProblem(programC("--release")) == "";
}

test "solanaFrames: a program built with the default mode calls the SDK's frames" {
	assert framesProblem(programC("")) == "";
}
