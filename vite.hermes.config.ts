import { svelte } from "@sveltejs/vite-plugin-svelte";
import { defineConfig } from "vite";
import { execSync } from "child_process";
import fs from "fs";

export default defineConfig({
	plugins: [
		svelte(),
		{
			name: "hermes-compile",
			closeBundle() {
				execSync(
					`./bin/hermesc -emit-binary -out ./static/bundle.hbc .hermes/bundle.iife.js`,
				);
				fs.rmSync(".hermes", { recursive: true });
				console.log("✅ bundle.hbc");
			},
		},
	],
	build: {
		lib: {
			entry: "./hermes-src/index.ts",
			name: "SvelteHermes",
			fileName: "bundle",
			formats: ["iife"],
		},
		outDir: ".hermes",
		minify: false,
		watch: {},
	},
});
