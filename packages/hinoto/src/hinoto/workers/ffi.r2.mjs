/**
 * FFI for the Cloudflare Workers R2 binding.
 *
 * Converts between the JavaScript R2 API and Gleam's R2 types.
 */

import { BitArray, List } from "../../../prelude.mjs";
import { Some, None } from "../../../gleam_stdlib/gleam/option.mjs";
import {
  HttpMetadata,
  R2Object,
  ListResult,
  IncludeHttpMetadata,
  IncludeCustomMetadata,
} from "./r2.mjs";
import { bindingFromEnv, nullToOption, bodyToBindingValue } from "./ffi.mjs";

function isPresent(value) {
  return value !== null && value !== undefined;
}

function dateToMillis(value) {
  if (value instanceof Date) return value.getTime();
  return Number(value ?? 0);
}

function optionalDateToMillis(value) {
  if (!isPresent(value)) return new None();
  return new Some(dateToMillis(value));
}

function convertHttpMetadata(metadata) {
  if (!isPresent(metadata)) {
    return new HttpMetadata(
      new None(),
      new None(),
      new None(),
      new None(),
      new None(),
      new None(),
    );
  }
  return new HttpMetadata(
    nullToOption(metadata.contentType),
    nullToOption(metadata.contentLanguage),
    nullToOption(metadata.contentDisposition),
    nullToOption(metadata.contentEncoding),
    nullToOption(metadata.cacheControl),
    optionalDateToMillis(metadata.cacheExpiry),
  );
}

function convertCustomMetadata(metadata) {
  if (!isPresent(metadata)) return List.fromArray([]);
  return List.fromArray(
    Object.entries(metadata).map(([key, value]) => [key, value]),
  );
}

function convertR2Object(object) {
  return new R2Object(
    object.key,
    object.version,
    object.size,
    object.etag,
    object.httpEtag,
    dateToMillis(object.uploaded),
    convertHttpMetadata(object.httpMetadata),
    convertCustomMetadata(object.customMetadata),
    object.storageClass ?? "",
  );
}

function httpMetadataToJs(metadata) {
  const result = {};
  if (metadata.content_type instanceof Some) {
    result.contentType = metadata.content_type[0];
  }
  if (metadata.content_language instanceof Some) {
    result.contentLanguage = metadata.content_language[0];
  }
  if (metadata.content_disposition instanceof Some) {
    result.contentDisposition = metadata.content_disposition[0];
  }
  if (metadata.content_encoding instanceof Some) {
    result.contentEncoding = metadata.content_encoding[0];
  }
  if (metadata.cache_control instanceof Some) {
    result.cacheControl = metadata.cache_control[0];
  }
  if (metadata.cache_expiry instanceof Some) {
    result.cacheExpiry = new Date(metadata.cache_expiry[0]);
  }
  return Object.keys(result).length === 0 ? null : result;
}

function customMetadataToJs(metadata) {
  const entries = metadata.toArray();
  if (entries.length === 0) return null;
  // Object.fromEntries defines own properties, so keys such as `__proto__`
  // are kept instead of hitting the prototype setter.
  return Object.fromEntries(entries);
}

function putOptionsToJs(options) {
  const result = {};
  const httpMetadata = httpMetadataToJs(options.http_metadata);
  if (httpMetadata !== null) result.httpMetadata = httpMetadata;
  const customMetadata = customMetadataToJs(options.custom_metadata);
  if (customMetadata !== null) result.customMetadata = customMetadata;
  if (options.storage_class instanceof Some) {
    result.storageClass = options.storage_class[0];
  }
  return result;
}

function listOptionsToJs(options) {
  const result = {};
  if (options.prefix instanceof Some) result.prefix = options.prefix[0];
  if (options.cursor instanceof Some) result.cursor = options.cursor[0];
  if (options.delimiter instanceof Some) result.delimiter = options.delimiter[0];
  if (options.limit instanceof Some) result.limit = options.limit[0];
  const include = [];
  for (const item of options.include.toArray()) {
    if (item instanceof IncludeHttpMetadata) {
      include.push("httpMetadata");
    } else if (item instanceof IncludeCustomMetadata) {
      include.push("customMetadata");
    }
  }
  if (include.length > 0) result.include = include;
  return result;
}

export function fromEnv(env, name) {
  return bindingFromEnv(env, name);
}

export async function head(bucket, key) {
  const result = await bucket.head(key);
  return isPresent(result) ? new Some(convertR2Object(result)) : new None();
}

export async function get(bucket, key) {
  const result = await bucket.get(key);
  return isPresent(result) ? new Some(result) : new None();
}

export async function put(bucket, key, value) {
  const result = await bucket.put(key, bodyToBindingValue(value));
  return convertR2Object(result);
}

export async function putWithOptions(bucket, key, value, options) {
  const jsValue = bodyToBindingValue(value);
  const jsOptions = putOptionsToJs(options);
  const result = await bucket.put(key, jsValue, jsOptions);
  return isPresent(result) ? new Some(convertR2Object(result)) : new None();
}

export async function deleteObject(bucket, key) {
  await bucket.delete(key);
  return undefined;
}

export async function deleteMany(bucket, keys) {
  await bucket.delete(keys.toArray());
  return undefined;
}

export async function list(bucket, options) {
  const result = await bucket.list(listOptionsToJs(options));
  return new ListResult(
    List.fromArray(result.objects.map(convertR2Object)),
    result.truncated,
    nullToOption(result.cursor),
    List.fromArray(result.delimitedPrefixes ?? []),
  );
}

export async function bodyText(body) {
  return await body.text();
}

export async function bodyArrayBuffer(body) {
  const buffer = await body.arrayBuffer();
  return new BitArray(new Uint8Array(buffer));
}

export async function bodyJson(body) {
  return await body.json();
}

export async function bodyBlob(body) {
  return await body.blob();
}

export function bodyObject(body) {
  return convertR2Object(body);
}
