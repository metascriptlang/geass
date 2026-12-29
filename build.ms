import {
	Arg, BuildNode, LazyPath, addPrefixedDepFileOutputArg, addPrefixedOutputFileArg, captureStdOut, executable, glob,
	mscExe, path, project, runArtifact, step, systemCommand, test as testOf,
} from "std/build";

project({
	resolve: { alias: { "geass/": "./" } },
	fmt: { useTabs: true },
	package: { name: "geass", version: "0.1.0", license: "MIT" },
});

const JS = "--target=js";
const SBPF = "--os=solana";
const RELEASE = "--release";
const COMPILES = { maxRss: 1.2e9, maxRssIsEstimate: true };

function tested(file: string, args: string[] = []): LazyPath {
	return testOf({ entry: path(file), testsInDir: true, args, ...COMPILES }).captureStdOut();
}

const starters = ["counter", "vault", "poll", "profile"];
const onC = [
	"solana/test.ms", "solana/hostTest.ms", "solana/token.ms", "solana/index.ms", "solana/vrf.ms", "solana/idlTest.ms",
	"solana/simulatorProgramsTest.ms", "solana/simulatorTokenTest.ms", "solana/simulatorInvokeTest.ms",
	"solana/arithmetic.ms", "solana/signers.ms", "examples/onchainCounter/rules.ms",
	"examples/escrow/program.ms", "examples/escrow/idl.cms", "examples/anchorBench/helloworld/program.ms",
	"examples/anchorBench/vault/hostTest.ms",
	"test/solanaFrames.ms", "test/solanaSyscalls.ms",
].concat(starters.map((name: string): string => `examples/${name}/src/index.test.ms`));
const onJs = [
	"solana/memoryMachineTest.jms", "solana/kernelTest.jms", "solana/memoryViewTest.jms", "solana/typedViewTest.jms",
];
const onBoth = [
	"solana/accountCodecTest.ms", "solana/memoryTest.ms", "solana/simulatorContextTest.ms",
	"solana/simulatorSeedsTest.ms", "solana/simulatorMetasTest.ms", "solana/simulatorLogTest.ms",
	"solana/simulatorHostTest.ms", "solana/accountLayoutTextTest.ms",
];
const testReports = onC.concat(onBoth).map((file: string): LazyPath => tested(file))
	.concat(onBoth.concat(onJs).map((file: string): LazyPath => tested(file, [JS])));
const everyTestRuns = runArtifact(executable({ entry: path("test/everyTestRuns.ms") }), [], {
	expectExitCode: 0,
	description: "every file that holds tests is run by a test node",
});
for (const report of testReports) everyTestRuns.addFileArg(report);
everyTestRuns.addArgs(["--"]);
for (const source of glob("solana/*").concat(glob("arbitrum/*")).concat(glob("test/*.ms")).concat(glob("examples/escrow/*ms"))
	.concat(glob("examples/onchainCounter/*.ms")).concat(glob("examples/anchorBench/*/*.ms")).concat(glob("examples/*/src/*.ms"))) everyTestRuns.addFileArg(source);

const guardRunner = executable({ entry: path("test/runGuard.ms") });

function guarded(file: LazyPath, args: string[] = []): BuildNode {
	const c = runArtifact(guardRunner, [mscExe()], { expectExitCode: 0, description: [file.sub].concat(args).join(" "), ...COMPILES });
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
	["killed", "signal 9"],
];

function refusedByRunner(name: string, why: string): BuildNode {
	const c = runArtifact(guardRunner, [mscExe()], { expectExitCode: 1, description: `a ${name} guard goes red`, ...COMPILES });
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
replayPackages.hasSideEffects = true;

function program(entry: string, args: string[], name: string): LazyPath {
	const argv: Arg[] = [mscExe(), "build", path(entry), SBPF];
	for (const arg of args) argv.push(arg);
	const c = systemCommand(argv, { expectExitCode: 0, description: `sBPF ${name}`, ...COMPILES });
	const built = c.addPrefixedOutputFileArg("--output=", `${name}.so`);
	c.addPrefixedDepFileOutputArg("--depfile=", "inputs.d");
	return built;
}

const replaySources = glob("tools/solana/*.mjs").concat([path("tools/solana/package-lock.json")]).concat(glob("examples/*/build.ms"));

function replayed(script: string, programs: LazyPath[], prefixes: string[] = programs.map((): string => "")): BuildNode {
	const c = systemCommand(["node", path(`tools/solana/${script}.mjs`)], {
		expectExitCode: 0,
		inputs: replaySources,
		env: { BENCH_REFUSALS: "1" },
		description: `LiteSVM ${script}`,
	});
	for (const [i, built] of programs.entries()) c.addPrefixedFileArg(prefixes[i], built);
	c.deps.push(replayPackages);
	return c;
}

function replayedProbe(script: string, probe: string, args: string[]): BuildNode {
	return replayed(script, [program(`tools/solana/${probe}Probe.ms`, args, probe)]);
}

function idlOf(entry: string): LazyPath {
	return runArtifact(executable({ entry: path(entry), ...COMPILES }), [], { expectExitCode: 0, description: `IDL ${entry}` }).captureStdOut();
}

const escrowIdl = idlOf("examples/escrow/idl.cms");
const benchmarks = ["helloworld", "vault", "nested", "multisig", "propAmm"];
const suites = benchmarks.map((name: string): string => name == "propAmm" ? "prop-amm" : name);
const benchmarkPrograms = benchmarks.map((name: string): LazyPath => program(`examples/anchorBench/${name}/program.ms`, [RELEASE], name));
const escrow = program("examples/escrow/program.ms", [RELEASE], "escrow");

const releaseProbes = [
	"accountValues", "logText", "createAccountPrefund", "failFirst", "arrayCount", "tokenInterface", "pow", "hostFidelity", "tokenOps",
];
const accountLimit = "tools/solana/accountLimitProbe.ms";
const securityTxt = "tools/solana/securityTxtProbe.ms";

export const test = step({
	description: "the host tests of both SDKs, on C and on JS",
	inputs: [everyTestRuns],
});
export const guard = step({
	description: "what the SDKs refuse, and the programs they must build",
	inputs: glob("test/guard/*.ms").map((file: LazyPath): BuildNode => guarded(file))
		.concat(glob("test/programs/*.ms").map((file: LazyPath): BuildNode => guarded(file)))
		.concat(glob("test/programs/*.ms").map((file: LazyPath): BuildNode => guarded(file, [JS])))
		.concat(brokenGuards.map((broken: [string, string]): BuildNode => refusedByRunner(broken[0], broken[1])))
		.concat([program("examples/onchainCounter/solana.ms", [RELEASE], "onchainCounter").producer!]),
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
		replayed("escrow", [escrow, escrowIdl]),
		replayed("codamaPdaCheck", [escrowIdl]),
		replayed(
			"starters",
			starters.map((name: string): LazyPath => program(`examples/${name}/src/index.ms`, [RELEASE], name)),
			starters.map((name: string): string => `${name}=`),
		),
		replayed("foreignDeploy", benchmarkPrograms.concat([escrow]), suites.concat(["escrow"]).map((suite: string): string => `${suite}=`)),
		replayed("fixedArgumentArrays", [
			program("test/guard/fixtures/solanaFixedArgumentArrays.ms", [RELEASE], "fixedArgumentArrays"),
			idlOf("test/guard/fixtures/solanaFixedArgumentArrayIdl.ms"),
		]),
		replayed("securityTxt", [
			program(securityTxt, [RELEASE, "-d:withSecurityTxt"], "securityTxt"),
			program(securityTxt, [RELEASE], "noSecurityTxt"),
		]),
		replayed("anchorBench", benchmarkPrograms, suites.map((suite: string): string => `${suite}:geass:anchor:`)),
	]),
});
export default step({ description: "test, guard and svm", inputs: [test, guard, svm] });
