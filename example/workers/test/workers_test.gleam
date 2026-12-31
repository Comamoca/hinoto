import gleam/http
import gleam/http/request
import gleam/http/response.{type Response}
import gleam/javascript/promise.{type Promise, await}
import gleeunit
import hinoto/body.{type Body, EmptyBody, StringBody}
import hinoto/runtime/workers.{type Env}
import workers as app

@external(javascript, "./test_ffi.mjs", "fakeEnv")
fn fake_env() -> Env

@external(javascript, "./test_ffi.mjs", "kvWriteCount")
fn kv_write_count(env: Env) -> Int

pub fn main() -> Nil {
  gleeunit.main()
}

fn body_text(response: Response(Body)) -> String {
  case response.body {
    StringBody(text) -> text
    _ -> ""
  }
}

pub fn kv_route_writes_only_when_missing_test() -> Promise(Nil) {
  let env = fake_env()
  let req =
    request.new()
    |> request.set_method(http.Get)
    |> request.set_path("/kv")
    |> request.set_body(EmptyBody)

  use first <- await(app.handler(env)(req))
  assert first.status == 200
  assert body_text(first) == "Hello from KV!"

  use second <- await(app.handler(env)(req))
  assert second.status == 200
  assert body_text(second) == "Hello from KV!"
  assert kv_write_count(env) == 1
  promise.resolve(Nil)
}
