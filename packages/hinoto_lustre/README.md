# hinoto_lustre

[Lustre](https://lustre.build) server components for [Hinoto](../hinoto).

A Lustre server component runs your component on the server and sends DOM
patches to a small browser runtime over a WebSocket. Lustre leaves the
transport to you. This package connects that runtime to Hinoto's WebSocket
support and renders the HTML page that loads it.

It works on every Hinoto runtime: Node.js, Deno, Bun, Cloudflare Workers and
Mist.

## Install

```sh
gleam add hinoto_lustre lustre
```

The component is a normal Lustre application. Export a function that builds it,
as in [Lustre's server component example](https://github.com/lustre-labs/lustre/tree/main/examples/06-server-components/01-basic-setup-javascript):

```gleam
import gleam/int
import lustre
import lustre/element.{type Element}
import lustre/element/html
import lustre/event

pub type Message {
  Increment
}

pub fn app() -> lustre.App(Nil, Int, Message) {
  lustre.simple(
    init: fn(_) { 0 },
    update: fn(model, message) {
      case message {
        Increment -> model + 1
      }
    },
    view: fn(model) -> Element(Message) {
      html.button([event.on_click(Increment)], [
        html.text(int.to_string(model)),
      ])
    },
  )
}
```

## Use with a JavaScript runtime

The WebSocket handler and the routes are the same on Node.js, Deno, Bun and
Cloudflare Workers. The server around them differs: Deno and Bun use a `Nil`
context and a `nil`-typed handler, Cloudflare Workers uses a `WorkersContext`
and starts with `workers.serve` instead of `handler` and `start_server`. See
[the Workers example](https://github.com/Comamoca/hinoto/tree/main/example/server_component)
for its entry point.

The code below runs on Node.js. Swap `hinoto/runtime/node` for `deno` or `bun`
to run it there.

```gleam
import counter
import gleam/http/request
import gleam/http/response
import gleam/javascript/promise
import gleam/option.{None}
import hinoto
import hinoto/body.{StringBody}
import hinoto/lustre/server_component
import hinoto/runtime/node

pub fn main() {
  let component = server_component.new(app: counter.app(), with: Nil)

  let fetch_handler =
    node.handler(fn(ctx) {
      case request.path_segments(ctx.request) {
        ["ws"] ->
          node.upgrade_websocket(
            ctx,
            server_component.websocket_handler(component),
            None,
          )
        [] -> {
          use _req <- hinoto.handle(ctx)
          server_component.document(title: "Counter", body: [
            server_component.element(route: "/ws"),
          ])
          |> server_component.html_response
          |> promise.resolve
        }
        _ -> {
          use _req <- hinoto.handle(ctx)
          response.new(404)
          |> response.set_body(StringBody("not found"))
          |> promise.resolve
        }
      }
    })

  node.start_server(fetch_handler, None, None)
}
```

## Use with Mist

On Erlang the handler is synchronous and is passed to `app_upgrade_websocket`.

```gleam
import counter
import gleam/http/request
import gleam/http/response
import gleam/option.{None}
import hinoto
import hinoto/body.{StringBody}
import hinoto/lustre/server_component
import hinoto/runtime/mist as hinoto_mist

pub fn main() {
  let component = server_component.new(app: counter.app(), with: Nil)

  hinoto_mist.app_handler(fn(ctx) {
    case request.path_segments(ctx.request) {
      ["ws"] ->
        hinoto_mist.app_upgrade_websocket(
          ctx,
          server_component.websocket_handler(component),
          None,
        )
      [] -> {
        use _req <- hinoto.handle(ctx)
        server_component.html_response(
          server_component.document(title: "Counter", body: [
            server_component.element(route: "/ws"),
          ]),
        )
      }
      _ -> {
        use _req <- hinoto.handle(ctx)
        response.new(404) |> response.set_body(StringBody("not found"))
      }
    }
  })
  |> hinoto_mist.start_server(None, None)
}
```

## API

- `new(app, with: arguments)` prepares a Lustre `App` as a `ServerComponent`.
  Each WebSocket connection starts its own runtime, so each client has its own
  model. Build the value once and reuse it between routes.
- `document(title:, body:)` renders a complete HTML document with the Lustre
  client runtime inlined. Inlining means the page works on runtimes without a
  filesystem, such as Cloudflare Workers.
- `element(route:)` renders the `<lustre-server-component>` element that connects
  to your WebSocket route. To set other attributes, use `element` in
  `lustre/server_component`.
- `html_response(html)` returns a `200 OK` response with
  `content-type: text/html; charset=utf-8`.
- `websocket_handler(component)` returns a `WebSocketHandler` on JavaScript and
  a `SyncWebSocketHandler` on Erlang. The initial state is `None`. The handler
  starts the component when the connection opens, forwards DOM events to it,
  forwards patches to the client, and deregisters it when the connection
  closes, which runs `on_disconnect`. On Erlang the runtime process then stops.
- `sync_websocket_handler(component)` is the synchronous handler behind
  `websocket_handler`. Use it directly only if you need a sync handler on
  JavaScript.

## Notes

- Only the WebSocket transport is served. The client runtime can also poll or
  use server-sent events, but those transports are server-to-client only.
- Lustre's client runtime adds a `csrf-token` query parameter when it connects
  (`null` when no token is set). Check it in your handler before upgrading if
  you need CSRF protection.
- The WebSocket route must be handled before `hinoto.handle` runs, as in the
  examples above.
