//// Runs the `dev/embed-templates` script at the repository root with a fake
//// `gleam`, to check it starts `gleam dev` in `packages/cli`.

import filepath
import gleam/string
import simplifile
import temporary

@external(erlang, "embed_templates_script_ffi", "run")
@external(javascript, "./embed_templates_script_ffi.mjs", "run")
fn run(command: String) -> String

const script = "../../dev/embed-templates"

pub fn script_runs_gleam_dev_in_the_cli_package_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())

    let assert Ok(Nil) =
      simplifile.create_directory_all(filepath.join(dir, "dev"))
    let assert Ok(Nil) =
      simplifile.create_directory_all(filepath.join(dir, "packages/cli"))
    let assert Ok(Nil) =
      simplifile.create_directory_all(filepath.join(dir, "bin"))
    let assert Ok(Nil) =
      simplifile.create_directory_all(filepath.join(dir, "elsewhere"))

    // The checked-in script, copied next to the package it points at.
    let assert Ok(contents) = simplifile.read(script)
    let copy = filepath.join(dir, "dev/embed-templates")
    let assert Ok(Nil) = simplifile.write(copy, contents)

    // A stand-in for gleam that records the directory and the arguments.
    let marker = filepath.join(dir, "marker.txt")
    let gleam = filepath.join(dir, "bin/gleam")
    let assert Ok(Nil) =
      simplifile.write(
        gleam,
        "#!/usr/bin/env sh\nprintf '%s\\n%s' \"$(pwd)\" \"$*\" > '"
          <> marker
          <> "'\n",
      )

    let _ = run("chmod +x '" <> copy <> "' '" <> gleam <> "'")
    let _ =
      run(
        "cd '"
        <> filepath.join(dir, "elsewhere")
        <> "' && PATH='"
        <> filepath.join(dir, "bin")
        <> "':$PATH '"
        <> copy
        <> "'",
      )

    let assert Ok(recorded) = simplifile.read(marker)
    let assert [directory, arguments] = string.split(recorded, "\n")

    assert string.ends_with(directory, "/packages/cli")
    assert arguments == "dev"
  }
}
