import filepath
import gleam/list
import gleam/string
import hinoto/cli/scaffold.{File}
import hinoto/cli/templates
import hinoto_cli_dev
import metamon
import metamon/generator
import simplifile
import temporary

pub fn templates_module_is_up_to_date_test() {
  let assert Ok(expected) =
    hinoto_cli_dev.generate(hinoto_cli_dev.templates_directory)

  // If this fails, run `gleam dev`.
  assert simplifile.read(hinoto_cli_dev.output_file) == Ok(expected)
}

pub fn embedded_constants_equal_template_files_test() {
  list.each(
    [
      #("servers/javascript.gleam", templates.servers_javascript_gleam),
      #("servers/mist.gleam", templates.servers_mist_gleam),
      #("workers/index.js", templates.workers_index_js),
      #("workers/main.gleam", templates.workers_main_gleam),
      #("workers/wrangler.toml", templates.workers_wrangler_toml),
    ],
    fn(template) {
      let #(path, embedded) = template
      assert simplifile.read(filepath.join(
          hinoto_cli_dev.templates_directory,
          path,
        ))
        == Ok(embedded)
    },
  )
}

pub fn run_writes_the_generated_module_test() {
  use dir <- temporary.create(temporary.directory())
  let templates = filepath.join(dir, "templates")
  let assert Ok(Nil) =
    simplifile.create_directory_all(filepath.join(templates, "a"))
  let assert Ok(Nil) =
    simplifile.write(filepath.join(templates, "a/b.js"), "say(\"hi\");\n")
  let output = filepath.join(dir, "templates.gleam")

  assert hinoto_cli_dev.run(templates, output) == Ok(Nil)
  assert simplifile.read(output)
    == Ok(hinoto_cli_dev.render([File("a/b.js", "say(\"hi\");\n")]))
}

pub fn run_missing_templates_writes_nothing_test() {
  use dir <- temporary.create(temporary.directory())
  let output = filepath.join(dir, "templates.gleam")

  assert hinoto_cli_dev.run(filepath.join(dir, "missing"), output)
    == Error(simplifile.Enoent)
  assert simplifile.read(output) == Error(simplifile.Enoent)
}

pub fn generate_lists_nested_files_in_order_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())
    let assert Ok(Nil) = simplifile.write(filepath.join(dir, "b.txt"), "b\n")
    let assert Ok(Nil) =
      simplifile.create_directory_all(filepath.join(dir, "a/nested"))
    let assert Ok(Nil) =
      simplifile.write(filepath.join(dir, "a/nested/My-file.js"), "a\n")

    assert hinoto_cli_dev.generate(dir)
      == Ok(
        hinoto_cli_dev.render([
          File("a/nested/My-file.js", "a\n"),
          File("b.txt", "b\n"),
        ]),
      )
  }
}

pub fn generate_missing_directory_test() {
  assert hinoto_cli_dev.generate("does/not/exist") == Error(simplifile.Enoent)
}

pub fn render_test() {
  let module =
    hinoto_cli_dev.render([File("a/My-file.js", "say(\"hi\\n\");\n")])

  assert string.ends_with(
    module,
    "\n/// templates/a/My-file.js
pub const a_my_file_js =
  \"say(\\\"hi\\\\n\\\");
\"
",
  )
}

pub fn escape_round_trip_test() {
  generator.list_of(
    generator.element_of(["\\", "\"", "\n", "\r", "n", "r", "{", "あ"]),
    length: generator.range(from: 0, to: 20),
  )
  |> metamon.forall(fn(parts) {
    let text = string.concat(parts)
    let escaped = hinoto_cli_dev.escape(text)

    assert unescape(string.to_utf_codepoints(escaped), [])
      == string.to_utf_codepoints(text)
    // The compiler would normalise or reject a raw carriage return.
    assert !string.contains(escaped, "\r")
  })
}

/// Reads the body of a Gleam string literal the way the compiler does.
/// Works on code points, since `\r\n` is a single grapheme.
fn unescape(
  codepoints: List(UtfCodepoint),
  acc: List(UtfCodepoint),
) -> List(UtfCodepoint) {
  let assert [backslash, quote, carriage_return, letter_r] =
    string.to_utf_codepoints("\\\"\rr")
  case codepoints {
    [] -> list.reverse(acc)
    [first, second, ..rest] if first == backslash && second == letter_r ->
      unescape(rest, [carriage_return, ..acc])
    [first, second, ..rest]
      if first == backslash && { second == backslash || second == quote }
    -> unescape(rest, [second, ..acc])
    [first, ..rest] -> {
      assert first != backslash && first != quote
      unescape(rest, [first, ..acc])
    }
  }
}
