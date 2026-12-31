# Lustre server component on Cloudflare Workers

A counter that runs on Cloudflare Workers as a
[Lustre server component](https://hexdocs.pm/lustre/lustre/server_component.html).
It is based on [`example/workers`](../workers).

```sh
npx wrangler dev
```

Open the URL that wrangler prints and click the buttons.

| Path | Response |
| --- | --- |
| `/` | HTML page with the `<lustre-server-component>` element and its browser runtime |
| `/ws` | WebSocket that receives clicks and sends DOM patches |

- `src/counter.gleam` is the Lustre application.
- `src/server_component.gleam` has the routes.
- `src/index.js` is the Worker entry point.

Each WebSocket connection has its own counter, which is lost when the
connection closes. To share or keep state between connections, use a
[Durable Object](https://developers.cloudflare.com/durable-objects/). This
example does not cover that.

Run the tests with `gleam test`.
