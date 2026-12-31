import birdie
import filepath
import gleam/list
import gleam/string
import hinoto/cli/bindings
import hinoto/cli/scaffold.{Skipped, Written}
import metamon
import metamon/generator
import simplifile
import snag
import temporary

const wrangler =
  "name = \"workers\"
compatibility_date = \"2024-09-23\"

[[kv_namespaces]]
binding = \"KV\"
id = \"00000000000000000000000000000000\"

[[r2_buckets]]
binding = \"R2\"
bucket_name = \"example-r2\"

[[durable_objects.bindings]]
name = \"COUNTER\"
class_name = \"Counter\"

[ai]
binding = \"AI\"

[[services]]
binding = \"SERVICE\"
service = \"worker_b\"

[[dispatch_namespaces]]
binding = \"DISPATCHER\"
namespace = \"my-dispatch-namespace\"
"

/// Words the Gleam compiler rejects as a field name, including the ones it
/// only reserves for future use.
const keywords = [
  "auto", "delegate", "derive", "implement", "macro", "test", "as", "assert",
  "case", "const", "echo", "else", "fn", "if", "import", "let", "opaque",
  "panic", "pub", "todo", "type", "use",
]

pub fn parse_all_services_test() {
  assert bindings.parse(wrangler)
    == Ok([
      bindings.Binding("KV", "kv", bindings.Kv),
      bindings.Binding("R2", "r2", bindings.R2),
      bindings.Binding("COUNTER", "counter", bindings.DurableObject),
      bindings.Binding("AI", "ai", bindings.Ai),
      bindings.Binding("SERVICE", "service", bindings.ServiceBinding),
      bindings.Binding("DISPATCHER", "dispatcher", bindings.Dispatch),
    ])
}

pub fn parse_no_bindings_test() {
  let assert Error(err) = bindings.parse("name = \"app\"\n")
  assert string.contains(snag.line_print(err), "No bindings")
}

pub fn parse_invalid_toml_test() {
  let assert Error(err) = bindings.parse("name = \n")
  assert string.contains(snag.line_print(err), "wrangler.toml")
}

pub fn parse_missing_binding_name_test() {
  let assert Error(err) = bindings.parse("[[kv_namespaces]]\nid = \"0000\"\n")
  assert string.contains(snag.line_print(err), "binding")
}

pub fn parse_duplicate_fields_test() {
  let text =
    "[[kv_namespaces]]
binding = \"MY-KV\"

[[kv_namespaces]]
binding = \"my_kv\"
"
  assert bindings.parse(text)
    == Ok([
      bindings.Binding("MY-KV", "my_kv", bindings.Kv),
      bindings.Binding("my_kv", "my_kv_2", bindings.Kv),
    ])
}

pub fn field_name_test() {
  assert bindings.field_name("KV") == "kv"
  assert bindings.field_name("MY_KV") == "my_kv"
  assert bindings.field_name("my-kv") == "my_kv"
  assert bindings.field_name("2fast") == "b_2fast"
  assert bindings.field_name("type") == "type_"
  assert bindings.field_name("") == "binding"
  assert bindings.field_name("__") == "binding"
}

pub fn field_name_escapes_every_reserved_word_test() {
  list.each(keywords, fn(word) {
    assert bindings.field_name(string.uppercase(word)) == word <> "_"
  })
}

pub fn module_source_test() {
  let assert Ok(parsed) = bindings.parse(wrangler)
  bindings.module_source(parsed)
  |> birdie.snap(title: "workers bindings module")
}

pub fn module_source_single_binding_test() {
  let assert Ok(parsed) =
    bindings.parse("[[kv_namespaces]]\nbinding = \"KV\"\n")
  bindings.module_source(parsed)
  |> birdie.snap(title: "workers bindings module single")
}

pub fn run_writes_module_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())
    let assert Ok(Nil) =
      simplifile.write(filepath.join(dir, "wrangler.toml"), wrangler)

    let assert Ok(outcome) = bindings.run(dir, fn(_) { True })

    assert outcome == Written("src/bindings.gleam")
    let assert Ok(parsed) = bindings.parse(wrangler)
    let assert Ok(source) =
      simplifile.read(filepath.join(dir, "src/bindings.gleam"))
    assert source == bindings.module_source(parsed)
  }
}

pub fn run_keeps_existing_when_declined_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())
    let assert Ok(Nil) =
      simplifile.write(filepath.join(dir, "wrangler.toml"), wrangler)
    let src = filepath.join(dir, "src")
    let assert Ok(Nil) = simplifile.create_directory_all(src)
    let path = filepath.join(src, "bindings.gleam")
    let assert Ok(Nil) = simplifile.write(path, "// keep\n")

    let assert Ok(outcome) = bindings.run(dir, fn(_) { False })

    assert outcome == Skipped("src/bindings.gleam")
    assert simplifile.read(path) == Ok("// keep\n")
  }
}

pub fn run_missing_wrangler_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())
    let assert Error(err) = bindings.run(dir, fn(_) { True })
    assert string.contains(snag.line_print(err), "wrangler.toml")
  }
}

pub fn field_name_is_valid_identifier_property_test() {
  generator.string(
    of: generator.PrintableAscii,
    length: generator.range(from: 0, to: 20),
  )
  |> metamon.forall(fn(name) {
    let field = bindings.field_name(name)

    assert string.length(field) > 0
    assert is_valid_field(field)
    assert !list.contains(keywords, field)
    assert bindings.field_name(field) == field
  })
}

fn is_valid_field(field: String) -> Bool {
  case string.to_graphemes(field) {
    [] -> False
    [first, ..rest] ->
      is_lowercase_letter(first)
      && list.all(rest, is_field_char)
      && !string.contains(field, "__")
  }
}

fn is_lowercase_letter(char: String) -> Bool {
  string.length(char) == 1
  && string.contains("abcdefghijklmnopqrstuvwxyz", char)
}

fn is_field_char(char: String) -> Bool {
  string.length(char) == 1
  && string.contains("abcdefghijklmnopqrstuvwxyz0123456789_", char)
}
