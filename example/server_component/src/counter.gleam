import gleam/int
import lustre
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event

pub type Message {
  Increment
  Decrement
}

/// The component renders in a shadow root, so these rules only apply to it.
/// `:host` is the `<lustre-server-component>` element, which fills the screen.
const css =
  "
:host {
  position: fixed;
  inset: 0;
  display: grid;
  place-items: center;
  background: #f5f5f7;
  color: #222;
  font-family: system-ui, sans-serif;
}

.counter {
  display: flex;
  align-items: center;
  gap: 1rem;
  padding: 1.5rem 2rem;
  border-radius: 1rem;
  background: #fff;
  box-shadow: 0 4px 16px rgb(0 0 0 / 0.1);
}

span {
  min-width: 8rem;
  text-align: center;
  font-size: 1.5rem;
  font-variant-numeric: tabular-nums;
}

button {
  width: 3rem;
  height: 3rem;
  border: none;
  border-radius: 50%;
  background: #6b3fa0;
  color: #fff;
  font-size: 1.5rem;
  cursor: pointer;
}

button:hover {
  background: #57318a;
}
"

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
      html.div([attribute.class("counter")], [
        html.style([], css),
        html.button([event.on_click(Decrement)], [html.text("-")]),
        html.span([], [html.text(" Count: "), html.text(int.to_string(model))]),
        html.button([event.on_click(Increment)], [html.text("+")]),
      ])
    },
  )
}
