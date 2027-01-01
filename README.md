<div align="center">

![Last commit](https://img.shields.io/github/last-commit/Comamoca/hinoto?style=flat-square)
![Repository Stars](https://img.shields.io/github/stars/Comamoca/hinoto?style=flat-square)
![Issues](https://img.shields.io/github/issues/Comamoca/hinoto?style=flat-square)
![Open Issues](https://img.shields.io/github/issues-raw/Comamoca/hinoto?style=flat-square)
![Bug Issues](https://img.shields.io/github/issues/Comamoca/hinoto/bug?style=flat-square)

<img src="https://emoji2svg.comamoca.dev/api/🔥" alt="fire" height="100">

# Hinoto

A web framework written in Gleam, designed for multiple JavaScript runtimes!

</div>

## ✨ Features

- 🌐 Multi runtime support\
  Node.js, Deno, Bun, Cloudflare Workers, and Erlang (Mist).
- 🧩 Module-first\
  Features are divided into modules, generating JavaScript that is advantageous for tree-shaking. No extra FFI code is mixed in during bundling.
- 🔧 Custom context\
  The `Hinoto` type can contain arbitrary context, allowing runtime-specific information to be handled uniformly.
- ⚡ Promise-based async\
  JavaScript targets use Promise-based handlers for async operations. Erlang remains synchronous.
- 🕸️ WebSocket support\
  All runtimes expose the same `websocket.handler` / `websocket.sync_handler` abstraction. See [WebSocket Support](#-websocket-support).

## 🚀 How to use

### Deno

```gleam
import gleam/http/request
import gleam/http/response
import gleam/javascript/promise
import gleam/option.{None}
import hinoto
import hinoto/body.{StringBody}
import hinoto/runtime/deno

pub fn main() -> Nil {
  deno.start_server(
    deno.handler(fn(hinoto) {
      use updated <- promise.await(hinoto |> hinoto.handle(handler))
      promise.resolve(updated)
    }),
    None,
    None,
  )
}

pub fn handler(req) {
  case request.path_segments(req) {
    [] -> response.new(200) |> response.set_body(StringBody("<h1>Hello from Deno!</h1>"))
    _ -> response.new(404) |> response.set_body(StringBody("<h1>Not Found</h1>"))
  }
  |> promise.resolve
}
```

### Bun

Bun is identical to Deno -- change only the module name:

```gleam
import hinoto/runtime/bun

pub fn main() -> Nil {
  bun.start_server(
    bun.handler(fn(hinoto) {
      use updated <- promise.await(hinoto |> hinoto.handle(handler))
      promise.resolve(updated)
    }),
    None,
    None,
  )
}
```

### Node.js

Node.js requires `@hono/node-server` (and `ws` for WebSocket support).

```gleam
import gleam/http/request
import gleam/http/response
import gleam/javascript/promise
import gleam/option.{None}
import gleam/string
import hinoto
import hinoto/body.{StringBody}
import hinoto/runtime/node

pub fn main() -> Nil {
  node.start_server(
    node.handler(fn(hinoto) {
      use updated <- promise.await(hinoto |> hinoto.handle(handler))
      promise.resolve(updated)
    }),
    None,
    None,
  )
}

pub fn handler(req) {
  case request.path_segments(req) {
    [] -> response.new(200) |> response.set_body(StringBody("<h1>Hello from Node.js!</h1>"))
    _ -> response.new(404) |> response.set_body(StringBody("<h1>Not Found</h1>"))
  }
  |> promise.resolve
}
```

### Cloudflare Workers

```gleam
import gleam/http/request
import gleam/http/response
import gleam/javascript/promise.{type Promise}
import gleam/string
import hinoto.{type Hinoto}
import hinoto/body.{type Body, StringBody}
import hinoto/runtime/workers.{type WorkersContext}

pub fn main() {
  workers.serve(fn(hinoto: Hinoto(WorkersContext, Body)) -> Promise(
    Hinoto(WorkersContext, Body),
  ) {
    use updated <- promise.await(hinoto |> hinoto.handle(handler))
    promise.resolve(updated)
  })
}

pub fn handler(req) {
  case request.path_segments(req) {
    [] ->
      response.new(200) |> response.set_body(StringBody("<h1>Hello from Workers!</h1>"))
    _ -> response.new(404) |> response.set_body(StringBody("<h1>Not Found</h1>"))
  }
  |> promise.resolve
}
```

### Mist (Erlang)

Handlers have the same shape as on JavaScript, but without promises:

```gleam
import gleam/http/request
import gleam/http/response
import gleam/option.{None}
import hinoto
import hinoto/body.{StringBody}
import hinoto/runtime/mist as hinoto_mist

pub fn main() {
  hinoto_mist.app_handler(fn(ctx) {
    use req <- hinoto.handle(ctx)
    case request.path_segments(req) {
      [] -> response.new(200) |> response.set_body(StringBody("<h1>Hello from Mist!</h1>"))
      _ -> response.new(404) |> response.set_body(StringBody("<h1>Not Found</h1>"))
    }
    |> response.set_header("content-type", "text/html")
  })
  |> hinoto_mist.start_server(None, None)
}
```

- `from_mist_response` and `to_mist_request` give access to Mist's own files, chunked responses, server-sent events and streaming request bodies.
- `builder` returns the Mist builder, for supervision, TLS, IPv6 or handling a start failure.
- `start_server` also accepts a plain Mist handler, `fn(Request(Connection)) -> Response(ResponseData)`.

## ⬇️ Install

This repository is a monorepo. Each package lives under `packages/`.

| Package | Path | Description |
| --- | --- | --- |
| `hinoto` | [`packages/hinoto`](./packages/hinoto) | The framework itself |
| `hinoto_cli` | [`packages/cli`](./packages/cli) | Setup tools (`gleam run -m hinoto/cli -- <runtime> init`) |
| `hinoto_lustre` | [`packages/hinoto_lustre`](./packages/hinoto_lustre) | [Lustre](https://lustre.build) server components (`hinoto/lustre/server_component`) |

Add the dependency to your `gleam.toml`:

```toml
# Hex (when published)
hinoto = ">= 0.0.1"

# Local path (monorepo development)
hinoto = { path = "../hinoto/packages/hinoto" }
```

For Cloudflare Workers, use the CLI to scaffold a project:

```sh
gleam run -m hinoto/cli -- workers init
wrangler dev
```

## 🕸️ WebSocket Support

All runtimes support server-side WebSockets through `hinoto/websocket`. JavaScript runtimes share the same `upgrade_websocket` signature. Mist uses `app_upgrade_websocket`, a synchronous variant.

```gleam
// JavaScript runtimes (Deno, Bun, Node.js, Workers)
pub fn upgrade_websocket(
  hinoto: Hinoto(ctx, Body),
  handler: WebSocketHandler(state, ctx),
  initial_state: state,
) -> Promise(Hinoto(ctx, Body))

// Mist (Erlang)
pub fn app_upgrade_websocket(
  hinoto: Hinoto(ctx, Body),
  handler: SyncWebSocketHandler(state, ctx),
  initial_state: state,
) -> Hinoto(ctx, Body)
```

To share one handler between Erlang and JavaScript, write it with `websocket.sync_handler` and pass it through `websocket.from_sync` on JavaScript.

`send_text`, `send_binary` and `close` may be called from any Erlang process, so a socket can be kept in a registry and used for broadcasts.

| Runtime | Context type (`ctx`) | Handler type |
|---------|---------------------|--------------|
| **Cloudflare Workers** | `WorkersContext` | `WebSocketHandler` |
| **Deno** | `Nil` | `WebSocketHandler` |
| **Bun** | `Nil` | `WebSocketHandler` |
| **Node.js** | `NodeEnv` | `WebSocketHandler` |
| **Mist (Erlang)** | `Nil` | `SyncWebSocketHandler` |

See [`example/`](./example) for complete WebSocket examples for each runtime.

## 🧩 Lustre server components

[`hinoto_lustre`](./packages/hinoto_lustre) serves [Lustre server components](https://hexdocs.pm/lustre/lustre/server_component.html) on every runtime, including Mist. It renders the page with the inlined Lustre client runtime and bridges a Hinoto WebSocket route to the component.

```gleam
import hinoto/lustre/server_component

let component = server_component.new(app: counter.app(), with: Nil)

// The page
server_component.document(title: "Counter", body: [
  server_component.element(route: "/ws"),
])
|> server_component.html_response

// JavaScript runtimes
node.upgrade_websocket(ctx, server_component.websocket_handler(component), None)

// Mist
hinoto_mist.app_upgrade_websocket(ctx, server_component.websocket_handler(component), None)
```

See [`example/lustre_server`](./example/lustre_server) (Node.js) and [`example/server_component`](./example/server_component) (Cloudflare Workers) for complete examples.

## ⚠️ Request body types

Each runtime uses a body type suited to its environment:

| Runtime | Body type | Description |
|---------|-----------|-------------|
| **Mist (Erlang)**, `app_handler` | `Body` | Lazy-reading body. The `read_*` functions return a `Result` and accept up to 8 MiB (`body.read_bits_up_to` takes another limit) |
| **Mist (Erlang)**, plain Mist handler | `Connection` | Streaming body for large uploads and chunked data |
| **Node.js / Deno / Bun / Workers** | `Body` | Lazy-reading body (`body.read_text()`, `body.read_json()`, etc.) |

## ⛏️ Development

```sh
cd example/

# Cloudflare Workers (requires wrangler)
cd workers && wrangler dev

# Deno
cd deno_server && gleam run --target javascript

# Bun
cd bun_server && gleam run --target javascript

# Node.js
cd node_server && gleam run --target javascript

# Mist (Erlang)
cd mist_server && gleam run --target erlang
```

## 📝 Todo

See [todo.md](./packages/hinoto/docs/todo.md)

## 📜 License

MIT

## 👏 Affected projects

- [glen](https://hexdocs.pm/glen/index.html)

## 💕 Special Thanks

- [Hono](https://hono.dev/)