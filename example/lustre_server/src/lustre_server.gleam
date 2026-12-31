import counter
import gleam/http/request.{type Request}
import gleam/http/response.{type Response}
import gleam/javascript/promise
import gleam/option.{None}
import hinoto.{type Hinoto}
import hinoto/body.{type Body, StringBody}
import hinoto/lustre/server_component
import hinoto/runtime/node

/// Starts the server on port 3000.
pub fn main() -> Nil {
  let component = server_component.new(app: counter.app(), with: Nil)

  let fetch_handler =
    node.handler(fn(ctx: Hinoto(node.NodeEnv, Body)) {
      case request.path_segments(ctx.request) {
        // The browser runtime connects here. Each connection has its own counter.
        ["ws"] ->
          node.upgrade_websocket(
            ctx,
            server_component.websocket_handler(component),
            None,
          )
        _ -> hinoto.handle(ctx, fn(req) { promise.resolve(handler(req)) })
      }
    })

  node.start_server(fetch_handler, None, None)
}

/// Serves the page that loads the component, and a 404 for any other path.
pub fn handler(req: Request(body)) -> Response(Body) {
  case request.path_segments(req) {
    [] ->
      server_component.document(title: "Lustre counter", body: [
        server_component.element(route: "/ws"),
      ])
      |> server_component.html_response
    _ -> response.new(404) |> response.set_body(StringBody("not found"))
  }
}
