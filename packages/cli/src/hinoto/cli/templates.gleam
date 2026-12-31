//// Generated from `templates/` by `gleam dev`. Do not edit by hand.

/// templates/servers/javascript.gleam
pub const servers_javascript_gleam =
  "import gleam/http/response
import gleam/javascript/promise
import gleam/option.{None}
import hinoto
import hinoto/body
import hinoto/runtime/runtime_module

pub fn main() {
  runtime_module.handler(fn(hinoto) {
    use _req <- hinoto.handle(hinoto)

    response.new(200)
    |> response.set_body(body.StringBody(\"Hello from Hinoto!\"))
    |> promise.resolve
  })
  |> runtime_module.start_server(None, None)
}
"

/// templates/servers/mist.gleam
pub const servers_mist_gleam =
  "import gleam/http/response
import gleam/option.{None}
import hinoto/runtime/mist as hinoto_mist

pub fn main() {
  hinoto_mist.handler(fn(_req) {
    response.new(200)
    |> response.set_body(\"Hello from Hinoto!\")
  })
  |> hinoto_mist.start_server(None, None)
}
"

/// templates/workers/index.js
pub const workers_index_js =
  "import { main } from \"./{{name}}.mjs\";

const handler = main();

export default {
  async fetch(req, env, ctx) {
    return await handler(req, env, ctx);
  },
};
"

/// templates/workers/main.gleam
pub const workers_main_gleam =
  "import gleam/http/response
import gleam/javascript/promise
import hinoto
import hinoto/body
import hinoto/runtime/workers

pub fn main() {
  use hinoto <- workers.serve
  use _req <- hinoto.handle(hinoto)

  response.new(200)
  |> response.set_body(body.StringBody(\"Hello from Hinoto!\"))
  |> promise.resolve
}
"

/// templates/workers/wrangler.toml
pub const workers_wrangler_toml =
  "name = \"{{name}}\"
main = \"build/dev/javascript/{{name}}/index.js\"
compatibility_date = \"{{compatibility_date}}\"

[build]
command = \"gleam build --target javascript --no-print-progress\"
"
