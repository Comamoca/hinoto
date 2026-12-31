@target(javascript)
import gleam/javascript/promise.{type Promise}
@target(javascript)
import gleam/string
@target(javascript)
import hinoto/runtime/workers.{type Env}
@target(javascript)
import hinoto/workers/service
@target(javascript)
import metamon
@target(javascript)
import support/generators
@target(javascript)
import support/js

@target(javascript)
@external(javascript, "../../support/workers_service_ffi.mjs", "fakeEnv")
fn fake_env(name: String, binding: a) -> Env

@target(javascript)
@external(javascript, "../../support/workers_service_ffi.mjs", "fakeService")
fn fake_service() -> service.Fetcher

@target(javascript)
@external(javascript, "../../support/workers_service_ffi.mjs", "fakeServiceRejecting")
fn fake_service_rejecting(message: String) -> service.Fetcher

@target(javascript)
@external(javascript, "../../support/workers_service_ffi.mjs", "serviceCalls")
fn service_calls(binding: service.Fetcher) -> List(String)

@target(javascript)
@external(javascript, "../../support/workers_service_ffi.mjs", "fakeDispatch")
fn fake_dispatch() -> service.DispatchNamespace

@target(javascript)
@external(javascript, "../../support/workers_service_ffi.mjs", "dispatchCalls")
fn dispatch_calls(ns: service.DispatchNamespace) -> List(String)

@target(javascript)
@external(javascript, "../../support/workers_service_ffi.mjs", "lastPropsJson")
fn last_props_json(ns: service.DispatchNamespace) -> String

@target(javascript)
@external(javascript, "../../support/workers_service_ffi.mjs", "dispatchFetchCalls")
fn dispatch_fetch_calls(ns: service.DispatchNamespace) -> List(String)

@target(javascript)
@external(javascript, "../../support/workers_service_ffi.mjs", "errorMessage")
fn error_message(callback: fn() -> a) -> String

@target(javascript)
@external(javascript, "../../support/workers_service_ffi.mjs", "settle")
fn settle(task: fn() -> Promise(Nil)) -> Promise(Result(Nil, String))

@target(javascript)
fn dispatch_env(ns: service.DispatchNamespace) -> service.DispatchNamespace {
  service.dispatch_from_env(fake_env("DISPATCHER", ns), "DISPATCHER")
}

@target(javascript)
pub fn from_env_returns_service_binding_test() -> Promise(Nil) {
  let binding = fake_service()
  let fetcher = service.from_env(fake_env("SERVICE", binding), "SERVICE")
  let req = js.new_request("http://localhost/", "GET", [])

  use _response <- promise.await(service.fetch(fetcher, req))
  assert service_calls(binding) == ["GET http://localhost/ "]
  promise.resolve(Nil)
}

@target(javascript)
pub fn from_env_missing_binding_throws_test() {
  let env = fake_env("OTHER", fake_service())
  let message = error_message(fn() { service.from_env(env, "SERVICE") })
  assert string.contains(message, "SERVICE")
}

@target(javascript)
pub fn dispatch_from_env_returns_dispatch_namespace_test() {
  let ns = fake_dispatch()
  let dispatcher = dispatch_env(ns)
  let _fetcher = service.dispatch_get(dispatcher, "worker_b")
  assert dispatch_calls(ns) == ["worker_b"]
}

@target(javascript)
pub fn dispatch_from_env_missing_binding_throws_test() {
  let env = fake_env("OTHER", fake_dispatch())
  let message =
    error_message(fn() { service.dispatch_from_env(env, "DISPATCHER") })
  assert string.contains(message, "DISPATCHER")
}

@target(javascript)
pub fn fetch_passes_request_to_service_test() -> Promise(Nil) {
  let binding = fake_service()
  let fetcher = service.from_env(fake_env("SERVICE", binding), "SERVICE")
  let req = js.new_text_request("hello")

  use response <- promise.await(service.fetch(fetcher, req))

  assert service_calls(binding) == ["POST http://localhost/ hello"]
  assert js.response_status(response) == 200
  use bytes <- promise.map(js.response_bytes(response))
  assert bytes == <<"echo:POST http://localhost/ hello":utf8>>
}

@target(javascript)
pub fn fetch_propagates_rejection_test() -> Promise(Nil) {
  let binding = fake_service_rejecting("boom")
  let fetcher = service.from_env(fake_env("SERVICE", binding), "SERVICE")
  let req = js.new_request("http://localhost/", "GET", [])

  use outcome <- promise.await(
    settle(fn() {
      use _response <- promise.await(service.fetch(fetcher, req))
      promise.resolve(Nil)
    }),
  )
  assert outcome == Error("boom")
  promise.resolve(Nil)
}

@target(javascript)
pub fn dispatch_get_calls_get_with_worker_name_only_test() -> Promise(Nil) {
  let ns = fake_dispatch()
  let fetcher = service.dispatch_get(dispatch_env(ns), "worker_b")
  let req = js.new_request("http://localhost/", "GET", [])

  use response <- promise.await(service.fetch(fetcher, req))

  assert dispatch_calls(ns) == ["worker_b"]
  assert js.response_status(response) == 200
  use bytes <- promise.map(js.response_bytes(response))
  assert bytes == <<"dispatch:worker_b":utf8>>
  assert dispatch_fetch_calls(ns) == ["worker_b GET http://localhost/ "]
}

@target(javascript)
pub fn dispatch_get_with_props_passes_parsed_props_test() {
  let ns = fake_dispatch()
  let _fetcher =
    service.dispatch_get_with_props(
      dispatch_env(ns),
      "worker_b",
      "{\"value\":\"abc\",\"count\":2}",
    )

  assert dispatch_calls(ns)
    == ["worker_b {\"props\":{\"value\":\"abc\",\"count\":2}}"]
  assert last_props_json(ns) == "{\"value\":\"abc\",\"count\":2}"
}

@target(javascript)
pub fn dispatch_get_with_props_invalid_json_throws_test() {
  let ns = fake_dispatch()
  let message =
    error_message(fn() {
      service.dispatch_get_with_props(dispatch_env(ns), "worker_b", "{")
    })

  assert message != ""
  assert dispatch_calls(ns) == []
}

@target(javascript)
pub fn dispatch_get_passes_exact_worker_name_test() {
  generators.token()
  |> metamon.forall(fn(name) {
    let ns = fake_dispatch()
    let _fetcher = service.dispatch_get(dispatch_env(ns), name)
    assert dispatch_calls(ns) == [name]
  })
}

@target(javascript)
pub fn dispatch_get_with_props_passes_exact_props_test() {
  generators.token()
  |> metamon.forall(fn(token) {
    let ns = fake_dispatch()
    let props_json = "{\"value\":\"" <> token <> "\"}"
    let _fetcher =
      service.dispatch_get_with_props(dispatch_env(ns), "worker_b", props_json)
    assert last_props_json(ns) == props_json
  })
}
