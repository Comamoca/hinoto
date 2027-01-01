//// End-to-end tests for the Mist runtime over a real TCP connection.

@target(erlang)
import gleam/erlang/process
@target(erlang)
import gleam/http/request
@target(erlang)
import gleam/http/response
@target(erlang)
import gleam/option.{None, Some}
@target(erlang)
import gleam/string
@target(erlang)
import gleeunit/should
@target(erlang)
import hinoto.{type Hinoto}
@target(erlang)
import hinoto/body.{type Body, StringBody}
@target(erlang)
import hinoto/lustre/server_component
@target(erlang)
import hinoto/runtime/mist as hinoto_mist
@target(erlang)
import lustre
@target(erlang)
import lustre/component
@target(erlang)
import lustre/effect
@target(erlang)
import lustre/element/html
@target(erlang)
import lustre/event
@target(erlang)
import mist
@target(erlang)
import support/counter

@target(erlang)
type Client

@target(erlang)
type Frame {
  TextFrame(String)
}

@target(erlang)
@external(erlang, "lustre_tcp_client", "request")
fn raw_request(port: Int, data: String) -> String

@target(erlang)
@external(erlang, "lustre_tcp_client", "connect")
fn connect(port: Int, deflate: Bool) -> Client

@target(erlang)
@external(erlang, "lustre_tcp_client", "send_text")
fn client_send(client: Client, text: String) -> Nil

@target(erlang)
@external(erlang, "lustre_tcp_client", "send_close")
fn client_close(client: Client) -> Nil

@target(erlang)
@external(erlang, "lustre_tcp_client", "receive_frame")
fn receive_frame(client: Client, timeout: Int) -> Frame

@target(erlang)
fn app(ctx: Hinoto(Nil, Body)) -> Hinoto(Nil, Body) {
  routes(ctx, server_component.new(app: counter.app(), with: Nil))
}

@target(erlang)
fn routes(
  ctx: Hinoto(Nil, Body),
  component: server_component.ServerComponent(message),
) -> Hinoto(Nil, Body) {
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
}

@target(erlang)
/// Starts a server on a free port and returns the port.
fn start() -> Int {
  start_with(app)
}

@target(erlang)
fn start_with(handler: fn(Hinoto(Nil, Body)) -> Hinoto(Nil, Body)) -> Int {
  let started = process.new_subject()
  let assert Ok(_) =
    hinoto_mist.app_handler(handler)
    |> hinoto_mist.builder(Some(0), Some("127.0.0.1"))
    |> mist.after_start(fn(port, _, _) { process.send(started, port) })
    |> mist.start
  let assert Ok(port) = process.receive(started, 1000)
  port
}

@target(erlang)
type Message {
  Connected
  Slow
  Disconnected
}

@target(erlang)
@external(erlang, "erlang", "self")
fn erlang_self() -> process.Pid

@target(erlang)
/// Reports its own pid when it starts, and each lifecycle message it receives.
/// Clicking the button keeps the runtime busy for a while.
fn reporting_app(
  pid_report: process.Subject(process.Pid),
  connected: process.Subject(Nil),
  disconnected: process.Subject(Nil),
) -> lustre.App(Nil, Nil, Message) {
  lustre.component(
    init: fn(_) {
      process.send(pid_report, erlang_self())
      #(Nil, effect.none())
    },
    update: fn(_, message) {
      case message {
        Connected -> {
          process.send(connected, Nil)
          #(Nil, effect.none())
        }
        Slow -> {
          process.sleep(300)
          #(Nil, effect.none())
        }
        Disconnected -> {
          process.send(disconnected, Nil)
          #(Nil, effect.none())
        }
      }
    },
    view: fn(_) { html.button([event.on_click(Slow)], []) },
    options: [
      component.on_connect(Connected),
      component.on_disconnect(Disconnected),
    ],
  )
}

@target(erlang)
pub fn serves_the_html_page_test() {
  let port = start()
  let reply = raw_request(port, "GET / HTTP/1.0\r\nHost: localhost\r\n\r\n")

  should.be_true(string.starts_with(reply, "HTTP/1.0 200"))
  should.be_true(string.contains(
    reply,
    "content-type: text/html; charset=utf-8\r\n",
  ))
  should.be_true(string.contains(reply, "<lustre-server-component"))
  should.be_true(string.contains(reply, "route=\"/ws\""))
  should.be_true(string.contains(reply, "customElements.define"))
}

@target(erlang)
pub fn websocket_bridge_sends_mount_and_reconcile_test() {
  let port = start()
  let client = connect(port, False)

  let TextFrame(mount) = receive_frame(client, 1000)
  should.be_true(string.contains(mount, "\"kind\":0"))
  should.be_true(string.contains(mount, "\"vdom\""))

  client_send(client, counter.click_event())
  let TextFrame(patch) = receive_frame(client, 1000)
  should.be_true(string.contains(patch, "\"kind\":1"))
  should.be_true(string.contains(patch, "\"content\":\"1\""))

  client_close(client)
  Nil
}

@target(erlang)
pub fn close_runs_on_disconnect_and_stops_the_component_test() {
  let pid_report = process.new_subject()
  let connected = process.new_subject()
  let disconnected = process.new_subject()
  let port =
    start_with(fn(ctx) {
      routes(
        ctx,
        server_component.new(
          app: reporting_app(pid_report, connected, disconnected),
          with: Nil,
        ),
      )
    })
  let client = connect(port, False)
  let TextFrame(_mount) = receive_frame(client, 1000)
  let assert Ok(pid) = process.receive(pid_report, 1000)
  // One connection runs `on_connect` once.
  let assert Ok(Nil) = process.receive(connected, 1000)
  // `on_disconnect` runs in the runtime process, so its report proves the
  // update ran before the runtime stopped.
  let selector =
    process.new_selector()
    |> process.select_monitors(fn(down) { down })
  let _ = process.monitor(pid)

  client_close(client)

  let assert Ok(Nil) = process.receive(disconnected, 1000)
  let assert Ok(_) = process.selector_receive(selector, 1000)
  // Closing does not connect again.
  let assert Error(Nil) = process.receive(connected, 100)
  Nil
}

@target(erlang)
pub fn close_keeps_on_disconnect_while_the_runtime_is_busy_test() {
  let pid_report = process.new_subject()
  let connected = process.new_subject()
  let disconnected = process.new_subject()
  let port =
    start_with(fn(ctx) {
      routes(
        ctx,
        server_component.new(
          app: reporting_app(pid_report, connected, disconnected),
          with: Nil,
        ),
      )
    })
  let client = connect(port, False)
  let TextFrame(_mount) = receive_frame(client, 1000)
  let assert Ok(_pid) = process.receive(pid_report, 1000)
  let assert Ok(Nil) = process.receive(connected, 1000)

  // The click keeps the runtime busy while the connection closes.
  client_send(client, counter.click_event())
  client_close(client)

  let assert Ok(Nil) = process.receive(disconnected, 2000)
  Nil
}

@target(erlang)
pub fn close_keeps_on_disconnect_for_a_named_runtime_test() {
  let pid_report = process.new_subject()
  let connected = process.new_subject()
  let disconnected = process.new_subject()
  let name = process.new_name("hinoto_lustre_named_component_test")
  let app =
    reporting_app(pid_report, connected, disconnected) |> lustre.named(name)
  let port =
    start_with(fn(ctx) { routes(ctx, server_component.new(app:, with: Nil)) })
  let client = connect(port, False)
  let TextFrame(_mount) = receive_frame(client, 1000)
  let assert Ok(_pid) = process.receive(pid_report, 1000)
  let assert Ok(Nil) = process.receive(connected, 1000)

  client_send(client, counter.click_event())
  client_close(client)

  let assert Ok(Nil) = process.receive(disconnected, 2000)
  Nil
}
