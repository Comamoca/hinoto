import { List } from "../gleam.mjs";

export function create() {
  const sent = [];
  return {
    sent,
    send(text) {
      sent.push(text);
    },
    close() {},
  };
}

export function sent(handle) {
  return List.fromArray(handle.sent);
}
