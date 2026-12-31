import bindings
import gleam/http
import gleam/http/request.{type Request}
import gleam/http/response.{type Response}
import gleam/javascript/promise.{type Promise, await}
import gleeunit
import hinoto/body.{type Body, EmptyBody, StringBody}
import hinoto/runtime/workers.{type Env}
import workers_kv

@external(javascript, "./test_ffi.mjs", "fakeEnv")
fn fake_env() -> Env

pub fn main() -> Nil {
  gleeunit.main()
}

fn req(method: http.Method, path: String) -> Request(Body) {
  request.new()
  |> request.set_method(method)
  |> request.set_path(path)
  |> request.set_body(EmptyBody)
}

fn body_text(response: Response(Body)) -> String {
  case response.body {
    StringBody(text) -> text
    _ -> ""
  }
}

pub fn home_test() -> Promise(Nil) {
  let env = bindings.from_env(fake_env())
  use res <- await(workers_kv.handler(env)(req(http.Get, "/")))
  assert res.status == 200
  promise.resolve(Nil)
}

pub fn put_get_delete_test() -> Promise(Nil) {
  let env = bindings.from_env(fake_env())

  use put_res <- await(workers_kv.handler(env)(
    req(http.Put, "/greeting") |> request.set_body(StringBody("hello")),
  ))
  assert put_res.status == 201

  use get_res <- await(workers_kv.handler(env)(req(http.Get, "/greeting")))
  assert get_res.status == 200
  assert body_text(get_res) == "hello"

  use delete_res <- await(
    workers_kv.handler(env)(req(http.Delete, "/greeting")),
  )
  assert delete_res.status == 204

  use missing_res <- await(workers_kv.handler(env)(req(http.Get, "/greeting")))
  assert missing_res.status == 404

  promise.resolve(Nil)
}

pub fn missing_key_test() -> Promise(Nil) {
  let env = bindings.from_env(fake_env())
  use res <- await(workers_kv.handler(env)(req(http.Get, "/missing")))
  assert res.status == 404
  promise.resolve(Nil)
}

pub fn list_keys_test() -> Promise(Nil) {
  let env = bindings.from_env(fake_env())
  use _ <- await(workers_kv.handler(env)(
    req(http.Put, "/a") |> request.set_body(StringBody("1")),
  ))
  use _ <- await(workers_kv.handler(env)(
    req(http.Put, "/b") |> request.set_body(StringBody("2")),
  ))
  use res <- await(workers_kv.handler(env)(req(http.Get, "/keys")))
  assert res.status == 200
  assert body_text(res) == "a\nb"
  promise.resolve(Nil)
}

pub fn keys_rejects_non_get_test() -> Promise(Nil) {
  let env = bindings.from_env(fake_env())
  use put_res <- await(workers_kv.handler(env)(
    req(http.Put, "/keys") |> request.set_body(StringBody("nope")),
  ))
  assert put_res.status == 405
  use list_res <- await(workers_kv.handler(env)(req(http.Get, "/keys")))
  assert list_res.status == 200
  assert body_text(list_res) == ""
  promise.resolve(Nil)
}

pub fn list_keys_pages_through_all_keys_test() -> Promise(Nil) {
  let env = bindings.from_env(fake_env())
  use _ <- await(workers_kv.handler(env)(
    req(http.Put, "/a") |> request.set_body(StringBody("1")),
  ))
  use _ <- await(workers_kv.handler(env)(
    req(http.Put, "/b") |> request.set_body(StringBody("2")),
  ))
  use _ <- await(workers_kv.handler(env)(
    req(http.Put, "/c") |> request.set_body(StringBody("3")),
  ))
  use res <- await(workers_kv.handler(env)(req(http.Get, "/keys")))
  assert res.status == 200
  assert body_text(res) == "a\nb\nc"
  promise.resolve(Nil)
}

pub fn method_not_allowed_test() -> Promise(Nil) {
  let env = bindings.from_env(fake_env())
  use res <- await(workers_kv.handler(env)(req(http.Post, "/greeting")))
  assert res.status == 405
  promise.resolve(Nil)
}

pub fn nested_path_not_found_test() -> Promise(Nil) {
  let env = bindings.from_env(fake_env())
  use res <- await(workers_kv.handler(env)(req(http.Get, "/a/b")))
  assert res.status == 404
  promise.resolve(Nil)
}
