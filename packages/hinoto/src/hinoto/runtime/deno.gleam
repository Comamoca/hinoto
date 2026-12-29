////
//// Runtime module for Deno
////
//// This module provides utilities for running Hinoto applications in the Deno runtime.
//// It handles the setup and configuration of HTTP servers specifically for Deno.
////

@target(javascript)
import gleam/http/request.{type Request}

@target(javascript)
import gleam/http/response.{type Response}

@target(javascript)
import gleam/javascript/promise.{type Promise, await as promise_await}

@target(javascript)
import gleam/option.{type Option, None, Some}

@target(javascript)
import hinoto.{type Hinoto, type JsRequest, type JsResponse}

@target(javascript)
import hinoto/body.{RequestBody, WebSocketBody}

@target(javascript)
import hinoto/websocket.{type WebSocketHandler}

@target(javascript)
/// Default hostname used when none is specified
const default_hostname = "0.0.0.0"

@target(javascript)
/// Default port used when none is specified
const default_port = 3000

@target(javascript)
/// Converts a Deno request to a Gleam HTTP request
///
/// The request body is wrapped in a `Body` type with lazy evaluation.
/// Use `body.read_text()`, `body.read_json()`, etc. to read the body content.
@external(javascript, "./ffi.deno.mjs", "toGleamRequest")
pub fn to_gleam_request(req: JsRequest) -> Promise(Request(body.Body))

@target(javascript)
/// Converts a Gleam HTTP Response to a Deno response
/// Note: Returns JsResponse directly for better performance (no unnecessary Promise wrapping)
@external(javascript, "./ffi.deno.mjs", "toDenoResponse")
pub fn to_deno_response(resp: Response(body.Body)) -> JsResponse

@target(javascript)
/// External FFI function that interfaces with Deno's HTTP server
@external(javascript, "./ffi.deno.mjs", "serve")
fn deno_serve(
  fetch: fn(JsRequest) -> Promise(JsResponse),
  port: Int,
  hostname: String,
) -> Nil

@target(javascript)
/// Creates a handler for Deno server with Hinoto
///
/// This function wraps your application handler to work with Deno's HTTP server.
/// The handler uses Promise-based async operations for handling requests.
///
/// **Important**: In JavaScript targets, the `hinoto.handle` function returns a
/// `Promise(Hinoto)`, so you must use `promise.await` to handle the result.
///
/// ## Parameters
/// - `app_handler`: Your application handler that processes Hinoto instances and
///   returns a Promise of the updated instance
///
/// ## Returns
/// A Promise-based function that can be used with `serve`
///
/// ## Example (Promise-based handler)
/// ```gleam
/// import hinoto
/// import hinoto/runtime/deno
/// import gleam/http/response
/// import gleam/javascript/promise
///
/// pub fn main() {
///   let handler = deno.handler(fn(hinoto_instance) {
///     use updated_hinoto <- promise.await(
///       hinoto_instance
///       |> hinoto.handle(fn(_req) {
///         promise.resolve(
///           response.new(200)
///           |> response.set_body("Hello from Deno!")
///         )
///       })
///     )
///     promise.resolve(updated_hinoto)
///   })
///   deno.start_server(handler, None, None)
/// }
/// ```
pub fn handler(
  app_handler: fn(Hinoto(Nil, body.Body)) -> Promise(Hinoto(Nil, body.Body)),
) -> fn(JsRequest) -> Promise(JsResponse) {
  fn(req: JsRequest) {
    use gleam_request <- promise.await(to_gleam_request(req))

    let hinoto_instance =
      hinoto.Hinoto(
        request: gleam_request,
        response: body.default_response_body(),
        context: Nil,
      )

    use updated_hinoto <- promise.await(app_handler(hinoto_instance))
    // Optimization: Wrap in promise.resolve only when needed for return type
    promise.resolve(to_deno_response(updated_hinoto.response))
  }
}

@target(javascript)
@external(javascript, "./ffi.deno.mjs", "upgradeWebSocket")
fn do_upgrade_websocket(
  req: JsRequest,
  handler: WebSocketHandler(state, Nil),
  initial_state: state,
  ctx: Nil,
) -> JsResponse

@target(javascript)
/// Upgrades the current request to a WebSocket in Deno.
///
/// The raw request is taken from `hinoto.request`, which carries it as
/// `RequestBody`, so the handler does not need to thread it through.
pub fn upgrade_websocket(
  hinoto: Hinoto(Nil, body.Body),
  handler: WebSocketHandler(state, Nil),
  initial_state: state,
) -> Promise(Hinoto(Nil, body.Body)) {
  let req = case hinoto.request.body {
    RequestBody(req) -> req
    // nolint: avoid_panic -- invariant: the runtime always supplies RequestBody
    _ -> panic as "Deno request body must be RequestBody"
  }

  let js_response =
    do_upgrade_websocket(req, handler, initial_state, hinoto.context)

  promise.resolve(hinoto.Hinoto(
    request: hinoto.request |> request.set_body(body.EmptyBody),
    response: response.new(101)
      |> response.set_body(WebSocketBody(js_response)),
    context: hinoto.context,
  ))
}

@target(javascript)
/// Starts an HTTP server using Deno's runtime (with handler function)
///
/// This function provides a convenient interface to start a server with optional
/// port and hostname configuration. If values are not provided, defaults will be used.
///
/// ## Parameters
///
/// - `fetch`: A function that handles incoming HTTP requests and returns a Promise of JsResponse
/// - `port`: Optional port number to listen on (defaults to 3000)
/// - `hostname`: Optional hostname to bind to (defaults to "0.0.0.0")
///
/// ## Example
///
/// ```gleam
/// import hinoto/runtime/deno
/// import gleam/option.{None}
///
/// let my_handler = deno.handler(fn(hinoto_instance) {
///   // ... your handler logic
/// })
/// deno.start_server(my_handler, None, None)
/// ```
pub fn start_server(
  fetch: fn(JsRequest) -> Promise(JsResponse),
  port: Option(Int),
  hostname: Option(String),
) {
  case port, hostname {
    Some(port), Some(hostname) -> deno_serve(fetch, port, hostname)
    Some(port), None -> deno_serve(fetch, port, default_hostname)
    None, Some(hostname) -> deno_serve(fetch, default_port, hostname)
    None, None -> deno_serve(fetch, default_port, default_hostname)
  }
}

@target(javascript)
/// Starts an HTTP server using Deno's runtime (low-level)
///
/// This is a low-level function that takes a raw JsRequest handler.
/// For most use cases, prefer using `handler` and `start_server` instead.
///
/// ## Parameters
///
/// - `fetch`: A Promise-based function that handles incoming HTTP requests
/// - `port`: Optional port number to listen on (defaults to 3000)
/// - `hostname`: Optional hostname to bind to (defaults to "0.0.0.0")
///
/// ## Example (Promise-based handler)
///
/// ```gleam
/// import hinoto
/// import hinoto/runtime/deno
/// import gleam/http/response
/// import gleam/javascript/promise
/// import gleam/option.{None}
///
/// pub fn main() {
///   let fetch_handler = fn(req) {
///     promise.resolve(
///       response.new(200)
///       |> response.set_body("Hello from Deno!")
///     )
///   }
///
///   deno.serve(fetch_handler, None, None)
/// }
/// ```
///
pub fn serve(
  fetch: fn(JsRequest) -> Promise(JsResponse),
  port: Option(Int),
  hostname: Option(String),
) {
  start_server(fetch, port, hostname)
}
