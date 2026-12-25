import { ExecFileResult, argv, env, execFileResult, exit } from "std/process";
import { readFile } from "std/fs";
import { succeeded } from "./succeeded";

const msc = argv[1];
const guard = argv[2];
const program = argv[3];
const target = argv.slice(4);
env.set("MSC", msc);

function refuse(why: string): never {
	console.log(`GUARD-FAIL ${guard}: ${why}`);
	exit(1);
}

function outputOf(r: ExecFileResult): string {
	const text = r.output + r.errorOutput;
	let plain = "";
	let escaped = false;
	for (let i: int32 = 0; i < text.length; i += 1) {
		const c = text.charAt(i);
		if (c == "\u001b") escaped = true;
		if (!escaped) plain += c;
		if (escaped && c == "m") escaped = false;
	}
	return plain;
}

const file = readFile(guard);
if (!file.ok) refuse("cannot be read");
const flags: string[] = [];
const diagnostics: string[] = [];
const refusedLines: int32[] = [];
const printed: string[] = [];
let line: int32 = 0;
for (const text of (file.ok ? file.value : "").split("\n")) {
	line += 1;
	if (text.startsWith("// GUARD-OS ")) {
		const words = text.slice("// GUARD-OS ".length, text.length).trim().split(" ");
		flags.push(`--os=${words[0]}`);
		for (const flag of words.slice(1)) flags.push(flag);
	} else if (text.startsWith("// GUARD-CHECK-FAIL ")) {
		diagnostics.push(text.slice("// GUARD-CHECK-FAIL ".length, text.length).trim());
	} else if (text.startsWith("// @stdout: ")) {
		printed.push(text.slice("// @stdout: ".length, text.length).trim());
	} else if (text.trim().endsWith("// GUARD-REFUSED")) {
		refusedLines.push(line);
	} else if (text.contains("// GUARD-")) {
		refuse(`line ${line} holds a directive this runner does not read`);
	}
}

if (printed.length > 0) {
	const ran = execFileResult(msc, ["run", `--cache-dir=${program}.cache`].concat(target).concat([guard]));
	const said = outputOf(ran);
	if (!succeeded(ran)) refuse(`exit ${ran.exitCode}, signal ${ran.signal}\n${said}`);
	for (const wanted of printed) {
		if (!said.contains(wanted)) refuse(`does not print: ${wanted}\n${said}`);
	}
	exit(0);
}

const built = execFileResult(msc, ["build", guard].concat(flags).concat([`--output=${program}`, `--cache-dir=${program}.cache`]));
const log = outputOf(built);

if (diagnostics.length == 0) {
	if (!succeeded(built)) refuse(`does not build\n${log}`);
	if (flags.length > 0) exit(0);
	const ran = execFileResult(program, []);
	const said = outputOf(ran);
	if (!succeeded(ran)) refuse(`exit ${ran.exitCode}, signal ${ran.signal}\n${said}`);
	if (said.contains("GUARD-SKIP")) refuse(`checked nothing\n${said}`);
	exit(0);
}

if (built.exitCode == 0) refuse("compiles, so a refusal was dropped");
for (const wanted of diagnostics) {
	if (!log.contains(wanted)) refuse(`misses the diagnostic: ${wanted}\n${log}`);
}
const errorLines: int32[] = [];
let severity = "";
for (const text of log.split("\n")) {
	const said = text.trim();
	if (said.startsWith("error")) severity = "error";
	else if (said.startsWith("warning")) severity = "warning";
	const at = said.indexOf(`${guard}:`);
	if (severity != "error" || !said.startsWith("-->") || at < 0) continue;
	const n = said.slice(at + guard.length + 1, said.length).split(":")[0].parseInt() as int32;
	if (!errorLines.includes(n)) errorLines.push(n);
}
for (const n of refusedLines) {
	if (!errorLines.includes(n)) refuse(`line ${n} is marked GUARD-REFUSED and compiles`);
}
if (refusedLines.length == 0 && errorLines.length > 1) {
	refuse(`reports errors on lines ${errorLines.join(", ")} and marks none GUARD-REFUSED`);
}
