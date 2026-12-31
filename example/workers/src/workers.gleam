import gleam/http
import gleam/http/request
import gleam/http/response.{type Response}
import gleam/javascript/promise.{type Promise}
import gleam/option.{None, Some}
import gleam/string
import hinoto.{type Hinoto}
import hinoto/body.{type Body}
import hinoto/runtime/workers.{type Env, type WorkersContext}
import hinoto/websocket.{type WebSocketHandler, Text}
import hinoto/workers/durable_object
import hinoto/workers/kv
import hinoto/workers/r2

pub fn main() {
  workers.serve(fn(hinoto: Hinoto(WorkersContext, Body)) -> Promise(
    Hinoto(WorkersContext, Body),
  ) {
    case request.path_segments(hinoto.request) {
      ["ws"] -> workers.upgrade_websocket(hinoto, ws_handler(), Nil)
      ["do"] -> forward_to_durable_object(hinoto)
      _ -> {
        let env = hinoto.context.env
        use hinoto <- promise.await(
          hinoto
          |> hinoto.handle(handler(env)),
        )
        promise.resolve(hinoto)
      }
    }
  })
}

fn forward_to_durable_object(
  hinoto: Hinoto(WorkersContext, Body),
) -> Promise(Hinoto(WorkersContext, Body)) {
  let js_request = case hinoto.request.body {
    body.RequestBody(req) -> req
    _ -> panic as "Workers request body must be RequestBody"
  }

  let namespace = durable_object.from_env(hinoto.context.env, "COUNTER")
  let stub = durable_object.get_by_name(namespace, "example")

  use js_response <- promise.await(durable_object.fetch(stub, js_request))

  // WebSocketBody carries a pre-built JS Response, which to_workers_response
  // returns as-is.
  promise.resolve(hinoto.Hinoto(
    request: hinoto.request |> request.set_body(body.EmptyBody),
    response: response.new(200)
      |> response.set_body(body.WebSocketBody(js_response)),
    context: hinoto.context,
  ))
}

fn ws_handler() -> WebSocketHandler(Nil, WorkersContext) {
  websocket.handler(
    on_open: fn(_ws, state, _ctx) { promise.resolve(state) },
    on_message: fn(ws, state, _ctx, message) {
      case message {
        Text(text) -> websocket.send_text(ws, "echo: " <> text)
        _ -> Nil
      }
      promise.resolve(state)
    },
    on_close: fn(ws, _state, _ctx) {
      websocket.close(ws)
      promise.resolve(Nil)
    },
  )
}

pub fn handler(env: Env) {
  fn(req: request.Request(Body)) {
    case request.path_segments(req) {
      [] ->
        create_response(200, "<h1>Hello, Hinoto with Cloudflare Workers!</h1>")
        |> promise.resolve
      ["greet", name] ->
        create_response(200, string.concat(["Hello! ", name, "!"]))
        |> promise.resolve
      // Issue #22 verification: check req.method type at GET /method-check
      ["method-check"] -> verify_method(req) |> promise.resolve
      ["kv"] -> kv_round_trip(env)
      ["r2"] -> r2_round_trip(env)
      _ -> create_response(404, "<h1>Not Found</h1>") |> promise.resolve
    }
  }
}

fn kv_round_trip(env: Env) -> Promise(Response(Body)) {
  let namespace = kv.from_env(env, "KV")
  // Read first so repeated requests do not rewrite the key. KV allows one
  // write per second for each key.
  use existing <- promise.await(kv.get_text(namespace, "greeting"))
  case existing {
    Some(value) -> create_response(200, value) |> promise.resolve
    None -> {
      let greeting = "Hello from KV!"
      use _ <- promise.await(kv.put(namespace, "greeting", kv.Text(greeting)))
      create_response(200, greeting) |> promise.resolve
    }
  }
}

fn r2_round_trip(env: Env) -> Promise(Response(Body)) {
  let bucket = r2.from_env(env, "R2")
  use _ <- promise.await(r2.put(
    bucket,
    "greeting.txt",
    body.StringBody("Hello from R2!"),
  ))
  use maybe_object <- promise.await(r2.get(bucket, "greeting.txt"))
  case maybe_object {
    Some(object) -> {
      use text <- promise.await(r2.body_text(object))
      create_response(200, text) |> promise.resolve
    }
    None -> create_response(404, "R2 object not found") |> promise.resolve
  }
}

/// Issue #22: Verify that req.method is parsed as http.Method type
///
/// Expected: GET /method-check returns req.method == http.Get as True
/// Bug symptom: req.method was the string "GET", so == http.Get returned False
pub fn verify_method(req: request.Request(Body)) {
  let method_value = string.inspect(req.method)

  // Compare against each http.Method variant
  let is_get = req.method == http.Get
  let is_post = req.method == http.Post
  let is_put = req.method == http.Put
  let is_delete = req.method == http.Delete

  // Verify pattern matching works correctly
  let matched_method = case req.method {
    http.Get -> "Matched: http.Get"
    http.Post -> "Matched: http.Post"
    http.Put -> "Matched: http.Put"
    http.Delete -> "Matched: http.Delete"
    _ ->
      "Matched: _ (fallback) <- Issue #22: method is not parsed as http.Method type"
  }

  let body =
    string.join(
      [
        "=== Issue #22 Method Verification ===",
        "",
        "req.method raw value: " <> method_value,
        "",
        "== Equality checks ==",
        "req.method == http.Get: " <> string.inspect(is_get),
        "req.method == http.Post: " <> string.inspect(is_post),
        "req.method == http.Put: " <> string.inspect(is_put),
        "req.method == http.Delete: " <> string.inspect(is_delete),
        "",
        "== Pattern match result ==",
        matched_method,
        "",
        "Expected for GET request: Matched: http.Get",
      ],
      "\n",
    )

  create_response(200, body)
}

pub fn create_response(status: Int, text: String) {
  response.new(status)
  |> response.set_body(body.StringBody(text))
  |> response.set_header("content-type", "text/plain")
}
