import gleam/http/response
import gleam/javascript/promise
import gleam/option.{None}
import hinoto
import hinoto/body
import hinoto/runtime/runtime_module

pub fn main() {
  runtime_module.handler(fn(hinoto) {
    use _req <- hinoto.handle(hinoto)

    response.new(200)
    |> response.set_body(body.StringBody("Hello from Hinoto!"))
    |> promise.resolve
  })
  |> runtime_module.start_server(None, None)
}
