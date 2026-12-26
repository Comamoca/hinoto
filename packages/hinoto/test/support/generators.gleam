//// metamon generators shared by the property tests.

import gleam/http
import gleam/http/request.{type Request}
import gleam/http/response.{type Response}
import gleam/string
import hinoto.{type Hinoto}
import metamon/generator.{type Generator}

/// Unicode text without a leading byte order mark, which the Fetch standard
/// strips when a body is decoded as text.
pub fn text() -> Generator(String) {
  generator.string(
    of: generator.Unicode,
    length: generator.range(from: 0, to: 40),
  )
  |> generator.filter(keeping: fn(text) {
    !string.starts_with(text, "\u{FEFF}")
  })
}

/// Whole bytes, held either in their own buffer or as a view that starts in the
/// middle of a byte. Both are equal in Gleam but differ in memory on JavaScript.
pub fn bytes() -> Generator(BitArray) {
  let bytes = generator.bit_array(bytes: generator.range(from: 0, to: 64))
  generator.one_of([bytes, generator.map(bytes, with: offset_view)])
}

fn offset_view(bytes: BitArray) -> BitArray {
  let assert <<_:size(3), view:bits>> = <<0:size(3), bytes:bits>>
  view
}

/// Statuses that may carry a body. 1xx is rejected by the `Response`
/// constructor, and 204, 205 and 304 must not have a body.
pub fn status_with_body() -> Generator(Int) {
  generator.int(generator.range(from: 200, to: 599))
  |> generator.filter(keeping: fn(status) {
    status != 204 && status != 205 && status != 304
  })
}

/// The header names `headers` draws from. The set is small so that repeated
/// names, such as several `set-cookie` headers, are common.
pub const header_names = ["set-cookie", "vary", "x-request-id"]

/// Response headers in which a name may appear more than once.
pub fn headers() -> Generator(List(http.Header)) {
  generator.list_of(
    generator.tuple2(generator.element_of(header_names), token()),
    length: generator.range(from: 0, to: 6),
  )
}

/// A non-empty alphanumeric string, safe in URLs and header values.
pub fn token() -> Generator(String) {
  generator.string(
    of: generator.Alphanumeric,
    length: generator.range(from: 1, to: 12),
  )
}

/// Methods the `Request` constructor accepts on every JavaScript runtime.
pub fn method() -> Generator(http.Method) {
  generator.element_of([
    http.Get,
    http.Post,
    http.Put,
    http.Delete,
    http.Patch,
    http.Head,
    http.Options,
  ])
}

pub fn request() -> Generator(Request(String)) {
  generator.map3(method(), token(), text(), with: fn(method, path, body) {
    request.new()
    |> request.set_method(method)
    |> request.set_path("/" <> path)
    |> request.set_body(body)
  })
}

pub fn response() -> Generator(Response(String)) {
  generator.map3(status_with_body(), headers(), text(), with: response.Response)
}

pub fn hinoto() -> Generator(Hinoto(Int, String)) {
  generator.map3(
    request(),
    response(),
    generator.int(generator.range(from: -1000, to: 1000)),
    with: hinoto.Hinoto,
  )
}
