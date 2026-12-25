import {
	Arg, BuildNode, LazyPath, addPrefixedDepFileOutputArg, addPrefixedOutputFileArg, executable, glob, mscExe,
	path, project, runArtifact, step, systemCommand, test as testOf,
} from "std/build";

project({
	resolve: { alias: { "geass/": "./" } },
	fmt: { useTabs: true },
	package: { name: "geass", version: "0.1.0" },
});

const JS = "--target=js";
const SBPF = "--os=solana";
const RELEASE = "--release";

function tested(file: string, args: string[] = []): BuildNode {
	const c = testOf({ entry: path(file), testsInDir: true, args });
	c.expectStdOutMatch("✓ ");
	return c;
}

const onC = [
	"solana/test.ms", "solana/hostTest.ms", "solana/token.ms", "solana/index.ms", "solana/vrf.ms", "solana/idlTest.ms",
	"solana/simulatorProgramsTest.ms", "solana/simulatorTokenTest.ms", "solana/simulatorInvokeTest.ms",
	"examples/escrow/program.ms", "examples/escrow/idl.cms", "examples/anchorBench/helloworld/program.ms",
	"examples/anchorBench/vault/hostTest.ms",
	"test/solanaFrames.ms", "test/solanaSyscalls.ms",
];
const onJs = ["solana/memoryMachineTest.jms", "solana/kernelTest.jms"];
const onBoth = [
	"solana/accountCodecTest.ms", "solana/memoryTest.ms", "solana/simulatorContextTest.ms",
	"solana/simulatorSeedsTest.ms", "solana/simulatorMetasTest.ms", "solana/simulatorLogTest.ms",
	"solana/simulatorHostTest.ms",
];

const guardRunner = executable({ entry: path("test/runGuard.ms") });

function guarded(file: LazyPath, args: string[] = []): BuildNode {
	const c = runArtifact(guardRunner, [mscExe()], { expectExitCode: 0, description: [file.sub].concat(args).join(" ") });
	c.addFileArg(file);
	c.addOutputFileArg("program");
	c.addArgs(args);
	c.hasSideEffects = true;
	return c;
}

const brokenGuards: [string, string][] = [
	["unknownDirective", "holds a directive this runner does not read"],
	["acceptedShape", "compiles, so a refusal was dropped"],
	["missingDiagnostic", "misses the diagnostic: no such text"],
	["markedLineCompiles", "line 3 is marked GUARD-REFUSED and compiles"],
	["unmarkedLines", "marks none GUARD-REFUSED"],
	["skipped", "checked nothing"],
];

function refusedByRunner(name: string, why: string): BuildNode {
	const c = runArtifact(guardRunner, [mscExe()], { expectExitCode: 1, description: `a ${name} guard goes red` });
	c.addFileArg(path(`test/brokenGuard/${name}.ms`));
	c.addOutputFileArg("program");
	c.expectStdOutMatch(why);
	c.hasSideEffects = true;
	return c;
}

const replayPackages = systemCommand(["npm", "ci", "--no-audit", "--no-fund"], {
	cwd: path("tools/solana"),
	expectExitCode: 0,
	inputs: [path("tools/solana/package-lock.json")],
	description: "npm ci in tools/solana",
});

function program(entry: string, args: string[], name: string): LazyPath {
	const argv: Arg[] = [mscExe(), "build", path(entry), SBPF];
	for (const arg of args) argv.push(arg);
	const c = systemCommand(argv, { expectExitCode: 0, description: `sBPF ${name}` });
	const built = c.addPrefixedOutputFileArg("--output=", `${name}.so`);
	c.addPrefixedDepFileOutputArg("--depfile=", "inputs.d");
	return built;
}

function replayed(script: string, programs: LazyPath[], prefix: string = ""): BuildNode {
	const c = systemCommand(["node", path(`tools/solana/${script}.mjs`)], { expectExitCode: 0, description: `LiteSVM ${script}` });
	for (const built of programs) c.addPrefixedFileArg(prefix, built);
	c.setEnvironmentVariable("BENCH_REFUSALS", "1");
	c.deps.push(replayPackages);
	c.hasSideEffects = true;
	return c;
}

function replayedProbe(script: string, probe: string, args: string[]): BuildNode {
	return replayed(script, [program(`tools/solana/${probe}Probe.ms`, args, probe)]);
}

const escrowIdlRun = systemCommand([mscExe(), "run", path("examples/escrow/idl.cms")], { expectExitCode: 0, description: "escrow IDL" });
escrowIdlRun.hasSideEffects = true;
const escrowIdl = escrowIdlRun.captureStdOut();

const benchmarks = systemCommand(["node", path("tools/solana/anchorBench.mjs")], { expectExitCode: 0, description: "LiteSVM anchorBench" });
for (const [suite, directory] of [["helloworld", "helloworld"], ["vault", "vault"], ["nested", "nested"], ["multisig", "multisig"], ["prop-amm", "propAmm"]]) {
	benchmarks.addPrefixedFileArg(`${suite}:geass:anchor:`, program(`examples/anchorBench/${directory}/program.ms`, [RELEASE], directory));
}
benchmarks.setEnvironmentVariable("BENCH_REFUSALS", "1");
benchmarks.deps.push(replayPackages);
benchmarks.hasSideEffects = true;

const releaseProbes = [
	"accountValues", "logText", "createAccountPrefund", "failFirst", "arrayCount", "tokenInterface", "pow", "hostFidelity", "tokenOps",
];
const accountLimit = "tools/solana/accountLimitProbe.ms";

export const test = step({
	description: "the host tests of both SDKs, on C and on JS",
	inputs: onC.concat(onBoth).map((file: string): BuildNode => tested(file))
		.concat(onBoth.concat(onJs).map((file: string): BuildNode => tested(file, [JS]))),
});
export const guard = step({
	description: "what the SDKs refuse, and the programs they must build",
	inputs: glob("test/guard/*.ms").map((file: LazyPath): BuildNode => guarded(file))
		.concat(glob("test/programs/*.ms").map((file: LazyPath): BuildNode => guarded(file)))
		.concat(glob("test/programs/*.ms").map((file: LazyPath): BuildNode => guarded(file, [JS])))
		.concat(brokenGuards.map((broken: [string, string]): BuildNode => refusedByRunner(broken[0], broken[1]))),
});
export const svm = step({
	description: "on-chain programs replayed on LiteSVM",
	inputs: releaseProbes.map((name: string): BuildNode => replayedProbe(name, name, [RELEASE])).concat([
		replayedProbe("heapExhausted", "heap", []),
		replayedProbe("resizeAfterCpi", "resize", []),
		replayed("accountLimit", [
			program(accountLimit, [RELEASE, "-d:MS_SOL_MAX_ACCOUNTS=2"], "accountLimit2"),
			program(accountLimit, [RELEASE], "accountLimit"),
		]),
		replayed("escrow", [program("examples/escrow/program.ms", [], "escrowDebug"), escrowIdl]),
		replayed("escrow", [program("examples/escrow/program.ms", [RELEASE], "escrow"), escrowIdl]),
		benchmarks,
	]),
});
export default step({ description: "test, guard and svm", inputs: [test, guard, svm] });
