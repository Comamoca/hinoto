import { BitArray, Error as GleamError, List, Ok } from "../gleam.mjs";

export function identity(value) {
  return value;
}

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
