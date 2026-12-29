import gleam/http/request
import gleam/http/response.{type Response}
import gleam/option.{None}
import hinoto.{type Hinoto}
import hinoto/body.{type Body, StringBody}
import hinoto/runtime/mist as hinoto_mist
import hinoto/websocket

pub fn main() {
  hinoto_mist.app_handler(handler)
  |> hinoto_mist.start_server(None, None)
}

pub fn handler(ctx: Hinoto(Nil, Body)) -> Hinoto(Nil, Body) {
  case request.path_segments(ctx.request) {
    ["ws"] -> hinoto_mist.app_upgrade_websocket(ctx, ws_handler(), Nil)
    segments -> {
      use _req <- hinoto.handle(ctx)
      case segments {
        [] -> create_response(200, "<h1>Hello, Hinoto with Mist!</h1>")
        ["greet", name] -> create_response(200, "Hello! " <> name <> "!")
        _ -> create_response(404, "<h1>Not Found</h1>")
      }
    }
  }
}

fn ws_handler() -> websocket.SyncWebSocketHandler(Nil, Nil) {
  websocket.sync_handler(
    on_open: fn(_ws, state, _ctx) { state },
    on_message: fn(ws, state, _ctx, message) {
      case message {
        websocket.Text(text) -> websocket.send_text(ws, "echo: " <> text)
        _ -> Nil
      }
      state
    },
    on_close: fn(_ws, _state, _ctx) { Nil },
  )
}

pub fn create_response(status: Int, html: String) -> Response(Body) {
  response.new(status)
  |> response.set_body(StringBody(html))
  |> response.set_header("content-type", "text/html")
}
