@target(javascript)
/// Property tests for the body reading functions (JavaScript target only).
import gleam/dynamic/decode
@target(javascript)
import gleam/int
@target(javascript)
import gleam/javascript/promise
@target(javascript)
import gleam/list
@target(javascript)
import gleam/string
@target(javascript)
import hinoto/body
@target(javascript)
import metamon/generator
@target(javascript)
import support/generators
@target(javascript)
import support/js

@target(javascript)
pub fn read_text_returns_the_original_text_test() {
  use text <- js.forall_async(generators.text())
  use from_string <- promise.await(body.read_text(body.StringBody(text)))
  assert from_string == Ok(text)

  let request = body.RequestBody(js.new_text_request(text))
  use from_request <- promise.map(body.read_text(request))
  assert from_request == Ok(text)
}

@target(javascript)
pub fn read_bits_returns_the_original_bytes_test() {
  use bytes <- js.forall_async(generators.bytes())
  use from_bits <- promise.await(body.read_bits(body.BitArrayBody(bytes)))
  assert from_bits == Ok(bytes)

  let request = body.RequestBody(js.new_bytes_request(bytes))
  use from_request <- promise.map(body.read_bits(request))
  assert from_request == Ok(bytes)
}

@target(javascript)
pub fn second_read_of_a_request_is_already_read_test() {
  // An empty body is not marked as used on every runtime, so keep it non-empty.
  use text <- js.forall_async(generators.token())
  let request = body.RequestBody(js.new_text_request(text))
  use _ <- promise.await(body.read_text(request))
  use as_text <- promise.await(body.read_text(request))
  assert as_text == Error(body.AlreadyRead)
  use as_bits <- promise.await(body.read_bits(request))
  assert as_bits == Error(body.AlreadyRead)
  use as_json <- promise.map(body.read_json(request))
  assert as_json == Error(body.AlreadyRead)
}

@target(javascript)
pub fn read_json_decodes_valid_json_test() {
  let numbers =
    generator.list_of(
      generator.int(generator.range(from: -1_000_000, to: 1_000_000)),
      length: generator.range(from: 0, to: 20),
    )
  use numbers <- js.forall_async(numbers)
  let json =
    "[" <> string.join(list.map(numbers, int.to_string), with: ",") <> "]"
  use from_string <- promise.await(body.read_json(body.StringBody(json)))
  let assert Ok(value) = from_string
  assert decode.run(value, decode.list(decode.int)) == Ok(numbers)

  let request = body.RequestBody(js.new_text_request(json))
  use from_request <- promise.map(body.read_json(request))
  let assert Ok(value) = from_request
  assert decode.run(value, decode.list(decode.int)) == Ok(numbers)
}

@target(javascript)
pub fn read_json_reports_invalid_json_as_parse_error_test() {
  use text <- js.forall_async(generators.text())
  // An unclosed object is never valid JSON.
  let invalid = "{" <> string.replace(text, each: "}", with: "")
  use from_string <- promise.await(body.read_json(body.StringBody(invalid)))
  let assert Error(body.ParseError(_)) = from_string

  let request = body.RequestBody(js.new_text_request(invalid))
  use from_request <- promise.map(body.read_json(request))
  let assert Error(body.ParseError(_)) = from_request
  Nil
}
