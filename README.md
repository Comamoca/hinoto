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

Pass all three `fetch` arguments to the handler in the entry point (`src/index.js`):

```js
import { main } from "./my_app.mjs";

const handler = main();

export default {
  async fetch(req, env, ctx) {
    return await handler(req, env, ctx);
  },
};
```

`env` and `ctx` are then available as `hinoto.context.env` and `hinoto.context.execution`.

#### Workers bindings

Modules under `hinoto/workers` wrap the bindings on `env`. Each service has its own module and takes the binding name from your Wrangler configuration:

| Module | Binding | Main functions |
| --- | --- | --- |
| `hinoto/workers/kv` | KV namespace | `from_env`, `get_text`, `get_json`, `get_array_buffer`, `get_stream`, `put`, `put_with_options`, `delete`, `list` |
| `hinoto/workers/r2` | R2 bucket | `from_env`, `head`, `get`, `put`, `put_with_options`, `delete`, `delete_many`, `list`, `body_text`, `body_array_buffer`, `body_json`, `body_blob`, `body_object` |
| `hinoto/workers/durable_object` | Durable Object namespace | `from_env`, `id_from_name`, `id_from_string`, `new_unique_id`, `id_to_string`, `id_equals`, `id_name`, `get_by_id`, `get_by_name`, `jurisdiction`, `stub_id`, `stub_name`, `fetch` |
| `hinoto/workers/ai` | Workers AI | `from_env`, `run`, `run_stream` |
| `hinoto/workers/service` | Service binding, dispatch namespace | `from_env`, `dispatch_from_env`, `dispatch_get`, `dispatch_get_with_props`, `fetch` |

```gleam
import gleam/http/response
import gleam/javascript/promise
import gleam/option
import hinoto
import hinoto/body
import hinoto/runtime/workers
import hinoto/workers/kv

pub fn main() {
  use hinoto <- workers.serve
  let env = hinoto.context.env

  use hinoto <- promise.await(hinoto.handle(hinoto, fn(_req) {
    let ns = kv.from_env(env, "KV")
    use value <- promise.await(kv.get_text(ns, "greeting"))
    response.new(200)
    |> response.set_body(body.StringBody(option.unwrap(value, "missing")))
    |> promise.resolve
  }))

  promise.resolve(hinoto)
}
```

All modules are JavaScript-only. `from_env` throws when the binding is not configured, and rejected promises propagate unchanged.

#### Typed bindings

`hinoto/cli` can generate a `Bindings` record from `wrangler.toml`, so binding names live in one place and are read with dot access:

```sh
gleam run -m hinoto/cli workers bindings
```

It writes `src/bindings.gleam`, which you can use like this:

```gleam
import bindings

let env = bindings.from_env(hinoto.context.env)
use value <- promise.await(kv.get_text(env.kv, "greeting"))
```

Re-run the command after changing `wrangler.toml`.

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