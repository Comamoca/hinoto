/**
 * FFI for Cloudflare Workers service bindings and dynamic dispatch.
 */

import { bindingFromEnv } from "./ffi.mjs";

/**
 * Returns the service binding `name` from the Workers `env` object.
 *
 * @param {Object} env - The Workers `env` object
 * @param {string} name - The binding name in the Wrangler configuration
 * @returns {Object} The service binding as a Fetcher
 */
export function serviceFromEnv(env, name) {
  return bindingFromEnv(env, name);
}

/**
 * Returns the dispatch namespace binding `name` from the Workers `env` object.
 *
 * @param {Object} env - The Workers `env` object
 * @param {string} name - The binding name in the Wrangler configuration
 * @returns {Object} The dispatch namespace binding
 */
export function dispatchFromEnv(env, name) {
  return bindingFromEnv(env, name);
}

/**
 * Gets a Worker stub by name from a dispatch namespace.
 *
 * @param {Object} ns - The dispatch namespace binding
 * @param {string} workerName - The target Worker name
 * @returns {Object} The Worker stub as a Fetcher
 */
export function dispatchGet(ns, workerName) {
  return ns.get(workerName);
}

/**
 * Gets a Worker stub by name and passes parsed props to it.
 *
 * Throws synchronously when `propsJson` is not valid JSON.
 *
 * @param {Object} ns - The dispatch namespace binding
 * @param {string} workerName - The target Worker name
 * @param {string} propsJson - JSON text encoding the props object
 * @returns {Object} The Worker stub as a Fetcher
 */
export function dispatchGetWithProps(ns, workerName, propsJson) {
  const props = JSON.parse(propsJson);
  return ns.get(workerName, { props });
}

/**
 * Forwards a request to the Worker behind a Fetcher.
 *
 * @param {Object} fetcher - The service binding or Worker stub
 * @param {Request} req - The request to forward
 * @returns {Promise<Response>} The target Worker's response
 */
export function fetcherFetch(fetcher, req) {
  return fetcher.fetch(req);
}
