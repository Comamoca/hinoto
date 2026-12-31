import gleam/http/response
import gleam/option.{None}
import hinoto/runtime/mist as hinoto_mist

pub fn main() {
  hinoto_mist.handler(fn(_req) {
    response.new(200)
    |> response.set_body("Hello from Hinoto!")
  })
  |> hinoto_mist.start_server(None, None)
}
