@target(javascript)
/// Cloudflare Durable Objects binding support for Hinoto
///
/// This module wraps the Durable Objects binding API: namespaces, ids and
/// stubs. Only `fetch` is provided on stubs; RPC methods are out of scope.
import gleam/javascript/promise.{type Promise}

@target(javascript)
import gleam/option.{type Option}

@target(javascript)
import hinoto.{type JsRequest, type JsResponse}

@target(javascript)
import hinoto/runtime/workers.{type Env}

@target(javascript)
/// A Durable Object namespace binding from `env`.
pub type DurableObjectNamespace

@target(javascript)
/// An identifier for a single Durable Object.
pub type DurableObjectId

@target(javascript)
/// A stub that routes requests to a single Durable Object.
pub type DurableObjectStub

@target(javascript)
/// Gets a Durable Object namespace binding from the Workers `env`.
///
/// Throws when the binding is missing from `env`.
@external(javascript, "./ffi.durable_object.mjs", "fromEnv")
pub fn from_env(env: Env, name: String) -> DurableObjectNamespace

@target(javascript)
/// Creates an id from a name. The same name always yields the same id.
@external(javascript, "./ffi.durable_object.mjs", "idFromName")
pub fn id_from_name(
  namespace: DurableObjectNamespace,
  name: String,
) -> DurableObjectId

@target(javascript)
/// Parses an id from its string form.
///
/// Throws when the string is not a valid id.
@external(javascript, "./ffi.durable_object.mjs", "idFromString")
pub fn id_from_string(
  namespace: DurableObjectNamespace,
  id: String,
) -> DurableObjectId

@target(javascript)
/// Creates a new id that is not derived from a name.
@external(javascript, "./ffi.durable_object.mjs", "newUniqueId")
pub fn new_unique_id(namespace: DurableObjectNamespace) -> DurableObjectId

@target(javascript)
/// Returns the string form of an id.
@external(javascript, "./ffi.durable_object.mjs", "idToString")
pub fn id_to_string(id: DurableObjectId) -> String

@target(javascript)
/// Returns True when two ids refer to the same Durable Object.
@external(javascript, "./ffi.durable_object.mjs", "idEquals")
pub fn id_equals(a: DurableObjectId, b: DurableObjectId) -> Bool

@target(javascript)
/// Returns the name an id was derived from, or `None` for a unique id.
@external(javascript, "./ffi.durable_object.mjs", "idName")
pub fn id_name(id: DurableObjectId) -> Option(String)

@target(javascript)
/// Returns a stub for the Durable Object with the given id.
@external(javascript, "./ffi.durable_object.mjs", "getById")
pub fn get_by_id(
  namespace: DurableObjectNamespace,
  id: DurableObjectId,
) -> DurableObjectStub

@target(javascript)
/// Returns a stub for the Durable Object with the given name.
@external(javascript, "./ffi.durable_object.mjs", "getByName")
pub fn get_by_name(
  namespace: DurableObjectNamespace,
  name: String,
) -> DurableObjectStub

@target(javascript)
/// Returns a namespace scoped to the given jurisdiction.
@external(javascript, "./ffi.durable_object.mjs", "jurisdiction")
pub fn jurisdiction(
  namespace: DurableObjectNamespace,
  jurisdiction: String,
) -> DurableObjectNamespace

@target(javascript)
/// Returns the id of the Durable Object a stub targets.
@external(javascript, "./ffi.durable_object.mjs", "stubId")
pub fn stub_id(stub: DurableObjectStub) -> DurableObjectId

@target(javascript)
/// Returns the name of the Durable Object a stub targets, or `None` when the
/// stub was obtained from a unique id.
@external(javascript, "./ffi.durable_object.mjs", "stubName")
pub fn stub_name(stub: DurableObjectStub) -> Option(String)

@target(javascript)
/// Sends a request to the Durable Object through its stub.
///
/// The returned promise resolves to the object's response.
@external(javascript, "./ffi.durable_object.mjs", "fetch")
pub fn fetch(stub: DurableObjectStub, req: JsRequest) -> Promise(JsResponse)
