import { BuildConfig } from "std/build";

const config: BuildConfig = {
	entry: "src/index.ms",
	defines: {
		programId: "H1HpcbSzw1LQZNKSNRYGA5cYhzGPBLrV9HFv2BmfWVCN",
	},
	deps: {
		"geass": "file:../..",
	},
	fmt: {
		useTabs: true,
	},
};

export default config;
