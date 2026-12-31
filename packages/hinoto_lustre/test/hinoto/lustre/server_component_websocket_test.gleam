//// Tests for the WebSocket bridge that only run on the JavaScript target.

@target(javascript)
import gleam/javascript/promise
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
import support/counter
@target(javascript)
import support/fake_socket

@target(javascript)
pub fn sync_handler_sends_mount_and_reconcile_test() {
  let component = server_component.new(app: counter.app(), with: Nil)
  let handler = server_component.sync_websocket_handler(component)
  let raw = fake_socket.new()
  let socket = websocket.wrap(raw)

  let assert Some(session) = handler.on_open(socket, None, Nil)
  let mounted = fake_socket.sent(raw)
  mounted |> list.length |> should.equal(1)
  let assert [mount] = mounted
  should.be_true(string.contains(mount, "\"kind\":0"))
  should.be_true(string.contains(mount, "\"vdom\""))

  let assert Some(_session) =
    handler.on_message(
      socket,
      Some(session),
      Nil,
      websocket.Text(counter.click_event()),
    )

  let sent = fake_socket.sent(raw)
  sent |> list.length |> should.equal(2)
  let assert [_, patch] = sent
  should.be_true(string.contains(patch, "\"kind\":1"))
  should.be_true(string.contains(patch, "\"content\":\"1\""))
  Nil
}

@target(javascript)
pub fn sync_handler_ignores_malformed_and_binary_messages_test() {
  let component = server_component.new(app: counter.app(), with: Nil)
  let handler = server_component.sync_websocket_handler(component)
  let raw = fake_socket.new()
  let socket = websocket.wrap(raw)

  let assert Some(opened) = handler.on_open(socket, None, Nil)

  let assert Some(session) =
    handler.on_message(socket, Some(opened), Nil, websocket.Text("not json"))
  let assert Some(session) =
    handler.on_message(
      socket,
      Some(session),
      Nil,
      websocket.Text("{\"kind\":99}"),
    )
  let assert Some(session) =
    handler.on_message(socket, Some(session), Nil, websocket.Binary(<<1, 2>>))

  // None of those produced a new patch.
  fake_socket.sent(raw) |> list.length |> should.equal(1)

  handler.on_close(socket, Some(session), Nil)
  Nil
}

@target(javascript)
pub fn async_handler_wraps_the_sync_handler_test() {
  let component = server_component.new(app: counter.app(), with: Nil)
  let handler = server_component.websocket_handler(component)
  let raw = fake_socket.new()
  let socket = websocket.wrap(raw)

  use state <- promise.await(handler.on_open(socket, None, Nil))
  fake_socket.sent(raw) |> list.length |> should.equal(1)

  let assert Some(session) = state
  use state <- promise.await(handler.on_message(
    socket,
    Some(session),
    Nil,
    websocket.Text(counter.click_event()),
  ))
  fake_socket.sent(raw) |> list.length |> should.equal(2)

  let assert Some(session) = state
  use _ <- promise.await(handler.on_close(socket, Some(session), Nil))
  promise.resolve(Nil)
}

@target(javascript)
pub fn close_shuts_down_the_component_test() {
  let component = server_component.new(app: counter.app(), with: Nil)
  let handler = server_component.sync_websocket_handler(component)
  let raw = fake_socket.new()
  let socket = websocket.wrap(raw)

  let assert Some(session) = handler.on_open(socket, None, Nil)
  handler.on_close(socket, Some(session), Nil)

  // Closing does not send anything else to the client.
  fake_socket.sent(raw) |> list.length |> should.equal(1)
  Nil
}
