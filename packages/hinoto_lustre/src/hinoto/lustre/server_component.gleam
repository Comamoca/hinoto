//// Hinoto integration for [Lustre server components](https://hexdocs.pm/lustre/lustre/server_component.html).
////
//// A Lustre server component runs on the server and sends DOM patches to a
//// small client runtime in the browser. Lustre does not choose a transport, so
//// this module bridges the component to Hinoto's WebSocket support and renders
//// the HTML document that loads the client runtime.
////
//// The same handler works on every runtime. On the JavaScript target pass it to
//// `upgrade_websocket` in `hinoto/runtime/{node,deno,bun,workers}`, and on Erlang
//// pass it to `app_upgrade_websocket` in `hinoto/runtime/mist`.
////
//// ```gleam
//// import gleam/option.{None}
//// import hinoto/lustre/server_component
////
//// let component = server_component.new(app: counter.app(), with: Nil)
////
//// node.upgrade_websocket(ctx, server_component.websocket_handler(component), None)
//// ```

import gleam/http/response.{type Response}
import gleam/json
import gleam/option.{type Option, None, Some}
import gleam/result
import hinoto/body.{type Body, StringBody}
import hinoto/websocket
import lustre
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/server_component as lustre_server_component

/// A Lustre application ready to run as a server component.
///
/// The application is started once per WebSocket connection, so each client
/// gets its own model. Build it once and share it between your routes.
pub type ServerComponent(message) {
  ServerComponent(start: fn() -> Result(lustre.Runtime(message), lustre.Error))
}

/// A server component connected to one WebSocket.
pub type Session(message) {
  Session(
    runtime: lustre.Runtime(message),
    callback: fn(lustre_server_component.ClientMessage(message)) -> Nil,
  )
}

/// Prepares a Lustre application to be served as a server component.
///
/// Pass the result to `websocket_handler`.
pub fn new(
  app app: lustre.App(arguments, model, message),
  with arguments: arguments,
) -> ServerComponent(message) {
  ServerComponent(start: fn() { lustre.start_server_component(app, arguments) })
}

/// Renders a complete HTML document with the Lustre client runtime inlined.
///
/// The runtime is inlined instead of served from Lustre's `priv` directory so
/// the same code works on runtimes without a filesystem, such as Cloudflare
/// Workers.
pub fn document(
  title title: String,
  body body: List(Element(message)),
) -> String {
  html.html([attribute.lang("en")], [
    html.head([], [
      html.meta([attribute.charset("utf-8")]),
      html.title([], title),
      lustre_server_component.script(),
    ]),
    html.body([], body),
  ])
  |> element.to_document_string
}

/// Renders the element that connects the page to a server component.
///
/// `route` is the path of the WebSocket route that uses `websocket_handler`.
///
/// To set other attributes, use `element` in `lustre/server_component`.
///
/// ```gleam
/// server_component.document(title: "Counter", body: [
///   server_component.element(route: "/ws"),
/// ])
/// ```
pub fn element(route route: String) -> Element(message) {
  lustre_server_component.element([lustre_server_component.route(route)], [])
}

/// Wraps an HTML string in a `200 OK` response with the HTML content type.
pub fn html_response(html: String) -> Response(Body) {
  response.new(200)
  |> response.set_header("content-type", "text/html; charset=utf-8")
  |> response.set_body(StringBody(html))
}

@target(javascript)
/// Returns a WebSocket handler for a server component.
///
/// Pass it to `upgrade_websocket` in a JavaScript runtime module:
///
/// ```gleam
/// node.upgrade_websocket(ctx, server_component.websocket_handler(component), None)
/// ```
pub fn websocket_handler(
  component: ServerComponent(message),
) -> websocket.WebSocketHandler(Option(Session(message)), ctx) {
  websocket.from_sync(sync_websocket_handler(component))
}

@target(erlang)
/// Returns a WebSocket handler for a server component.
///
/// Pass it to `app_upgrade_websocket` in `hinoto/runtime/mist`:
///
/// ```gleam
/// hinoto_mist.app_upgrade_websocket(
///   ctx,
///   server_component.websocket_handler(component),
///   None,
/// )
/// ```
pub fn websocket_handler(
  component: ServerComponent(message),
) -> websocket.SyncWebSocketHandler(Option(Session(message)), ctx) {
  sync_websocket_handler(component)
}

/// Returns a synchronous WebSocket handler for a server component.
///
/// `websocket_handler` already wraps this for each target. Use this directly
/// only when you need the synchronous handler, for example to combine it with
/// `hinoto/websocket.from_sync` yourself.
///
/// The initial state is `None`. The handler starts the component when the
/// connection opens and stops its work when the connection closes.
pub fn sync_websocket_handler(
  component: ServerComponent(message),
) -> websocket.SyncWebSocketHandler(Option(Session(message)), ctx) {
  websocket.sync_handler(
    on_open: fn(socket, _state, _ctx) {
      component.start()
      |> result.map(fn(runtime) {
        let callback = fn(
          client_message: lustre_server_component.ClientMessage(message),
        ) {
          client_message
          |> lustre_server_component.client_message_to_json
          |> json.to_string
          |> websocket.send_text(socket, _)
        }

        lustre.send(
          runtime,
          lustre_server_component.register_callback(callback),
        )

        Some(Session(runtime:, callback:))
      })
      |> result.lazy_unwrap(fn() {
        websocket.close(socket)
        None
      })
    },
    on_message: fn(_socket, state: Option(Session(message)), _ctx, message) {
      case state {
        Some(session) -> {
          handle_message(session, message)
          Some(session)
        }
        None -> None
      }
    },
    on_close: fn(_socket, state: Option(Session(message)), _ctx) {
      case state {
        Some(session) -> close_session(session)
        None -> Nil
      }
      Nil
    },
  )
}

@target(javascript)
fn close_session(session: Session(message)) -> Nil {
  // `lustre.shutdown()` clears the JavaScript runtime's update function, so an
  // effect that dispatches after it throws. Without the callback the runtime
  // has nobody to send patches to, so deregistering is enough.
  lustre.send(
    session.runtime,
    lustre_server_component.deregister_callback(session.callback),
  )
}

@target(erlang)
/// A process id, as given by the Erlang FFI below.
///
type Pid

@target(erlang)
/// A reference that identifies one close.
///
type Ref

@target(erlang)
@external(erlang, "server_component_ffi", "current_pid")
fn current_pid() -> Pid

@target(erlang)
@external(erlang, "server_component_ffi", "new_ref")
fn new_ref() -> Ref

@target(erlang)
@external(erlang, "server_component_ffi", "notify")
fn notify(pid: Pid, ref: Ref) -> Nil

@target(erlang)
@external(erlang, "server_component_ffi", "await_notify")
fn await_notify(ref: Ref, timeout: Int) -> Nil

@target(erlang)
fn close_session(session: Session(message)) -> Nil {
  let pid = current_pid()
  let ref = new_ref()
  lustre.send(
    session.runtime,
    lustre_server_component.deregister_callback(session.callback),
  )
  // The runtime queues its `on_disconnect` update while it handles the
  // deregistration. Registering another callback is handled after that, so
  // when the ack arrives the update is already in the runtime's mailbox and
  // the shutdown sent next lands behind it.
  lustre.send(
    session.runtime,
    lustre_server_component.register_callback(fn(_) { notify(pid, ref) }),
  )
  await_notify(ref, 100)
  lustre.send(session.runtime, lustre.shutdown())
}

/// Forwards a message from the client runtime to the Lustre component.
fn handle_message(
  session: Session(message),
  message: websocket.WebSocketMessage,
) -> Nil {
  case message {
    websocket.Text(text) ->
      json.parse(text, lustre_server_component.runtime_message_decoder())
      |> result.map(fn(runtime_message) {
        lustre.send(session.runtime, runtime_message)
      })
      |> result.unwrap(Nil)
    _ -> Nil
  }
}
