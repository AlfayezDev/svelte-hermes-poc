import { defineConfig } from "vite";
import { svelte } from "@sveltejs/vite-plugin-svelte";
import { sveltekit } from "@sveltejs/kit/vite";
import { build } from "vite";
import { execSync } from "child_process";
import fs from "fs";
import path from "path";

export default defineConfig({
	plugins: [
		sveltekit(),
		{
			name: "hermes-build",
			apply: "build" as const,
			async closeBundle() {
				console.log("\n🔨 Building Hermes bundle...");

				const tmp = path.join(process.cwd(), ".hermes");

				await build({
					plugins: [svelte()],
					build: {
						lib: {
							entry: "./hermes-src/index.ts",
							name: "SvelteHermes",
							fileName: "bundle",
							formats: ["iife"],
						},
						outDir: tmp,
						minify: false,
						sourcemap: false,
					},
				});

				console.log("🔨 Compiling to HBC...");
				execSync(
					`./bin/hermesc -emit-binary -out ./static/bundle.hbc ${tmp}/bundle.iife.js`,
				);

				// Cleanup
				fs.rmSync(tmp, {
					recursive: true,
					force: true,
				});

				console.log("✅ static/bundle.hbc\n");
			},
		},
	],
});
