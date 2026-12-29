@target(erlang)
/// Property tests for the Mist response conversion (Erlang target only).
import gleam/bytes_tree
@target(erlang)
import gleam/http/request
@target(erlang)
import hinoto/runtime/mist as hinoto_mist
@target(erlang)
import metamon
@target(erlang)
import mist.{type Connection}
@target(erlang)
import support/generators

@target(erlang)
pub fn handler_keeps_status_headers_and_body_test() {
  use response <- metamon.forall(generators.response())
  let handler = hinoto_mist.handler(fn(_) { response })
  let converted = handler(request.new() |> request.set_body(fake_connection()))

  assert converted.status == response.status
  assert converted.headers == response.headers
  let assert mist.Bytes(body) = converted.body
  assert bytes_tree.to_bit_array(body) == <<response.body:utf8>>
}

@target(erlang)
/// The handler only passes the connection on, so any term can stand in for it.
fn fake_connection() -> Connection {
  coerce(Nil)
}

@target(erlang)
@external(erlang, "gleam_stdlib", "identity")
fn coerce(value: a) -> b
