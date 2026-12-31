@target(javascript)
/// Cloudflare Workers KV binding support for Hinoto
///
/// This module wraps a Workers KV namespace binding from the `env` object
/// passed to the fetch handler.
import gleam/dynamic.{type Dynamic}

@target(javascript)
import gleam/javascript/promise.{type Promise}

@target(javascript)
import gleam/option.{type Option, None}

@target(javascript)
import hinoto/body.{type JsReadableStream}

@target(javascript)
import hinoto/runtime/workers.{type Env}

@target(javascript)
/// A Cloudflare Workers KV namespace binding.
///
/// Obtain one from the Workers `env` object with `from_env`.
pub type KVNamespace

@target(javascript)
/// A value that can be stored in a KV namespace.
pub type KVValue {
  /// UTF-8 text.
  Text(String)
  /// Binary data.
  Bytes(BitArray)
  /// A readable stream.
  Stream(JsReadableStream)
}

@target(javascript)
/// Options for `put_with_options`.
///
/// Fields set to `None` are omitted from the options passed to the binding.
pub type PutOptions {
  /// Expiration time as a Unix timestamp in seconds.
  PutOptions(
    expiration: Option(Int),
    /// Time to live in seconds from the time of the write.
    expiration_ttl: Option(Int),
    /// JSON text stored as the key's metadata.
    metadata_json: Option(String),
  )
}

@target(javascript)
/// Options for `list`.
///
/// Fields set to `None` are omitted from the options passed to the binding.
pub type ListOptions {
  /// Only list keys starting with this prefix.
  ListOptions(
    prefix: Option(String),
    /// Maximum number of keys to return.
    limit: Option(Int),
    /// Cursor of the page to continue from.
    cursor: Option(String),
  )
}

@target(javascript)
/// A key returned by `list`.
pub type ListKey {
  /// The key name.
  ListKey(
    name: String,
    /// Expiration time as a Unix timestamp in seconds, when set.
    expiration: Option(Int),
    /// Metadata stored with the key, when set.
    metadata: Option(Dynamic),
  )
}

@target(javascript)
/// A page of keys returned by `list`.
pub type ListResult {
  /// Keys in the page.
  ListResult(
    keys: List(ListKey),
    /// True when there are no more keys to list.
    list_complete: Bool,
    /// Cursor for the next page, when the list is not complete.
    cursor: Option(String),
  )
}

@target(javascript)
/// Returns the KV namespace binding named `name` from `env`.
///
/// Throws when the binding is not defined in `env`.
@external(javascript, "./ffi.kv.mjs", "fromEnv")
pub fn from_env(env: Env, name: String) -> KVNamespace

@target(javascript)
/// Reads the value of `key` as text.
@external(javascript, "./ffi.kv.mjs", "getText")
pub fn get_text(ns: KVNamespace, key: String) -> Promise(Option(String))

@target(javascript)
/// Reads the value of `key` as parsed JSON.
///
/// Returns `None` only when the key is absent. A stored JSON `null` is
/// returned as `Some`, so the two cases stay distinguishable.
@external(javascript, "./ffi.kv.mjs", "getJson")
pub fn get_json(ns: KVNamespace, key: String) -> Promise(Option(Dynamic))

@target(javascript)
/// Reads the value of `key` as bytes.
@external(javascript, "./ffi.kv.mjs", "getArrayBuffer")
pub fn get_array_buffer(
  ns: KVNamespace,
  key: String,
) -> Promise(Option(BitArray))

@target(javascript)
/// Reads the value of `key` as a readable stream.
@external(javascript, "./ffi.kv.mjs", "getStream")
pub fn get_stream(
  ns: KVNamespace,
  key: String,
) -> Promise(Option(JsReadableStream))

@target(javascript)
/// Writes `value` to `key`.
@external(javascript, "./ffi.kv.mjs", "put")
pub fn put(ns: KVNamespace, key: String, value: KVValue) -> Promise(Nil)

@target(javascript)
/// Writes `value` to `key` with expiration and metadata options.
///
/// Rejects when `metadata_json` is not valid JSON.
@external(javascript, "./ffi.kv.mjs", "putWithOptions")
pub fn put_with_options(
  ns: KVNamespace,
  key: String,
  value: KVValue,
  options: PutOptions,
) -> Promise(Nil)

@target(javascript)
/// Deletes `key`.
@external(javascript, "./ffi.kv.mjs", "deleteKey")
pub fn delete(ns: KVNamespace, key: String) -> Promise(Nil)

@target(javascript)
/// Lists keys in the namespace.
@external(javascript, "./ffi.kv.mjs", "list")
pub fn list(ns: KVNamespace, options: ListOptions) -> Promise(ListResult)

@target(javascript)
/// Returns list options that omit every field.
pub fn default_list_options() -> ListOptions {
  ListOptions(prefix: None, limit: None, cursor: None)
}
