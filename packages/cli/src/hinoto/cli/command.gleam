import gleam/io
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import gleam_community/ansi
import hinoto/cli/project
import hinoto/cli/runtime.{type Runtime}
import hinoto/cli/scaffold.{File, Skipped, Written}
import snag

pub type Report {
  Report(
    outcomes: List(scaffold.Outcome),
    /// Settings the user has to change in `gleam.toml` themselves.
    manual: List(String),
    missing_dependencies: List(String),
  )
}

/// Sets up the project at `root` for `runtime`: generates its files and
/// updates `gleam.toml`, asking `confirm` before changing existing files.
pub fn init(
  root: String,
  runtime: Runtime,
  confirm: fn(String) -> Bool,
) -> snag.Result(Report) {
  use #(text, config) <- result.try(project.read(root))
  use outcomes <- result.try(scaffold.write(
    root,
    runtime.files(config.name),
    confirm,
  ))

  let plan = project.plan(text, config, runtime)
  use #(config_outcomes, manual) <- result.try(case plan.updated {
    None -> Ok(#([], plan.manual))
    Some(updated) -> {
      let changes = string.join(plan.changes, " and ")
      use outcome <- result.try(scaffold.update(
        root,
        File(project.config_file, updated),
        "Update " <> project.config_file <> " to " <> changes <> "?",
        confirm,
      ))
      case outcome {
        Written(_) -> Ok(#([outcome], plan.manual))
        Skipped(_) ->
          Ok(
            #([outcome], [
              "Update " <> project.config_file <> " to " <> changes <> ".",
              ..plan.manual
            ]),
          )
      }
    }
  })

  let report =
    Report(
      outcomes: list.append(outcomes, config_outcomes),
      manual:,
      missing_dependencies: project.missing_dependencies(config, runtime),
    )
  list.each(summary(runtime, report), io.println)
  Ok(report)
}

/// The lines printed after `init` has run.
pub fn summary(runtime: Runtime, report: Report) -> List(String) {
  let outcomes = list.map(report.outcomes, describe_outcome)
  let result = case list.any(report.outcomes, is_written) {
    False -> [
      "Nothing was changed. Run with "
      <> ansi.pink("--yes")
      <> " to overwrite existing files.",
    ]
    True -> ["🎉 Set up the project for " <> runtime.title <> "!"]
  }
  let manual = list.map(report.manual, fn(text) { "⚠️ " <> text })
  let steps = case report.missing_dependencies {
    [] -> runtime.next_steps
    missing -> ["gleam add " <> string.join(missing, " "), ..runtime.next_steps]
  }

  list.flatten([
    outcomes,
    result,
    manual,
    ["Next steps:"],
    list.map(steps, fn(step) { "  " <> ansi.pink(step) }),
  ])
}

fn is_written(outcome: scaffold.Outcome) -> Bool {
  case outcome {
    Written(_) -> True
    Skipped(_) -> False
  }
}

pub fn describe_outcome(outcome: scaffold.Outcome) -> String {
  case outcome {
    Written(path) -> "📝 Wrote " <> path
    Skipped(path) -> "⏭️ Kept existing " <> path
  }
}
