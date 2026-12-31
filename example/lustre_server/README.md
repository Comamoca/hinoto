# Lustre server component on Node.js

Serves a Lustre server component through Hinoto on Node.js.

```sh
npm install
gleam run
```

Open <http://localhost:3000/> and click the buttons. Each browser connection
starts its own Lustre component runtime.

The WebSocket handler and the route code are the same on every runtime. To run
it on Deno or Bun, swap `hinoto/runtime/node` for `deno` or `bun`; their
contexts are `Nil`, so `node.NodeEnv` becomes `Nil`. Cloudflare Workers has no
`handler` or `start_server`, so the entry point is
[`example/server_component`](../server_component) instead.
