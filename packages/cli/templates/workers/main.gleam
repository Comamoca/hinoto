import gleam/http/response
import gleam/javascript/promise
import hinoto
import hinoto/body
import hinoto/runtime/workers

pub fn main() {
  use hinoto <- workers.serve
  use _req <- hinoto.handle(hinoto)

  response.new(200)
  |> response.set_body(body.StringBody("Hello from Hinoto!"))
  |> promise.resolve
}
