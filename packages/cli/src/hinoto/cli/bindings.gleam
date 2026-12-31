//// Generating a typed bindings module from `wrangler.toml`.

import filepath
import gleam/bool
import gleam/dict
import gleam/int
import gleam/list
import gleam/result
import gleam/string
import hinoto/cli/scaffold.{type Outcome, File}
import simplifile
import snag
import tom

pub const wrangler_file = "wrangler.toml"

/// The module `workers bindings` writes.
pub const output_file = "src/bindings.gleam"

/// A Workers binding service.
pub type Kind {
  Kv
  R2
  DurableObject
  Ai
  ServiceBinding
  Dispatch
}

/// A binding declared in `wrangler.toml`.
pub type Binding {
  Binding(
    /// The binding name in `wrangler.toml`, e.g. `KV`.
    name: String,
    /// The field name in the generated record, e.g. `kv`.
    field: String,
    kind: Kind,
  )
}

/// Reads `wrangler.toml` in `root` and writes the generated module, asking
/// `confirm` before overwriting an existing file.
pub fn run(root: String, confirm: fn(String) -> Bool) -> snag.Result(Outcome) {
  let path = filepath.join(root, wrangler_file)
  use text <- result.try(
    simplifile.read(path)
    |> snag.map_error(simplifile.describe_error)
    |> snag.context("Failed to read " <> path),
  )
  use parsed <- result.try(parse(text) |> snag.context("Invalid " <> path))
  use outcomes <- result.try(scaffold.write(
    root,
    [File(output_file, module_source(parsed))],
    confirm,
  ))
  case outcomes {
    [outcome] -> Ok(outcome)
    _ -> snag.error("Expected one generated file")
  }
}

/// Reads the bindings declared in `wrangler.toml`.
pub fn parse(wrangler_text: String) -> snag.Result(List(Binding)) {
  use document <- result.try(
    tom.parse(wrangler_text)
    |> snag.map_error(describe_parse_error)
    |> snag.context("Failed to parse " <> wrangler_file),
  )
  use found <- result.try(found_bindings(document))
  case found {
    [] -> snag.error("No bindings found in " <> wrangler_file)
    _ -> Ok(assign_fields(found))
  }
}

fn found_bindings(
  document: dict.Dict(String, tom.Toml),
) -> snag.Result(List(#(String, Kind))) {
  use kv <- result.try(array_bindings(
    document:,
    path: ["kv_namespaces"],
    key: "binding",
    kind: Kv,
  ))
  use r2 <- result.try(array_bindings(
    document:,
    path: ["r2_buckets"],
    key: "binding",
    kind: R2,
  ))
  use durable_objects <- result.try(array_bindings(
    document:,
    path: ["durable_objects", "bindings"],
    key: "name",
    kind: DurableObject,
  ))
  use ai <- result.try(table_binding(
    document:,
    path: ["ai"],
    key: "binding",
    kind: Ai,
  ))
  use services <- result.try(array_bindings(
    document:,
    path: ["services"],
    key: "binding",
    kind: ServiceBinding,
  ))
  use dispatch <- result.try(array_bindings(
    document:,
    path: ["dispatch_namespaces"],
    key: "binding",
    kind: Dispatch,
  ))
  Ok(list.flatten([kv, r2, durable_objects, ai, services, dispatch]))
}

fn array_bindings(
  document document: dict.Dict(String, tom.Toml),
  path path: List(String),
  key key: String,
  kind kind: Kind,
) -> snag.Result(List(#(String, Kind))) {
  let section = "[[" <> string.join(path, ".") <> "]]"
  case tom.get_array(document, path) {
    Ok(entries) ->
      list.try_map(entries, fn(entry) {
        use table <- result.try(
          tom.as_table(entry)
          |> snag.replace_error(section <> " must be an array of tables"),
        )
        entry_name(table:, section:, key:, kind:)
      })
    Error(tom.NotFound(_)) -> Ok([])
    Error(err) -> snag.error(describe_get_error(err))
  }
}

fn table_binding(
  document document: dict.Dict(String, tom.Toml),
  path path: List(String),
  key key: String,
  kind kind: Kind,
) -> snag.Result(List(#(String, Kind))) {
  let section = "[" <> string.join(path, ".") <> "]"
  case tom.get_table(document, path) {
    Ok(table) ->
      entry_name(table:, section:, key:, kind:)
      |> result.map(fn(found) { [found] })
    Error(tom.NotFound(_)) -> Ok([])
    Error(err) -> snag.error(describe_get_error(err))
  }
}

fn entry_name(
  table table: dict.Dict(String, tom.Toml),
  section section: String,
  key key: String,
  kind kind: Kind,
) -> snag.Result(#(String, Kind)) {
  tom.get_string(table, [key])
  |> snag.replace_error("Missing `" <> key <> "` in " <> section)
  |> result.map(fn(name) { #(name, kind) })
}

fn assign_fields(found: List(#(String, Kind))) -> List(Binding) {
  let empty: dict.Dict(String, Nil) = dict.new()
  let #(_, bindings) =
    list.fold(found, #(empty, []), fn(acc, entry) {
      let #(used, bindings) = acc
      let #(name, kind) = entry
      let field = unique_field(base: field_name(name), used:)
      let used = dict.insert(used, field, Nil)
      #(used, [Binding(name:, field:, kind:), ..bindings])
    })
  list.reverse(bindings)
}

fn unique_field(
  base base: String,
  used used: dict.Dict(String, Nil),
) -> String {
  use <- bool.guard(when: !dict.has_key(used, base), return: base)
  unique_field_numbered(base:, number: 2, used:)
}

fn unique_field_numbered(
  base base: String,
  number number: Int,
  used used: dict.Dict(String, Nil),
) -> String {
  let candidate = base <> "_" <> int.to_string(number)
  use <- bool.guard(when: !dict.has_key(used, candidate), return: candidate)
  unique_field_numbered(base:, number: number + 1, used:)
}

/// Converts a binding name into a Gleam field name.
///
/// `KV` becomes `kv`, `MY-KV` becomes `my_kv`, and names that would be a
/// Gleam keyword get a trailing underscore.
pub fn field_name(name: String) -> String {
  let base =
    name
    |> string.lowercase
    |> string.to_graphemes
    |> list.map(fn(char) {
      case is_field_char(char) {
        True -> char
        False -> "_"
      }
    })
    |> string.concat
    |> string.split("_")
    |> list.filter(fn(part) { part != "" })
    |> string.join("_")

  let prefixed = case base {
    "" -> "binding"
    _ ->
      case starts_with_digit(base) {
        True -> "b_" <> base
        False -> base
      }
  }

  case list.contains(keywords, prefixed) {
    True -> prefixed <> "_"
    False -> prefixed
  }
}

/// Renders the Gleam module for `bindings`.
pub fn module_source(bindings: List(Binding)) -> String {
  let imports =
    [
      "hinoto/runtime/workers.{type Env}",
      ..list.map(bindings, fn(binding) { kind_import(binding.kind) })
    ]
    |> list.unique
    |> list.sort(string.compare)

  let type_record =
    render_record(bindings, fn(binding) {
      binding.field <> ": " <> kind_type(binding.kind)
    })

  let constructor =
    render_record(bindings, fn(binding) {
      binding.field
      <> ": "
      <> kind_accessor(binding.kind)
      <> "(env, \""
      <> escape_string(binding.name)
      <> "\")"
    })

  string.join(
    [
      "//// Bindings generated from "
        <> wrangler_file
        <> " by `hinoto/cli workers bindings`.",
      "//// Re-run the command after changing " <> wrangler_file <> ".",
      "",
      string.join(list.map(imports, fn(module) { "import " <> module }), "\n"),
      "",
      "pub type Bindings {",
      type_record,
      "}",
      "",
      "pub fn from_env(env: Env) -> Bindings {",
      constructor,
      "}",
    ],
    "\n",
  )
  <> "\n"
}

fn render_record(
  bindings: List(Binding),
  entry: fn(Binding) -> String,
) -> String {
  let one_line =
    "  Bindings(" <> string.join(list.map(bindings, entry), ", ") <> ")"

  case string.length(one_line) <= 80 {
    True -> one_line
    False ->
      string.join(
        [
          "  Bindings(",
          string.join(
            list.map(bindings, fn(binding) { "    " <> entry(binding) <> "," }),
            "\n",
          ),
          "  )",
        ],
        "\n",
      )
  }
}

fn kind_module(kind: Kind) -> String {
  case kind {
    Kv -> "kv"
    R2 -> "r2"
    DurableObject -> "durable_object"
    Ai -> "ai"
    ServiceBinding -> "service"
    Dispatch -> "service"
  }
}

fn kind_import(kind: Kind) -> String {
  "hinoto/workers/" <> kind_module(kind)
}

fn kind_type(kind: Kind) -> String {
  case kind {
    Kv -> "kv.KVNamespace"
    R2 -> "r2.Bucket"
    DurableObject -> "durable_object.DurableObjectNamespace"
    Ai -> "ai.Ai"
    ServiceBinding -> "service.Fetcher"
    Dispatch -> "service.DispatchNamespace"
  }
}

fn kind_accessor(kind: Kind) -> String {
  case kind {
    Kv -> "kv.from_env"
    R2 -> "r2.from_env"
    DurableObject -> "durable_object.from_env"
    Ai -> "ai.from_env"
    ServiceBinding -> "service.from_env"
    Dispatch -> "service.dispatch_from_env"
  }
}

fn escape_string(text: String) -> String {
  text
  |> string.replace("\\", "\\\\")
  |> string.replace("\"", "\\\"")
}

fn is_field_char(char: String) -> Bool {
  string.length(char) == 1
  && string.contains("abcdefghijklmnopqrstuvwxyz0123456789_", char)
}

fn starts_with_digit(text: String) -> Bool {
  list.any(["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"], fn(digit) {
    string.starts_with(text, digit)
  })
}

/// Words that cannot be a field name, including the ones Gleam only reserves
/// for future use (`auto`, `test` and so on).
const keywords = [
  "auto", "delegate", "derive", "implement", "macro", "test", "as", "assert",
  "case", "const", "echo", "else", "fn", "if", "import", "let", "opaque",
  "panic", "pub", "todo", "type", "use",
]

fn describe_parse_error(err: tom.ParseError) -> String {
  case err {
    tom.Unexpected(got:, expected:) ->
      "unexpected `" <> got <> "`, expected " <> expected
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
