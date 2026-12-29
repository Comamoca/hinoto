@target(javascript)
import gleam/dynamic
@target(javascript)
import gleam/javascript/promise
@target(javascript)
import hinoto/websocket

@target(javascript)
pub fn sync_handler_can_be_used_on_javascript_test() {
  let handler =
    websocket.sync_handler(
      on_open: fn(_socket, state, ctx) { state + ctx },
      on_message: fn(_socket, state, _ctx, message) {
        assert message == websocket.Text("hi")
        state * 2
      },
      on_close: fn(_socket, state, _ctx) {
        assert state == 6
        Nil
      },
    )
    |> websocket.from_sync
  let socket = websocket.wrap(dynamic.nil())

  use state <- promise.await(handler.on_open(socket, 1, 2))
  use state <- promise.await(handler.on_message(
    socket,
    state,
    2,
    websocket.Text("hi"),
  ))
  handler.on_close(socket, state, 2)
}
