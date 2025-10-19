import { defineConfig } from "vite";
import { sveltekit } from "@sveltejs/kit/vite";
import { execSync } from "child_process";
import fs from "fs";
import path from "path";
import { fileURLToPath } from "url";

let hermesBuilt = false;

export default defineConfig({
	plugins: [
		sveltekit(),
		{
			name: "hermes-build",
			apply: "serve" as const,
			configureServer(server) {
				server.middlewares.use(
					"/bundle.hbc",
					async (req, res, next) => {
						const hbcPath = path.join(
							process.cwd(),
							"static/bundle.hbc",
						);

						if (
							!hermesBuilt ||
							!fs.existsSync(hbcPath)
						) {
							console.log(
								"\n🔨 Building Hermes bundle...",
							);
							try {
								const tmp =
									path.join(
										process.cwd(),
										".hermes",
									);

								// Build with esbuild directly
								execSync(
									`npx esbuild hermes-src/index.ts --bundle --format=iife --global-name=SvelteHermes --outfile=${tmp}/bundle.js`,
									{
										stdio: "inherit",
									},
								);

								console.log(
									"🔨 Compiling to HBC...",
								);
								execSync(
									`./bin/hermesc -emit-binary -out ./static/bundle.hbc ${tmp}/bundle.js`,
									{
										stdio: "inherit",
									},
								);

								fs.rmSync(tmp, {
									recursive: true,
									force: true,
								});
								hermesBuilt = true;
								console.log(
									"✅ static/bundle.hbc\n",
								);
							} catch (err) {
								console.error(
									"❌ Hermes build failed:",
									err,
								);
								res.statusCode = 500;
								res.end(
									"Build failed",
								);
								return;
							}
						}

						if (fs.existsSync(hbcPath)) {
							res.setHeader(
								"Content-Type",
								"application/octet-stream",
							);
							fs.createReadStream(
								hbcPath,
							).pipe(res);
						} else {
							next();
						}
					},
				);
			},
		},
		{
			name: "hermes-build-prod",
			apply: "build" as const,
			async closeBundle() {
				console.log("\n🔨 Building Hermes bundle...");
				const tmp = path.join(process.cwd(), ".hermes");

				execSync(
					`npx esbuild hermes-src/index.ts --bundle --format=iife --global-name=SvelteHermes --outfile=${tmp}/bundle.js`,
					{ stdio: "inherit" },
				);

				console.log("🔨 Compiling to HBC...");
				execSync(
					`./bin/hermesc -emit-binary -out ./static/bundle.hbc ${tmp}/bundle.js`,
					{ stdio: "inherit" },
				);

				fs.rmSync(tmp, {
					recursive: true,
					force: true,
				});
				console.log("✅ static/bundle.hbc\n");
			},
		},
	],
});
