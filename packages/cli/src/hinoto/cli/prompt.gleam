import gleam/string

/// Prints `message` and reads one line from stdin.
/// Returns "" when stdin is closed.
@external(erlang, "hinoto_cli_prompt_ffi", "prompt")
@external(javascript, "./prompt.ffi.mjs", "prompt")
pub fn prompt(message: String) -> String

/// Asks a yes/no question. Anything but "y"/"yes" means no.
pub fn confirm(message: String) -> Bool {
  case string.lowercase(prompt(message <> " (y/N): ")) {
    "y" | "yes" -> True
    _ -> False
  }
}
