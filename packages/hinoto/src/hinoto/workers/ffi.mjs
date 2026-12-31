/**
 * Shared FFI helpers for Cloudflare Workers bindings.
 *
 * Each binding service has its own FFI file (`ffi.<service>.mjs`) so that
 * adding a service only touches its own files. This module holds the helpers
 * that more than one binding needs.
 */

import { Some, None } from "../../../gleam_stdlib/gleam/option.mjs";
import {
  StringBody,
  BitArrayBody,
  BlobBody,
  ArrayBufferBody,
  TypedArrayBody,
  DataViewBody,
  ReadableStreamBody,
  RequestBody,
  EmptyBody,
} from "../body.mjs";
import { toUint8Array } from "../body_ffi.mjs";

/**
 * Returns the binding `name` from the Workers `env` object.
 *
 * Throws when the binding is missing, because a missing binding is a
 * deployment configuration error, not a recoverable failure.
 *
 * @param {Object} env - The Workers `env` object
 * @param {string} name - The binding name in the Wrangler configuration
 * @returns {*} The binding object
 */
export function bindingFromEnv(env, name) {
  if (env === null || env === undefined) {
    throw new Error("Workers env is not available");
  }
  const binding = env[name];
  if (binding === undefined || binding === null) {
    throw new Error(`Workers binding \`${name}\` is not defined in env`);
  }
  return binding;
}

/**
 * Converts a JavaScript `null` or `undefined` into Gleam `None`,
 * and any other value into `Some(value)`.
 *
 * @param {*} value - A JavaScript value
 * @returns {Some | None} Gleam Option value
 */
export function nullToOption(value) {
  return value === null || value === undefined ? new None() : new Some(value);
}

/**
 * Converts a Hinoto Body into a value Workers bindings accept:
 * `string | ArrayBuffer | ArrayBufferView | Blob | ReadableStream | null`.
 *
 * Throws for body types that cannot be stored in a binding.
 *
 * @param {Object} body - The Gleam Body type
 * @returns {*} A value accepted by Workers binding APIs
 */
export function bodyToBindingValue(body) {
  if (body instanceof StringBody) {
    return body[0];
  }
  if (body instanceof BitArrayBody) {
    return toUint8Array(body[0]);
  }
  if (body instanceof BlobBody) {
    return body[0];
  }
  if (body instanceof ArrayBufferBody) {
    return body[0];
  }
  if (body instanceof TypedArrayBody) {
    return body[0];
  }
  if (body instanceof DataViewBody) {
    return body[0];
  }
  if (body instanceof ReadableStreamBody) {
    return body[0];
  }
  if (body instanceof RequestBody) {
    return body[0].body;
  }
  if (body instanceof EmptyBody) {
    return null;
  }
  const name = body?.constructor?.name ?? typeof body;
  throw new Error(`This body type cannot be stored in a binding: ${name}`);
}
