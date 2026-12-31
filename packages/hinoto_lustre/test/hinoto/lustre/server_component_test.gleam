import gleam/http/response
import gleam/string
import gleeunit/should
import hinoto/body.{StringBody}
import hinoto/lustre/server_component
import lustre/element/html
import lustre/server_component as lustre_server_component

pub fn document_includes_the_client_runtime_and_element_test() {
  let component_element =
    lustre_server_component.element([lustre_server_component.route("/ws")], [])

  let html =
    server_component.document(title: "Counter", body: [
      html.div([], [component_element]),
    ])

  should.be_true(string.starts_with(html, "<!doctype html>"))
  should.be_true(string.contains(html, "<title>Counter</title>"))
  should.be_true(string.contains(html, "<lustre-server-component"))
  should.be_true(string.contains(html, "route=\"/ws\""))
  should.be_true(string.contains(html, "<script type=\"module\">"))
  should.be_true(string.contains(html, "customElements.define"))
}

pub fn html_response_sets_the_html_content_type_test() {
  let res = server_component.html_response("<h1>Hi</h1>")

  res.status |> should.equal(200)
  res.body |> should.equal(StringBody("<h1>Hi</h1>"))
  response.get_header(res, "content-type")
  |> should.equal(Ok("text/html; charset=utf-8"))
}
