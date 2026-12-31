import gleam/http/request
import gleam/string
import gleeunit
import hinoto/body.{StringBody}
import server_component

pub fn main() -> Nil {
  gleeunit.main()
}

pub fn index_connects_the_component_to_the_websocket_route_test() {
  let res = server_component.handler(request.new() |> request.set_path("/"))
  let assert StringBody(html) = res.body

  assert res.status == 200
  assert string.contains(html, "<lustre-server-component route=\"/ws\">")
}

pub fn unknown_path_is_not_found_test() {
  let res = server_component.handler(request.new() |> request.set_path("/nope"))

  assert res.status == 404
}
