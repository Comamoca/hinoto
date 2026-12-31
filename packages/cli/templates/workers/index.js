import { main } from "./{{name}}.mjs";

const handler = main();

export default {
  async fetch(req, env, ctx) {
    return await handler(req, env, ctx);
  },
};
