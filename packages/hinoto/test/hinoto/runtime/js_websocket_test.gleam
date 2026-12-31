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
  wait: Int,
) -> Promise(List(String))

@target(javascript)
@external(javascript, "../../support/js_ffi.mjs", "runDenoWebSocket")
fn run_deno(
  upgrade: fn(JsRequest) -> a,
  messages: List(String),
  endings: List(String),
  wait: Int,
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
@external(javascript, "../../support/js_ffi.mjs", "delay")
fn delay(ms: Int) -> Promise(Nil)

@target(javascript)
/// Answers after a pause, so that messages arrive while `on_open` is pending.
fn slow_open_handler() -> WebSocketHandler(Int, context) {
  websocket.handler(
    on_open: fn(socket, state, _ctx) {
      websocket.send_text(socket, "open")
      use _ <- promise.await(delay(50))
      promise.resolve(state + 1)
    },
    on_message: fn(socket, state, _ctx, _message) {
      websocket.send_text(socket, int.to_string(state))
      promise.resolve(state + 1)
    },
    on_close: fn(socket, state, _ctx) {
      websocket.send_text(socket, "closing " <> int.to_string(state))
      promise.resolve(Nil)
    },
  )
}

@target(javascript)
/// Throws inside `on_open`, which `from_sync` does synchronously.
fn throwing_open_handler() -> WebSocketHandler(Int, context) {
  websocket.sync_handler(
    on_open: fn(_, _, _) { panic as "on_open failed" },
    on_message: fn(socket, state, _ctx, _message) {
      websocket.send_text(socket, int.to_string(state))
      state + 1
    },
    on_close: fn(socket, state, _ctx) {
      websocket.send_text(socket, "closing " <> int.to_string(state))
      Nil
    },
  )
  |> websocket.from_sync
}

@target(javascript)
/// Throws inside `on_close`, which `from_sync` does synchronously.
fn throwing_close_handler() -> WebSocketHandler(Int, context) {
  websocket.sync_handler(
    on_open: fn(socket, state, _ctx) {
      websocket.send_text(socket, "open")
      state + 1
    },
    on_message: fn(socket, state, _ctx, _message) {
      websocket.send_text(socket, int.to_string(state))
      state + 1
    },
    on_close: fn(_, _, _) { panic as "on_close failed" },
  )
  |> websocket.from_sync
}

@target(javascript)
fn workers_sends(
  handler: WebSocketHandler(Int, WorkersContext),
  endings: List(String),
  wait: Int,
) -> Promise(List(String)) {
  run_workers(
    fn(js_request, ctx) {
      context(js_request, ctx)
      |> workers.upgrade_websocket(handler, 10)
    },
    ["a", "b"],
    endings,
    wait,
  )
}

@target(javascript)
fn workers(endings: List(String)) -> Promise(List(String)) {
  workers_sends(counting_handler(), endings, 0)
}

@target(javascript)
fn deno_sends(
  handler: WebSocketHandler(Int, Nil),
  endings: List(String),
  wait: Int,
) -> Promise(List(String)) {
  run_deno(
    fn(js_request) {
      context(js_request, Nil)
      |> deno.upgrade_websocket(handler, 10)
    },
    ["a", "b"],
    endings,
    wait,
  )
}

@target(javascript)
fn deno(endings: List(String)) -> Promise(List(String)) {
  deno_sends(counting_handler(), endings, 0)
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

@target(javascript)
/// Messages wait for an `on_open` that has not finished yet.
pub fn workers_waits_for_a_pending_on_open_before_messages_test() {
  use sent <- promise.map(workers_sends(slow_open_handler(), ["close"], 80))
  assert sent == ["open", "11", "12", "closing 13", "<close>"]
}

@target(javascript)
pub fn deno_waits_for_a_pending_on_open_before_messages_test() {
  use sent <- promise.map(deno_sends(slow_open_handler(), ["close"], 80))
  assert sent == ["open", "11", "12", "closing 13"]
}

@target(javascript)
/// A throw in `on_open` is reported like a rejected promise, and the
/// connection keeps working.
pub fn workers_catches_a_throw_in_on_open_test() {
  use sent <- promise.map(workers_sends(throwing_open_handler(), ["close"], 0))
  assert sent == ["10", "11", "closing 12", "<close>"]
}

@target(javascript)
pub fn deno_catches_a_throw_in_on_open_test() {
  use sent <- promise.map(deno_sends(throwing_open_handler(), ["close"], 0))
  assert sent == ["10", "11", "closing 12"]
}

@target(javascript)
/// Workers answers the close handshake even when `on_close` throws.
pub fn workers_closes_when_on_close_throws_test() {
  use sent <- promise.map(workers_sends(throwing_close_handler(), ["close"], 0))
  assert sent == ["open", "11", "12", "<close>"]
}

@target(javascript)
pub fn deno_ignores_a_throw_in_on_close_test() {
  use sent <- promise.map(deno_sends(throwing_close_handler(), ["close"], 0))
  assert sent == ["open", "11", "12"]
}
