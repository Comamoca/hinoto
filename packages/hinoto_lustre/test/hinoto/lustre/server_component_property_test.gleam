//// Property tests for the WebSocket bridge.

@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{None, Some}
@target(javascript)
import gleam/string
@target(javascript)
import gleeunit/should
@target(javascript)
import hinoto/lustre/server_component
@target(javascript)
import hinoto/websocket
@target(javascript)
import metamon
@target(javascript)
import metamon/generator
@target(javascript)
import support/counter
@target(javascript)
import support/fake_socket

@target(javascript)
/// Text that is not JSON never reaches the component, and the connection keeps
/// working for the next valid message.
pub fn invalid_text_keeps_the_session_usable_test() {
  generator.string(
    of: generator.Unicode,
    length: generator.range(from: 0, to: 100),
  )
  |> metamon.forall(fn(text) {
    let component = server_component.new(app: counter.app(), with: Nil)
    let handler = server_component.sync_websocket_handler(component)
    let raw = fake_socket.new()
    let socket = websocket.wrap(raw)

    let assert Some(opened) = handler.on_open(socket, None, Nil)
    // No JSON value can start with "x", so this is never a valid message.
    let assert Some(session) =
      handler.on_message(socket, Some(opened), Nil, websocket.Text("x" <> text))

    let assert Some(_) =
      handler.on_message(
        socket,
        Some(session),
        Nil,
        websocket.Text(counter.click_event()),
      )

    let sent = fake_socket.sent(raw)
    sent |> list.length |> should.equal(2)
    let assert [_, patch] = sent
    string.contains(patch, "\"content\":\"1\"") |> should.be_true
  })
}
