//// Property tests for the WebSocket bridge and the HTML helpers.

@target(javascript)
import gleam/int
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hinoto/body.{StringBody}
import hinoto/lustre/server_component
@target(javascript)
import hinoto/websocket
import lustre/server_component as lustre_server_component
import metamon
import metamon/generator.{type Generator}
@target(javascript)
import support/counter
@target(javascript)
import support/fake_socket

fn any_text() -> Generator(String) {
  generator.string(
    of: generator.Unicode,
    length: generator.range(from: 0, to: 100),
  )
}

/// Any route gives the same element as Lustre's own `element` and `route`.
pub fn element_matches_lustre_for_any_route_test() {
  use route <- metamon.forall(any_text())
  server_component.element(route:)
  |> should.equal(
    lustre_server_component.element([lustre_server_component.route(route)], []),
  )
}

/// A title cannot add markup to the page, and the browser shows it unchanged.
pub fn document_escapes_any_title_test() {
  let markup =
    generator.string_from(
      characters: generator.element_of([
        "<", ">", "&", "\"", "'", "/", "a", ";", " ", "日",
      ]),
      length: generator.range(from: 0, to: 30),
    )
  use title <- metamon.forall(markup)
  let html = server_component.document(title:, body: [])
  let assert Ok(#(_, rest)) = string.split_once(html, "<title>")
  let assert Ok(#(escaped, _)) = string.split_once(rest, "</title>")

  string.contains(escaped, "<") |> should.be_false
  unescape(escaped) |> should.equal(title)
}

fn unescape(html: String) -> String {
  html
  |> string.replace("&lt;", "<")
  |> string.replace("&gt;", ">")
  |> string.replace("&quot;", "\"")
  |> string.replace("&#39;", "'")
  |> string.replace("&amp;", "&")
}

/// The response body is the given HTML, unchanged.
pub fn html_response_keeps_any_html_test() {
  use html <- metamon.forall(any_text())
  server_component.html_response(html).body |> should.equal(StringBody(html))
}

@target(javascript)
/// Two connections to one component count their own clicks, in any order.
pub fn connections_do_not_share_state_test() {
  let clicks =
    generator.list_of(
      generator.bool(),
      length: generator.range(from: 0, to: 20),
    )
  use clicks <- metamon.forall(clicks)
  let component = server_component.new(app: counter.app(), with: Nil)
  let handler = server_component.sync_websocket_handler(component)
  let first = fake_socket.new()
  let second = fake_socket.new()
  let first_state = handler.on_open(websocket.wrap(first), None, Nil)
  let second_state = handler.on_open(websocket.wrap(second), None, Nil)

  list.each(clicks, fn(is_first) {
    let #(raw, state) = case is_first {
      True -> #(first, first_state)
      False -> #(second, second_state)
    }
    let click = websocket.Text(counter.click_event())
    handler.on_message(websocket.wrap(raw), state, Nil, click)
  })

  let first_clicks = list.count(clicks, fn(is_first) { is_first })
  should_have_counted(fake_socket.sent(first), first_clicks)
  should_have_counted(
    fake_socket.sent(second),
    list.length(clicks) - first_clicks,
  )
}

@target(javascript)
/// Checks that the frames are the mount and then one patch per click.
fn should_have_counted(frames: List(String), clicks: Int) -> Nil {
  let assert [_mount, ..patches] = frames
  patches |> list.length |> should.equal(clicks)
  list.index_map(patches, fn(patch, index) {
    let content = "\"content\":\"" <> int.to_string(index + 1) <> "\""
    string.contains(patch, content) |> should.be_true
  })
  Nil
}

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
