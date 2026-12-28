// @stdout: refused before any run: the running program's id was read while no program runs
// @stdout: refused after the host was only asked for its accounts: the running program's id was read while no program runs
// @stdout: inside run the address is the running program's: true
import { accountCount, findProgramAddress, findProgramAddressOf, Pubkey } from "geass/solana";
import { HostAccount, run } from "geass/solana/host";
import { argv, execFileResult, execPath } from "std/process";

function programKey(): Pubkey {
	let made = Pubkey.zero();
	made.bytes[0] = 7;
	return made;
}

const PROGRAM = programKey();
const REFUSAL = "the running program's id was read while no program runs";

function derive(): void {
	const found = findProgramAddress(["counter"]);
	console.log(`derived ${found.ok}`);
}

function deriveAfterAsking(): void {
	if (accountCount() == 0) derive();
}

function saidBy(name: string, action: () => void): string {
	when (js) {
		try { action(); } catch (e) { return e.message; }
		return "nothing";
	} else {
		const child = execFileResult(execPath, [name]);
		return child.output + child.errorOutput;
	}
}

function report(moment: string, said: string): void {
	console.log(`refused ${moment}: ${said.includes(REFUSAL) ? REFUSAL : said}`);
}

if (argv.includes("derive")) derive();
else if (argv.includes("deriveAfterAsking")) deriveAfterAsking();
else {
	report("before any run", saidBy("derive", derive));
	report("after the host was only asked for its accounts", saidBy("deriveAfterAsking", deriveAfterAsking));
	let same = false;
	const none: HostAccount[] = [];
	run(PROGRAM, none, [], (): void => {
		const own = findProgramAddress(["counter"]);
		const named = findProgramAddressOf(PROGRAM, ["counter"]);
		same = own.ok && named.ok && own.value.key.toBase58() == named.value.key.toBase58() && own.value.bump == named.value.bump;
	});
	console.log(`inside run the address is the running program's: ${same}`);
}
