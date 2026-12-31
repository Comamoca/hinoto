import counter
import gleam/http/request.{type Request}
import gleam/http/response.{type Response}
import gleam/javascript/promise.{type Promise}
import gleam/option.{None}
import hinoto.{type Hinoto, type JsRequest, type JsResponse}
import hinoto/body.{type Body, StringBody}
import hinoto/lustre/server_component
import hinoto/runtime/workers.{type WorkersContext}
import lustre/server_component as lustre_server_component

pub fn main() -> fn(JsRequest, WorkersContext) -> Promise(JsResponse) {
  let component = server_component.new(app: counter.app(), with: Nil)

  workers.serve(fn(ctx: Hinoto(WorkersContext, Body)) {
    case request.path_segments(ctx.request) {
      // The browser runtime connects here. Each connection has its own counter.
      ["ws"] ->
        workers.upgrade_websocket(
          ctx,
          server_component.websocket_handler(component),
          None,
        )
      _ -> hinoto.handle(ctx, fn(req) { promise.resolve(handler(req)) })
    }
  })
}

pub fn handler(req: Request(body)) -> Response(Body) {
  case request.path_segments(req) {
    [] ->
      server_component.document(title: "Lustre on Workers", body: [
        lustre_server_component.element(
          [lustre_server_component.route("/ws")],
          [],
        ),
      ])
      |> server_component.html_response
    _ -> response.new(404) |> response.set_body(StringBody("Not Found"))
  }
}
