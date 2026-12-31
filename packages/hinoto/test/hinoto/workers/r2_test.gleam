@target(javascript)
import gleam/dynamic/decode
@target(javascript)
import gleam/int
@target(javascript)
import gleam/javascript/promise.{type Promise, await as promise_await}
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{None, Some}
@target(javascript)
import gleam/string
@target(javascript)
import gleeunit/should
@target(javascript)
import hinoto/body.{
  type JsArrayBuffer, type JsBlob, type JsFormData, type JsReadableStream,
  type JsTypedArray,
}
@target(javascript)
import hinoto/runtime/workers.{type Env}
@target(javascript)
import hinoto/workers/r2.{type Bucket}
@target(javascript)
import metamon/generator.{type Generator}
@target(javascript)
import support/generators
@target(javascript)
import support/js

@target(javascript)
@external(javascript, "../../support/workers_r2_ffi.mjs", "fakeBucket")
fn fake_bucket() -> Bucket

@target(javascript)
@external(javascript, "../../support/workers_r2_ffi.mjs", "fakeEnv")
fn fake_env(name: String, binding: Bucket) -> Env

@target(javascript)
@external(javascript, "../../support/workers_r2_ffi.mjs", "bucketCalls")
fn bucket_calls(bucket: Bucket) -> List(String)

@target(javascript)
@external(javascript, "../../support/workers_r2_ffi.mjs", "errorMessage")
fn error_message(task: fn() -> a) -> String

@target(javascript)
@external(javascript, "../../support/workers_r2_ffi.mjs", "settle")
fn settle(task: fn() -> Promise(a)) -> Promise(Result(Nil, String))

@target(javascript)
@external(javascript, "../../support/workers_r2_ffi.mjs", "failNext")
fn fail_next(bucket: Bucket, message: String) -> Nil

@target(javascript)
@external(javascript, "../../support/workers_r2_ffi.mjs", "fakeFormData")
fn fake_form_data() -> JsFormData

@target(javascript)
@external(javascript, "../../support/workers_r2_ffi.mjs", "blobFromText")
fn blob_from_text(text: String) -> JsBlob

@target(javascript)
@external(javascript, "../../support/workers_r2_ffi.mjs", "blobText")
fn blob_text(blob: JsBlob) -> Promise(String)

@target(javascript)
@external(javascript, "../../support/workers_r2_ffi.mjs", "arrayBufferFromText")
fn array_buffer_from_text(text: String) -> JsArrayBuffer

@target(javascript)
@external(javascript, "../../support/workers_r2_ffi.mjs", "typedArrayFromText")
fn typed_array_from_text(text: String) -> JsTypedArray

@target(javascript)
@external(javascript, "../../support/workers_r2_ffi.mjs", "streamFromText")
fn stream_from_text(text: String) -> JsReadableStream

@target(javascript)
@external(javascript, "../../support/workers_r2_ffi.mjs", "etagOf")
fn etag_of(text: String) -> String

@target(javascript)
@external(javascript, "../../support/workers_r2_ffi.mjs", "uploadedMillis")
fn uploaded_millis() -> Int

@target(javascript)
fn empty_http_metadata() -> r2.HttpMetadata {
  r2.HttpMetadata(
    content_type: None,
    content_language: None,
    content_disposition: None,
    content_encoding: None,
    cache_control: None,
    cache_expiry: None,
  )
}

@target(javascript)
fn put_and_read_text(
  bucket: Bucket,
  key: String,
  value: body.Body,
) -> Promise(String) {
  use _ <- promise_await(r2.put(bucket, key, value))
  use maybe <- promise_await(r2.get(bucket, key))
  let assert Some(object) = maybe
  r2.body_text(object)
}

@target(javascript)
fn put_and_read_bits(
  bucket: Bucket,
  key: String,
  value: body.Body,
) -> Promise(BitArray) {
  use _ <- promise_await(r2.put(bucket, key, value))
  use maybe <- promise_await(r2.get(bucket, key))
  let assert Some(object) = maybe
  r2.body_array_buffer(object)
}

@target(javascript)
pub fn from_env_returns_bucket_test() -> Promise(Nil) {
  let bucket = fake_bucket()
  let env = fake_env("BUCKET", bucket)
  let from_env = r2.from_env(env, "BUCKET")

  use _ <- promise_await(r2.put(from_env, "key", body.StringBody("value")))
  use maybe <- promise_await(r2.get(from_env, "key"))
  let assert Some(object) = maybe
  use text <- promise_await(r2.body_text(object))

  text |> should.equal("value")
  bucket_calls(bucket)
  |> list.first
  |> should.equal(Ok(
    "{\"op\":\"put\",\"key\":\"key\",\"value\":{\"type\":\"string\",\"value\":\"value\"},\"options\":null}",
  ))
  promise.resolve(Nil)
}

@target(javascript)
pub fn from_env_missing_binding_throws_test() {
  let bucket = fake_bucket()
  let env = fake_env("BUCKET", bucket)

  let message = error_message(fn() { r2.from_env(env, "MISSING") })

  assert string.contains(message, "MISSING")
  assert string.contains(message, "not defined")
}

@target(javascript)
pub fn put_text_body_test() -> Promise(Nil) {
  let bucket = fake_bucket()

  use text <- promise_await(put_and_read_text(
    bucket,
    "k",
    body.StringBody("hello"),
  ))

  text |> should.equal("hello")
  bucket_calls(bucket)
  |> list.first
  |> should.equal(Ok(
    "{\"op\":\"put\",\"key\":\"k\",\"value\":{\"type\":\"string\",\"value\":\"hello\"},\"options\":null}",
  ))
  promise.resolve(Nil)
}

@target(javascript)
pub fn put_bytes_body_test() -> Promise(Nil) {
  let bucket = fake_bucket()
  let bits = <<"hi":utf8>>

  use read <- promise_await(put_and_read_bits(
    bucket,
    "k",
    body.BitArrayBody(bits),
  ))

  read |> should.equal(bits)
  bucket_calls(bucket)
  |> list.first
  |> should.equal(Ok(
    "{\"op\":\"put\",\"key\":\"k\",\"value\":{\"type\":\"Uint8Array\",\"bytes\":[104,105]},\"options\":null}",
  ))
  promise.resolve(Nil)
}

@target(javascript)
pub fn put_blob_body_test() -> Promise(Nil) {
  let bucket = fake_bucket()

  use text <- promise_await(put_and_read_text(
    bucket,
    "k",
    body.BlobBody(blob_from_text("blob text")),
  ))

  text |> should.equal("blob text")
  bucket_calls(bucket)
  |> list.first
  |> should.equal(Ok(
    "{\"op\":\"put\",\"key\":\"k\",\"value\":{\"type\":\"Blob\",\"size\":9},\"options\":null}",
  ))
  promise.resolve(Nil)
}

@target(javascript)
pub fn put_array_buffer_body_test() -> Promise(Nil) {
  let bucket = fake_bucket()

  use text <- promise_await(put_and_read_text(
    bucket,
    "k",
    body.ArrayBufferBody(array_buffer_from_text("buffer")),
  ))

  text |> should.equal("buffer")
  bucket_calls(bucket)
  |> list.first
  |> should.equal(Ok(
    "{\"op\":\"put\",\"key\":\"k\",\"value\":{\"type\":\"ArrayBuffer\",\"bytes\":[98,117,102,102,101,114]},\"options\":null}",
  ))
  promise.resolve(Nil)
}

@target(javascript)
pub fn put_typed_array_body_test() -> Promise(Nil) {
  let bucket = fake_bucket()

  use text <- promise_await(put_and_read_text(
    bucket,
    "k",
    body.TypedArrayBody(typed_array_from_text("typed")),
  ))

  text |> should.equal("typed")
  bucket_calls(bucket)
  |> list.first
  |> should.equal(Ok(
    "{\"op\":\"put\",\"key\":\"k\",\"value\":{\"type\":\"Uint8Array\",\"bytes\":[116,121,112,101,100]},\"options\":null}",
  ))
  promise.resolve(Nil)
}

@target(javascript)
pub fn put_readable_stream_body_test() -> Promise(Nil) {
  let bucket = fake_bucket()

  use text <- promise_await(put_and_read_text(
    bucket,
    "k",
    body.ReadableStreamBody(stream_from_text("stream")),
  ))

  text |> should.equal("stream")
  bucket_calls(bucket)
  |> list.first
  |> should.equal(Ok(
    "{\"op\":\"put\",\"key\":\"k\",\"value\":{\"type\":\"ReadableStream\"},\"options\":null}",
  ))
  promise.resolve(Nil)
}

@target(javascript)
pub fn put_empty_body_test() -> Promise(Nil) {
  let bucket = fake_bucket()

  use text <- promise_await(put_and_read_text(bucket, "k", body.EmptyBody))

  text |> should.equal("")
  bucket_calls(bucket)
  |> list.first
  |> should.equal(Ok(
    "{\"op\":\"put\",\"key\":\"k\",\"value\":{\"type\":\"null\"},\"options\":null}",
  ))
  promise.resolve(Nil)
}

@target(javascript)
pub fn put_unsupported_body_rejects_test() -> Promise(Nil) {
  let bucket = fake_bucket()

  use outcome <- promise_await(
    settle(fn() { r2.put(bucket, "k", body.FormDataBody(fake_form_data())) }),
  )

  let assert Error(message) = outcome
  assert string.contains(message, "FormDataBody")
  bucket_calls(bucket) |> should.equal([])
  promise.resolve(Nil)
}

@target(javascript)
pub fn put_with_options_forwards_all_options_test() -> Promise(Nil) {
  let bucket = fake_bucket()
  let options =
    r2.PutOptions(
      http_metadata: r2.HttpMetadata(
        content_type: Some("text/plain"),
        content_language: Some("en"),
        content_disposition: Some("inline"),
        content_encoding: Some("identity"),
        cache_control: Some("max-age=60"),
        cache_expiry: Some(1_600_000_000_000),
      ),
      custom_metadata: [#("a", "1"), #("b", "2")],
      storage_class: Some("Standard"),
    )

  use maybe <- promise_await(r2.put_with_options(
    bucket,
    "k",
    body.StringBody("hello"),
    options,
  ))
  let assert Some(object) = maybe
  object.size |> should.equal(5)

  bucket_calls(bucket)
  |> list.first
  |> should.equal(Ok(
    "{\"op\":\"put\",\"key\":\"k\",\"value\":{\"type\":\"string\",\"value\":\"hello\"},\"options\":{\"customMetadata\":{\"a\":\"1\",\"b\":\"2\"},\"httpMetadata\":{\"cacheControl\":\"max-age=60\",\"cacheExpiry\":{\"date\":1600000000000},\"contentDisposition\":\"inline\",\"contentEncoding\":\"identity\",\"contentLanguage\":\"en\",\"contentType\":\"text/plain\"},\"storageClass\":\"Standard\"}}",
  ))
  promise.resolve(Nil)
}

@target(javascript)
pub fn custom_metadata_keeps_proto_key_test() -> Promise(Nil) {
  let bucket = fake_bucket()
  let options =
    r2.PutOptions(
      http_metadata: r2.HttpMetadata(
        content_type: None,
        content_language: None,
        content_disposition: None,
        content_encoding: None,
        cache_control: None,
        cache_expiry: None,
      ),
      custom_metadata: [#("__proto__", "value"), #("a", "1")],
      storage_class: None,
    )

  use _ <- promise_await(r2.put_with_options(
    bucket,
    "k",
    body.StringBody("hello"),
    options,
  ))
  use maybe <- promise_await(r2.head(bucket, "k"))
  let assert Some(object) = maybe

  assert list.contains(object.custom_metadata, #("__proto__", "value"))
  assert list.contains(object.custom_metadata, #("a", "1"))
  promise.resolve(Nil)
}

@target(javascript)
pub fn put_with_options_omits_unset_options_test() -> Promise(Nil) {
  let bucket = fake_bucket()

  use maybe <- promise_await(r2.put_with_options(
    bucket,
    "k",
    body.StringBody("hello"),
    r2.default_put_options(),
  ))
  let assert Some(_) = maybe

  bucket_calls(bucket)
  |> list.first
  |> should.equal(Ok(
    "{\"op\":\"put\",\"key\":\"k\",\"value\":{\"type\":\"string\",\"value\":\"hello\"},\"options\":{}}",
  ))
  promise.resolve(Nil)
}

@target(javascript)
pub fn put_with_options_forwards_partial_options_test() -> Promise(Nil) {
  let bucket = fake_bucket()
  let options =
    r2.PutOptions(
      http_metadata: empty_http_metadata(),
      custom_metadata: [],
      storage_class: Some("InfrequentAccess"),
    )

  use maybe <- promise_await(r2.put_with_options(
    bucket,
    "k",
    body.StringBody("hello"),
    options,
  ))
  let assert Some(_) = maybe

  bucket_calls(bucket)
  |> list.first
  |> should.equal(Ok(
    "{\"op\":\"put\",\"key\":\"k\",\"value\":{\"type\":\"string\",\"value\":\"hello\"},\"options\":{\"storageClass\":\"InfrequentAccess\"}}",
  ))
  promise.resolve(Nil)
}

@target(javascript)
pub fn head_missing_returns_none_test() -> Promise(Nil) {
  let bucket = fake_bucket()

  use maybe <- promise_await(r2.head(bucket, "missing"))

  maybe |> should.equal(None)
  bucket_calls(bucket)
  |> list.first
  |> should.equal(Ok("{\"op\":\"head\",\"key\":\"missing\"}"))
  promise.resolve(Nil)
}

@target(javascript)
pub fn head_converts_object_fields_test() -> Promise(Nil) {
  let bucket = fake_bucket()
  let options =
    r2.PutOptions(
      http_metadata: r2.HttpMetadata(
        content_type: Some("text/plain"),
        content_language: Some("en"),
        content_disposition: Some("inline"),
        content_encoding: Some("identity"),
        cache_control: Some("max-age=60"),
        cache_expiry: Some(1_600_000_000_000),
      ),
      custom_metadata: [#("a", "1"), #("b", "2")],
      storage_class: Some("Standard"),
    )
  use _ <- promise_await(r2.put_with_options(
    bucket,
    "key",
    body.StringBody("hello"),
    options,
  ))

  use maybe <- promise_await(r2.head(bucket, "key"))
  let assert Some(object) = maybe

  object
  |> should.equal(r2.R2Object(
    key: "key",
    version: "v1",
    size: 5,
    etag: etag_of("hello"),
    http_etag: "\"" <> etag_of("hello") <> "\"",
    uploaded: uploaded_millis(),
    http_metadata: r2.HttpMetadata(
      content_type: Some("text/plain"),
      content_language: Some("en"),
      content_disposition: Some("inline"),
      content_encoding: Some("identity"),
      cache_control: Some("max-age=60"),
      cache_expiry: Some(1_600_000_000_000),
    ),
    custom_metadata: [#("a", "1"), #("b", "2")],
    storage_class: "Standard",
  ))
  promise.resolve(Nil)
}

@target(javascript)
pub fn head_without_metadata_uses_defaults_test() -> Promise(Nil) {
  let bucket = fake_bucket()
  use _ <- promise_await(r2.put(bucket, "key", body.StringBody("hello")))

  use maybe <- promise_await(r2.head(bucket, "key"))
  let assert Some(object) = maybe

  object.http_metadata |> should.equal(empty_http_metadata())
  object.custom_metadata |> should.equal([])
  object.storage_class |> should.equal("Standard")
  promise.resolve(Nil)
}

@target(javascript)
pub fn get_missing_returns_none_test() -> Promise(Nil) {
  let bucket = fake_bucket()

  use maybe <- promise_await(r2.get(bucket, "missing"))

  maybe |> should.equal(None)
  bucket_calls(bucket)
  |> list.first
  |> should.equal(Ok("{\"op\":\"get\",\"key\":\"missing\"}"))
  promise.resolve(Nil)
}

@target(javascript)
pub fn get_body_methods_test() -> Promise(Nil) {
  let bucket = fake_bucket()
  use _ <- promise_await(r2.put(bucket, "text", body.StringBody("hello world")))
  use _ <- promise_await(r2.put(
    bucket,
    "json",
    body.StringBody("{\"a\":1,\"b\":[true]}"),
  ))
  use _ <- promise_await(r2.put(bucket, "blob", body.StringBody("blob content")))

  use maybe_text <- promise_await(r2.get(bucket, "text"))
  let assert Some(text_object) = maybe_text
  use text <- promise_await(r2.body_text(text_object))
  text |> should.equal("hello world")
  use second_read <- promise_await(
    settle(fn() { r2.body_array_buffer(text_object) }),
  )
  case second_read {
    Error(_) -> Nil
    Ok(_) -> panic as "expected reading a consumed R2 body to reject"
  }
  use maybe_text_again <- promise_await(r2.get(bucket, "text"))
  let assert Some(text_object_again) = maybe_text_again
  use bits <- promise_await(r2.body_array_buffer(text_object_again))
  bits |> should.equal(<<"hello world":utf8>>)
  text_object
  |> r2.body_object
  |> should.equal(r2.R2Object(
    key: "text",
    version: "v1",
    size: 11,
    etag: etag_of("hello world"),
    http_etag: "\"" <> etag_of("hello world") <> "\"",
    uploaded: uploaded_millis(),
    http_metadata: empty_http_metadata(),
    custom_metadata: [],
    storage_class: "Standard",
  ))

  use maybe_json <- promise_await(r2.get(bucket, "json"))
  let assert Some(json_object) = maybe_json
  use json <- promise_await(r2.body_json(json_object))
  decode.run(json, decode.at(["a"], decode.int))
  |> should.equal(Ok(1))

  use maybe_blob <- promise_await(r2.get(bucket, "blob"))
  let assert Some(blob_object) = maybe_blob
  use blob <- promise_await(r2.body_blob(blob_object))
  use blob_content <- promise_await(blob_text(blob))
  blob_content |> should.equal("blob content")
  promise.resolve(Nil)
}

@target(javascript)
pub fn delete_removes_object_test() -> Promise(Nil) {
  let bucket = fake_bucket()
  use _ <- promise_await(r2.put(bucket, "a", body.StringBody("value")))

  use result <- promise_await(r2.delete(bucket, "a"))

  result |> should.equal(Nil)
  bucket_calls(bucket)
  |> list.contains("{\"op\":\"delete\",\"keys\":\"a\"}")
  |> should.equal(True)
  use maybe <- promise_await(r2.head(bucket, "a"))
  maybe |> should.equal(None)
  promise.resolve(Nil)
}

@target(javascript)
pub fn delete_many_removes_objects_test() -> Promise(Nil) {
  let bucket = fake_bucket()
  use _ <- promise_await(r2.put(bucket, "a", body.StringBody("1")))
  use _ <- promise_await(r2.put(bucket, "b", body.StringBody("2")))
  use _ <- promise_await(r2.put(bucket, "c", body.StringBody("3")))

  use result <- promise_await(r2.delete_many(bucket, ["a", "b"]))

  result |> should.equal(Nil)
  bucket_calls(bucket)
  |> list.contains("{\"op\":\"delete\",\"keys\":[\"a\",\"b\"]}")
  |> should.equal(True)
  use maybe_a <- promise_await(r2.head(bucket, "a"))
  maybe_a |> should.equal(None)
  use maybe_b <- promise_await(r2.head(bucket, "b"))
  maybe_b |> should.equal(None)
  use maybe_c <- promise_await(r2.head(bucket, "c"))
  let assert Some(object) = maybe_c
  object.key |> should.equal("c")
  promise.resolve(Nil)
}

@target(javascript)
fn seed_list_bucket() -> Promise(Bucket) {
  let bucket = fake_bucket()
  use _ <- promise_await(r2.put_with_options(
    bucket,
    "a/1",
    body.StringBody("one"),
    r2.PutOptions(
      http_metadata: r2.HttpMetadata(
        content_type: Some("text/plain"),
        content_language: None,
        content_disposition: None,
        content_encoding: None,
        cache_control: None,
        cache_expiry: None,
      ),
      custom_metadata: [#("id", "1")],
      storage_class: None,
    ),
  ))
  use _ <- promise_await(r2.put(bucket, "a/2", body.StringBody("two")))
  use _ <- promise_await(r2.put(bucket, "b/1", body.StringBody("three")))
  promise.resolve(bucket)
}

@target(javascript)
pub fn list_filters_and_converts_objects_test() -> Promise(Nil) {
  use bucket <- promise_await(seed_list_bucket())

  use result <- promise_await(r2.list(
    bucket,
    r2.ListOptions(
      prefix: Some("a/"),
      cursor: None,
      delimiter: None,
      limit: Some(10),
      include: [r2.IncludeHttpMetadata, r2.IncludeCustomMetadata],
    ),
  ))

  result.truncated |> should.equal(False)
  result.cursor |> should.equal(None)
  result.delimited_prefixes |> should.equal([])
  result.objects
  |> list.map(fn(object) { object.key })
  |> should.equal(["a/1", "a/2"])
  let assert [first, _] = result.objects
  first.http_metadata.content_type |> should.equal(Some("text/plain"))
  first.http_metadata.content_language |> should.equal(None)
  first.http_metadata.content_disposition |> should.equal(None)
  first.http_metadata.content_encoding |> should.equal(None)
  first.http_metadata.cache_control |> should.equal(None)
  first.http_metadata.cache_expiry |> should.equal(None)
  first.custom_metadata |> should.equal([#("id", "1")])

  bucket_calls(bucket)
  |> list.last
  |> should.equal(Ok(
    "{\"op\":\"list\",\"options\":{\"include\":[\"httpMetadata\",\"customMetadata\"],\"limit\":10,\"prefix\":\"a/\"}}",
  ))
  promise.resolve(Nil)
}

@target(javascript)
pub fn list_pagination_test() -> Promise(Nil) {
  use bucket <- promise_await(seed_list_bucket())

  use first_page <- promise_await(r2.list(
    bucket,
    r2.ListOptions(
      prefix: None,
      cursor: None,
      delimiter: None,
      limit: Some(2),
      include: [],
    ),
  ))
  first_page.truncated |> should.equal(True)
  first_page.cursor |> should.equal(Some("a/2"))
  first_page.objects
  |> list.map(fn(object) { object.key })
  |> should.equal(["a/1", "a/2"])

  use second_page <- promise_await(r2.list(
    bucket,
    r2.ListOptions(
      prefix: None,
      cursor: Some("a/2"),
      delimiter: None,
      limit: Some(2),
      include: [],
    ),
  ))
  second_page.truncated |> should.equal(False)
  second_page.cursor |> should.equal(None)
  second_page.objects
  |> list.map(fn(object) { object.key })
  |> should.equal(["b/1"])

  bucket_calls(bucket)
  |> list.last
  |> should.equal(Ok(
    "{\"op\":\"list\",\"options\":{\"cursor\":\"a/2\",\"limit\":2}}",
  ))
  promise.resolve(Nil)
}

@target(javascript)
pub fn list_delimiter_test() -> Promise(Nil) {
  use bucket <- promise_await(seed_list_bucket())

  use result <- promise_await(r2.list(
    bucket,
    r2.ListOptions(
      prefix: None,
      cursor: None,
      delimiter: Some("/"),
      limit: None,
      include: [],
    ),
  ))

  result.objects |> should.equal([])
  result.delimited_prefixes |> should.equal(["a/", "b/"])

  bucket_calls(bucket)
  |> list.last
  |> should.equal(Ok("{\"op\":\"list\",\"options\":{\"delimiter\":\"/\"}}"))
  promise.resolve(Nil)
}

@target(javascript)
pub fn list_include_options_test() -> Promise(Nil) {
  use bucket <- promise_await(seed_list_bucket())

  use result <- promise_await(r2.list(
    bucket,
    r2.ListOptions(
      prefix: Some("a/"),
      cursor: None,
      delimiter: None,
      limit: None,
      include: [r2.IncludeCustomMetadata, r2.IncludeHttpMetadata],
    ),
  ))

  let assert [first, _] = result.objects
  first.http_metadata.content_type |> should.equal(Some("text/plain"))
  first.http_metadata.content_language |> should.equal(None)
  first.http_metadata.content_disposition |> should.equal(None)
  first.http_metadata.content_encoding |> should.equal(None)
  first.http_metadata.cache_control |> should.equal(None)
  first.http_metadata.cache_expiry |> should.equal(None)
  first.custom_metadata |> should.equal([#("id", "1")])

  bucket_calls(bucket)
  |> list.last
  |> should.equal(Ok(
    "{\"op\":\"list\",\"options\":{\"include\":[\"customMetadata\",\"httpMetadata\"],\"prefix\":\"a/\"}}",
  ))

  use without_include <- promise_await(r2.list(
    bucket,
    r2.default_list_options(),
  ))
  let assert [default_first, ..] = without_include.objects
  default_first.http_metadata.content_type |> should.equal(None)
  default_first.custom_metadata |> should.equal([])
  bucket_calls(bucket)
  |> list.last
  |> should.equal(Ok("{\"op\":\"list\",\"options\":{}}"))
  promise.resolve(Nil)
}

@target(javascript)
pub fn default_list_options_test() {
  r2.default_list_options()
  |> should.equal(
    r2.ListOptions(
      prefix: None,
      cursor: None,
      delimiter: None,
      limit: None,
      include: [],
    ),
  )
}

@target(javascript)
pub fn default_put_options_test() {
  r2.default_put_options()
  |> should.equal(r2.PutOptions(
    http_metadata: empty_http_metadata(),
    custom_metadata: [],
    storage_class: None,
  ))
}

@target(javascript)
pub fn rejected_promises_propagate_test() -> Promise(Nil) {
  let bucket = fake_bucket()

  fail_next(bucket, "head failed")
  use head_outcome <- promise_await(settle(fn() { r2.head(bucket, "k") }))
  head_outcome |> should.equal(Error("head failed"))

  fail_next(bucket, "get failed")
  use get_outcome <- promise_await(settle(fn() { r2.get(bucket, "k") }))
  get_outcome |> should.equal(Error("get failed"))

  fail_next(bucket, "put failed")
  use put_outcome <- promise_await(
    settle(fn() { r2.put(bucket, "k", body.StringBody("v")) }),
  )
  put_outcome |> should.equal(Error("put failed"))

  fail_next(bucket, "put options failed")
  use put_options_outcome <- promise_await(
    settle(fn() {
      r2.put_with_options(
        bucket,
        "k",
        body.StringBody("v"),
        r2.default_put_options(),
      )
    }),
  )
  put_options_outcome |> should.equal(Error("put options failed"))

  fail_next(bucket, "delete failed")
  use delete_outcome <- promise_await(settle(fn() { r2.delete(bucket, "k") }))
  delete_outcome |> should.equal(Error("delete failed"))

  fail_next(bucket, "delete many failed")
  use delete_many_outcome <- promise_await(
    settle(fn() { r2.delete_many(bucket, ["k"]) }),
  )
  delete_many_outcome |> should.equal(Error("delete many failed"))

  fail_next(bucket, "list failed")
  use list_outcome <- promise_await(
    settle(fn() { r2.list(bucket, r2.default_list_options()) }),
  )
  list_outcome |> should.equal(Error("list failed"))

  promise.resolve(Nil)
}

@target(javascript)
pub fn put_text_round_trip_property_test() -> Promise(Nil) {
  generators.text()
  |> js.forall_async(fn(text) {
    let bucket = fake_bucket()
    use _ <- promise_await(r2.put(bucket, "key", body.StringBody(text)))
    use maybe <- promise_await(r2.get(bucket, "key"))
    let assert Some(object) = maybe
    use read <- promise_await(r2.body_text(object))
    assert read == text
    promise.resolve(Nil)
  })
}

@target(javascript)
pub fn put_bytes_round_trip_property_test() -> Promise(Nil) {
  generators.bytes()
  |> js.forall_async(fn(bits) {
    let bucket = fake_bucket()
    use _ <- promise_await(r2.put(bucket, "key", body.BitArrayBody(bits)))
    use maybe <- promise_await(r2.get(bucket, "key"))
    let assert Some(object) = maybe
    use read <- promise_await(r2.body_array_buffer(object))
    assert read == bits
    promise.resolve(Nil)
  })
}

@target(javascript)
fn custom_metadata_generator() -> Generator(List(#(String, String))) {
  generator.list_of(generators.token(), length: generator.range(from: 0, to: 4))
  |> generator.map(with: fn(values) {
    list.index_map(values, fn(value, index) {
      #("k-" <> int.to_string(index), value)
    })
  })
}

@target(javascript)
pub fn custom_metadata_round_trip_property_test() -> Promise(Nil) {
  custom_metadata_generator()
  |> js.forall_async(fn(metadata) {
    let bucket = fake_bucket()
    use _ <- promise_await(r2.put_with_options(
      bucket,
      "key",
      body.StringBody("value"),
      r2.PutOptions(
        http_metadata: empty_http_metadata(),
        custom_metadata: metadata,
        storage_class: None,
      ),
    ))
    use maybe <- promise_await(r2.head(bucket, "key"))
    let assert Some(object) = maybe
    assert object.custom_metadata == metadata
    promise.resolve(Nil)
  })
}
