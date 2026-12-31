# Lustre server component on Node.js

Serves a Lustre server component through Hinoto on Node.js.

```sh
npm install
gleam run
```

Open <http://localhost:3000/> and click the buttons. Each browser connection
starts its own Lustre component runtime.

The WebSocket handler is the same on every runtime. Swap
`hinoto/runtime/node` for `deno`, `bun` or `workers` to run it elsewhere.
