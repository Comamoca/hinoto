import counter
import gleam/http/request
import gleam/http/response
import gleam/javascript/promise
import gleam/option.{None}
import hinoto.{type Hinoto}
import hinoto/body.{type Body, StringBody}
import hinoto/lustre/server_component
import hinoto/runtime/node
import lustre/server_component as lustre_server_component

pub fn main() -> Nil {
  let component = server_component.new(app: counter.app(), with: Nil)

  let fetch_handler =
    node.handler(fn(ctx: Hinoto(node.NodeEnv, Body)) {
      case request.path_segments(ctx.request) {
        ["ws"] ->
          node.upgrade_websocket(
            ctx,
            server_component.websocket_handler(component),
            None,
          )
        [] -> {
          use updated <- promise.await(
            hinoto.handle(ctx, fn(_) {
              promise.resolve(
                server_component.html_response(
                  server_component.document(title: "Lustre counter", body: [
                    lustre_server_component.element(
                      [lustre_server_component.route("/ws")],
                      [],
                    ),
                  ]),
                ),
              )
            }),
          )
          promise.resolve(updated)
        }
        _ -> {
          use updated <- promise.await(
            hinoto.handle(ctx, fn(_) {
              promise.resolve(
                response.new(404)
                |> response.set_body(StringBody("not found")),
              )
            }),
          )
          promise.resolve(updated)
        }
      }
    })

  node.start_server(fetch_handler, None, None)
}
