import { List } from "../gleam.mjs";

export function create() {
  const sent = [];
  return {
    sent,
    closed: false,
    send(text) {
      sent.push(text);
    },
    close() {
      this.closed = true;
    },
  };
}

export function sent(handle) {
  return List.fromArray(handle.sent);
}

export function isClosed(handle) {
  return handle.closed;
}
