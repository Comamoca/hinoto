//// Embeds the files in `templates/` into `hinoto/cli/templates` as constants.
//// Run it with `gleam dev` after changing a template.

import filepath
import gleam/io
import gleam/list
import gleam/result
import gleam/string
import hinoto/cli/scaffold.{type File, File}
import simplifile

pub const templates_directory = "templates"

pub const output_file = "src/hinoto/cli/templates.gleam"

pub fn main() -> Nil {
  let assert Ok(Nil) = run(templates_directory, output_file)
    as "Failed to write the generated module, run this in packages/cli"
  io.println("Generated " <> output_file)
}

/// Writes the module for the files under `directory` to `output`.
pub fn run(
  directory: String,
  output: String,
) -> Result(Nil, simplifile.FileError) {
  use module <- result.try(generate(directory))
  simplifile.write(output, module)
}

/// The source of a module with one constant per file under `directory`.
pub fn generate(directory: String) -> Result(String, simplifile.FileError) {
  use paths <- result.try(simplifile.get_files(directory))
  use files <- result.map(
    paths
    |> list.sort(string.compare)
    |> list.try_map(fn(path) {
      use contents <- result.map(simplifile.read(path))
      File(string.drop_start(path, string.length(directory) + 1), contents)
    }),
  )
  render(files)
}

pub fn render(files: List(File)) -> String {
  "//// Generated from `templates/` by `gleam dev`. Do not edit by hand.\n"
  <> string.concat(list.map(files, render_constant))
}

fn render_constant(file: File) -> String {
  "\n/// "
  <> filepath.join(templates_directory, file.path)
  <> "\npub const "
  <> constant_name(file.path)
  <> " =\n  \""
  <> escape(file.contents)
  <> "\"\n"
}

fn constant_name(path: String) -> String {
  ["/", ".", "-"]
  |> list.fold(path, fn(name, separator) {
    string.replace(name, each: separator, with: "_")
  })
  |> string.lowercase
}

/// Escapes `text` for a Gleam string literal. Newlines are kept as they are,
/// so the generated module stays readable in diffs.
pub fn escape(text: String) -> String {
  text
  |> string.replace(each: "\\", with: "\\\\")
  |> string.replace(each: "\"", with: "\\\"")
  |> string.replace(each: "\r", with: "\\r")
}
