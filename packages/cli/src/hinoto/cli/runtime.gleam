//// What `<runtime> init` needs to know about each runtime.

import gleam/option.{type Option}
import hinoto/cli/scaffold.{type File}

pub type Target {
  /// `runtime` is the value of `[javascript] runtime` in `gleam.toml`, or
  /// `None` when the project is not run by `gleam run` (Cloudflare Workers).
  JavaScript(runtime: Option(String))
  Erlang
}

pub type Runtime {
  Runtime(
    /// Name used in messages, e.g. "Deno".
    title: String,
    target: Target,
    /// Extra TOML appended together with `[javascript] runtime`.
    javascript_config: String,
    /// The files generated for a project with the given name.
    files: fn(String) -> List(File),
    /// Gleam packages the generated code imports directly.
    dependencies: List(String),
    /// Commands to run after the files are generated.
    next_steps: List(String),
  )
}
