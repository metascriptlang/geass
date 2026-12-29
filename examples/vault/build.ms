import { BuildConfig } from "std/build";

const config: BuildConfig = {
	entry: "src/index.ms",
	defines: {
		programId: "5SbQfxzVN9rKFsuGaTneTSabC3zkiR1bFY9A6hzTJVQW",
	},
	deps: {
		"geass": "file:../..",
	},
	fmt: {
		useTabs: true,
	},
};

export default config;
