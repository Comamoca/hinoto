import { BitArray, Error as GleamError, List, Ok } from "../gleam.mjs";

export async function settle(task) {
  try {
    await task();
    return new Ok(undefined);
  } catch (error) {
    return new GleamError(String(error?.message ?? error));
  }
}

export function newRequest(url, method, headers) {
  return new Request(url, { method, headers: headers.toArray() });
}

export function newTextRequest(body) {
  return new Request("http://localhost/", { method: "POST", body });
}

export function newBytesRequest(bits) {
  const body = Uint8Array.from({ length: bits.byteSize }, (_, i) =>
    bits.byteAt(i),
  );
  return new Request("http://localhost/", { method: "POST", body });
}

export function responseStatus(response) {
  return response.status;
}

// Generated values are alphanumeric, so splitting the combined value is exact.
export function responseHeaderValues(response, name) {
  if (name === "set-cookie") {
    return List.fromArray(response.headers.getSetCookie());
  }
  return List.fromArray(response.headers.get(name)?.split(", ") ?? []);
}

export async function responseBytes(response) {
  return new BitArray(new Uint8Array(await response.arrayBuffer()));
}

const nextEvent = () => new Promise((resolve) => setTimeout(resolve, 0));

// Resolves after `ms`, so a test can keep a handler pending while it sends
// messages.
export function delay(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

const upgradeRequest = () =>
  newRequest("http://localhost/ws", "GET", List.fromArray([]));

// A socket that records the frames sent to it, where "<close>" is the close
// frame. `emit` calls the listener that was added for an event.
function fakeSocket() {
  const sent = [];
  const listeners = {};
  return {
    sent,
    emit: (type, event) => listeners[type]?.(event),
    accept() {},
    addEventListener(type, listener) {
      listeners[type] = listener;
    },
    send(text) {
      sent.push(text);
    },
    close() {
      sent.push("<close>");
    },
  };
}

// Runs `run` with `console.error` silenced, because the handlers under test
// log the errors they are meant to survive.
async function quiet(run) {
  const { error } = console;
  console.error = () => {};
  try {
    return await run();
  } finally {
    console.error = error;
  }
}

// Sends `messages` to the upgraded socket and then emits `endings`, which are
// "close" or "error". Waits `wait` ms after the last event, so a handler that
// answers late can finish. Returns the frames that were sent back.
async function converse({ emit, sent }, messages, endings, wait) {
  await nextEvent();
  for (const data of messages) {
    emit("message", { data });
    await nextEvent();
  }
  for (const type of endings.toArray()) {
    emit(type, { type });
    await nextEvent();
  }
  if (wait > 0) await delay(wait);
  return List.fromArray(sent);
}

// Upgrades a request with a stand-in for the `WebSocketPair` of Cloudflare
// Workers.
//
// Like the real one, the accepted server socket never emits "open" and does not
// answer a close frame by itself. `Response` is replaced too, because only
// Workers accepts the status 101.
export function runWorkersWebSocket(upgrade, messages, endings, wait) {
  return quiet(async () => {
    const server = fakeSocket();
    const { WebSocketPair, Response } = globalThis;
    globalThis.WebSocketPair = class {
      0 = {};
      1 = server;
    };
    globalThis.Response = class {};
    try {
      upgrade(upgradeRequest(), {});
    } finally {
      globalThis.WebSocketPair = WebSocketPair;
      globalThis.Response = Response;
    }
    return converse(server, messages, endings, wait);
  });
}

// Upgrades a request with a stand-in for `Deno.upgradeWebSocket`.
export function runDenoWebSocket(upgrade, messages, endings, wait) {
  return quiet(async () => {
    const socket = fakeSocket();
    // On Deno the global is read-only, but it can be redefined.
    const original = Object.getOwnPropertyDescriptor(globalThis, "Deno");
    Object.defineProperty(globalThis, "Deno", {
      configurable: true,
      value: { upgradeWebSocket: () => ({ socket, response: {} }) },
    });
    try {
      upgrade(upgradeRequest());
    } finally {
      delete globalThis.Deno;
      if (original) Object.defineProperty(globalThis, "Deno", original);
    }
    socket.emit("open", {});
    return converse(socket, messages, endings, wait);
  });
}
