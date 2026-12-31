import { Error as GleamError, List, Ok } from "../gleam.mjs";

/**
 * Creates an `env` object holding one binding under `name`.
 */
export function fakeEnv(name, binding) {
  return { [name]: binding };
}

/**
 * Creates a fake service binding whose `fetch` echoes the request and records
 * every call as `"METHOD URL BODY"`.
 */
export function fakeService() {
  const calls = [];
  const binding = {
    __calls: calls,
    async fetch(req) {
      const body = await req.text();
      calls.push(`${req.method} ${req.url} ${body}`);
      return new Response(`echo:${req.method} ${req.url} ${body}`, {
        status: 200,
      });
    },
  };
  return binding;
}

/**
 * Creates a fake service binding whose `fetch` rejects with `message`.
 */
export function fakeServiceRejecting(message) {
  return {
    __calls: [],
    fetch(_req) {
      return Promise.reject(new Error(message));
    },
  };
}

/**
 * The recorded calls of a fake service binding.
 */
export function serviceCalls(binding) {
  return List.fromArray(binding.__calls ?? []);
}

/**
 * Creates a fake dispatch namespace whose `get` records the call and returns a
 * fake fetcher that echoes the target worker name.
 */
export function fakeDispatch() {
  const calls = [];
  const fetchCalls = [];
  return {
    __calls: calls,
    __fetchCalls: fetchCalls,
    get(name, args) {
      if (args === undefined) {
        calls.push({ name, hasArgs: false });
      } else {
        calls.push({ name, hasArgs: true, args });
      }
      return {
        async fetch(req) {
          const body = await req.text();
          fetchCalls.push(`${name} ${req.method} ${req.url} ${body}`);
          return new Response(`dispatch:${name}`, { status: 200 });
        },
      };
    },
  };
}

/**
 * The recorded `get` calls of a fake dispatch namespace, formatted as the
 * worker name, followed by the JSON arguments when arguments were passed.
 */
export function dispatchCalls(ns) {
  return List.fromArray(
    ns.__calls.map((call) =>
      call.hasArgs ? `${call.name} ${JSON.stringify(call.args)}` : call.name,
    ),
  );
}

/**
 * The JSON of the `props` value passed to the most recent `get` call, or an
 * empty string when no props were passed.
 */
export function lastPropsJson(ns) {
  const calls = ns.__calls;
  if (calls.length === 0) {
    return "";
  }
  const last = calls[calls.length - 1];
  if (!last.hasArgs) {
    return "";
  }
  const props = last.args?.props;
  return props === undefined ? "" : JSON.stringify(props);
}

/**
 * The recorded `fetch` calls of the fetchers returned by `get`, formatted as
 * `"NAME METHOD URL BODY"`.
 */
export function dispatchFetchCalls(ns) {
  return List.fromArray(ns.__fetchCalls ?? []);
}

/**
 * Runs `callback` and returns its error message, or an empty string when it
 * does not throw.
 */
export function errorMessage(callback) {
  try {
    callback();
    return "";
  } catch (error) {
    return String(error?.message ?? error);
  }
}

/**
 * Runs `task` and turns a panic or a rejected promise into `Error(message)`.
 */
export async function settle(task) {
  try {
    await task();
    return new Ok(undefined);
  } catch (error) {
    return new GleamError(String(error?.message ?? error));
  }
}
