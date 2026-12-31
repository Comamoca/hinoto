@target(javascript)
import gleam/javascript/promise.{type Promise}
@target(javascript)
import gleam/option.{None, Some}
@target(javascript)
import gleam/string
@target(javascript)
import hinoto/runtime/workers.{type Env}
@target(javascript)
import hinoto/workers/durable_object.{type DurableObjectNamespace}
@target(javascript)
import metamon
@target(javascript)
import support/generators
@target(javascript)
import support/js

@target(javascript)
@external(javascript, "../../support/workers_durable_object_ffi.mjs", "fakeNamespace")
fn fake_namespace() -> DurableObjectNamespace

@target(javascript)
@external(javascript, "../../support/workers_durable_object_ffi.mjs", "rejectingNamespace")
fn rejecting_namespace(message: String) -> DurableObjectNamespace

@target(javascript)
@external(javascript, "../../support/workers_durable_object_ffi.mjs", "fakeEnv")
fn fake_env(name: String, binding: DurableObjectNamespace) -> Env

@target(javascript)
@external(javascript, "../../support/workers_durable_object_ffi.mjs", "doCalls")
fn do_calls(namespace: DurableObjectNamespace) -> List(String)

@target(javascript)
@external(javascript, "../../support/workers_durable_object_ffi.mjs", "errorMessage")
fn error_message(callback: fn() -> Nil) -> String

@target(javascript)
@external(javascript, "../../support/workers_durable_object_ffi.mjs", "settle")
fn settle(task: fn() -> Promise(Nil)) -> Promise(Result(Nil, String))

@target(javascript)
fn namespace_from_env() -> DurableObjectNamespace {
  durable_object.from_env(fake_env("NAMESPACE", fake_namespace()), "NAMESPACE")
}

@target(javascript)
pub fn from_env_returns_binding_test() {
  let ns = fake_namespace()
  let env = fake_env("ROOMS", ns)
  let binding = durable_object.from_env(env, "ROOMS")
  let _ = durable_object.id_from_name(binding, "room")
  assert do_calls(ns) == ["idFromName:room"]
}

@target(javascript)
pub fn from_env_missing_binding_test() {
  let env = fake_env("OTHER", fake_namespace())
  let message =
    error_message(fn() {
      let _ = durable_object.from_env(env, "NAMESPACE")
      Nil
    })
  assert string.contains(message, "NAMESPACE")
}

@target(javascript)
pub fn id_round_trip_test() {
  let ns = namespace_from_env()
  let id = durable_object.id_from_name(ns, "room-1")
  let text = durable_object.id_to_string(id)
  let parsed = durable_object.id_from_string(ns, text)

  assert durable_object.id_equals(id, parsed)
  assert durable_object.id_to_string(parsed) == text
  assert durable_object.id_equals(id, durable_object.id_from_name(ns, "room-1"))
  assert !durable_object.id_equals(
    id,
    durable_object.id_from_name(ns, "room-2"),
  )
}

@target(javascript)
pub fn unique_id_round_trip_test() {
  let ns = namespace_from_env()
  let id = durable_object.new_unique_id(ns)
  let parsed =
    durable_object.id_from_string(ns, durable_object.id_to_string(id))

  assert durable_object.id_equals(id, parsed)
  assert durable_object.id_name(parsed) == None
  assert durable_object.stub_name(durable_object.get_by_id(ns, parsed)) == None
}

@target(javascript)
pub fn id_from_string_invalid_test() {
  let ns = namespace_from_env()
  let message =
    error_message(fn() {
      let _ = durable_object.id_from_string(ns, "not-an-id")
      Nil
    })
  assert string.contains(message, "Invalid Durable Object id")
}

@target(javascript)
pub fn id_name_test() {
  let ns = namespace_from_env()
  let named = durable_object.id_from_name(ns, "room")
  let unique = durable_object.new_unique_id(ns)

  assert durable_object.id_name(named) == Some("room")
  assert durable_object.id_name(unique) == None
}

@target(javascript)
pub fn get_by_id_and_name_test() {
  let ns = namespace_from_env()
  let id = durable_object.id_from_name(ns, "room")

  let by_id = durable_object.get_by_id(ns, id)
  assert durable_object.id_equals(durable_object.stub_id(by_id), id)
  assert durable_object.stub_name(by_id) == Some("room")

  let by_name = durable_object.get_by_name(ns, "room")
  assert durable_object.stub_name(by_name) == Some("room")

  let unique_id = durable_object.new_unique_id(ns)
  let unique_stub = durable_object.get_by_id(ns, unique_id)
  assert durable_object.stub_name(unique_stub) == None

  assert do_calls(ns)
    == [
      "idFromName:room",
      "get:id:room",
      "getByName:room",
      "newUniqueId",
      "get:unique:1",
    ]
}

@target(javascript)
pub fn jurisdiction_scopes_namespace_test() {
  let ns = namespace_from_env()
  let scoped = durable_object.jurisdiction(ns, "eu")
  let stub = durable_object.get_by_name(scoped, "room")

  assert durable_object.stub_name(stub) == Some("room")
  assert do_calls(ns) == ["jurisdiction:eu", "[j:eu] getByName:room"]
}

@target(javascript)
pub fn fetch_passes_request_test() -> Promise(Nil) {
  let ns = namespace_from_env()
  let stub = durable_object.get_by_name(ns, "room")
  let req = js.new_request("http://localhost/room", "POST", [])

  use response <- promise.await(durable_object.fetch(stub, req))
  use bytes <- promise.map(js.response_bytes(response))

  assert js.response_status(response) == 200
  assert bytes == <<"POST http://localhost/room":utf8>>
  assert do_calls(ns) == ["getByName:room", "fetch:POST http://localhost/room"]
}

@target(javascript)
pub fn fetch_rejection_propagates_test() -> Promise(Nil) {
  let ns = rejecting_namespace("stub fetch failed")
  let binding = durable_object.from_env(fake_env("NAMESPACE", ns), "NAMESPACE")
  let stub = durable_object.get_by_name(binding, "room")
  let req = js.new_request("http://localhost/", "GET", [])

  use outcome <- promise.await(
    settle(fn() {
      use _response <- promise.await(durable_object.fetch(stub, req))
      promise.resolve(Nil)
    }),
  )

  assert outcome == Error("stub fetch failed")
  promise.resolve(Nil)
}

@target(javascript)
pub fn id_from_name_property_test() {
  let ns = namespace_from_env()
  generators.token()
  |> metamon.forall(fn(name) {
    let id = durable_object.id_from_name(ns, name)
    assert durable_object.id_name(id) == Some(name)

    let parsed =
      durable_object.id_from_string(ns, durable_object.id_to_string(id))
    assert durable_object.id_equals(id, parsed)

    let stub = durable_object.get_by_name(ns, name)
    assert durable_object.stub_name(stub) == Some(name)
  })
}
