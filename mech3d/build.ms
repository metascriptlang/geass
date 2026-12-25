import {
	LazyPath, Optimize, addPrefixedDepFileOutputArg, addPrefixedOutputFileArg, executable, findProgram, mscExe, path,
	project, runArtifact, step, systemCommand, updateSourceFiles,
} from "std/build";

project({ fmt: { useTabs: true } });

const SITE = "../landing/public/void";
const PRELOAD = `--preload-file ${path("coreUnfold.json").resolved()}@coreUnfold.json -sALLOW_MEMORY_GROWTH=1`;

findProgram(["emcc"]);
const pack = executable({ entry: path("pack.ms") });
const shipAssets = executable({ entry: path("../../void/src/loader/shipAssets.ms"), optimize: Optimize.ReleaseSafe });

function shipped(api: string): LazyPath {
	const build = systemCommand([mscExe(), "build", path("mechView.ms"), "--os=emcc", `-d:${api}`, `--passL=${PRELOAD}`], {
		expectExitCode: 0,
		inputs: [path("coreUnfold.json")],
		description: `mechView ${api}`,
	});
	const program = build.addPrefixedOutputFileArg("--output=", "mechView.js");
	const read = build.addPrefixedDepFileOutputArg("--depfile=", "inputs.d");
	const ship = runArtifact(shipAssets, [], { expectExitCode: 0, description: `ship ${api}` });
	ship.addFileArg(read);
	ship.addFileArg(program);
	const folder = ship.addPrefixedOutputDirectoryArg("", "shipped");
	ship.addArgs([`--msc=${mscExe()}`]);
	return folder;
}

const site = updateSourceFiles();
for (const [folder, api] of [["gl", "webgl2"], ["wgpu", "webgpu"]]) {
	const built = shipped(api);
	for (const name of ["mechView.js", "mechView.wasm", "mechView.data"]) {
		site.addCopyFileToSource(built.file(name), path(`${SITE}/${folder}/${name}`));
	}
}
for (const model of ["body", "coreLite", "coreDetail"]) {
	const run = runArtifact(pack, [], { expectExitCode: 0, description: `pack ${model}.glb` });
	run.addFileArg(path(`${model}.glb`));
	site.addCopyFileToSource(run.addOutputFileArg(`${model}.glb.packed`), path(`${SITE}/models/${model}.glb.packed`));
}
export const web = step({ description: "the 3D view and its models, placed in the site", inputs: [site] });
export default web;
