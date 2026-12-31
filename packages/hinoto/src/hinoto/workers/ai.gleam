@target(javascript)
/// Cloudflare Workers AI binding support.
///
/// This module wraps the Workers AI binding so models can be run from a
/// Worker with either a single response or a streamed response.
import gleam/dynamic.{type Dynamic}

@target(javascript)
import gleam/javascript/promise.{type Promise}

@target(javascript)
import hinoto/body.{type JsReadableStream}

@target(javascript)
import hinoto/runtime/workers.{type Env}

@target(javascript)
/// The Cloudflare Workers AI binding.
pub type Ai

@target(javascript)
/// Gets the AI binding named `name` from the Workers `env` object.
///
/// Throws when the binding is missing, because a missing binding is a
/// deployment configuration error.
@external(javascript, "./ffi.ai.mjs", "fromEnv")
pub fn from_env(env: Env, name: String) -> Ai

@target(javascript)
/// Runs a model. `inputs_json` must be a JSON object string.
///
/// The result is the model output as returned by the binding.
@external(javascript, "./ffi.ai.mjs", "run")
pub fn run(ai: Ai, model: String, inputs_json: String) -> Promise(Dynamic)

@target(javascript)
/// Runs a model with streaming enabled.
///
/// `inputs_json` must be a JSON object string. The binding receives the parsed
/// inputs with `stream: true` added.
@external(javascript, "./ffi.ai.mjs", "runStream")
pub fn run_stream(
  ai: Ai,
  model: String,
  inputs_json: String,
) -> Promise(JsReadableStream)
