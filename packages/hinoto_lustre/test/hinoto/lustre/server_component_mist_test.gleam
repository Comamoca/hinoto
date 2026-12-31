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
import lustre/server_component as lustre_server_component
@target(erlang)
import mist
@target(erlang)
import support/counter
@target(erlang)
import support/probe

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
  case request.path_segments(ctx.request) {
    ["ws"] ->
      hinoto_mist.app_upgrade_websocket(
        ctx,
        server_component.websocket_handler(server_component.new(
          app: counter.app(),
          with: Nil,
        )),
        None,
      )
    [] -> {
      use _req <- hinoto.handle(ctx)
      server_component.html_response(
        server_component.document(title: "Counter", body: [
          lustre_server_component.element(
            [lustre_server_component.route("/ws")],
            [],
          ),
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
  let started = process.new_subject()
  let assert Ok(_) =
    hinoto_mist.app_handler(app)
    |> hinoto_mist.builder(Some(0), Some("127.0.0.1"))
    |> mist.after_start(fn(port, _, _) { process.send(started, port) })
    |> mist.start
  let assert Ok(port) = process.receive(started, 1000)
  port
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
  let before = probe.process_count()
  let client = connect(port, False)

  let TextFrame(mount) = receive_frame(client, 1000)
  should.be_true(string.contains(mount, "\"kind\":0"))
  should.be_true(string.contains(mount, "\"vdom\""))

  client_send(client, counter.click_event())
  let TextFrame(patch) = receive_frame(client, 1000)
  should.be_true(string.contains(patch, "\"kind\":1"))
  should.be_true(string.contains(patch, "\"content\":\"1\""))

  client_close(client)
  process.sleep(50)
  // The component runtime stops when the connection closes.
  let after = probe.process_count()
  let stopped = after <= before
  stopped |> should.be_true
  Nil
}
