@target(javascript)
import gleam/http/response
@target(javascript)
import gleam/javascript/promise.{type Promise}
@target(javascript)
import hinoto
@target(javascript)
import hinoto/body
@target(javascript)
import hinoto/runtime/workers.{type Env, type ExecutionContext}
@target(javascript)
import support/js

@target(javascript)
@external(javascript, "../../support/js_ffi.mjs", "identity")
fn fake_env(name: String) -> Env

@target(javascript)
@external(javascript, "../../support/js_ffi.mjs", "identity")
fn env_name(env: Env) -> String

@target(javascript)
@external(javascript, "../../support/js_ffi.mjs", "identity")
fn fake_execution(name: String) -> ExecutionContext

@target(javascript)
@external(javascript, "../../support/js_ffi.mjs", "identity")
fn execution_name(execution: ExecutionContext) -> String

@target(javascript)
pub fn serve_passes_env_and_execution_to_the_handler_test() -> Promise(Nil) {
  let fetch =
    workers.serve(fn(hinoto) {
      let text =
        env_name(hinoto.context.env)
        <> ","
        <> execution_name(hinoto.context.execution)
      hinoto.set_response(
        hinoto,
        response.new(201) |> response.set_body(body.StringBody(text)),
      )
      |> promise.resolve
    })

  use response <- promise.await(fetch(
    js.new_request("http://localhost/", "GET", []),
    fake_env("env"),
    fake_execution("ctx"),
  ))
  use bytes <- promise.map(js.response_bytes(response))

  assert js.response_status(response) == 201
  assert bytes == <<"env,ctx":utf8>>
}
