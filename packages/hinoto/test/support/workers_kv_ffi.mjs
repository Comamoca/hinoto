import { List, Ok, Error as GleamError } from "../gleam.mjs";

export function fakeEnv(name, binding) {
  return { [name]: binding };
}

export function errorMessage(callback) {
  try {
    callback();
    return "";
  } catch (error) {
    return String(error?.message ?? error);
  }
}

export async function settle(task) {
  try {
    await task();
    return new Ok(undefined);
  } catch (error) {
    return new GleamError(String(error?.message ?? error));
  }
}

export function newStream(text) {
  const bytes = new TextEncoder().encode(text);
  return new ReadableStream({
    start(controller) {
      controller.enqueue(bytes);
      controller.close();
    },
  });
}

export async function readStreamText(stream) {
  const reader = stream.getReader();
  const decoder = new TextDecoder();
  let result = "";
  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    result += decoder.decode(value, { stream: true });
  }
  result += decoder.decode();
  return result;
}

function toBytes(value) {
  if (value instanceof Uint8Array) {
    return new Uint8Array(value);
  }
  if (value instanceof ArrayBuffer) {
    return new Uint8Array(value.slice(0));
  }
  if (ArrayBuffer.isView(value)) {
    return new Uint8Array(
      value.buffer.slice(value.byteOffset, value.byteOffset + value.byteLength),
    );
  }
  return null;
}

function entryText(entry) {
  if (entry.kind === "text") {
    return entry.value;
  }
  if (entry.kind === "bytes") {
    return new TextDecoder().decode(entry.value);
  }
  return null;
}

function entryBytes(entry) {
  if (entry.kind === "bytes") {
    return entry.value;
  }
  if (entry.kind === "text") {
    return new TextEncoder().encode(entry.value);
  }
  return null;
}

/**
 * An in-memory stand-in for a Cloudflare Workers KV namespace.
 *
 * It exposes the same methods, option keys and result shapes as the real
 * binding, and records every call as a string so tests can assert what the
 * Gleam layer passed to JavaScript.
 */
export function fakeKv() {
  const store = new Map();
  const calls = [];

  return {
    _store: store,
    _calls: calls,

    async get(key, type = "text") {
      calls.push(`get:${key}:${type}`);
      const entry = store.get(key);
      if (entry === undefined) {
        return null;
      }
      switch (type) {
        case "text": {
          const text = entryText(entry);
          return text === null ? null : text;
        }
        case "json": {
          const text = entryText(entry);
          return text === null ? null : JSON.parse(text);
        }
        case "arrayBuffer": {
          const bytes = entryBytes(entry);
          if (bytes === null) {
            return null;
          }
          return bytes.buffer.slice(
            bytes.byteOffset,
            bytes.byteOffset + bytes.byteLength,
          );
        }
        case "stream": {
          if (entry.kind === "stream") {
            return entry.value;
          }
          const bytes = entryBytes(entry);
          if (bytes === null) {
            return null;
          }
          return new ReadableStream({
            start(controller) {
              controller.enqueue(new Uint8Array(bytes));
              controller.close();
            },
          });
        }
        default:
          throw new Error(`Unsupported KV get type: ${type}`);
      }
    },

    async put(key, value, options) {
      let entry;
      let kind;
      if (typeof value === "string") {
        kind = "text";
        entry = { kind: "text", value };
      } else if (value instanceof ReadableStream) {
        kind = "stream";
        entry = { kind: "stream", value };
      } else {
        const bytes = toBytes(value);
        if (bytes === null) {
          throw new Error(`Unsupported KV put value type: ${typeof value}`);
        }
        kind = "bytes";
        entry = { kind: "bytes", value: bytes };
      }

      if (options !== undefined && options !== null) {
        if (options.expiration !== undefined) {
          entry.expiration = options.expiration;
        }
        if (options.expirationTtl !== undefined) {
          entry.expiration_ttl = options.expirationTtl;
        }
        if (options.metadata !== undefined) {
          entry.metadata = options.metadata;
        }
      }

      store.set(key, entry);
      calls.push(
        `put:${key}:${kind}:${options === undefined ? "null" : JSON.stringify(options)}`,
      );
    },

    async delete(key) {
      calls.push(`delete:${key}`);
      store.delete(key);
    },

    async list(options) {
      const opts = options ?? {};
      calls.push(`list:${JSON.stringify(opts)}`);
      const prefix = opts.prefix ?? "";
      const limit = opts.limit ?? 1000;
      const start = opts.cursor === undefined ? 0 : Number(opts.cursor);
      const names = [...store.keys()]
        .filter((name) => name.startsWith(prefix))
        .sort();
      const end = start + limit;
      const page = names.slice(start, end);
      const listComplete = end >= names.length;
      const keys = page.map((name) => {
        const entry = store.get(name);
        const item = { name };
        if (entry.expiration !== undefined) {
          item.expiration = entry.expiration;
        }
        if (entry.metadata !== undefined) {
          item.metadata = entry.metadata;
        }
        return item;
      });
      const result = { keys, list_complete: listComplete };
      if (!listComplete) {
        result.cursor = String(end);
      }
      return result;
    },
  };
}

export function failingKv(message) {
  const fail = async () => {
    throw new Error(message);
  };
  return { get: fail, put: fail, delete: fail, list: fail };
}

export function kvCalls(ns) {
  return List.fromArray(ns._calls);
}
