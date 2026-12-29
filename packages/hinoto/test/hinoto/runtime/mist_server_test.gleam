//// Tests that run a real Mist server and talk to it over TCP (Erlang only).

@target(erlang)
import gleam/bytes_tree
@target(erlang)
import gleam/dynamic/decode
@target(erlang)
import gleam/erlang/process.{type Subject}
@target(erlang)
import gleam/http/request
@target(erlang)
import gleam/http/response
@target(erlang)
import gleam/int
@target(erlang)
import gleam/list
@target(erlang)
import gleam/option.{None, Some}
@target(erlang)
import gleam/string
@target(erlang)
import hinoto.{type Hinoto}
@target(erlang)
import hinoto/body.{type Body, BitArrayBody, EmptyBody, StringBody}
@target(erlang)
import hinoto/runtime/mist as hinoto_mist
@target(erlang)
import hinoto/websocket.{type WebSocket}
@target(erlang)
import mist

@target(erlang)
type Client

@target(erlang)
type Frame {
  TextFrame(String)
  BinaryFrame(BitArray)
  CloseFrame
  Disconnected
}

@target(erlang)
@external(erlang, "tcp_client", "request")
fn raw_request(port: Int, data: String) -> String

@target(erlang)
@external(erlang, "tcp_client", "connect")
fn connect(port: Int, deflate: Bool) -> Client

@target(erlang)
@external(erlang, "tcp_client", "send_text")
fn client_send(client: Client, text: String) -> Nil

@target(erlang)
@external(erlang, "tcp_client", "send_close")
fn client_close(client: Client) -> Nil

@target(erlang)
@external(erlang, "tcp_client", "receive_frame")
fn receive_frame(client: Client, timeout: Int) -> Frame

@target(erlang)
/// Starts a server on a free port and returns the port.
fn start(app: fn(Hinoto(Nil, Body)) -> Hinoto(Nil, Body)) -> Int {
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
/// Uses HTTP/1.0, because Mist then closes the connection after the response.
fn post(port: Int, body: String) -> String {
  raw_request(
    port,
    "POST / HTTP/1.0\r\nHost: localhost\r\nContent-Length: "
      <> int.to_string(string.byte_size(body))
      <> "\r\n\r\n"
      <> body,
  )
}

// --- HTTP

@target(erlang)
pub fn app_handler_sends_status_headers_and_body_test() {
  let port =
    start(fn(ctx) {
      use _req <- hinoto.handle(ctx)
      response.new(201)
      |> response.set_header("content-type", "application/nostr+json")
      |> response.set_header("access-control-allow-origin", "*")
      |> response.set_body(StringBody("{}"))
    })
  let reply = post(port, "")

  assert string.starts_with(reply, "HTTP/1.0 201")
  assert string.contains(reply, "content-type: application/nostr+json\r\n")
  assert string.contains(reply, "access-control-allow-origin: *\r\n")
  assert string.ends_with(reply, "\r\n\r\n{}")
}

@target(erlang)
pub fn app_handler_sends_binary_and_empty_bodies_test() {
  let binary =
    start(fn(ctx) {
      use _req <- hinoto.handle(ctx)
      response.new(200) |> response.set_body(BitArrayBody(<<"bits">>))
    })
  assert string.ends_with(post(binary, ""), "\r\n\r\nbits")

  let empty =
    start(fn(ctx) {
      use _req <- hinoto.handle(ctx)
      response.new(204) |> response.set_body(EmptyBody)
    })
  assert string.ends_with(post(empty, ""), "\r\n\r\n")
}

@target(erlang)
pub fn app_handler_sends_mist_responses_test() {
  let port =
    start(fn(ctx) {
      use req <- hinoto.handle(ctx)
      let assert Ok(req) = hinoto_mist.to_mist_request(req)
      let assert Ok(file) =
        mist.send_file("gleam.toml", offset: 0, limit: Some(4))
      let assert Ok(_) = mist.get_connection_info(req.body)
      response.new(200)
      |> response.set_body(file)
      |> hinoto_mist.from_mist_response
      |> response.set_header("x-added-later", "yes")
    })
  let reply = post(port, "")

  assert string.contains(reply, "x-added-later: yes\r\n")
  assert string.ends_with(reply, "\r\n\r\nname")
}

// --- Request bodies

@target(erlang)
/// Starts a server that answers with what `read` returned.
fn echo_result(read: fn(Body) -> a) -> Int {
  start(fn(ctx) {
    use req <- hinoto.handle(ctx)
    response.new(200)
    |> response.set_body(StringBody(string.inspect(read(req.body))))
  })
}

@target(erlang)
pub fn request_body_can_be_read_test() {
  assert string.ends_with(
    post(echo_result(body.read_text), "hello"),
    "\r\n\r\nOk(\"hello\")",
  )
  assert string.ends_with(
    post(echo_result(body.read_bits), "hello"),
    "\r\n\r\nOk(\"hello\")",
  )
}

@target(erlang)
pub fn request_body_can_be_read_as_json_test() {
  let port =
    echo_result(fn(body) {
      let assert Ok(json) = body.read_json(body)
      decode.run(json, decode.at(["a"], decode.list(decode.string)))
    })
  assert string.ends_with(
    post(port, "{\"a\":[\"x\",\"y\"]}"),
    "\r\n\r\nOk([\"x\", \"y\"])",
  )
}

@target(erlang)
pub fn reading_a_request_body_twice_is_an_error_test() {
  let port =
    echo_result(fn(body) {
      let assert Ok(_) = body.read_text(body)
      body.read_text(body)
    })
  assert string.ends_with(post(port, "hello"), "\r\n\r\nError(AlreadyRead)")
}

@target(erlang)
pub fn request_body_over_the_limit_is_an_error_test() {
  let port = echo_result(body.read_bits_up_to(_, 4))
  assert string.contains(post(port, "hello"), "larger than 4 bytes")
  assert string.ends_with(post(port, "four"), "Ok(\"four\")")
}

@target(erlang)
pub fn invalid_json_is_a_parse_error_test() {
  use text <- list.each(["", "{", "nope", "1 2", "\"\\ud800\""])
  let assert Error(body.ParseError(_)) = body.read_json(StringBody(text))
}

// --- WebSocket

@target(erlang)
type Event {
  Opened(WebSocket)
  Closed(state: Int)
}

@target(erlang)
/// Counts messages in its state, and reports open and close to `events`.
fn websocket_app(
  events: Subject(Event),
) -> fn(Hinoto(Nil, Body)) -> Hinoto(Nil, Body) {
  let handler =
    websocket.sync_handler(
      on_open: fn(socket, count, _ctx) {
        process.send(events, Opened(socket))
        count
      },
      on_message: fn(socket, count, _ctx, message) {
        case message {
          websocket.Text("close") -> websocket.close(socket)
          websocket.Text(text) -> websocket.send_text(socket, "echo " <> text)
          _ -> Nil
        }
        count + 1
      },
      on_close: fn(socket, count, _ctx) {
        // The peer may be gone, so this must not crash.
        websocket.send_text(socket, "bye")
        process.send(events, Closed(count))
      },
    )
  fn(ctx: Hinoto(Nil, Body)) {
    case request.get_header(ctx.request, "upgrade") {
      Ok(_) -> hinoto_mist.app_upgrade_websocket(ctx, handler, 0)
      Error(_) -> {
        use _req <- hinoto.handle(ctx)
        response.new(200) |> response.set_body(StringBody("http"))
      }
    }
  }
}

@target(erlang)
/// Runs a test with and without compression. Mist only checks which process
/// writes when the frames are compressed.
fn with_websocket(
  run: fn(Client, WebSocket, Subject(Event), Int) -> Nil,
) -> Nil {
  use deflate <- list.each([False, True])
  let events = process.new_subject()
  let port = start(websocket_app(events))
  let client = connect(port, deflate)
  let assert Ok(Opened(socket)) = process.receive(events, 1000)
  run(client, socket, events, port)
}

@target(erlang)
pub fn http_and_websocket_share_a_handler_test() {
  use client, _socket, _events, port <- with_websocket
  client_send(client, "hi")
  assert receive_frame(client, 1000) == TextFrame("echo hi")
  assert string.ends_with(post(port, ""), "\r\n\r\nhttp")
  Nil
}

@target(erlang)
pub fn websocket_can_be_written_from_another_process_test() {
  use client, socket, events, _port <- with_websocket
  // This is the test process, not the one that owns the connection.
  websocket.send_text(socket, "one")
  websocket.send_binary(socket, <<1, 2>>)
  assert receive_frame(client, 1000) == TextFrame("one")
  assert receive_frame(client, 1000) == BinaryFrame(<<1, 2>>)

  // The connection still works, and the state was not touched.
  client_send(client, "hi")
  assert receive_frame(client, 1000) == TextFrame("echo hi")
  client_close(client)
  assert process.receive(events, 1000) == Ok(Closed(1))
  Nil
}

@target(erlang)
pub fn websocket_can_be_closed_from_its_handler_test() {
  use client, _socket, events, _port <- with_websocket
  client_send(client, "close")
  assert receive_frame(client, 1000) == CloseFrame
  assert receive_frame(client, 1000) == Disconnected
  assert process.receive(events, 1000) == Ok(Closed(1))
  // on_close runs only once.
  assert process.receive(events, 50) == Error(Nil)
  Nil
}

@target(erlang)
pub fn websocket_can_be_closed_from_another_process_test() {
  use client, socket, events, _port <- with_websocket
  websocket.close(socket)
  assert receive_frame(client, 1000) == CloseFrame
  assert receive_frame(client, 1000) == Disconnected
  assert process.receive(events, 1000) == Ok(Closed(0))

  // Using a closed socket does nothing.
  websocket.send_text(socket, "late")
  websocket.close(socket)
}

@target(erlang)
pub fn existing_mist_handlers_can_still_upgrade_test() {
  let started = process.new_subject()
  let handler =
    websocket.sync_handler(
      on_open: fn(socket, state, _ctx) {
        websocket.send_text(socket, "welcome")
        state
      },
      on_message: fn(_, state, _, _) { state },
      on_close: fn(_, _, _) { Nil },
    )
  let assert Ok(_) =
    fn(req) {
      case request.get_header(req, "upgrade") {
        Ok(_) -> hinoto_mist.upgrade_websocket(req, handler, Nil)
        Error(_) ->
          response.new(200) |> response.set_body(mist.Bytes(bytes_tree.new()))
      }
    }
    |> hinoto_mist.builder(Some(0), None)
    |> mist.after_start(fn(port, _, _) { process.send(started, port) })
    |> mist.start
  let assert Ok(port) = process.receive(started, 1000)

  assert receive_frame(connect(port, True), 1000) == TextFrame("welcome")
}
