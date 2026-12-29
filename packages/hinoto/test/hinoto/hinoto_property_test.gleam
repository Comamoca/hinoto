/// Property tests for the core `hinoto` module.
import gleam/http/response
import hinoto
import metamon
import metamon/generator
import support/generators

@target(javascript)
import gleam/javascript/promise
@target(javascript)
import support/js

pub fn set_request_replaces_only_the_request_test() {
  generator.tuple2(generators.hinoto(), generators.request())
  |> metamon.forall(fn(input) {
    let #(before, request) = input
    assert hinoto.set_request(before, request)
      == hinoto.Hinoto(..before, request:)
  })
}

pub fn set_response_replaces_only_the_response_test() {
  generator.tuple2(generators.hinoto(), generators.response())
  |> metamon.forall(fn(input) {
    let #(before, response) = input
    assert hinoto.set_response(before, response)
      == hinoto.Hinoto(..before, response:)
  })
}

pub fn set_context_replaces_only_the_context_test() {
  generator.tuple2(generators.hinoto(), generators.text())
  |> metamon.forall(fn(input) {
    let #(before, context) = input
    assert hinoto.set_context(before, context)
      == hinoto.Hinoto(
        request: before.request,
        response: before.response,
        context:,
      )
  })
}

// The handler echoes the request body, so the property fails if `handle` passes
// anything but the current request.
@target(erlang)
pub fn handle_sets_the_handler_response_test() {
  generator.tuple2(generators.hinoto(), generators.status_with_body())
  |> metamon.forall(fn(input) {
    let #(before, status) = input
    let after =
      hinoto.handle(before, fn(request) {
        response.new(status) |> response.set_body(request.body)
      })
    let expected =
      response.new(status) |> response.set_body(before.request.body)
    assert after == hinoto.Hinoto(..before, response: expected)
  })
}

@target(javascript)
pub fn handle_sets_the_handler_response_test() {
  generator.tuple2(generators.hinoto(), generators.status_with_body())
  |> js.forall_async(fn(input) {
    let #(before, status) = input
    use after <- promise.map(
      hinoto.handle(before, fn(request) {
        response.new(status)
        |> response.set_body(request.body)
        |> promise.resolve
      }),
    )
    let expected =
      response.new(status) |> response.set_body(before.request.body)
    assert after == hinoto.Hinoto(..before, response: expected)
  })
}
