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
import lustre
@target(javascript)
import lustre/component
@target(javascript)
import lustre/effect
@target(javascript)
import lustre/element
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
  fake_socket.is_closed(raw) |> should.be_false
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
type Message {
  Disconnected
  Late
}

@target(javascript)
pub fn close_runs_effects_that_dispatch_later_test() {
  // `on_disconnect` starts an effect that dispatches after the close. That
  // dispatch must still reach `update` rather than throw.
  let log = fake_socket.new()
  let app =
    lustre.component(
      init: fn(_) { #(Nil, effect.none()) },
      update: fn(_, message) {
        case message {
          Disconnected -> #(Nil, effect.from(fn(dispatch) { dispatch(Late) }))
          Late -> {
            websocket.send_text(websocket.wrap(log), "late")
            #(Nil, effect.none())
          }
        }
      },
      view: fn(_) { element.none() },
      options: [component.on_disconnect(Disconnected)],
    )
  let handler =
    server_component.sync_websocket_handler(server_component.new(
      app:,
      with: Nil,
    ))
  let raw = fake_socket.new()
  let socket = websocket.wrap(raw)

  let assert Some(session) = handler.on_open(socket, None, Nil)
  handler.on_close(socket, Some(session), Nil)
  // Lets the effect queued by `on_disconnect` run.
  use _ <- promise.await(promise.resolve(Nil))

  fake_socket.sent(log) |> should.equal(["late"])
  promise.resolve(Nil)
}

@target(javascript)
pub fn close_disconnects_the_component_test() {
  // `update` runs with `Nil` only when the client disconnects.
  let log = fake_socket.new()
  let app =
    lustre.component(
      init: fn(_) { #(Nil, effect.none()) },
      update: fn(_, _) {
        websocket.send_text(websocket.wrap(log), "disconnected")
        #(Nil, effect.none())
      },
      view: fn(_) { element.none() },
      options: [component.on_disconnect(Nil)],
    )
  let handler =
    server_component.sync_websocket_handler(server_component.new(
      app:,
      with: Nil,
    ))
  let raw = fake_socket.new()
  let socket = websocket.wrap(raw)

  let assert Some(session) = handler.on_open(socket, None, Nil)
  fake_socket.sent(log) |> should.equal([])

  handler.on_close(socket, Some(session), Nil)

  fake_socket.sent(log) |> should.equal(["disconnected"])
  // Closing does not send anything else to the client.
  fake_socket.sent(raw) |> list.length |> should.equal(1)
}

@target(javascript)
pub fn failed_start_closes_the_socket_test() {
  let component =
    server_component.ServerComponent(start: fn() { Error(lustre.NotABrowser) })
  let handler = server_component.sync_websocket_handler(component)
  let raw = fake_socket.new()
  let socket = websocket.wrap(raw)

  handler.on_open(socket, None, Nil) |> should.equal(None)
  fake_socket.is_closed(raw) |> should.be_true

  // The callbacks that still arrive have no component to reach.
  handler.on_message(socket, None, Nil, websocket.Text(counter.click_event()))
  |> should.equal(None)
  handler.on_close(socket, None, Nil)
  fake_socket.sent(raw) |> should.equal([])
}
