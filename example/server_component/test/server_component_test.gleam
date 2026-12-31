import gleam/http/request
import gleam/http/response
import gleam/list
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
  assert response.get_header(res, "content-type")
    == Ok("text/html; charset=utf-8")
  assert string.contains(html, "<title>Lustre on Workers</title>")
  assert string.contains(html, "<lustre-server-component route=\"/ws\">")
}

pub fn unknown_path_is_not_found_test() {
  use path <- list.each(["/nope", "/ws/nope", "/index.html"])
  let res = server_component.handler(request.new() |> request.set_path(path))

  assert res.status == 404
  assert res.body == StringBody("Not Found")
}
