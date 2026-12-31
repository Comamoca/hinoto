import { DurableObject } from "cloudflare:workers";
import { main } from "./workers.mjs";

export class Counter extends DurableObject {
  async fetch(request) {
    const url = new URL(request.url);
    const name = url.searchParams.get("name") ?? "world";
    return new Response(`Hello, ${name} from Durable Object!`);
  }
}

export default {
  async fetch(req, env, ctx) {
    return await main()(req, env, ctx);
  },
};
