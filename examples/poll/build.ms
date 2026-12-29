import { BuildConfig } from "std/build";

const config: BuildConfig = {
	entry: "src/index.ms",
	defines: {
		programId: "74Vty6SSX3g2WBmsS8pQHGMQmy7dVEvjgVRKUKiTAKzB",
	},
	deps: {
		"geass": "file:../..",
	},
	fmt: {
		useTabs: true,
	},
};

export default config;
