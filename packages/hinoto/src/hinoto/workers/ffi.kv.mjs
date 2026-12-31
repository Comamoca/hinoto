/**
 * FFI functions for the Cloudflare Workers KV binding.
 */

import { BitArray, List } from "../../../prelude.mjs";
import { Some, None } from "../../../gleam_stdlib/gleam/option.mjs";
import { toUint8Array } from "../body_ffi.mjs";
import { bindingFromEnv, nullToOption } from "./ffi.mjs";
import { Text, Bytes, Stream, ListKey, ListResult } from "./kv.mjs";

export function fromEnv(env, name) {
  return bindingFromEnv(env, name);
}

export async function getText(ns, key) {
  return nullToOption(await ns.get(key));
}

export async function getJson(ns, key) {
  const text = await ns.get(key);
  if (text === null || text === undefined) {
    return new None();
  }
  return new Some(JSON.parse(text));
}

export async function getArrayBuffer(ns, key) {
  const buffer = await ns.get(key, "arrayBuffer");
  if (buffer === null || buffer === undefined) {
    return nullToOption(null);
  }
  return new Some(new BitArray(new Uint8Array(buffer)));
}

export async function getStream(ns, key) {
  return nullToOption(await ns.get(key, "stream"));
}

function valueToJs(value) {
  if (value instanceof Text) {
    return value[0];
  }
  if (value instanceof Bytes) {
    return toUint8Array(value[0]);
  }
  if (value instanceof Stream) {
    return value[0];
  }
  const name = value?.constructor?.name ?? typeof value;
  throw new Error(`Unsupported KV value: ${name}`);
}

export async function put(ns, key, value) {
  await ns.put(key, valueToJs(value));
}

export async function putWithOptions(ns, key, value, options) {
  const jsOptions = {};
  if (options.expiration instanceof Some) {
    jsOptions.expiration = options.expiration[0];
  }
  if (options.expiration_ttl instanceof Some) {
    jsOptions.expirationTtl = options.expiration_ttl[0];
  }
  if (options.metadata_json instanceof Some) {
    jsOptions.metadata = JSON.parse(options.metadata_json[0]);
  }
  await ns.put(key, valueToJs(value), jsOptions);
}

export async function deleteKey(ns, key) {
  await ns.delete(key);
}

export async function list(ns, options) {
  const jsOptions = {};
  if (options.prefix instanceof Some) {
    jsOptions.prefix = options.prefix[0];
  }
  if (options.limit instanceof Some) {
    jsOptions.limit = options.limit[0];
  }
  if (options.cursor instanceof Some) {
    jsOptions.cursor = options.cursor[0];
  }

  const result = await ns.list(jsOptions);
  const keys = List.fromArray(
    result.keys.map(
      (key) =>
        new ListKey(
          key.name,
          nullToOption(key.expiration),
          nullToOption(key.metadata),
        ),
    ),
  );
  return new ListResult(keys, result.list_complete, nullToOption(result.cursor));
}
