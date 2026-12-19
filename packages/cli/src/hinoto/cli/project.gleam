//// Reading and updating the `gleam.toml` of the project the CLI is run in.

import filepath
import gleam/dict
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hinoto/cli/runtime.{type Runtime, Erlang, JavaScript}
import simplifile
import snag
import tom

pub const config_file = "gleam.toml"

pub type Config {
  Config(
    name: String,
    target: Option(String),
    javascript_runtime: Option(String),
    has_javascript_table: Bool,
    dependencies: List(String),
  )
}

/// Reads `gleam.toml` in `root`, returning its text and parsed contents.
pub fn read(root: String) -> snag.Result(#(String, Config)) {
  let path = filepath.join(root, config_file)

  use text <- result.try(
    simplifile.read(path)
    |> snag.map_error(simplifile.describe_error)
    |> snag.context("Failed to read " <> path),
  )
  use config <- result.try(parse(text) |> snag.context("Invalid " <> path))
  Ok(#(text, config))
}

pub fn parse(toml_text: String) -> snag.Result(Config) {
  use toml <- result.try(
    tom.parse(toml_text) |> snag.map_error(describe_parse_error),
  )
  use name <- result.try(
    tom.get_string(toml, ["name"]) |> snag.map_error(describe_get_error),
  )
  use target <- result.try(optional_string(toml, ["target"]))
  use javascript_runtime <- result.try(
    optional_string(toml, ["javascript", "runtime"]),
  )
  let dependencies =
    tom.get_table(toml, ["dependencies"])
    |> result.map(dict.keys)
    |> result.unwrap([])

  Ok(Config(
    name:,
    target:,
    javascript_runtime:,
    has_javascript_table: result.is_ok(tom.get_table(toml, ["javascript"])),
    dependencies: list.sort(dependencies, string.compare),
  ))
}

/// Changes `gleam.toml` needs before `runtime` can run the project.
pub type Plan {
  Plan(
    /// The new contents of `gleam.toml`, if it can be updated automatically.
    updated: Option(String),
    /// What `updated` changes, for the confirmation question.
    changes: List(String),
    /// Settings that conflict with the runtime and must be fixed by hand.
    manual: List(String),
  )
}

pub fn plan(text: String, config: Config, runtime: Runtime) -> Plan {
  let empty = Plan(updated: None, changes: [], manual: [])
  case runtime.target {
    Erlang ->
      case config.target {
        Some("javascript") ->
          Plan(..empty, manual: [
            "Remove `target = \"javascript\"` from gleam.toml, "
            <> runtime.title
            <> " runs on Erlang.",
          ])
        _ -> empty
      }

    JavaScript(js_runtime) -> {
      let #(text, plan) = case config.target {
        None -> #(
          "target = \"javascript\"\n" <> text,
          add_change(empty, "set `target = \"javascript\"`"),
        )
        Some("javascript") -> #(text, empty)
        Some(other) -> #(
          text,
          add_manual(
            empty,
            "Set `target = \"javascript\"` in gleam.toml (currently \""
              <> other
              <> "\").",
          ),
        )
      }
      let #(text, plan) = case js_runtime {
        None -> #(text, plan)
        Some(wanted) ->
          plan_javascript_runtime(text, plan, config, wanted, runtime)
      }
      case plan.changes {
        [] -> plan
        _ -> Plan(..plan, updated: Some(text))
      }
    }
  }
}

fn plan_javascript_runtime(
  text: String,
  plan: Plan,
  config: Config,
  wanted: String,
  runtime: Runtime,
) -> #(String, Plan) {
  let section =
    "[javascript]\nruntime = \""
    <> wanted
    <> "\"\n"
    <> runtime.javascript_config

  case config.javascript_runtime, config.has_javascript_table {
    Some(current), _ if current == wanted -> #(text, plan)
    Some(current), _ -> #(
      text,
      add_manual(
        plan,
        "Set `runtime = \""
          <> wanted
          <> "\"` in the [javascript] table of gleam.toml (currently \""
          <> current
          <> "\").",
      ),
    )
    None, False -> #(
      ensure_trailing_newline(text) <> "\n" <> section,
      add_change(plan, "add `[javascript] runtime = \"" <> wanted <> "\"`"),
    )
    None, True -> #(
      text,
      add_manual(
        plan,
        "Add the following to gleam.toml:\n\n" <> string.trim_end(section),
      ),
    )
  }
}

/// Packages in `runtime.dependencies` that the project does not depend on.
pub fn missing_dependencies(config: Config, runtime: Runtime) -> List(String) {
  list.filter(runtime.dependencies, fn(dependency) {
    !list.contains(config.dependencies, dependency)
  })
}

fn add_change(plan: Plan, change: String) -> Plan {
  Plan(..plan, changes: list.append(plan.changes, [change]))
}

fn add_manual(plan: Plan, manual: String) -> Plan {
  Plan(..plan, manual: list.append(plan.manual, [manual]))
}

fn ensure_trailing_newline(text: String) -> String {
  case string.ends_with(text, "\n") {
    True -> text
    False -> text <> "\n"
  }
}

fn optional_string(
  toml: dict.Dict(String, tom.Toml),
  key: List(String),
) -> snag.Result(Option(String)) {
  case tom.get_string(toml, key) {
    Ok(value) -> Ok(Some(value))
    Error(tom.NotFound(_)) -> Ok(None)
    Error(err) -> snag.error(describe_get_error(err))
  }
}

fn describe_parse_error(err: tom.ParseError) -> String {
  case err {
    tom.Unexpected(got:, expected:) ->
      "unexpected " <> string.inspect(got) <> ", expected " <> expected
    tom.KeyAlreadyInUse(key:) ->
      "duplicate key `" <> string.join(key, ".") <> "`"
  }
}

fn describe_get_error(err: tom.GetError) -> String {
  case err {
    tom.NotFound(key:) -> "`" <> string.join(key, ".") <> "` is not set"
    tom.WrongType(key:, expected:, got:) ->
      "`"
      <> string.join(key, ".")
      <> "` must be a "
      <> expected
      <> ", got "
      <> got
  }
}
