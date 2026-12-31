@target(javascript)
/// Cloudflare Workers service bindings and dynamic dispatch.
///
/// A service binding connects a Worker to another Worker, and a dispatch
/// namespace creates or looks up Workers for Platforms at runtime. Both return
/// a `Fetcher` whose `fetch` forwards a request to the target Worker.
import gleam/javascript/promise.{type Promise}

@target(javascript)
import hinoto.{type JsRequest, type JsResponse}

@target(javascript)
import hinoto/runtime/workers.{type Env}

@target(javascript)
/// A Worker stub that can forward requests with `fetch`.
///
/// It represents either a service binding declared with `[[services]]` in
/// Wrangler, or a Worker obtained from a `DispatchNamespace`.
pub type Fetcher

@target(javascript)
/// A Workers for Platforms dispatch namespace binding.
///
/// Use `dispatch_get` or `dispatch_get_with_props` to obtain a `Fetcher` for a
/// Worker by name.
pub type DispatchNamespace

@target(javascript)
/// Looks up a service binding in the Workers `env` object.
///
/// Throws when `env` is unavailable or has no binding named `name`, because a
/// missing binding is a deployment configuration error.
@external(javascript, "./ffi.service.mjs", "serviceFromEnv")
pub fn from_env(env: Env, name: String) -> Fetcher

@target(javascript)
/// Looks up a dispatch namespace binding in the Workers `env` object.
///
/// Throws when `env` is unavailable or has no binding named `name`, because a
/// missing binding is a deployment configuration error.
@external(javascript, "./ffi.service.mjs", "dispatchFromEnv")
pub fn dispatch_from_env(env: Env, name: String) -> DispatchNamespace

@target(javascript)
/// Gets a `Fetcher` for the Worker named `worker_name` from a dispatch
/// namespace.
@external(javascript, "./ffi.service.mjs", "dispatchGet")
pub fn dispatch_get(ns: DispatchNamespace, worker_name: String) -> Fetcher

@target(javascript)
/// Gets a `Fetcher` for the Worker named `worker_name` and passes `props` to
/// it.
///
/// `props_json` must be valid JSON encoding an object; it is parsed before
/// being passed to the dispatch namespace as `{ props: <parsed object> }`.
/// Throws synchronously when `props_json` is not valid JSON.
@external(javascript, "./ffi.service.mjs", "dispatchGetWithProps")
pub fn dispatch_get_with_props(
  ns: DispatchNamespace,
  worker_name: String,
  props_json: String,
) -> Fetcher

@target(javascript)
/// Forwards `req` to the Worker behind `fetcher` and returns its response.
///
/// Rejections from the target Worker propagate to the returned promise.
@external(javascript, "./ffi.service.mjs", "fetcherFetch")
pub fn fetch(fetcher: Fetcher, req: JsRequest) -> Promise(JsResponse)
