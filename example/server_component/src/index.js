import { main } from "./server_component.mjs";

const handler = main();

export default {
  async fetch(req, env, ctx) {
    return await handler(req, ctx);
  },
};
