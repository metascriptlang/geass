// The entry of a program that uses geass/solana is std's (`geass/solana/kernel.cms`): it holds the account
// table in its own frame and parses the input into it before the program runs, as the reference entry
// does, so no instruction takes the table from the program heap. The table holds at most
// MS_SOL_MAX_ACCOUNTS accounts, 255 by default and `-d:MS_SOL_MAX_ACCOUNTS=<n>` otherwise; a maximum the
// runtime cannot send (0, or 256 and up) and the C macro of that name fail the build.
//
// WHY A SUBPROCESS: the observable is the C the compiler emits for the entry and the refusals of a
// build, which a program's own tests cannot reach. The compiler under test is $MSC, else `msc`.
// A host without the SBF toolchain prints GUARD-SKIP after the emission checks, which the runner
// reports as unscored.
//
// RED MEANS: the entry stopped declaring the table or parsing into it before MsMain, no longer finds
// the instruction data of a runtime that leaves r2 empty (a MagicBlock ephemeral rollup), or an
// out-of-range maximum builds.
import { execFileResult, ExecFileResult, cwd, exit, env } from "std/process";
import { writeFile, ensureDir, removeAll, exists, readDir, readFile } from "std/fs";
import { succeeded } from "../succeeded";

const root = cwd();
const mscEnv = env.get("MSC");
const msc = mscEnv != "" ? mscEnv : "msc";
const dir = `${root}/out/guardSolanaEntryTable`;

let failed = 0;

function report(msg: string): void {
	console.log(`GUARD-FAIL ${msg}`);
	failed = failed + 1;
}

removeAll(dir);
ensureDir(dir);
writeFile(`${dir}/prog.ms`, "import { instructionData, logU64 } from \"geass/solana\";\nfunction main(): void { logU64(instructionData().length as uint64); }\nmain();\n");

function build(args: string[]): ExecFileResult {
	const all: string[] = ["build", "prog.ms", "--os=bare", "--cpu=sbf"];
	for (const a of args) all.push(a);
	return execFileResult(msc, all, dir);
}

const ENTRY = "uint64_t entrypoint(uint64_t input_p0, uint64_t instructionData_p1) {";

function unitHolding(text: string): string {
	for (const mode of ["debug", "release"]) {
		const at = `${dir}/out/${mode}`;
		if (!exists(at)) continue;
		for (const file of readDir(at)) {
			if (!file.endsWith(".c")) continue;
			const unit = readFile(`${at}/${file}`);
			if (unit.ok && unit.value.contains(text)) return unit.value;
		}
	}
	return "";
}

const emitted = build(["--emit=c"]);
if (!succeeded(emitted)) {
	report(`--emit=c failed: ${emitted.output}${emitted.errorOutput}`);
	exit(1);
}

const text = unitHolding(ENTRY);
const entry = text.indexOf(ENTRY);
if (entry < 0) {
	report("no unit of the program defines the entry of geass/solana");
	exit(1);
}
const rest = text.slice(entry, text.length);
const body = rest.slice(0, rest.indexOf("\n}\n"));
const declared = body.indexOf("msSizedArray_uint64_t_255 accounts_1_;");
const found = body.indexOf("instructionDataOf__");
const parsed = body.indexOf("parseAccounts__");
const started = body.indexOf("MsMain();");
if (declared < 0) report("the entry does not declare the account table in its frame, with no zero store");
if (found < 0) report("the entry does not look for the instruction data of a runtime that leaves r2 empty");
if (parsed < 0) report("the entry does not parse the input into the table");
if (started < 0) report("the entry does not call MsMain");
if (declared >= 0 && parsed >= 0 && started >= 0 && !(declared < parsed && parsed < started)) {
	report("the entry must declare the table, parse into it, then call MsMain");
}
if (failed != 0) exit(1);

const probe = build(["--output=default.so"]);
if (probe.exitCode != 0 && (probe.output + probe.errorOutput).includes("--os=bare --cpu=sbf requires ")) {
	console.log("GUARD-SKIP no SBF toolchain on this host");
	exit(0);
}
if (!succeeded(probe)) report(`default build failed: ${probe.output}${probe.errorOutput}`);

for (const bad of ["0", "256"]) {
	const refused = build([`-d:MS_SOL_MAX_ACCOUNTS=${bad}`, `--output=bad${bad}.so`]);
	if (refused.exitCode == 0) report(`MS_SOL_MAX_ACCOUNTS=${bad} built`);
	else if (!(refused.output + refused.errorOutput).includes("MS_SOL_MAX_ACCOUNTS is 1 to 255")) {
		report(`MS_SOL_MAX_ACCOUNTS=${bad} failed without naming the limit: ${refused.output}${refused.errorOutput}`);
	}
}
const macro = build(["--passC=-DMS_SOL_MAX_ACCOUNTS=2", "--output=macro.so"]);
if (macro.exitCode == 0) report("the C macro MS_SOL_MAX_ACCOUNTS built and changed nothing");
else if (!(macro.output + macro.errorOutput).includes("-d:MS_SOL_MAX_ACCOUNTS=")) {
	report(`the C macro MS_SOL_MAX_ACCOUNTS failed without naming the define: ${macro.output}${macro.errorOutput}`);
}
for (const good of ["1", "255"]) {
	const built = build([`-d:MS_SOL_MAX_ACCOUNTS=${good}`, `--output=good${good}.so`]);
	if (!succeeded(built)) report(`MS_SOL_MAX_ACCOUNTS=${good} did not build: ${built.output}${built.errorOutput}`);
}

if (failed != 0) exit(1);
console.log("GUARD-OK");
