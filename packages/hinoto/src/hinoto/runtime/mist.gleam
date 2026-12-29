////
//// Runtime module for Mist (Erlang HTTP server)
////
//// This module provides utilities for running Hinoto applications with the Mist
//// HTTP server on the Erlang runtime. It handles conversion between Hinoto's
//// Request/Response types and Mist's Connection/ResponseData types.
////

@target(erlang)
import gleam/bytes_tree
@target(erlang)
import gleam/erlang/process
@target(erlang)
import gleam/http/request.{type Request}
@target(erlang)
import gleam/http/response.{type Response}
@target(erlang)
import gleam/io
@target(erlang)
import gleam/option.{type Option}
@target(erlang)
import hinoto.{type Hinoto, Hinoto}
@target(erlang)
import hinoto/body.{
  type Body, BitArrayBody, EmptyBody, RequestBody, StringBody, WebSocketBody,
}
@target(erlang)
import hinoto/websocket.{type SyncWebSocketHandler, Binary, Text}
@target(erlang)
import mist.{type Connection, type ResponseData}

/// Default hostname used when none is specified
const default_hostname = "0.0.0.0"

/// Default port used when none is specified
const default_port = 3000

@target(erlang)
/// The core Hinoto type for Mist runtime (Erlang target only).
///
/// This type encapsulates an HTTP request-response cycle specifically for
/// the Mist HTTP server on the Erlang runtime. It uses Mist's Connection type
/// as the body type.
///
/// ## Fields
/// - `request`: The incoming HTTP request with Connection body
/// - `response`: The HTTP response with Connection body
/// - `context`: The context data (environment, execution context, etc.)
///
/// ## Type Parameters
/// - `context`: The type of context data
///
/// ## Example
/// ```gleam
/// import hinoto/runtime/mist.{type HinotoMist}
/// import gleam/http/response
///
/// pub fn my_handler(hinoto: HinotoMist(Nil)) -> HinotoMist(Nil) {
///   let new_response = response.new(200)
///     |> response.set_body("Hello from Mist!")
///
///   HinotoMist(
///     request: hinoto.request,
///     response: new_response,
///     context: hinoto.context
///   )
/// }
/// ```
pub type HinotoMist(context) {
  HinotoMist(
    request: Request(Connection),
    response: Response(Connection),
    context: context,
  )
}

@target(erlang)
/// Converts a Hinoto Response(String) to a Mist Response(ResponseData)
///
/// This function converts a string-based response to Mist's ResponseData format,
/// wrapping the body in Bytes for transmission.
///
/// ## Parameters
/// - `hinoto_response`: The response from a Hinoto handler
///
/// ## Returns
/// A Response(ResponseData) that Mist can send to the client
fn convert_response(
  hinoto_response: Response(String),
) -> Response(ResponseData) {
  let body_data =
    hinoto_response.body
    |> bytes_tree.from_string
    |> mist.Bytes

  hinoto_response
  |> response.set_body(body_data)
}

@target(erlang)
/// Creates a Mist handler from a Hinoto-style handler function
///
/// This function takes a handler that works with Request(Connection) and Response(String)
/// and converts it to a Mist-compatible handler that works with Response(ResponseData).
///
/// ## Parameters
/// - `hinoto_handler`: A function that takes Request(Connection) and returns Response(String)
///
/// ## Returns
/// A Mist-compatible handler function
///
/// ## Example
/// ```gleam
/// let my_handler = fn(req: Request(Connection)) {
///   response.new(200)
///   |> response.set_body("Hello from Hinoto!")
/// }
///
/// let mist_handler = mist.handler(my_handler)
/// ```
pub fn handler(
  hinoto_handler: fn(Request(Connection)) -> Response(String),
) -> fn(Request(Connection)) -> Response(ResponseData) {
  fn(mist_request: Request(Connection)) {
    let hinoto_response = hinoto_handler(mist_request)
    convert_response(hinoto_response)
  }
}

@target(erlang)
/// Starts an HTTP server using Mist
///
/// This function provides a convenient interface to start a Mist HTTP server
/// with a Hinoto-style handler. It handles the conversion between Hinoto and
/// Mist types automatically.
///
/// ## Parameters
/// - `hinoto_handler`: A function that takes Request(Connection) and returns Response(String)
/// - `port`: Optional port number to listen on (defaults to 3000)
/// - `hostname`: Optional hostname to bind to (defaults to "0.0.0.0")
///
/// ## Returns
/// Result indicating success or failure
///
/// ## Example
/// ```gleam
/// import hinoto/runtime/mist
/// import gleam/option.{Some, None}
/// import mist.{type Connection}
///
/// let my_handler = fn(req: Request(Connection)) {
///   response.new(200)
///   |> response.set_body("Hello!")
/// }
///
/// // Start server with default settings
/// mist.start_server(my_handler, None, None)
///
/// // Start server on specific port
/// mist.start_server(my_handler, Some(8080), None)
/// ```
pub fn start_server(
  mist_handler: fn(Request(Connection)) -> Response(ResponseData),
  port: option.Option(Int),
  hostname: option.Option(String),
) {
  let assert Ok(_) = builder(mist_handler, port, hostname) |> mist.start

  process.sleep_forever()
}

@target(erlang)
/// Prepares a Mist server without starting it
///
/// Use this instead of `start_server` to handle a start failure with
/// `mist.start`, to put the server in a supervision tree with
/// `mist.supervised`, or to set options such as `mist.with_tls` and
/// `mist.with_ipv6`.
///
/// ## Example
/// ```gleam
/// hinoto_mist.app_handler(app)
/// |> hinoto_mist.builder(Some(8080), None)
/// |> mist.with_ipv6
/// |> mist.supervised
/// ```
pub fn builder(
  mist_handler: fn(Request(Connection)) -> Response(ResponseData),
  port: Option(Int),
  hostname: Option(String),
) -> mist.Builder(Connection, ResponseData) {
  mist_handler
  |> mist.new
  |> mist.port(option.unwrap(port, default_port))
  |> mist.bind(option.unwrap(hostname, default_hostname))
}

@target(erlang)
/// Creates a Mist handler from a handler that works with `Hinoto` and `Body`
///
/// This has the same shape as `handler` in the JavaScript runtimes, without the
/// promises. Read the request with `body.read_text`, `body.read_bits` or
/// `body.read_json`, and use `app_upgrade_websocket` for WebSockets.
///
/// ## Example
/// ```gleam
/// hinoto_mist.app_handler(fn(ctx) {
///   use _req <- hinoto.handle(ctx)
///   response.new(200)
///   |> response.set_body(StringBody("Hello from Mist!"))
/// })
/// |> hinoto_mist.start_server(None, None)
/// ```
pub fn app_handler(
  app: fn(Hinoto(Nil, Body)) -> Hinoto(Nil, Body),
) -> fn(Request(Connection)) -> Response(ResponseData) {
  fn(req: Request(Connection)) {
    let ctx =
      app(Hinoto(
        request: request.set_body(req, body.from_mist_request(req)),
        response: body.default_response_body(),
        context: Nil,
      ))
    response.map(ctx.response, to_response_data)
  }
}

@target(erlang)
/// Turns a Mist response into one that an `app_handler` can return
///
/// This is how to send files (`mist.send_file`), chunked responses
/// (`mist.chunked`) and server-sent events (`mist.server_sent_events`). Get
/// the Mist request that those need from `to_mist_request`.
pub fn from_mist_response(res: Response(ResponseData)) -> Response(Body) {
  response.map(res, fn(data) { WebSocketBody(from_response_data(data)) })
}

@target(erlang)
/// Returns the Mist request behind a request passed to an `app_handler`
///
/// Returns an error if the body was replaced.
pub fn to_mist_request(req: Request(Body)) -> Result(Request(Connection), Nil) {
  case req.body {
    RequestBody(original) ->
      Ok(request.set_body(req, body.to_mist_request(original).body))
    _ -> Error(Nil)
  }
}

@target(erlang)
fn to_response_data(body: Body) -> ResponseData {
  case body {
    StringBody(text) -> mist.Bytes(bytes_tree.from_string(text))
    BitArrayBody(bits) -> mist.Bytes(bytes_tree.from_bit_array(bits))
    EmptyBody -> mist.Bytes(bytes_tree.new())
    WebSocketBody(data) -> coerce_response_data(data)
    // The rest wrap JavaScript objects, which do not exist on Erlang, except
    // for `RequestBody`.
    _ -> {
      io.println_error(
        "This body cannot be sent as a response. Sending nothing.",
      )
      mist.Bytes(bytes_tree.new())
    }
  }
}

// `JsResponse` is an opaque stand-in for the runtime's response. Only
// `from_mist_response` creates one on Erlang, so these casts always match.
@target(erlang)
@external(erlang, "hinoto_body_ffi", "identity")
fn from_response_data(data: ResponseData) -> hinoto.JsResponse

@target(erlang)
@external(erlang, "hinoto_body_ffi", "identity")
fn coerce_response_data(data: hinoto.JsResponse) -> ResponseData

@target(erlang)
/// Upgrades the current request to a WebSocket inside an `app_handler`
///
/// This has the same shape as `upgrade_websocket` in the JavaScript runtimes,
/// but takes a `SyncWebSocketHandler`.
pub fn app_upgrade_websocket(
  hinoto: Hinoto(context, Body),
  handler: SyncWebSocketHandler(state, context),
  initial_state: state,
) -> Hinoto(context, Body) {
  let assert Ok(req) = to_mist_request(hinoto.request)
    as "Mist request body must be RequestBody"

  do_upgrade_websocket(req, handler, initial_state, hinoto.context)
  |> from_mist_response
  |> hinoto.set_response(hinoto, _)
}

@target(erlang)
/// Upgrades the current request to a WebSocket using Mist.
///
/// Mist uses synchronous callbacks, so this function takes a
/// `SyncWebSocketHandler` instead of the promise-based `WebSocketHandler`.
pub fn upgrade_websocket(
  req: Request(Connection),
  handler: SyncWebSocketHandler(state, Nil),
  initial_state: state,
) -> Response(ResponseData) {
  do_upgrade_websocket(req, handler, initial_state, Nil)
}

@target(erlang)
fn do_upgrade_websocket(
  req: Request(Connection),
  handler: SyncWebSocketHandler(state, context),
  initial_state: state,
  context: context,
) -> Response(ResponseData) {
  mist.websocket(
    request: req,
    on_init: fn(connection) {
      let commands = process.new_subject()
      let socket = websocket.from_mist(connection, commands)
      let state = handler.on_open(socket, initial_state, context)
      let selector = process.new_selector() |> process.select(commands)
      #(#(socket, state), option.Some(selector))
    },
    on_close: fn(state) {
      let #(socket, state) = state
      websocket.mark_closed()
      handler.on_close(socket, state, context)
    },
    handler: fn(state, message, _connection) {
      let #(socket, user_state) = state
      let on_message = fn(message) {
        let user_state =
          handler.on_message(socket, user_state, context, message)
        mist.continue(#(socket, user_state))
      }
      case message {
        mist.Text(text) -> on_message(Text(text))
        mist.Binary(bits) -> on_message(Binary(bits))
        mist.Custom(command) ->
          case websocket.run_command(socket, command) {
            True -> mist.continue(state)
            False -> mist.stop()
          }
        // Mist calls `on_close` after this.
        mist.Closed | mist.Shutdown -> mist.stop()
      }
    },
  )
}
