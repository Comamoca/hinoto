import { bindingFromEnv, nullToOption } from "./ffi.mjs";

/**
 * Returns the Durable Object namespace binding `name` from the Workers `env`.
 *
 * @param {Object} env - The Workers `env` object
 * @param {string} name - The binding name in the Wrangler configuration
 * @returns {Object} The Durable Object namespace
 */
export function fromEnv(env, name) {
  return bindingFromEnv(env, name);
}

export function idFromName(namespace, name) {
  return namespace.idFromName(name);
}

export function idFromString(namespace, id) {
  return namespace.idFromString(id);
}

export function newUniqueId(namespace) {
  return namespace.newUniqueId();
}

export function idToString(id) {
  return id.toString();
}

export function idEquals(a, b) {
  return a.equals(b);
}

export function idName(id) {
  return nullToOption(id.name);
}

export function getById(namespace, id) {
  return namespace.get(id);
}

export function getByName(namespace, name) {
  return namespace.getByName(name);
}

export function jurisdiction(namespace, name) {
  return namespace.jurisdiction(name);
}

export function stubId(stub) {
  return stub.id;
}

export function stubName(stub) {
  return nullToOption(stub.name);
}

export function fetch(stub, request) {
  return stub.fetch(request);
}
