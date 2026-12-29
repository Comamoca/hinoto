//// Helpers for property tests that only exist on the JavaScript target.

@target(javascript)
import gleam/int
@target(javascript)
import gleam/javascript/promise.{type Promise}
@target(javascript)
import gleam/string
@target(javascript)
import hinoto.{type JsRequest, type JsResponse}
@target(javascript)
import metamon/generator.{type Generator}

@target(javascript)
/// `metamon.forall` for a property that returns a promise.
///
/// metamon runs properties synchronously, so a rejected promise would go
/// unnoticed there. This draws the inputs with `generator.sample` and awaits
/// them one by one. It does not shrink and does not try edge values, so prefer
/// `metamon.forall` whenever the property can be synchronous.
///
/// The failure message contains the seed. Pass it to `forall_async_seeded` to
/// replay the same inputs.
pub fn forall_async(
  generator: Generator(a),
  property: fn(a) -> Promise(Nil),
) -> Promise(Nil) {
  forall_async_seeded(generator, seed: int.random(1_000_000_000), property:)
}

@target(javascript)
pub fn forall_async_seeded(
  generator: Generator(a),
  seed seed: Int,
  property property: fn(a) -> Promise(Nil),
) -> Promise(Nil) {
  generator.sample(generator, count: 100, seed:)
  |> check_each(seed, property)
}

@target(javascript)
fn check_each(
  inputs: List(a),
  seed: Int,
  property: fn(a) -> Promise(Nil),
) -> Promise(Nil) {
  case inputs {
    [] -> promise.resolve(Nil)
    [input, ..rest] -> {
      use outcome <- promise.await(settle(fn() { property(input) }))
      case outcome {
        Ok(Nil) -> check_each(rest, seed, property)
        Error(message) ->
          panic as {
            "async property failed\n  seed:  "
            <> int.to_string(seed)
            <> "\n  input: "
            <> string.inspect(input)
            <> "\n  error: "
            <> message
          }
      }
    }
  }
}

@target(javascript)
/// Runs `task` and turns a panic or a rejected promise into `Error(message)`.
@external(javascript, "./js_ffi.mjs", "settle")
fn settle(task: fn() -> Promise(Nil)) -> Promise(Result(Nil, String))

@target(javascript)
@external(javascript, "./js_ffi.mjs", "newRequest")
pub fn new_request(
  url: String,
  method: String,
  headers: List(#(String, String)),
) -> JsRequest

@target(javascript)
@external(javascript, "./js_ffi.mjs", "newTextRequest")
pub fn new_text_request(body: String) -> JsRequest

@target(javascript)
@external(javascript, "./js_ffi.mjs", "newBytesRequest")
pub fn new_bytes_request(body: BitArray) -> JsRequest

@target(javascript)
@external(javascript, "./js_ffi.mjs", "responseStatus")
pub fn response_status(response: JsResponse) -> Int

@target(javascript)
/// Every value of the header `name`, in order.
@external(javascript, "./js_ffi.mjs", "responseHeaderValues")
pub fn response_header_values(
  response: JsResponse,
  name: String,
) -> List(String)

@target(javascript)
@external(javascript, "./js_ffi.mjs", "responseBytes")
pub fn response_bytes(response: JsResponse) -> Promise(BitArray)
