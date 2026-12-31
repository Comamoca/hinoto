/**
 * Test helpers and an in-memory fake of the Cloudflare R2 Workers API.
 *
 * The fake mirrors the JavaScript R2 binding: same method names, same option
 * keys (camelCase) and the same return shapes. It records every call as a
 * JSON string so tests can assert what crossed the FFI boundary.
 */

import { Error as GleamError, List, Ok } from "../gleam.mjs";

const UPLOADED_MILLIS = 1_700_000_000_000;

function hex(bytes) {
  let out = "";
  for (const byte of bytes) {
    out += byte.toString(16).padStart(2, "0");
  }
  return out;
}

function etagForBytes(bytes) {
  return "etag-" + bytes.length + "-" + hex(bytes);
}

function cloneHttpMetadata(metadata) {
  if (metadata === null || metadata === undefined) return undefined;
  const clone = { ...metadata };
  if (clone.cacheExpiry instanceof Date) {
    clone.cacheExpiry = new Date(clone.cacheExpiry.getTime());
  }
  return clone;
}

function describeValue(value) {
  if (value instanceof Date) return { date: value.getTime() };
  if (Array.isArray(value)) return value.map(describeValue);
  if (value !== null && typeof value === "object") {
    const out = {};
    for (const key of Object.keys(value).sort()) {
      out[key] = describeValue(value[key]);
    }
    return out;
  }
  return value;
}

function describeOptions(options) {
  if (options === null || options === undefined) return null;
  return describeValue(options);
}

function describeStoredValue(value) {
  if (value === null || value === undefined) return { type: "null" };
  if (typeof value === "string") return { type: "string", value };
  if (value instanceof ArrayBuffer) {
    return { type: "ArrayBuffer", bytes: Array.from(new Uint8Array(value)) };
  }
  if (ArrayBuffer.isView(value)) {
    return {
      type: value.constructor.name,
      bytes: Array.from(
        new Uint8Array(value.buffer, value.byteOffset, value.byteLength),
      ),
    };
  }
  if (typeof Blob !== "undefined" && value instanceof Blob) {
    return { type: "Blob", size: value.size };
  }
  if (typeof ReadableStream !== "undefined" && value instanceof ReadableStream) {
    return { type: "ReadableStream" };
  }
  return { type: typeof value };
}

async function toBytes(value) {
  if (value === null || value === undefined) return new Uint8Array(0);
  if (typeof value === "string") return new TextEncoder().encode(value);
  if (value instanceof ArrayBuffer) return new Uint8Array(value.slice(0));
  if (ArrayBuffer.isView(value)) {
    return new Uint8Array(
      value.buffer,
      value.byteOffset,
      value.byteLength,
    ).slice();
  }
  if (typeof Blob !== "undefined" && value instanceof Blob) {
    return new Uint8Array(await value.arrayBuffer());
  }
  if (typeof ReadableStream !== "undefined" && value instanceof ReadableStream) {
    const reader = value.getReader();
    const chunks = [];
    let total = 0;
    while (true) {
      const { done, value: chunk } = await reader.read();
      if (done) break;
      const bytes =
        chunk instanceof Uint8Array ? chunk : new Uint8Array(chunk);
      chunks.push(bytes);
      total += bytes.length;
    }
    const out = new Uint8Array(total);
    let offset = 0;
    for (const chunk of chunks) {
      out.set(chunk, offset);
      offset += chunk.length;
    }
    return out;
  }
  throw new Error(`Fake R2 put does not accept value of type ${typeof value}`);
}

class FakeBucket {
  constructor() {
    this.store = new Map();
    this.calls = [];
    this.nextError = null;
  }

  record(op, detail) {
    this.calls.push(JSON.stringify({ op, ...detail }));
  }

  checkFailure() {
    if (this.nextError !== null) {
      const message = this.nextError;
      this.nextError = null;
      throw new Error(message);
    }
  }

  objectFor(entry, include) {
    const object = {
      key: entry.key,
      version: entry.version,
      size: entry.bytes.length,
      etag: entry.etag,
      httpEtag: `"${entry.etag}"`,
      uploaded: new Date(entry.uploadedMillis),
      storageClass: entry.storageClass,
    };
    if (include.httpMetadata) {
      object.httpMetadata = cloneHttpMetadata(entry.httpMetadata);
    }
    if (include.customMetadata) {
      object.customMetadata = entry.customMetadata
        ? { ...entry.customMetadata }
        : undefined;
    }
    return object;
  }

  async head(key) {
    this.record("head", { key });
    this.checkFailure();
    const entry = this.store.get(key);
    if (entry === undefined) return null;
    return this.objectFor(entry, {
      httpMetadata: true,
      customMetadata: true,
    });
  }

  async get(key) {
    this.record("get", { key });
    this.checkFailure();
    const entry = this.store.get(key);
    if (entry === undefined) return null;
    const bytes = entry.bytes;
    const object = this.objectFor(entry, {
      httpMetadata: true,
      customMetadata: true,
    });
    return {
      ...object,
      async text() {
        return new TextDecoder().decode(bytes);
      },
      async arrayBuffer() {
        return bytes.slice().buffer;
      },
      async json() {
        return JSON.parse(new TextDecoder().decode(bytes));
      },
      async blob() {
        return new Blob([bytes]);
      },
      body: new ReadableStream({
        start(controller) {
          controller.enqueue(bytes.slice());
          controller.close();
        },
      }),
    };
  }

  async put(key, value, options) {
    this.record("put", {
      key,
      value: describeStoredValue(value),
      options: describeOptions(options),
    });
    this.checkFailure();
    const bytes = await toBytes(value);
    const existing = this.store.get(key);
    const versionNumber = existing === undefined ? 1 : existing.versionNumber + 1;
    const entry = {
      key,
      version: `v${versionNumber}`,
      versionNumber,
      bytes,
      etag: etagForBytes(bytes),
      uploadedMillis: UPLOADED_MILLIS,
      httpMetadata: cloneHttpMetadata(options?.httpMetadata),
      customMetadata: options?.customMetadata
        ? { ...options.customMetadata }
        : undefined,
      storageClass: options?.storageClass ?? "Standard",
    };
    this.store.set(key, entry);
    return this.objectFor(entry, {
      httpMetadata: true,
      customMetadata: true,
    });
  }

  async delete(keyOrKeys) {
    this.record("delete", { keys: describeValue(keyOrKeys) });
    this.checkFailure();
    if (Array.isArray(keyOrKeys)) {
      for (const key of keyOrKeys) this.store.delete(key);
    } else {
      this.store.delete(keyOrKeys);
    }
  }

  async list(options) {
    this.record("list", { options: describeOptions(options) });
    this.checkFailure();
    const opts = options ?? {};
    const prefix = opts.prefix ?? "";
    const delimiter = opts.delimiter ?? undefined;
    const limit = opts.limit ?? 1000;
    const includeList = Array.isArray(opts.include) ? opts.include : [];
    const include = {
      httpMetadata: includeList.includes("httpMetadata"),
      customMetadata: includeList.includes("customMetadata"),
    };

    let keys = [...this.store.keys()]
      .filter((key) => key.startsWith(prefix))
      .sort();
    if (opts.cursor !== undefined && opts.cursor !== null) {
      keys = keys.filter((key) => key > opts.cursor);
    }

    const objects = [];
    const delimitedPrefixes = new Set();
    for (const key of keys) {
      if (delimiter !== undefined) {
        const rest = key.slice(prefix.length);
        const index = rest.indexOf(delimiter);
        if (index !== -1) {
          delimitedPrefixes.add(prefix + rest.slice(0, index + delimiter.length));
          continue;
        }
      }
      objects.push(this.objectFor(this.store.get(key), include));
    }

    const truncated = objects.length > limit;
    const page = objects.slice(0, limit);
    return {
      objects: page,
      truncated,
      cursor: truncated ? page[page.length - 1].key : undefined,
      delimitedPrefixes: [...delimitedPrefixes].sort(),
    };
  }
}

export function fakeBucket() {
  return new FakeBucket();
}

export function fakeEnv(name, binding) {
  return { [name]: binding };
}

export function bucketCalls(bucket) {
  return List.fromArray(bucket.calls);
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

export function failNext(bucket, message) {
  bucket.nextError = message;
  return undefined;
}

export function etagOf(text) {
  return etagForBytes(new TextEncoder().encode(text));
}

export function uploadedMillis() {
  return UPLOADED_MILLIS;
}

export function fakeFormData() {
  return new FormData();
}

export function blobFromText(text) {
  return new Blob([text]);
}

export function arrayBufferFromText(text) {
  return new TextEncoder().encode(text).buffer;
}

export function typedArrayFromText(text) {
  return new TextEncoder().encode(text);
}

export function streamFromText(text) {
  const bytes = new TextEncoder().encode(text);
  return new ReadableStream({
    start(controller) {
      controller.enqueue(bytes);
      controller.close();
    },
  });
}

export async function blobText(blob) {
  return await blob.text();
}
