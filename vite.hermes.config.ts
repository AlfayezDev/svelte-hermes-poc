import { defineConfig } from "vite";
import { svelte } from "@sveltejs/vite-plugin-svelte";

export default defineConfig({
	plugins: [svelte()],
	build: {
		lib: {
			entry: "./hermes-src/index.ts",
			name: "SvelteHermes",
			fileName: "bundle",
			formats: ["iife"],
		},
		rollupOptions: {
			external: [],
			output: {
				globals: {},
			},
		},
		outDir: "hermes-dist",
		minify: false,
		sourcemap: false,
	},
});
