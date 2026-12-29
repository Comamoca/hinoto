//// Runtimes that run the project with `gleam run`: Deno, Bun, Node.js and
//// Mist (Erlang).

import filepath
import gleam/option.{Some}
import hinoto/cli/runtime.{type Runtime, Erlang, JavaScript, Runtime}
import hinoto/cli/scaffold.{type File, File}

const javascript_dependencies = ["gleam_http", "gleam_javascript"]

pub fn deno() -> Runtime {
  Runtime(
    title: "Deno",
    target: JavaScript(runtime: Some("deno")),
    javascript_config: "\n[javascript.deno]\nallow_net = true\n",
    files: main_file(_, javascript_main("deno")),
    dependencies: javascript_dependencies,
    next_steps: ["gleam run"],
  )
}

pub fn bun() -> Runtime {
  Runtime(
    title: "Bun",
    target: JavaScript(runtime: Some("bun")),
    javascript_config: "",
    files: main_file(_, javascript_main("bun")),
    dependencies: javascript_dependencies,
    next_steps: ["gleam run"],
  )
}

pub fn node() -> Runtime {
  Runtime(
    title: "Node.js",
    target: JavaScript(runtime: Some("node")),
    javascript_config: "",
    files: main_file(_, javascript_main("node")),
    dependencies: javascript_dependencies,
    // hinoto/runtime/node imports these npm packages.
    next_steps: ["npm install @hono/node-server ws", "gleam run"],
  )
}

pub fn mist() -> Runtime {
  Runtime(
    title: "Mist",
    target: Erlang,
    javascript_config: "",
    files: main_file(_, mist_main()),
    dependencies: ["gleam_http"],
    next_steps: ["gleam run"],
  )
}

fn main_file(name: String, contents: String) -> List(File) {
  [File(filepath.join("src", name <> ".gleam"), contents)]
}

/// A minimal application for `hinoto/runtime/<module>`. Deno, Bun and Node.js
/// share the same `handler` and `start_server` shape.
pub fn javascript_main(module: String) -> String {
  "import gleam/http/response
import gleam/javascript/promise
import gleam/option.{None}
import hinoto
import hinoto/body
import hinoto/runtime/" <> module <> "

pub fn main() {
  " <> module <> ".handler(fn(hinoto) {
    use _req <- hinoto.handle(hinoto)

    response.new(200)
    |> response.set_body(body.StringBody(\"Hello from Hinoto!\"))
    |> promise.resolve
  })
  |> " <> module <> ".start_server(None, None)
}
"
}

pub fn mist_main() -> String {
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
}
