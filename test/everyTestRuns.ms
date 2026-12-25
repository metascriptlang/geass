import { readFile } from "std/fs";
import { argv, exit } from "std/process";

const split = argv.indexOf("--");
let reports = "";
for (const report of argv.slice(1, split)) {
	const text = readFile(report);
	if (text.ok) reports += text.value.replaceAll("\\", "/");
}

let missed = 0;
for (const source of argv.slice(split + 1)) {
	const text = readFile(source);
	if (!text.ok) {
		console.log(`${source} cannot be read`);
		missed += 1;
		continue;
	}
	const holdsTests = text.value.split("\n").some((line: string): boolean => line.trim().startsWith("test \""));
	if (holdsTests && !reports.contains(`${source.replaceAll("\\", "/")} (`)) {
		console.log(`${source} holds tests and no test node of build.ms runs them`);
		missed += 1;
	}
}
exit(missed == 0 ? 0 : 1);
