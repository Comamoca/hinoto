import filepath
import gleam/option.{None, Some}
import gleam/string
import gleam/time/calendar.{Date}
import hinoto/cli/project.{Config, Plan}
import hinoto/cli/servers
import hinoto/cli/workers
import simplifile
import snag
import temporary

const minimal = "name = \"app\"\n"

fn config(text: String) -> project.Config {
  let assert Ok(config) = project.parse(text)
  config
}

pub fn parse_test() {
  let text =
    "name = \"app\"
target = \"javascript\"

[dependencies]
hinoto = \"1.0.0\"
gleam_http = \"4.0.0\"

[javascript]
runtime = \"deno\"
"
  assert project.parse(text)
    == Ok(
      Config(
        name: "app",
        target: Some("javascript"),
        javascript_runtime: Some("deno"),
        has_javascript_table: True,
        dependencies: ["gleam_http", "hinoto"],
      ),
    )
}

pub fn parse_minimal_test() {
  assert project.parse(minimal)
    == Ok(
      Config(
        name: "app",
        target: None,
        javascript_runtime: None,
        has_javascript_table: False,
        dependencies: [],
      ),
    )
}

pub fn parse_missing_name_test() {
  let assert Error(err) = project.parse("version = \"1.0.0\"\n")
  assert snag.line_print(err) == "error: `name` is not set"
}

pub fn parse_wrong_type_test() {
  let assert Error(err) = project.parse("name = 1\n")
  assert string.contains(snag.line_print(err), "`name` must be a String")
}

pub fn parse_invalid_toml_test() {
  let assert Error(err) = project.parse("name = \n")
  assert string.contains(snag.line_print(err), "unexpected")
}

pub fn read_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())
    let assert Ok(Nil) =
      simplifile.write(filepath.join(dir, "gleam.toml"), minimal)
    let assert Ok(#(text, config)) = project.read(dir)
    assert text == minimal
    assert config.name == "app"
  }
}

pub fn read_missing_file_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())
    let assert Error(err) = project.read(dir)
    assert string.contains(snag.line_print(err), "Failed to read")
  }
}

pub fn plan_adds_target_and_runtime_test() {
  let Plan(updated:, changes:, manual:) =
    project.plan(minimal, config(minimal), servers.deno())

  assert updated
    == Some(
      "target = \"javascript\"
name = \"app\"

[javascript]
runtime = \"deno\"

[javascript.deno]
allow_net = true
",
    )
  assert changes
    == [
      "set `target = \"javascript\"`",
      "add `[javascript] runtime = \"deno\"`",
    ]
  assert manual == []
}

pub fn plan_updated_toml_is_valid_test() {
  let assert Plan(updated: Some(updated), ..) =
    project.plan(minimal, config(minimal), servers.node())
  assert project.parse(updated)
    == Ok(
      Config(
        name: "app",
        target: Some("javascript"),
        javascript_runtime: Some("node"),
        has_javascript_table: True,
        dependencies: [],
      ),
    )
}

pub fn plan_nothing_to_do_test() {
  let text =
    "name = \"app\"\ntarget = \"javascript\"\n[javascript]\nruntime = \"bun\"\n"
  assert project.plan(text, config(text), servers.bun())
    == Plan(updated: None, changes: [], manual: [])
}

pub fn plan_workers_only_sets_target_test() {
  let runtime = workers.runtime(Date(2026, calendar.December, 1))
  let Plan(updated:, changes:, manual:) =
    project.plan(minimal, config(minimal), runtime)
  assert updated == Some("target = \"javascript\"\n" <> minimal)
  assert changes == ["set `target = \"javascript\"`"]
  assert manual == []
}

pub fn plan_conflicting_settings_are_manual_test() {
  let text =
    "name = \"app\"\ntarget = \"erlang\"\n[javascript]\nruntime = \"node\"\n"
  let Plan(updated:, manual:, ..) =
    project.plan(text, config(text), servers.deno())
  assert updated == None
  assert manual
    == [
      "Set `target = \"javascript\"` in gleam.toml (currently \"erlang\").",
      "Set `runtime = \"deno\"` in the [javascript] table of gleam.toml (currently \"node\").",
    ]
}

pub fn plan_existing_javascript_table_is_manual_test() {
  let text =
    "name = \"app\"\ntarget = \"javascript\"\n[javascript.deno]\nallow_read = true\n"
  let Plan(updated:, manual:, ..) =
    project.plan(text, config(text), servers.deno())
  assert updated == None
  let assert [message] = manual
  assert string.starts_with(message, "Add the following to gleam.toml:")
  assert string.contains(message, "runtime = \"deno\"")
}

pub fn plan_mist_rejects_javascript_target_test() {
  let text = "name = \"app\"\ntarget = \"javascript\"\n"
  let Plan(updated:, manual:, ..) =
    project.plan(text, config(text), servers.mist())
  assert updated == None
  let assert [message] = manual
  assert string.contains(message, "Mist runs on Erlang")
}

pub fn plan_mist_on_erlang_test() {
  assert project.plan(minimal, config(minimal), servers.mist())
    == Plan(updated: None, changes: [], manual: [])
}

pub fn missing_dependencies_test() {
  let text = "name = \"app\"\n[dependencies]\ngleam_http = \"4.0.0\"\n"
  assert project.missing_dependencies(config(text), servers.deno())
    == ["gleam_javascript"]
  assert project.missing_dependencies(config(text), servers.mist()) == []
}
