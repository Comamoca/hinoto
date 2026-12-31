@target(javascript)
import gleam/dynamic/decode
@target(javascript)
import gleam/javascript/promise.{type Promise}
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{None, Some}
@target(javascript)
import gleam/string
@target(javascript)
import hinoto/body.{type JsReadableStream}
@target(javascript)
import hinoto/runtime/workers.{type Env}
@target(javascript)
import hinoto/workers/kv
@target(javascript)
import metamon/generator
@target(javascript)
import support/generators
@target(javascript)
import support/js

@target(javascript)
@external(javascript, "../../support/workers_kv_ffi.mjs", "fakeKv")
fn fake_kv() -> kv.KVNamespace

@target(javascript)
@external(javascript, "../../support/workers_kv_ffi.mjs", "failingKv")
fn failing_kv(message: String) -> kv.KVNamespace

@target(javascript)
@external(javascript, "../../support/workers_kv_ffi.mjs", "fakeEnv")
fn fake_env(name: String, binding: kv.KVNamespace) -> Env

@target(javascript)
@external(javascript, "../../support/workers_kv_ffi.mjs", "kvCalls")
fn kv_calls(ns: kv.KVNamespace) -> List(String)

@target(javascript)
@external(javascript, "../../support/workers_kv_ffi.mjs", "errorMessage")
fn error_message(callback: fn() -> a) -> String

@target(javascript)
@external(javascript, "../../support/workers_kv_ffi.mjs", "settle")
fn settle(task: fn() -> Promise(a)) -> Promise(Result(Nil, String))

@target(javascript)
@external(javascript, "../../support/workers_kv_ffi.mjs", "newStream")
fn new_stream(text: String) -> JsReadableStream

@target(javascript)
@external(javascript, "../../support/workers_kv_ffi.mjs", "readStreamText")
fn read_stream_text(stream: JsReadableStream) -> Promise(String)

@target(javascript)
fn key_names(result: kv.ListResult) -> List(String) {
  list.map(result.keys, fn(key) { key.name })
}

@target(javascript)
fn error_of(result: Result(a, String)) -> String {
  case result {
    Ok(_) -> ""
    Error(message) -> message
  }
}

@target(javascript)
fn put_keys(ns: kv.KVNamespace, keys: List(String)) -> Promise(Nil) {
  case keys {
    [] -> promise.resolve(Nil)
    [key, ..rest] -> {
      use _ <- promise.await(kv.put(ns, key, kv.Text("v")))
      put_keys(ns, rest)
    }
  }
}

@target(javascript)
pub fn from_env_returns_binding_test() -> Promise(Nil) {
  let ns = fake_kv()
  let env = fake_env("KV", ns)
  let bound = kv.from_env(env, "KV")
  use _ <- promise.await(kv.put(bound, "key", kv.Text("value")))
  use found <- promise.await(kv.get_text(ns, "key"))
  assert found == Some("value")
  promise.resolve(Nil)
}

@target(javascript)
pub fn from_env_missing_binding_throws_test() {
  let env = fake_env("KV", fake_kv())
  let message = error_message(fn() { kv.from_env(env, "MISSING") })
  assert string.contains(message, "MISSING")
}

@target(javascript)
pub fn get_text_returns_some_and_none_test() -> Promise(Nil) {
  let ns = fake_kv()
  use _ <- promise.await(kv.put(ns, "greeting", kv.Text("hello")))
  use found <- promise.await(kv.get_text(ns, "greeting"))
  use missing <- promise.await(kv.get_text(ns, "absent"))
  assert found == Some("hello")
  assert missing == None
  promise.resolve(Nil)
}

@target(javascript)
pub fn get_json_decodes_objects_test() -> Promise(Nil) {
  let ns = fake_kv()
  use _ <- promise.await(kv.put(
    ns,
    "user",
    kv.Text("{\"name\":\"ada\",\"age\":36}"),
  ))
  use found <- promise.await(kv.get_json(ns, "user"))
  use missing <- promise.await(kv.get_json(ns, "absent"))
  let decoder = {
    use name <- decode.field("name", decode.string)
    use age <- decode.field("age", decode.int)
    decode.success(#(name, age))
  }
  let decoded = case found {
    Some(json) -> decode.run(json, decoder)
    None -> panic as "expected a JSON value"
  }
  assert decoded == Ok(#("ada", 36))
  assert missing == None
  promise.resolve(Nil)
}

@target(javascript)
pub fn get_json_keeps_stored_null_test() -> Promise(Nil) {
  let ns = fake_kv()
  use _ <- promise.await(kv.put(ns, "null", kv.Text("null")))
  use found <- promise.await(kv.get_json(ns, "null"))
  let json = case found {
    Some(value) -> value
    None -> panic as "expected a stored JSON null to be Some"
  }
  assert decode.run(json, decode.optional(decode.string)) == Ok(None)
  promise.resolve(Nil)
}

@target(javascript)
pub fn get_array_buffer_returns_bytes_test() -> Promise(Nil) {
  let ns = fake_kv()
  let bytes = <<1, 2, 3, 255>>
  use _ <- promise.await(kv.put(ns, "blob", kv.Bytes(bytes)))
  use found <- promise.await(kv.get_array_buffer(ns, "blob"))
  use missing <- promise.await(kv.get_array_buffer(ns, "absent"))
  assert found == Some(bytes)
  assert missing == None
  promise.resolve(Nil)
}

@target(javascript)
pub fn get_stream_returns_some_and_none_test() -> Promise(Nil) {
  let ns = fake_kv()
  use _ <- promise.await(kv.put(ns, "stream", kv.Text("streamed")))
  use found <- promise.await(kv.get_stream(ns, "stream"))
  use missing <- promise.await(kv.get_stream(ns, "absent"))
  let text = case found {
    Some(stream) -> read_stream_text(stream)
    None -> promise.resolve("")
  }
  use text <- promise.await(text)
  assert text == "streamed"
  assert missing == None
  promise.resolve(Nil)
}

@target(javascript)
pub fn put_round_trips_text_bytes_and_stream_test() -> Promise(Nil) {
  let ns = fake_kv()
  use _ <- promise.await(kv.put(ns, "text", kv.Text("hello")))
  use _ <- promise.await(kv.put(ns, "bytes", kv.Bytes(<<9, 8, 7>>)))
  let stream = new_stream("streamed")
  use _ <- promise.await(kv.put(ns, "stream", kv.Stream(stream)))
  use text <- promise.await(kv.get_text(ns, "text"))
  use bytes <- promise.await(kv.get_array_buffer(ns, "bytes"))
  use found_stream <- promise.await(kv.get_stream(ns, "stream"))
  let streamed = case found_stream {
    Some(stream) -> read_stream_text(stream)
    None -> promise.resolve("")
  }
  use streamed <- promise.await(streamed)
  assert text == Some("hello")
  assert bytes == Some(<<9, 8, 7>>)
  assert streamed == "streamed"
  let calls = kv_calls(ns)
  assert list.contains(calls, "put:text:text:null")
  assert list.contains(calls, "put:bytes:bytes:null")
  assert list.contains(calls, "put:stream:stream:null")
  promise.resolve(Nil)
}

@target(javascript)
pub fn put_with_options_passes_options_test() -> Promise(Nil) {
  let ns = fake_kv()
  let options =
    kv.PutOptions(
      expiration: Some(1_700_000_000),
      expiration_ttl: Some(60),
      metadata_json: Some("{\"tag\":\"v1\"}"),
    )
  use _ <- promise.await(kv.put_with_options(ns, "key", kv.Text("v"), options))
  assert list.contains(
    kv_calls(ns),
    "put:key:text:{\"expiration\":1700000000,\"expirationTtl\":60,\"metadata\":{\"tag\":\"v1\"}}",
  )
  promise.resolve(Nil)
}

@target(javascript)
pub fn put_with_options_omits_undefined_fields_test() -> Promise(Nil) {
  let ns = fake_kv()
  let options =
    kv.PutOptions(
      expiration: None,
      expiration_ttl: Some(30),
      metadata_json: None,
    )
  use _ <- promise.await(kv.put_with_options(ns, "key", kv.Text("v"), options))
  assert list.contains(kv_calls(ns), "put:key:text:{\"expirationTtl\":30}")
  promise.resolve(Nil)
}

@target(javascript)
pub fn put_with_options_invalid_metadata_rejects_test() -> Promise(Nil) {
  let ns = fake_kv()
  let options =
    kv.PutOptions(
      expiration: None,
      expiration_ttl: None,
      metadata_json: Some("{not json"),
    )
  use outcome <- promise.await(
    settle(fn() { kv.put_with_options(ns, "key", kv.Text("v"), options) }),
  )
  assert case outcome {
    Error(_) -> True
    Ok(_) -> False
  }
  promise.resolve(Nil)
}

@target(javascript)
pub fn delete_removes_key_test() -> Promise(Nil) {
  let ns = fake_kv()
  use _ <- promise.await(kv.put(ns, "key", kv.Text("value")))
  use _ <- promise.await(kv.delete(ns, "key"))
  use found <- promise.await(kv.get_text(ns, "key"))
  assert found == None
  assert list.contains(kv_calls(ns), "delete:key")
  promise.resolve(Nil)
}

@target(javascript)
pub fn list_converts_result_test() -> Promise(Nil) {
  let ns = fake_kv()
  let with_meta =
    kv.PutOptions(
      expiration: Some(123),
      expiration_ttl: None,
      metadata_json: Some("{\"tag\":\"a\"}"),
    )
  use _ <- promise.await(kv.put_with_options(
    ns,
    "user:1",
    kv.Text("one"),
    with_meta,
  ))
  use _ <- promise.await(kv.put(ns, "user:2", kv.Text("two")))
  use _ <- promise.await(kv.put(ns, "other:1", kv.Text("other")))

  use result <- promise.await(kv.list(
    ns,
    kv.ListOptions(prefix: Some("user:"), limit: Some(10), cursor: None),
  ))
  assert result.list_complete == True
  assert result.cursor == None
  assert key_names(result) == ["user:1", "user:2"]
  let first = case result.keys {
    [first, ..] -> first
    [] -> panic as "expected at least one key"
  }
  let second = case result.keys {
    [_, second, ..] -> second
    _ -> panic as "expected two keys"
  }
  assert first.expiration == Some(123)
  case first.metadata {
    Some(metadata) -> {
      let decoder = {
        use tag <- decode.field("tag", decode.string)
        decode.success(tag)
      }
      let decoded = decode.run(metadata, decoder)
      assert decoded == Ok("a")
    }
    None -> panic as "expected metadata"
  }
  assert second.expiration == None
  assert second.metadata == None
  assert list.contains(kv_calls(ns), "list:{\"prefix\":\"user:\",\"limit\":10}")
  promise.resolve(Nil)
}

@target(javascript)
pub fn list_passes_cursor_and_reports_cursor_test() -> Promise(Nil) {
  let ns = fake_kv()
  use _ <- promise.await(kv.put(ns, "a", kv.Text("1")))
  use _ <- promise.await(kv.put(ns, "b", kv.Text("2")))
  use _ <- promise.await(kv.put(ns, "c", kv.Text("3")))
  use first <- promise.await(kv.list(
    ns,
    kv.ListOptions(prefix: None, limit: Some(2), cursor: None),
  ))
  assert first.list_complete == False
  assert first.cursor == Some("2")
  assert key_names(first) == ["a", "b"]
  use second <- promise.await(kv.list(
    ns,
    kv.ListOptions(prefix: None, limit: Some(2), cursor: first.cursor),
  ))
  assert second.list_complete == True
  assert second.cursor == None
  assert key_names(second) == ["c"]
  let calls = kv_calls(ns)
  assert list.contains(calls, "list:{\"limit\":2}")
  assert list.contains(calls, "list:{\"limit\":2,\"cursor\":\"2\"}")
  promise.resolve(Nil)
}

@target(javascript)
pub fn default_list_options_test() {
  let kv.ListOptions(prefix:, limit:, cursor:) = kv.default_list_options()
  assert prefix == None
  assert limit == None
  assert cursor == None
}

@target(javascript)
pub fn rejected_promises_propagate_test() -> Promise(Nil) {
  let ns = failing_kv("KV unavailable")
  use get_outcome <- promise.await(settle(fn() { kv.get_text(ns, "key") }))
  use json_outcome <- promise.await(settle(fn() { kv.get_json(ns, "key") }))
  use buffer_outcome <- promise.await(
    settle(fn() { kv.get_array_buffer(ns, "key") }),
  )
  use stream_outcome <- promise.await(settle(fn() { kv.get_stream(ns, "key") }))
  use put_outcome <- promise.await(
    settle(fn() { kv.put(ns, "key", kv.Text("v")) }),
  )
  use delete_outcome <- promise.await(settle(fn() { kv.delete(ns, "key") }))
  use list_outcome <- promise.await(
    settle(fn() { kv.list(ns, kv.default_list_options()) }),
  )
  assert error_of(get_outcome) == "KV unavailable"
  assert error_of(json_outcome) == "KV unavailable"
  assert error_of(buffer_outcome) == "KV unavailable"
  assert error_of(stream_outcome) == "KV unavailable"
  assert error_of(put_outcome) == "KV unavailable"
  assert error_of(delete_outcome) == "KV unavailable"
  assert error_of(list_outcome) == "KV unavailable"
  promise.resolve(Nil)
}

@target(javascript)
pub fn text_round_trip_property_test() -> Promise(Nil) {
  generators.text()
  |> js.forall_async(fn(text) {
    let ns = fake_kv()
    use _ <- promise.await(kv.put(ns, "key", kv.Text(text)))
    use found <- promise.await(kv.get_text(ns, "key"))
    assert found == Some(text)
    promise.resolve(Nil)
  })
}

@target(javascript)
pub fn bytes_round_trip_property_test() -> Promise(Nil) {
  generators.bytes()
  |> js.forall_async(fn(bytes) {
    let ns = fake_kv()
    use _ <- promise.await(kv.put(ns, "key", kv.Bytes(bytes)))
    use found <- promise.await(kv.get_array_buffer(ns, "key"))
    assert found == Some(bytes)
    promise.resolve(Nil)
  })
}

@target(javascript)
pub fn list_prefix_filtering_property_test() -> Promise(Nil) {
  generator.tuple2(
    generator.list_of(
      generator.string(
        of: generator.Alphanumeric,
        length: generator.range(from: 1, to: 6),
      ),
      length: generator.range(from: 0, to: 12),
    ),
    generator.element_of(["a", "b", "ab", "abc", ""]),
  )
  |> js.forall_async(fn(input) {
    let #(raw_keys, prefix) = input
    let keys = list.unique(raw_keys)
    let ns = fake_kv()
    use _ <- promise.await(put_keys(ns, keys))
    use result <- promise.await(kv.list(
      ns,
      kv.ListOptions(prefix: Some(prefix), limit: None, cursor: None),
    ))
    let expected =
      keys
      |> list.filter(fn(key) { string.starts_with(key, prefix) })
      |> list.sort(string.compare)
    assert key_names(result) == expected
    assert result.list_complete == True
    promise.resolve(Nil)
  })
}
