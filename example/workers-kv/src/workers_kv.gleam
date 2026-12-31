import gleam/http
import gleam/http/request.{type Request}
import gleam/http/response.{type Response}
import gleam/javascript/promise.{type Promise, await}
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import hinoto.{type Hinoto}
import hinoto/body.{type Body, StringBody}
import hinoto/runtime/workers.{type Env, type WorkersContext}
import hinoto/workers/kv

/// A minimal KV-backed key-value store for Cloudflare Workers.
///
/// The KV namespace is read from `env` under the binding name `KV`.
/// See `wrangler.toml` for the binding configuration.
pub fn main() {
  workers.serve(fn(hinoto: Hinoto(WorkersContext, Body)) -> Promise(
    Hinoto(WorkersContext, Body),
  ) {
    let env = bindings(hinoto.context.env)
    use hinoto <- await(hinoto |> hinoto.handle(handler(env)))
    promise.resolve(hinoto)
  })
}

/// The bindings declared in `wrangler.toml`.
///
/// Wrapping the Workers `env` in a record gives dot access (`env.kv`) and
/// keeps binding names in one place.
pub type Bindings {
  Bindings(kv: kv.KVNamespace)
}

/// Reads the bindings from the Workers `env`.
pub fn bindings(env: Env) -> Bindings {
  Bindings(kv: kv.from_env(env, "KV"))
}

/// Builds the request handler for the given bindings.
pub fn handler(env: Bindings) {
  fn(req: Request(Body)) -> Promise(Response(Body)) {
    case request.path_segments(req) {
      [] -> text_response(200, usage()) |> promise.resolve
      ["keys"] -> list_keys(env)
      [key] -> handle_entry(env, req.method, key, req.body)
      _ -> text_response(404, "Not Found") |> promise.resolve
    }
  }
}

fn handle_entry(
  env: Bindings,
  method: http.Method,
  key: String,
  req_body: Body,
) -> Promise(Response(Body)) {
  case method {
    http.Get -> get_entry(env.kv, key)
    http.Put -> put_entry(env.kv, key, req_body)
    http.Delete -> delete_entry(env.kv, key)
    _ -> text_response(405, "Method Not Allowed") |> promise.resolve
  }
}

fn get_entry(ns: kv.KVNamespace, key: String) -> Promise(Response(Body)) {
  use value <- await(kv.get_text(ns, key))
  case value {
    Some(text) -> text_response(200, text) |> promise.resolve
    None -> text_response(404, "Not Found") |> promise.resolve
  }
}

fn put_entry(
  ns: kv.KVNamespace,
  key: String,
  req_body: Body,
) -> Promise(Response(Body)) {
  use body_result <- await(body.read_text(req_body))
  case body_result {
    Ok(text) -> {
      use _ <- await(kv.put(ns, key, kv.Text(text)))
      text_response(201, "Stored " <> key) |> promise.resolve
    }
    Error(_) ->
      text_response(400, "Could not read the request body") |> promise.resolve
  }
}

fn delete_entry(ns: kv.KVNamespace, key: String) -> Promise(Response(Body)) {
  use _ <- await(kv.delete(ns, key))
  response.new(204)
  |> response.set_body(body.EmptyBody)
  |> promise.resolve
}

fn list_keys(env: Bindings) -> Promise(Response(Body)) {
  use result <- await(kv.list(env.kv, kv.default_list_options()))
  let names = list.map(result.keys, fn(key) { key.name })
  text_response(200, string.join(names, "\n")) |> promise.resolve
}

fn text_response(status: Int, text: String) -> Response(Body) {
  response.new(status)
  |> response.set_body(StringBody(text))
  |> response.set_header("content-type", "text/plain; charset=utf-8")
}

fn usage() -> String {
  string.join(
    [
      "KV store example",
      "",
      "GET    /keys    list keys",
      "GET    /:key    read a value",
      "PUT    /:key    store the request body as text",
      "DELETE /:key    delete a key",
      "",
      "Try it:",
      "  curl -X PUT -d 'hello' http://localhost:8787/greeting",
      "  curl http://localhost:8787/greeting",
      "  curl http://localhost:8787/keys",
      "  curl -X DELETE http://localhost:8787/greeting",
    ],
    "\n",
  )
}
