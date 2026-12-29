import birdie
import gleam/list
import hinoto/cli/servers

pub fn files_paths_test() {
  list.each(
    [servers.deno(), servers.bun(), servers.node(), servers.mist()],
    fn(runtime) {
      assert list.map(runtime.files("my_app"), fn(file) { file.path })
        == ["src/my_app.gleam"]
    },
  )
}

pub fn deno_main_test() {
  servers.javascript_main("deno")
  |> birdie.snap(title: "deno main module")
}

pub fn bun_main_test() {
  servers.javascript_main("bun")
  |> birdie.snap(title: "bun main module")
}

pub fn node_main_test() {
  servers.javascript_main("node")
  |> birdie.snap(title: "node main module")
}

pub fn mist_main_test() {
  servers.mist_main()
  |> birdie.snap(title: "mist main module")
}
