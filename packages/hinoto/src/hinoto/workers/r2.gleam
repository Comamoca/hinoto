@target(javascript)
/// Cloudflare Workers R2 binding support for Hinoto
///
/// This module wraps the Workers R2 binding API. A `Bucket` is obtained with
/// `from_env` and then used to read, write, delete and list objects.
import gleam/dynamic.{type Dynamic}

@target(javascript)
import gleam/javascript/promise.{type Promise}

@target(javascript)
import gleam/option.{type Option, None, Some}

@target(javascript)
import hinoto/body.{type Body, type JsBlob}

@target(javascript)
import hinoto/runtime/workers.{type Env}

@target(javascript)
/// An R2 bucket binding from the Workers `env` object.
pub type Bucket

@target(javascript)
/// HTTP metadata stored with an R2 object.
pub type HttpMetadata {
  HttpMetadata(
    /// The `Content-Type` header value
    content_type: Option(String),
    /// The `Content-Language` header value
    content_language: Option(String),
    /// The `Content-Disposition` header value
    content_disposition: Option(String),
    /// The `Content-Encoding` header value
    content_encoding: Option(String),
    /// The `Cache-Control` header value
    cache_control: Option(String),
    /// When the cached response expires, in milliseconds since the epoch
    cache_expiry: Option(Int),
  )
}

@target(javascript)
/// An R2 object's metadata.
pub type R2Object {
  R2Object(
    /// The object key
    key: String,
    /// The object version
    version: String,
    /// The object size in bytes
    size: Int,
    /// The object ETag
    etag: String,
    /// The object ETag, quoted for use in HTTP headers
    http_etag: String,
    /// When the object was uploaded, in milliseconds since the epoch
    uploaded: Int,
    /// HTTP metadata attached to the object
    http_metadata: HttpMetadata,
    /// Custom metadata attached to the object
    custom_metadata: List(#(String, String)),
    /// The storage class of the object
    storage_class: String,
  )
}

@target(javascript)
/// An R2 object together with its readable body.
pub type R2ObjectBody

@target(javascript)
/// Options for storing an R2 object.
pub type PutOptions {
  PutOptions(
    /// HTTP metadata to store with the object
    http_metadata: HttpMetadata,
    /// Custom metadata to store with the object
    custom_metadata: List(#(String, String)),
    /// The storage class to store the object in
    storage_class: Option(String),
  )
}

@target(javascript)
/// Metadata to include in `list` results.
pub type Include {
  /// Include HTTP metadata in the listed objects
  IncludeHttpMetadata
  /// Include custom metadata in the listed objects
  IncludeCustomMetadata
}

@target(javascript)
/// Options for listing R2 objects.
pub type ListOptions {
  ListOptions(
    /// Only list keys that start with this prefix
    prefix: Option(String),
    /// Continue listing after this cursor
    cursor: Option(String),
    /// Group keys that share a delimiter into delimited prefixes
    delimiter: Option(String),
    /// The maximum number of objects to return
    limit: Option(Int),
    /// Metadata to include in the listed objects
    include: List(Include),
  )
}

@target(javascript)
/// The result of listing R2 objects.
pub type ListResult {
  ListResult(
    /// The objects in this page
    objects: List(R2Object),
    /// Whether more objects exist after this page
    truncated: Bool,
    /// The cursor for the next page, when truncated
    cursor: Option(String),
    /// Key prefixes grouped by the delimiter
    delimited_prefixes: List(String),
  )
}

@target(javascript)
/// Returns the R2 bucket binding named `name` from `env`.
///
/// Throws when the binding is missing, because a missing binding is a
/// deployment configuration error.
@external(javascript, "./ffi.r2.mjs", "fromEnv")
pub fn from_env(env: Env, name: String) -> Bucket

@target(javascript)
/// Reads the metadata of the object at `key`.
///
/// Returns `None` when the object does not exist.
@external(javascript, "./ffi.r2.mjs", "head")
pub fn head(bucket: Bucket, key: String) -> Promise(Option(R2Object))

@target(javascript)
/// Reads the object at `key` together with its body.
///
/// Returns `None` when the object does not exist.
@external(javascript, "./ffi.r2.mjs", "get")
pub fn get(bucket: Bucket, key: String) -> Promise(Option(R2ObjectBody))

@target(javascript)
/// Stores `value` at `key` and returns the stored object's metadata.
///
/// R2 requires the uploaded value to have a known length. Streams without a
/// known length, such as a chunked `ReadableStreamBody`, are rejected. Pass
/// buffered data instead (`StringBody` or `BitArrayBody`). A `RequestBody`
/// can be buffered with `body.read_bits`; for a `ReadableStreamBody`, wrap
/// the stream in a JS `FixedLengthStream` when its length is known.
@external(javascript, "./ffi.r2.mjs", "put")
pub fn put(bucket: Bucket, key: String, value: Body) -> Promise(R2Object)

@target(javascript)
/// Stores `value` at `key` with `options` and returns the stored object's
/// metadata.
///
/// Returns `None` when the store did not happen.
///
/// As with `put`, the uploaded value must have a known length. Buffer a
/// `RequestBody` with `body.read_bits`, or pass a `StringBody` or
/// `BitArrayBody`.
@external(javascript, "./ffi.r2.mjs", "putWithOptions")
pub fn put_with_options(
  bucket: Bucket,
  key: String,
  value: Body,
  options: PutOptions,
) -> Promise(Option(R2Object))

@target(javascript)
/// Deletes the object at `key`.
@external(javascript, "./ffi.r2.mjs", "deleteObject")
pub fn delete(bucket: Bucket, key: String) -> Promise(Nil)

@target(javascript)
/// Deletes all objects at `keys`.
@external(javascript, "./ffi.r2.mjs", "deleteMany")
pub fn delete_many(bucket: Bucket, keys: List(String)) -> Promise(Nil)

@target(javascript)
/// Lists objects in the bucket matching `options`.
@external(javascript, "./ffi.r2.mjs", "list")
pub fn list(bucket: Bucket, options: ListOptions) -> Promise(ListResult)

@target(javascript)
/// Returns list options with no filter and no included metadata.
pub fn default_list_options() -> ListOptions {
  ListOptions(
    prefix: None,
    cursor: None,
    delimiter: None,
    limit: None,
    include: [],
  )
}

@target(javascript)
/// Returns put options with no metadata and no storage class.
pub fn default_put_options() -> PutOptions {
  PutOptions(
    http_metadata: HttpMetadata(
      content_type: None,
      content_language: None,
      content_disposition: None,
      content_encoding: None,
      cache_control: None,
      cache_expiry: None,
    ),
    custom_metadata: [],
    storage_class: None,
  )
}

@target(javascript)
/// Reads the object body as text.
@external(javascript, "./ffi.r2.mjs", "bodyText")
pub fn body_text(body: R2ObjectBody) -> Promise(String)

@target(javascript)
/// Reads the object body as binary data.
@external(javascript, "./ffi.r2.mjs", "bodyArrayBuffer")
pub fn body_array_buffer(body: R2ObjectBody) -> Promise(BitArray)

@target(javascript)
/// Reads the object body as JSON.
@external(javascript, "./ffi.r2.mjs", "bodyJson")
pub fn body_json(body: R2ObjectBody) -> Promise(Dynamic)

@target(javascript)
/// Reads the object body as a Blob.
@external(javascript, "./ffi.r2.mjs", "bodyBlob")
pub fn body_blob(body: R2ObjectBody) -> Promise(JsBlob)

@target(javascript)
/// Returns the metadata of the object that owns `body`.
@external(javascript, "./ffi.r2.mjs", "bodyObject")
pub fn body_object(body: R2ObjectBody) -> R2Object
