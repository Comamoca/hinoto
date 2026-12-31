//// Tests for the WebSocket upgrade of the Cloudflare Workers and Deno runtimes,
//// with a fake socket in place of the one the platform provides.

@target(javascript)
import gleam/http/request
@target(javascript)
import gleam/int
@target(javascript)
import gleam/javascript/promise.{type Promise}
@target(javascript)
import hinoto.{type Hinoto, type JsRequest, Hinoto}
@target(javascript)
import hinoto/body.{type Body, RequestBody}
@target(javascript)
import hinoto/runtime/deno
@target(javascript)
import hinoto/runtime/workers.{type WorkersContext}
@target(javascript)
import hinoto/websocket.{type WebSocketHandler}

@target(javascript)
@external(javascript, "../../support/js_ffi.mjs", "runWorkersWebSocket")
fn run_workers(
  upgrade: fn(JsRequest, WorkersContext) -> a,
  messages: List(String),
  endings: List(String),
) -> Promise(List(String))

@target(javascript)
@external(javascript, "../../support/js_ffi.mjs", "runDenoWebSocket")
fn run_deno(
  upgrade: fn(JsRequest) -> a,
  messages: List(String),
  endings: List(String),
) -> Promise(List(String))

@target(javascript)
/// Sends back its state, which starts at 10 and grows with every callback.
fn counting_handler() -> WebSocketHandler(Int, context) {
  websocket.sync_handler(
    on_open: fn(socket, state, _ctx) {
      websocket.send_text(socket, "open")
      state + 1
    },
    on_message: fn(socket, state, _ctx, _message) {
      websocket.send_text(socket, int.to_string(state))
      state + 1
    },
    on_close: fn(socket, state, _ctx) {
      websocket.send_text(socket, "closing " <> int.to_string(state))
    },
  )
  |> websocket.from_sync
}

@target(javascript)
fn context(js_request: JsRequest, context: context) -> Hinoto(context, Body) {
  Hinoto(
    request: request.new() |> request.set_body(RequestBody(js_request)),
    response: body.default_response_body(),
    context:,
  )
}

@target(javascript)
fn workers(endings: List(String)) -> Promise(List(String)) {
  run_workers(
    fn(js_request, ctx) {
      context(js_request, ctx)
      |> workers.upgrade_websocket(counting_handler(), 10)
    },
    ["a", "b"],
    endings,
  )
}

@target(javascript)
fn deno(endings: List(String)) -> Promise(List(String)) {
  run_deno(
    fn(js_request) {
      context(js_request, Nil)
      |> deno.upgrade_websocket(counting_handler(), 10)
    },
    ["a", "b"],
    endings,
  )
}

@target(javascript)
pub fn workers_shares_state_and_answers_the_close_test() {
  use sent <- promise.map(workers(["close"]))
  assert sent == ["open", "11", "12", "closing 13", "<close>"]
}

@target(javascript)
/// Workers emits "error" after "close" when the client disconnects at once.
pub fn workers_runs_on_close_once_when_an_error_follows_test() {
  use sent <- promise.map(workers(["close", "error"]))
  assert sent == ["open", "11", "12", "closing 13", "<close>"]
}

@target(javascript)
pub fn workers_runs_on_close_after_an_error_alone_test() {
  use sent <- promise.map(workers(["error"]))
  assert sent == ["open", "11", "12", "closing 13", "<close>"]
}

@target(javascript)
/// Deno emits "close" after every "error".
pub fn deno_runs_on_close_once_after_an_error_test() {
  use sent <- promise.map(deno(["error", "close"]))
  assert sent == ["open", "11", "12", "closing 13"]
}

@target(javascript)
pub fn deno_runs_on_close_after_a_close_test() {
  use sent <- promise.map(deno(["close"]))
  assert sent == ["open", "11", "12", "closing 13"]
}
