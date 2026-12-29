//// Body types for HTTP Request/Response
////
//// This module provides types representing various body formats.
//// Body types support lazy evaluation - the actual body content is only read when explicitly requested.
////
//// The `read_*` functions return a `Promise` on JavaScript and a plain `Result`
//// on Erlang.

import gleam/dynamic.{type Dynamic}
import gleam/http/response.{type Response}
import hinoto.{type JsRequest, type JsResponse}

@target(erlang)
import gleam/bit_array
@target(erlang)
import gleam/erlang/reference.{type Reference}
@target(erlang)
import gleam/http/request.{type Request}
@target(erlang)
import gleam/int
@target(erlang)
import gleam/result
@target(erlang)
import mist

@target(javascript)
import gleam/javascript/promise.{type Promise}

/// Opaque type representing a JavaScript Blob object
pub type JsBlob

/// Opaque type representing a JavaScript ArrayBuffer object
pub type JsArrayBuffer

/// Opaque type representing a JavaScript TypedArray object (Uint8Array, Int8Array, etc.)
pub type JsTypedArray

/// Opaque type representing a JavaScript DataView object
pub type JsDataView

/// Opaque type representing a JavaScript FormData object
pub type JsFormData

/// Opaque type representing a JavaScript ReadableStream object
pub type JsReadableStream

/// Opaque type representing a JavaScript URLSearchParams object
pub type JsURLSearchParams

/// Represents different types of HTTP body content
///
/// This type provides a unified way to handle various body formats in HTTP requests and responses.
/// Each variant corresponds to a specific JavaScript body type defined in the MDN specification.
///
/// ## Lazy Evaluation
///
/// Body content is not read immediately when converting a JavaScript Request to a Gleam Request.
/// Instead, the Request object itself is stored and can be read later using specific reading functions.
/// This approach improves performance by avoiding unnecessary body reads (e.g., for GET requests).
///
/// ## Supported Body Types
///
/// - `StringBody`: Text content (already read as String)
/// - `BitArrayBody`: Binary content (already read as BitArray)
/// - `BlobBody`: Binary Large Object (files, images, etc.)
/// - `ArrayBufferBody`: Fixed-length binary data
/// - `TypedArrayBody`: Typed array views (Uint8Array, etc.)
/// - `DataViewBody`: Flexible view over ArrayBuffer
/// - `FormDataBody`: Form submission data
/// - `ReadableStreamBody`: Streaming data
/// - `URLSearchParamsBody`: URL query parameters
/// - `RequestBody`: JavaScript Request object for lazy reading
/// - `EmptyBody`: No body content
pub type Body {
  /// Text content (String)
  ///
  /// Used when body has already been read as text.
  StringBody(String)

  /// Binary content (BitArray)
  ///
  /// Used when body has already been read as binary data in Gleam.
  BitArrayBody(BitArray)

  /// Blob (Binary Large Object)
  ///
  /// Used for files, images, and other binary data.
  BlobBody(JsBlob)

  /// ArrayBuffer (fixed-length binary data)
  ///
  /// Used for raw binary data with fixed length.
  ArrayBufferBody(JsArrayBuffer)

  /// TypedArray (typed array view)
  ///
  /// Used for typed views over binary data (Uint8Array, Int8Array, etc.).
  TypedArrayBody(JsTypedArray)

  /// DataView (flexible ArrayBuffer view)
  ///
  /// Used for flexible reading/writing of binary data.
  DataViewBody(JsDataView)

  /// FormData (form submission data)
  ///
  /// Used for handling HTML form submissions.
  FormDataBody(JsFormData)

  /// ReadableStream (streaming data)
  ///
  /// Used for streaming large amounts of data.
  ReadableStreamBody(JsReadableStream)

  /// URLSearchParams (URL query parameters)
  ///
  /// Used for URL-encoded form data.
  URLSearchParamsBody(JsURLSearchParams)

  /// The runtime's own request (for lazy body reading)
  ///
  /// This is a JavaScript Request object, or the Mist request on Erlang.
  /// The most common variant for incoming requests.
  /// The body is not read until explicitly requested via read_* functions.
  RequestBody(JsRequest)

  /// Response built by the runtime itself, such as a WebSocket handshake
  ///
  /// On JavaScript this holds a pre-built Response object, which the runtime
  /// returns as it is. On Erlang it holds a Mist `ResponseData`, and the status
  /// and headers still come from the Gleam response.
  WebSocketBody(JsResponse)

  /// Empty body (no content)
  ///
  /// Used when there is no body content (e.g., GET requests, 204 responses).
  EmptyBody
}

/// Errors that can occur when reading body content
pub type BodyReadError {
  /// Body has already been read (cannot read twice)
  AlreadyRead

  /// Failed to parse body content (e.g., invalid JSON, invalid form data)
  ParseError(message: String)

  /// Failed to read body content (I/O error, network error, etc.)
  ReadError(message: String)

  /// Unsupported body type for the requested operation
  UnsupportedBodyType(message: String)
}

@target(javascript)
/// Reads the body content as text (String)
///
/// This function reads the entire body content as a UTF-8 text string.
/// It can be used with RequestBody to lazily read the body when needed.
///
/// ## Example
/// ```gleam
/// use body_text <- promise.await(read_text(request.body))
/// case body_text {
///   Ok(text) -> // Process text...
///   Error(AlreadyRead) -> // Body was already read
///   Error(ReadError(msg)) -> // I/O error occurred
/// }
/// ```
@external(javascript, "./body_ffi.mjs", "readText")
pub fn read_text(body: Body) -> Promise(Result(String, BodyReadError))

@target(javascript)
/// Reads the body content as binary data (BitArray)
///
/// This function reads the entire body content as binary data.
/// Useful for handling files, images, and other binary content.
///
/// ## Example
/// ```gleam
/// use body_bits <- promise.await(read_bits(request.body))
/// case body_bits {
///   Ok(bits) -> // Process binary data...
///   Error(AlreadyRead) -> // Body was already read
///   Error(ReadError(msg)) -> // I/O error occurred
/// }
/// ```
@external(javascript, "./body_ffi.mjs", "readBits")
pub fn read_bits(body: Body) -> Promise(Result(BitArray, BodyReadError))

@target(javascript)
/// Reads the body content as JSON
///
/// This function reads and parses the body content as JSON.
/// The result is a dynamic value that can be decoded using gleam/dynamic.
///
/// ## Example
/// ```gleam
/// use body_json <- promise.await(read_json(request.body))
/// case body_json {
///   Ok(json) -> // Decode JSON using gleam/dynamic...
///   Error(ParseError(msg)) -> // Invalid JSON
///   Error(ReadError(msg)) -> // I/O error occurred
/// }
/// ```
@external(javascript, "./body_ffi.mjs", "readJson")
pub fn read_json(body: Body) -> Promise(Result(Dynamic, BodyReadError))

/// Default response handler with Body type
///
/// This function creates a basic HTTP 200 OK response with a StringBody.
/// It's used as the default response in runtimes with Body type support.
pub fn default_response_body() -> Response(Body) {
  response.new(200)
  |> response.set_body(StringBody("Hello from hinoto!"))
}

@target(erlang)
/// The largest request body the `read_*` functions accept, in bytes (8 MiB).
///
/// Use `read_bits_up_to` to choose another limit.
pub const default_max_body_size = 8_388_608

@target(erlang)
/// A Mist request, with an identity so that a second read can be detected.
type LazyRequest {
  LazyRequest(id: Reference, request: Request(mist.Connection))
}

@target(erlang)
/// Reads the body content as text (String)
///
/// Bodies larger than `default_max_body_size` are rejected with `ReadError`.
pub fn read_text(body: Body) -> Result(String, BodyReadError) {
  case body {
    StringBody(text) -> Ok(text)
    EmptyBody -> Ok("")
    RequestBody(request) -> {
      use bits <- result.try(read_request(request, default_max_body_size))
      bit_array.to_string(bits)
      |> result.replace_error(ReadError("Request body is not valid UTF-8"))
    }
    _ -> Error(UnsupportedBodyType("Cannot read text from this body type"))
  }
}

@target(erlang)
/// Reads the body content as binary data (BitArray)
///
/// Bodies larger than `default_max_body_size` are rejected with `ReadError`.
pub fn read_bits(body: Body) -> Result(BitArray, BodyReadError) {
  read_bits_up_to(body, default_max_body_size)
}

@target(erlang)
/// Reads the body content as binary data, rejecting a request body larger than
/// `limit` bytes.
///
/// A chunked request does not announce its size, so Mist reads all of it before
/// the limit is checked.
pub fn read_bits_up_to(
  body: Body,
  limit: Int,
) -> Result(BitArray, BodyReadError) {
  case body {
    BitArrayBody(bits) -> Ok(bits)
    EmptyBody -> Ok(<<>>)
    RequestBody(request) -> read_request(request, limit)
    _ -> Error(UnsupportedBodyType("Cannot read bits from this body type"))
  }
}

@target(erlang)
/// Reads the body content as JSON
///
/// The result is a dynamic value that can be decoded using gleam/dynamic/decode.
/// This needs Erlang/OTP 27 or later.
pub fn read_json(body: Body) -> Result(Dynamic, BodyReadError) {
  case body {
    EmptyBody -> Error(ParseError("Cannot parse JSON from empty body"))
    StringBody(text) -> parse_json(<<text:utf8>>)
    RequestBody(request) ->
      read_request(request, default_max_body_size) |> result.try(parse_json)
    _ -> Error(UnsupportedBodyType("Cannot read JSON from this body type"))
  }
}

@target(erlang)
fn read_request(
  request: JsRequest,
  limit: Int,
) -> Result(BitArray, BodyReadError) {
  let LazyRequest(id:, request:) = to_lazy_request(request)
  // Mist would wait on the socket for bytes that were already taken.
  case mark_as_read(id) {
    False -> Error(AlreadyRead)
    True -> {
      let too_large =
        ReadError(
          "Request body is larger than " <> int.to_string(limit) <> " bytes",
        )
      case mist.read_body(request, limit) {
        Ok(request) ->
          case bit_array.byte_size(request.body) > limit {
            True -> Error(too_large)
            False -> Ok(request.body)
          }
        Error(mist.ExcessBody) -> Error(too_large)
        Error(mist.MalformedBody) -> Error(ReadError("Malformed request body"))
      }
    }
  }
}

@target(erlang)
fn parse_json(bits: BitArray) -> Result(Dynamic, BodyReadError) {
  decode_json(bits) |> result.map_error(ParseError)
}

@target(erlang)
/// Wraps a Mist request so that its body can be read later.
@internal
pub fn from_mist_request(request: Request(mist.Connection)) -> Body {
  RequestBody(from_lazy_request(LazyRequest(id: reference.new(), request:)))
}

@target(erlang)
/// Returns the Mist request held by a `RequestBody`.
@internal
pub fn to_mist_request(request: JsRequest) -> Request(mist.Connection) {
  to_lazy_request(request).request
}

// `JsRequest` is an opaque stand-in for the runtime's request. Only
// `from_mist_request` creates one on Erlang, so these casts always match.
@target(erlang)
@external(erlang, "hinoto_body_ffi", "identity")
fn from_lazy_request(request: LazyRequest) -> JsRequest

@target(erlang)
@external(erlang, "hinoto_body_ffi", "identity")
fn to_lazy_request(request: JsRequest) -> LazyRequest

@target(erlang)
/// Returns False if the request was marked before.
@external(erlang, "hinoto_body_ffi", "mark_as_read")
fn mark_as_read(id: Reference) -> Bool

@target(erlang)
@external(erlang, "hinoto_body_ffi", "decode_json")
fn decode_json(bits: BitArray) -> Result(Dynamic, String)
