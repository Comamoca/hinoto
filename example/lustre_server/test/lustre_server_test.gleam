import gleam/string
import gleeunit
import gleeunit/should
import hinoto/lustre/server_component
import lustre/server_component as lustre_server_component

pub fn main() -> Nil {
  gleeunit.main()
}

pub fn document_contains_the_component_test() {
  let html =
    server_component.document(title: "Counter", body: [
      lustre_server_component.element(
        [lustre_server_component.route("/ws")],
        [],
      ),
    ])

  html |> string.contains("<lustre-server-component") |> should.be_true
  html |> string.contains("route=\"/ws\"") |> should.be_true
}
