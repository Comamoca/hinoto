import birdie
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleam/time/calendar.{Date}
import hinoto/cli/workers
import snag

const date = Date(year: 2026, month: calendar.December, day: 1)

pub fn files_paths_test() {
  assert list.map(workers.files("my_app", date), fn(file) { file.path })
    == ["wrangler.toml", "src/index.js", "src/my_app.gleam"]
}

pub fn wrangler_toml_test() {
  workers.wrangler_toml("my_app", date)
  |> birdie.snap(title: "workers wrangler.toml")
}

pub fn entry_point_test() {
  workers.entry_point("my_app")
  |> birdie.snap(title: "workers entry point")
}

pub fn main_module_test() {
  workers.main_module()
  |> birdie.snap(title: "workers main module")
}

pub fn compatibility_date_given_test() {
  assert workers.compatibility_date(Some("2026-12-01")) == Ok(date)
}

pub fn compatibility_date_defaults_to_today_test() {
  let assert Ok(today) = workers.compatibility_date(None)
  assert calendar.is_valid_date(today)
}

pub fn compatibility_date_invalid_test() {
  list.each(["2026-13-01", "2026-02-30", "2026/12/01", "today", ""], fn(text) {
    let assert Error(err) = workers.compatibility_date(Some(text))
    assert string.contains(snag.line_print(err), "expected YYYY-MM-DD")
  })
}
