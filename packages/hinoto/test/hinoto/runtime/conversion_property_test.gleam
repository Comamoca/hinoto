@target(javascript)
/// Property tests for the request and response conversions of the JavaScript
/// runtimes. The conversions only use the Fetch API, so all of them run on
/// whichever runtime executes the tests.
///
/// `hinoto/runtime/node` is not covered here because importing it needs the npm
/// packages `@hono/node-server` and `ws`.
import gleam/bit_array
@target(javascript)
import gleam/http
@target(javascript)
import gleam/http/request.{type Request}
@target(javascript)
import gleam/http/response.{type Response}
@target(javascript)
import gleam/int
@target(javascript)
import gleam/javascript/promise.{type Promise}
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import gleam/string
@target(javascript)
import hinoto.{type JsRequest, type JsResponse}
@target(javascript)
import hinoto/body.{type Body}
@target(javascript)
import hinoto/runtime/bun
@target(javascript)
import hinoto/runtime/deno
@target(javascript)
import hinoto/runtime/workers
@target(javascript)
import metamon
@target(javascript)
import metamon/generator.{type Generator}
@target(javascript)
import support/generators
@target(javascript)
import support/js

@target(javascript)
fn response_converters() -> Generator(
  #(String, fn(Response(Body)) -> JsResponse),
) {
  generator.element_of([
    #("workers", workers.to_workers_response),
    #("deno", deno.to_deno_response),
    #("bun", bun.to_bun_response),
  ])
}

@target(javascript)
fn request_converters() -> Generator(
  #(String, fn(JsRequest) -> Promise(Request(Body))),
) {
  generator.element_of([
    #("workers", fn(request) {
      promise.resolve(workers.to_gleam_request(request))
    }),
    #("deno", deno.to_gleam_request),
    #("bun", bun.to_gleam_request),
  ])
}

@target(javascript)
pub fn response_keeps_status_and_headers_test() {
  generator.tuple2(response_converters(), generators.response())
  |> metamon.forall(fn(input) {
    let #(#(_, convert), response) = input
    let converted =
      convert(response.set_body(response, body.StringBody(response.body)))

    assert js.response_status(converted) == response.status
    list.each(generators.header_names, fn(name) {
      assert js.response_header_values(converted, name)
        == list.key_filter(response.headers, name)
    })
  })
}

@target(javascript)
pub fn response_without_body_keeps_status_test() {
  generator.tuple2(
    response_converters(),
    generator.int(generator.range(from: 200, to: 599)),
  )
  |> metamon.forall(fn(input) {
    let #(#(_, convert), status) = input
    let converted =
      convert(response.new(status) |> response.set_body(body.EmptyBody))
    assert js.response_status(converted) == status
  })
}

@target(javascript)
pub fn response_keeps_body_bytes_test() {
  let bodies =
    generator.one_of([
      generator.map(generators.text(), with: fn(text) {
        #(body.StringBody(text), bit_array.from_string(text))
      }),
      generator.map(generators.bytes(), with: fn(bytes) {
        #(body.BitArrayBody(bytes), bytes)
      }),
    ])
  generator.tuple2(response_converters(), bodies)
  |> js.forall_async(fn(input) {
    let #(#(_, convert), #(body, expected)) = input
    let converted = convert(response.new(200) |> response.set_body(body))
    use bytes <- promise.map(js.response_bytes(converted))
    assert bytes == expected
  })
}

@target(javascript)
type RequestParts {
  RequestParts(
    method: http.Method,
    scheme: http.Scheme,
    host: String,
    port: Option(Int),
    path: String,
    query: Option(String),
  )
}

@target(javascript)
fn request_parts() -> Generator(RequestParts) {
  let path =
    generator.list_of(
      generators.token(),
      length: generator.range(from: 0, to: 4),
    )
    |> generator.map(with: fn(segments) { "/" <> string.join(segments, "/") })
  let query =
    generator.map2(generators.token(), generators.token(), with: fn(key, value) {
      key <> "=" <> value
    })
  generator.map6(
    generators.method(),
    generator.element_of([http.Http, http.Https]),
    generator.element_of(["localhost", "example.com", "127.0.0.1"]),
    generator.option_of(generator.int(generator.range(from: 1024, to: 65_535))),
    path,
    generator.option_of(query),
    with: RequestParts,
  )
}

@target(javascript)
fn to_url(parts: RequestParts) -> String {
  let port = case parts.port {
    Some(port) -> ":" <> int.to_string(port)
    None -> ""
  }
  let query = case parts.query {
    Some(query) -> "?" <> query
    None -> ""
  }
  http.scheme_to_string(parts.scheme)
  <> "://"
  <> parts.host
  <> port
  <> parts.path
  <> query
}

@target(javascript)
pub fn request_keeps_method_url_and_headers_test() {
  generator.tuple3(request_converters(), request_parts(), generators.token())
  |> js.forall_async(fn(input) {
    let #(#(_, convert), parts, header) = input
    let js_request =
      js.new_request(
        to_url(parts),
        parts.method |> http.method_to_string |> string.uppercase,
        [#("X-Request-Id", header)],
      )
    use converted <- promise.map(convert(js_request))

    let default_port = case parts.scheme {
      http.Http -> 80
      http.Https -> 443
    }
    // Comparing whole records also checks that the conversion builds real Gleam
    // values and not look-alike JavaScript objects.
    assert converted
      == request.Request(
        method: parts.method,
        headers: converted.headers,
        body: body.RequestBody(js_request),
        scheme: parts.scheme,
        host: parts.host,
        port: Some(option.unwrap(parts.port, default_port)),
        path: parts.path,
        query: parts.query,
      )
    assert request.get_header(converted, "x-request-id") == Ok(header)
  })
}
