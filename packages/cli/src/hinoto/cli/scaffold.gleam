//// Writing generated files into a project, asking before overwriting.

import filepath
import gleam/list
import gleam/result
import simplifile
import snag

/// A file to generate, with `path` relative to the project root.
pub type File {
  File(path: String, contents: String)
}

pub type Outcome {
  Written(path: String)
  /// The file already existed and the user chose to keep it.
  Skipped(path: String)
}

/// Writes `files` under `root`.
///
/// When a file already exists, `confirm` is called with a question and the
/// file is only overwritten if it returns `True`. Stops at the first error.
pub fn write(
  root: String,
  files: List(File),
  confirm: fn(String) -> Bool,
) -> snag.Result(List(Outcome)) {
  list.try_map(files, write_file(root, _, confirm))
}

/// Replaces an existing file under `root` if `confirm(question)` agrees.
pub fn update(
  root: String,
  file: File,
  question: String,
  confirm: fn(String) -> Bool,
) -> snag.Result(Outcome) {
  case confirm(question) {
    False -> Ok(Skipped(file.path))
    True -> {
      use _ <- result.try(
        simplifile.write(filepath.join(root, file.path), file.contents)
        |> describe("Failed to write " <> file.path),
      )
      Ok(Written(file.path))
    }
  }
}

fn write_file(
  root: String,
  file: File,
  confirm: fn(String) -> Bool,
) -> snag.Result(Outcome) {
  let full_path = filepath.join(root, file.path)

  use exists <- result.try(
    simplifile.is_file(full_path)
    |> describe("Failed to check " <> file.path),
  )
  case exists && !confirm(file.path <> " already exists. Overwrite?") {
    True -> Ok(Skipped(file.path))
    False -> {
      use _ <- result.try(
        simplifile.create_directory_all(filepath.directory_name(full_path))
        |> describe("Failed to create the directory for " <> file.path),
      )
      use _ <- result.try(
        simplifile.write(full_path, file.contents)
        |> describe("Failed to write " <> file.path),
      )
      Ok(Written(file.path))
    }
  }
}

fn describe(
  result: Result(a, simplifile.FileError),
  context: String,
) -> snag.Result(a) {
  result
  |> snag.map_error(simplifile.describe_error)
  |> snag.context(context)
}
