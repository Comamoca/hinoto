import filepath
import hinoto/cli/scaffold.{File, Skipped, Written}
import simplifile
import temporary

fn never(_question: String) -> Bool {
  panic as "confirm must not be called for new files"
}

pub fn write_new_files_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())
    let files = [File("a.txt", "a"), File("nested/dir/b.txt", "b")]

    assert scaffold.write(dir, files, never)
      == Ok([Written("a.txt"), Written("nested/dir/b.txt")])
    assert simplifile.read(filepath.join(dir, "a.txt")) == Ok("a")
    assert simplifile.read(filepath.join(dir, "nested/dir/b.txt")) == Ok("b")
  }
}

pub fn keep_existing_file_when_declined_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())
    let path = filepath.join(dir, "a.txt")
    let assert Ok(Nil) = simplifile.write(path, "original")

    let confirm = fn(question) {
      assert question == "a.txt already exists. Overwrite?"
      False
    }
    assert scaffold.write(dir, [File("a.txt", "new")], confirm)
      == Ok([Skipped("a.txt")])
    assert simplifile.read(path) == Ok("original")
  }
}

pub fn overwrite_existing_file_when_confirmed_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())
    let path = filepath.join(dir, "a.txt")
    let assert Ok(Nil) = simplifile.write(path, "original")

    assert scaffold.write(dir, [File("a.txt", "new")], fn(_) { True })
      == Ok([Written("a.txt")])
    assert simplifile.read(path) == Ok("new")
  }
}

pub fn error_when_path_is_a_directory_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())
    let assert Ok(Nil) = simplifile.create_directory(filepath.join(dir, "a"))

    let assert Error(_) = scaffold.write(dir, [File("a", "x")], never)
    Nil
  }
}

pub fn update_when_confirmed_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())
    let path = filepath.join(dir, "a.txt")
    let assert Ok(Nil) = simplifile.write(path, "original")

    let confirm = fn(question) {
      assert question == "Update a.txt?"
      True
    }
    assert scaffold.update(dir, File("a.txt", "new"), "Update a.txt?", confirm)
      == Ok(Written("a.txt"))
    assert simplifile.read(path) == Ok("new")
  }
}

pub fn update_when_declined_test() {
  let assert Ok(Nil) = {
    use dir <- temporary.create(temporary.directory())
    let path = filepath.join(dir, "a.txt")
    let assert Ok(Nil) = simplifile.write(path, "original")

    assert scaffold.update(dir, File("a.txt", "new"), "Update?", fn(_) { False })
      == Ok(Skipped("a.txt"))
    assert simplifile.read(path) == Ok("original")
  }
}
