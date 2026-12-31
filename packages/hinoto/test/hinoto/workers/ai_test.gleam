@target(javascript)
import gleam/dynamic/decode
@target(javascript)
import gleam/javascript/promise.{type Promise}
@target(javascript)
import gleam/list
@target(javascript)
import gleam/string
@target(javascript)
import hinoto/body.{type JsReadableStream}
@target(javascript)
import hinoto/runtime/workers.{type Env}
@target(javascript)
import hinoto/workers/ai
@target(javascript)
import metamon/generator
@target(javascript)
import support/generators
@target(javascript)
import support/js

@target(javascript)
@external(javascript, "../../support/workers_ai_ffi.mjs", "fakeAi")
fn fake_ai() -> ai.Ai

@target(javascript)
@external(javascript, "../../support/workers_ai_ffi.mjs", "rejectingAi")
fn rejecting_ai(message: String) -> ai.Ai

@target(javascript)
@external(javascript, "../../support/workers_ai_ffi.mjs", "fakeEnv")
fn fake_env(name: String, binding: ai.Ai) -> Env

@target(javascript)
@external(javascript, "../../support/workers_ai_ffi.mjs", "aiCalls")
fn ai_calls(ai: ai.Ai) -> List(String)

@target(javascript)
@external(javascript, "../../support/workers_ai_ffi.mjs", "errorMessage")
fn error_message(callback: fn() -> a) -> String

@target(javascript)
@external(javascript, "../../support/workers_ai_ffi.mjs", "settle")
fn settle(task: fn() -> Promise(a)) -> Promise(Result(Nil, String))

@target(javascript)
@external(javascript, "../../support/workers_ai_ffi.mjs", "streamText")
fn stream_text(stream: JsReadableStream) -> Promise(String)

@target(javascript)
fn echo_decoder() -> decode.Decoder(#(String, String)) {
  use model <- decode.field("model", decode.string)
  use prompt <- decode.subfield(["inputs", "prompt"], decode.string)
  decode.success(#(model, prompt))
}

@target(javascript)
pub fn from_env_returns_binding_test() -> Promise(Nil) {
  let fake = fake_ai()
  let binding = ai.from_env(fake_env("AI", fake), "AI")
  use result <- promise.await(ai.run(binding, "model", "{\"prompt\":\"hi\"}"))
  assert decode.run(result, echo_decoder()) == Ok(#("model", "hi"))
  promise.resolve(Nil)
}

@target(javascript)
pub fn from_env_missing_binding_throws_test() {
  let env = fake_env("OTHER", fake_ai())
  let message = error_message(fn() { ai.from_env(env, "AI") })
  assert message != ""
  assert string.contains(message, "AI")
}

@target(javascript)
pub fn run_passes_model_and_inputs_test() -> Promise(Nil) {
  let fake = fake_ai()
  let binding = ai.from_env(fake_env("AI", fake), "AI")
  use result <- promise.await(ai.run(
    binding,
    "llama-3",
    "{\"prompt\":\"hello\"}",
  ))
  assert decode.run(result, echo_decoder()) == Ok(#("llama-3", "hello"))
  assert ai_calls(fake)
    == ["{\"model\":\"llama-3\",\"inputs\":{\"prompt\":\"hello\"}}"]
  promise.resolve(Nil)
}

@target(javascript)
pub fn run_stream_adds_stream_and_returns_stream_test() -> Promise(Nil) {
  let fake = fake_ai()
  let binding = ai.from_env(fake_env("AI", fake), "AI")
  use stream <- promise.await(ai.run_stream(
    binding,
    "model",
    "{\"prompt\":\"hi\"}",
  ))
  use text <- promise.await(stream_text(stream))
  assert text
    == "{\"model\":\"model\",\"inputs\":{\"prompt\":\"hi\",\"stream\":true}}"
  assert ai_calls(fake)
    == ["{\"model\":\"model\",\"inputs\":{\"prompt\":\"hi\",\"stream\":true}}"]
  promise.resolve(Nil)
}

@target(javascript)
pub fn run_rejects_invalid_json_test() -> Promise(Nil) {
  let binding = ai.from_env(fake_env("AI", fake_ai()), "AI")
  use outcome <- promise.await(settle(fn() { ai.run(binding, "model", "{") }))
  let assert Error(message) = outcome
  assert message != ""
  promise.resolve(Nil)
}

@target(javascript)
pub fn run_stream_rejects_invalid_json_test() -> Promise(Nil) {
  let binding = ai.from_env(fake_env("AI", fake_ai()), "AI")
  use outcome <- promise.await(
    settle(fn() { ai.run_stream(binding, "model", "{") }),
  )
  let assert Error(message) = outcome
  assert message != ""
  promise.resolve(Nil)
}

@target(javascript)
pub fn run_stream_rejects_non_object_json_test() -> Promise(Nil) {
  let binding = ai.from_env(fake_env("AI", fake_ai()), "AI")
  use _ <- promise.await(
    promise.await_list(
      list.map(["[]", "null", "42"], fn(inputs_json) {
        use outcome <- promise.await(
          settle(fn() { ai.run_stream(binding, "model", inputs_json) }),
        )
        let assert Error(message) = outcome
        assert string.contains(message, "object")
        promise.resolve(Nil)
      }),
    ),
  )
  promise.resolve(Nil)
}

@target(javascript)
pub fn run_propagates_binding_rejection_test() -> Promise(Nil) {
  let binding = ai.from_env(fake_env("AI", rejecting_ai("model failed")), "AI")
  use outcome <- promise.await(settle(fn() { ai.run(binding, "model", "{}") }))
  let assert Error(message) = outcome
  assert string.contains(message, "model failed")
  promise.resolve(Nil)
}

@target(javascript)
pub fn run_stream_propagates_binding_rejection_test() -> Promise(Nil) {
  let binding = ai.from_env(fake_env("AI", rejecting_ai("stream failed")), "AI")
  use outcome <- promise.await(
    settle(fn() { ai.run_stream(binding, "model", "{}") }),
  )
  let assert Error(message) = outcome
  assert string.contains(message, "stream failed")
  promise.resolve(Nil)
}

@target(javascript)
pub fn run_passes_arbitrary_model_and_prompt_test() {
  generator.tuple2(generators.token(), generators.token())
  |> js.forall_async(fn(input) {
    let #(model, prompt) = input
    let fake = fake_ai()
    let binding = ai.from_env(fake_env("AI", fake), "AI")
    let inputs_json = "{\"prompt\":\"" <> prompt <> "\"}"
    use result <- promise.await(ai.run(binding, model, inputs_json))
    assert decode.run(result, echo_decoder()) == Ok(#(model, prompt))
    assert ai_calls(fake)
      == [
        "{\"model\":\""
        <> model
        <> "\",\"inputs\":{\"prompt\":\""
        <> prompt
        <> "\"}}",
      ]
    promise.resolve(Nil)
  })
}
