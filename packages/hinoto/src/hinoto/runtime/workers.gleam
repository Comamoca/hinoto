@target(javascript)
/// Cloudflare Workers runtime support for Hinoto
///
/// This module provides types and functions specific to Cloudflare Workers runtime.
import gleam/http/request.{type Request}

@target(javascript)
import gleam/http/response.{type Response}

@target(javascript)
import gleam/javascript/promise.{type Promise, await as promise_await}

@target(javascript)
import hinoto.{type Hinoto, type JsRequest, type JsResponse}

@target(javascript)
import hinoto/body.{type Body, RequestBody, WebSocketBody}

@target(javascript)
import hinoto/websocket.{type WebSocketHandler}

@target(javascript)
/// The `env` object Cloudflare Workers passes to the fetch handler.
///
/// It holds the bindings, variables and secrets configured for the Worker.
pub type Env

@target(javascript)
/// The `ctx` object Cloudflare Workers passes to the fetch handler.
pub type ExecutionContext

@target(javascript)
/// The context of a Hinoto instance on Cloudflare Workers.
pub type WorkersContext {
  WorkersContext(
    /// Bindings, variables and secrets
    env: Env,
    /// Execution context of the current request
    execution: ExecutionContext,
  )
}

@target(javascript)
/// Converts a Cloudflare Workers request to a Gleam HTTP request
///
/// The request body is wrapped in a `Body` type with lazy evaluation.
/// Use `body.read_text()`, `body.read_json()`, etc. to read the body content.
@external(javascript, "./ffi.workers.mjs", "toGleamRequest")
pub fn to_gleam_request(req: JsRequest) -> Request(Body)

@target(javascript)
/// Converts a Gleam HTTP response to a Cloudflare Workers response
/// Note: Returns JsResponse directly for better performance (no unnecessary Promise wrapping)
@external(javascript, "./ffi.workers.mjs", "toWorkersResponse")
pub fn to_workers_response(resp: Response(Body)) -> JsResponse

@target(javascript)
/// Creates a fetch handler for Cloudflare Workers
///
/// This function wraps your application handler to work with Cloudflare Workers'
/// fetch event handler interface using Promise-based async operations.
///
/// **Important**: In JavaScript targets, the `hinoto.handle` function returns a
/// `Promise(Hinoto)`, so you must use `promise.await` to handle the result.
///
/// ## Parameters
/// - `handler`: Your application handler that processes Hinoto instances and
///   returns a Promise of the updated instance
///
/// ## Returns
/// A Promise-based function that takes the same arguments as the Cloudflare
/// Workers fetch handler. Call it from the entry point with all three:
///
/// ```js
/// const handler = main();
///
/// export default {
///   async fetch(req, env, ctx) {
///     return await handler(req, env, ctx);
///   },
/// };
/// ```
///
/// `env` and `ctx` are available as `hinoto.context.env` and
/// `hinoto.context.execution`.
///
/// ## Example (Promise-based handler)
/// ```gleam
/// import hinoto
/// import hinoto/runtime/workers
/// import gleam/http/response
/// import gleam/javascript/promise
///
/// pub fn main() {
///   workers.serve(fn(hinoto) {
///     use updated_hinoto <- promise.await(
///       hinoto
///       |> hinoto.handle(fn(_req) {
///         promise.resolve(
///           response.new(200)
///           |> response.set_body("Hello from Cloudflare Workers!")
///         )
///       })
///     )
///     promise.resolve(updated_hinoto)
///   })
/// }
/// ```
pub fn serve(
  handler: fn(Hinoto(WorkersContext, Body)) ->
    Promise(Hinoto(WorkersContext, Body)),
) -> fn(JsRequest, Env, ExecutionContext) -> Promise(JsResponse) {
  fn(req: JsRequest, env: Env, execution: ExecutionContext) {
    // Optimization: No await needed - to_gleam_request is synchronous now
    let gleam_request = to_gleam_request(req)

    let hinoto =
      hinoto.Hinoto(
        request: gleam_request,
        response: body.default_response_body(),
        context: WorkersContext(env:, execution:),
      )

    use updated_hinoto <- promise.await(handler(hinoto))
    // Optimization: Wrap in promise.resolve only when needed for return type
    promise.resolve(to_workers_response(updated_hinoto.response))
  }
}

@target(javascript)
@external(javascript, "./ffi.workers.mjs", "upgradeWebSocket")
fn do_upgrade_websocket(
  req: JsRequest,
  handler: WebSocketHandler(state, WorkersContext),
  initial_state: state,
  ctx: WorkersContext,
) -> JsResponse

@target(javascript)
/// Upgrades the current request to a WebSocket in Cloudflare Workers.
///
/// The response body is set to `WebSocketBody`, which `to_workers_response`
/// returns directly as the 101 Switching Protocols response required by
/// Cloudflare Workers.
pub fn upgrade_websocket(
  hinoto: Hinoto(WorkersContext, Body),
  handler: WebSocketHandler(state, WorkersContext),
  initial_state: state,
) -> Promise(Hinoto(WorkersContext, Body)) {
  let req = case hinoto.request.body {
    RequestBody(req) -> req
    // nolint: avoid_panic -- invariant: the runtime always supplies RequestBody
    _ -> panic as "Workers request body must be RequestBody"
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
