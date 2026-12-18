import filepath
import gleam/list
import gleam/string
import gleam_community/ansi
import hinoto/cli/command.{Report}
import hinoto/cli/scaffold.{Skipped, Written}
import hinoto/cli/servers
import simplifile
import temporary

fn plain(lines: List(String)) -> List(String) {
  list.map(lines, ansi.strip)
}

pub fn summary_when_files_written_test() {
  let report =
    Report(
      outcomes: [Written("src/app.gleam"), Skipped("gleam.toml")],
      manual: ["Fix it."],
      missing_dependencies: ["gleam_http", "gleam_javascript"],
    )
  assert plain(command.summary(servers.node(), report))
    == [
      "📝 Wrote src/app.gleam",
      "⏭️ Kept existing gleam.toml",
      "🎉 Set up the project for Node.js!",
      "⚠️ Fix it.",
      "Next steps:",
      "  gleam add gleam_http gleam_javascript",
      "  npm install @hono/node-server ws",
      "  gleam run",
    ]
}

pub fn summary_when_nothing_written_test() {
  let report =
    Report(
      outcomes: [Skipped("src/app.gleam")],
      manual: [],
      missing_dependencies: [],
    )
  assert plain(command.summary(servers.mist(), report))
    == [
      "⏭️ Kept existing src/app.gleam",
      "Nothing was changed. Run with --yes to overwrite existing files.",
      "Next steps:",
      "  gleam run",
    ]
}

pub fn init_writes_main_and_updates_gleam_toml_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())
    let assert Ok(Nil) =
      simplifile.write(filepath.join(dir, "gleam.toml"), "name = \"app\"\n")

    let assert Ok(report) = command.init(dir, servers.bun(), fn(_) { True })

    assert report.outcomes == [Written("src/app.gleam"), Written("gleam.toml")]
    assert report.manual == []
    assert report.missing_dependencies == ["gleam_http", "gleam_javascript"]
    let assert Ok(toml) = simplifile.read(filepath.join(dir, "gleam.toml"))
    assert string.contains(toml, "runtime = \"bun\"")
  }
}

pub fn init_declined_gleam_toml_becomes_manual_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())
    let path = filepath.join(dir, "gleam.toml")
    let assert Ok(Nil) = simplifile.write(path, "name = \"app\"\n")

    let assert Ok(report) = command.init(dir, servers.bun(), fn(_) { False })

    assert report.outcomes == [Written("src/app.gleam"), Skipped("gleam.toml")]
    assert simplifile.read(path) == Ok("name = \"app\"\n")
    let assert [message] = report.manual
    assert string.starts_with(message, "Update gleam.toml to set `target")
  }
}
