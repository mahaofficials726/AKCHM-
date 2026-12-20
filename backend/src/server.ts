import { buildApp } from "./app.js";
import { config } from "./config.js";

const app = await buildApp({ logger: !config.isProd ? false : true });
await app.listen({ port: config.port, host: "0.0.0.0" });
console.info(`DMST API listening on http://localhost:${config.port}`);
