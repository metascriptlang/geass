import { Arg, BuildNode, mscExe, path, project, step, systemCommand } from "std/build";

project({
	entry: "./src/main.ms",
	build: { target: "js" },
	fmt: { useTabs: true },
	globalImports: ["../../neon/src/converters"],
	deps: {
		"pulse": "file:../../pulse",
	},
});

function ran<A extends Arg>(argv: A[], after: BuildNode[]): BuildNode {
	const c = systemCommand(argv, { expectExitCode: 0 });
	c.hasSideEffects = true;
	for (const node of after) c.deps.push(node);
	return c;
}

const packages = ran(["npm", "ci", "--no-audit", "--no-fund"], []);
const generated = [ran(["node", path("tools/paint.mjs")], [packages]), ran(["node", path("tools/stage.mjs")], [packages])];
const vite = path("node_modules/vite/bin/vite.js");
const server: Arg[] = [mscExe(), "build", path("src/server.ms"), "--target=js", "-d:server"];

function tested(name: string, after: BuildNode[]): BuildNode {
	return ran(["node", path(`tests/${name}.mjs`)], after);
}

export const check = ran([mscExe(), "check", "src/main.ms", "--target=js"], generated);
export const site = step({ description: "the pages and the server that renders them", inputs: [ran(["node", vite, "build"], generated), ran(server, generated)] });
export const test = step({
	description: "what needs no browser",
	inputs: [tested("codeBlock", [packages]), tested("edge", [site]), tested("examples", [])],
});
export const browser = step({
	description: "the site in Chrome, named by CHROME_PATH",
	inputs: ["browser", "docs", "playground", "hydrate"].map((name: string): BuildNode => tested(name, [site])),
});
export const dev = systemCommand(["node", vite, "--host", "127.0.0.1"]);
for (const node of generated) dev.deps.push(node);
export default site;
