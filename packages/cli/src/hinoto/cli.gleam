import argv
import gleam/io
import gleam/option
import gleam/result
import gleam_community/ansi
import glint
import hinoto/cli/bindings
import hinoto/cli/command
import hinoto/cli/prompt
import hinoto/cli/runtime.{type Runtime}
import hinoto/cli/servers
import hinoto/cli/workers
import snag

pub fn main() -> Nil {
  app()
  |> glint.run_and_handle(argv.load().arguments, report)
}

fn app() -> glint.Glint(snag.Result(Nil)) {
  glint.new()
  |> glint.with_name("hinoto/cli")
  |> glint.pretty_help(glint.default_pretty_help())
  |> glint.global_help("Setup tools for Hinoto.")
  |> glint.path_help(at: ["workers"], put: "Commands for Cloudflare Workers.")
  |> glint.add(at: ["workers", "init"], do: workers_init())
  |> glint.add(at: ["workers", "bindings"], do: workers_bindings())
  |> add_server("deno", servers.deno())
  |> add_server("bun", servers.bun())
  |> add_server("node", servers.node())
  |> add_server("mist", servers.mist())
}

fn add_server(
  glint: glint.Glint(snag.Result(Nil)),
  name: String,
  runtime: Runtime,
) -> glint.Glint(snag.Result(Nil)) {
  glint
  |> glint.path_help(at: [name], put: "Commands for " <> runtime.title <> ".")
  |> glint.add(at: [name, "init"], do: server_init(runtime))
}

fn workers_init() -> glint.Command(snag.Result(Nil)) {
  use <- glint.command_help(
    "Generate wrangler.toml, an entry point and a minimal application for Cloudflare Workers.",
  )
  use <- glint.unnamed_args(glint.EqArgs(0))
  use yes <- glint.flag(yes_flag())
  use compatibility_date <- glint.flag(compatibility_date_flag())
  use _, _, flags <- glint.command()
  use compatibility_date <- result.try(
    compatibility_date(flags)
    |> option.from_result
    |> workers.compatibility_date,
  )
  run_init(workers.runtime(compatibility_date), yes(flags))
}

fn workers_bindings() -> glint.Command(snag.Result(Nil)) {
  use <- glint.command_help(
    "Generate a typed bindings module from wrangler.toml.",
  )
  use <- glint.unnamed_args(glint.EqArgs(0))
  use yes <- glint.flag(yes_flag())
  use _, _, flags <- glint.command()
  let assert Ok(yes) = yes(flags) as "--yes has a default value"
  let confirm = case yes {
    True -> fn(_question) { True }
    False -> prompt.confirm
  }
  case bindings.run(".", confirm) {
    Ok(outcome) -> {
      io.println(command.describe_outcome(outcome))
      io.println("")
      io.println("Next steps:")
      io.println("  " <> ansi.pink("import bindings"))
      io.println(
        "  " <> ansi.pink("let env = bindings.from_env(hinoto.context.env)"),
      )
      Ok(Nil)
    }
    Error(err) -> Error(err)
  }
}

fn server_init(runtime: Runtime) -> glint.Command(snag.Result(Nil)) {
  use <- glint.command_help(
    "Generate a minimal application for "
    <> runtime.title
    <> " and configure gleam.toml.",
  )
  use <- glint.unnamed_args(glint.EqArgs(0))
  use yes <- glint.flag(yes_flag())
  use _, _, flags <- glint.command()
  run_init(runtime, yes(flags))
}

fn run_init(runtime: Runtime, yes: snag.Result(Bool)) -> snag.Result(Nil) {
  let assert Ok(yes) = yes as "--yes has a default value"
  let confirm = case yes {
    True -> fn(_question) { True }
    False -> prompt.confirm
  }
  command.init(".", runtime, confirm)
  |> result.replace(Nil)
}

fn compatibility_date_flag() -> glint.Flag(String) {
  glint.string_flag("compatibility-date")
  |> glint.flag_help(
    "compatibility_date for wrangler.toml in YYYY-MM-DD. Defaults to today (UTC).",
  )
}

fn yes_flag() -> glint.Flag(Bool) {
  glint.bool_flag("yes")
  |> glint.flag_default(False)
  |> glint.flag_help("Change existing files without asking.")
}

fn report(result: snag.Result(Nil)) -> Nil {
  case result {
    Ok(Nil) -> Nil
    Error(err) -> {
      io.println_error(snag.pretty_print(err))
      exit(1)
    }
  }
}

@external(erlang, "erlang", "halt")
@external(javascript, "node:process", "exit")
fn exit(code: Int) -> Nil
