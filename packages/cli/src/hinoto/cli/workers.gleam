//// Files generated for a Cloudflare Workers project.

import filepath
import gleam/option.{type Option, None, Some}
import gleam/time/calendar.{type Date}
import gleam/time/timestamp
import hinoto/cli/runtime.{type Runtime, JavaScript, Runtime}
import hinoto/cli/scaffold.{type File, File}
import snag

pub const wrangler_file = "wrangler.toml"

/// Gleam copies `.js` files in `src/` next to the compiled modules, so this
/// ends up at `build/dev/javascript/<name>/index.js`.
pub const entry_file = "index.js"

pub fn runtime(compatibility_date: Date) -> Runtime {
  Runtime(
    title: "Cloudflare Workers",
    // wrangler runs the build, so `[javascript] runtime` is not needed.
    target: JavaScript(runtime: None),
    javascript_config: "",
    files: files(_, compatibility_date),
    dependencies: ["gleam_http", "gleam_javascript"],
    next_steps: ["wrangler dev"],
  )
}

/// All files `workers init` generates for the project `name`.
pub fn files(name: String, compatibility_date: Date) -> List(File) {
  [
    File(wrangler_file, wrangler_toml(name, compatibility_date)),
    File(filepath.join("src", entry_file), entry_point(name)),
    File(filepath.join("src", name <> ".gleam"), main_module()),
  ]
}

pub fn wrangler_toml(name: String, compatibility_date: Date) -> String {
  let main =
    "build/dev/javascript"
    |> filepath.join(name)
    |> filepath.join(entry_file)

  "name = \"" <> name <> "\"
main = \"" <> main <> "\"
compatibility_date = \"" <> calendar.to_rfc3339_full_date(compatibility_date) <> "\"

[build]
command = \"gleam build --target javascript --no-print-progress\"
"
}

/// The Workers entry point. `main` returns the fetch handler built by
/// `hinoto/runtime/workers.serve`.
pub fn entry_point(name: String) -> String {
  "import { main } from \"./" <> name <> ".mjs\";

const handler = main();

export default {
  async fetch(req, env, ctx) {
    return await handler(req, env, ctx);
  },
};
"
}

/// A minimal Hinoto application for Cloudflare Workers.
pub fn main_module() -> String {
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
}

/// The compatibility date to write: `given` if set, otherwise today in UTC.
///
/// Cloudflare recommends the current date for new projects. UTC keeps it
/// from running ahead of the date the Workers runtime knows about.
pub fn compatibility_date(given: Option(String)) -> snag.Result(Date) {
  case given {
    Some(text) -> parse_compatibility_date(text)
    None -> Ok(today_utc())
  }
}

pub fn parse_compatibility_date(text: String) -> snag.Result(Date) {
  case calendar.parse_rfc3339_full_date(text) {
    Ok(date) -> Ok(date)
    Error(Nil) ->
      snag.error(
        "Invalid compatibility date `" <> text <> "`, expected YYYY-MM-DD",
      )
  }
}

fn today_utc() -> Date {
  let #(date, _time) =
    timestamp.system_time() |> timestamp.to_calendar(calendar.utc_offset)
  date
}
