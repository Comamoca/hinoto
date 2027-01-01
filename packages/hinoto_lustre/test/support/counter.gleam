//// A small Lustre application shared by the adapter tests.

import gleam/int
import lustre
import lustre/element.{type Element}
import lustre/element/html
import lustre/event

pub type Message {
  Increment
}

pub fn app() -> lustre.App(Nil, Int, Message) {
  lustre.simple(
    init: fn(_) { 0 },
    update: fn(model, message) {
      case message {
        Increment -> model + 1
      }
    },
    view: fn(model) -> Element(Message) {
      html.button([event.on_click(Increment)], [html.text(int.to_string(model))])
    },
  )
}

/// The path the client runtime sends for an event on the root element.
pub const root_path = "0"

/// A client runtime message that clicks the button in `app`.
pub fn click_event() -> String {
  "{\"kind\":1,\"path\":\""
  <> root_path
  <> "\",\"name\":\"click\",\"event\":{}}"
}
