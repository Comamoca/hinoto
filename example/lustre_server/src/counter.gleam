import gleam/int
import lustre
import lustre/element.{type Element}
import lustre/element/html
import lustre/event

pub type Message {
  Increment
  Decrement
}

/// A universal component: `lustre.start` runs it in the browser and
/// `lustre.start_server_component` runs it on the server.
pub fn app() -> lustre.App(Nil, Int, Message) {
  lustre.simple(
    init: fn(_) { 0 },
    update: fn(model, message) {
      case message {
        Increment -> model + 1
        Decrement -> model - 1
      }
    },
    view: fn(model) -> Element(Message) {
      html.div([], [
        html.button([event.on_click(Decrement)], [html.text("-")]),
        html.span([], [html.text(" Count: "), html.text(int.to_string(model))]),
        html.button([event.on_click(Increment)], [html.text("+")]),
      ])
    },
  )
}
