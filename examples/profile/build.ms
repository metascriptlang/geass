import { BuildConfig } from "std/build";

const config: BuildConfig = {
	entry: "src/index.ms",
	defines: {
		programId: "FFF5UMRsbbBoYYVUPgWrNg3ozXPLpN1y7rrXKua3QVJ3",
	},
	deps: {
		"geass": "file:../..",
	},
	fmt: {
		useTabs: true,
	},
};

export default config;
