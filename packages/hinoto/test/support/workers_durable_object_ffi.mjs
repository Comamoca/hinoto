import { Error as GleamError, List, Ok } from "../gleam.mjs";

class FakeDurableObjectId {
  constructor(text, name) {
    this._text = text;
    this.name = name;
  }

  toString() {
    return this._text;
  }

  equals(other) {
    return (
      other !== null &&
      other !== undefined &&
      this._text === other.toString()
    );
  }
}

function createState(rejectMessage) {
  return { calls: [], counter: 0, rejectMessage };
}

class FakeDurableObjectNamespace {
  constructor(state, jurisdiction = undefined) {
    this._state = state;
    this._jurisdiction = jurisdiction;
  }

  _record(call) {
    const prefix = this._jurisdiction ? `[j:${this._jurisdiction}] ` : "";
    this._state.calls.push(prefix + call);
  }

  idFromName(name) {
    this._record(`idFromName:${name}`);
    return new FakeDurableObjectId(`id:${name}`, name);
  }

  idFromString(id) {
    this._record(`idFromString:${id}`);
    if (typeof id !== "string") {
      throw new Error(`Invalid Durable Object id: ${id}`);
    }
    if (id.startsWith("unique:")) {
      return new FakeDurableObjectId(id, undefined);
    }
    if (!id.startsWith("id:")) {
      throw new Error(`Invalid Durable Object id: ${id}`);
    }
    return new FakeDurableObjectId(id, id.slice(3));
  }

  newUniqueId() {
    this._record("newUniqueId");
    this._state.counter += 1;
    return new FakeDurableObjectId(`unique:${this._state.counter}`, undefined);
  }

  get(id) {
    this._record(`get:${id.toString()}`);
    return new FakeDurableObjectStub(this, id);
  }

  getByName(name) {
    this._record(`getByName:${name}`);
    const id = new FakeDurableObjectId(`id:${name}`, name);
    return new FakeDurableObjectStub(this, id);
  }

  jurisdiction(name) {
    this._record(`jurisdiction:${name}`);
    return new FakeDurableObjectNamespace(this._state, name);
  }
}

class FakeDurableObjectStub {
  constructor(namespace, id) {
    this._namespace = namespace;
    this.id = id;
    this.name = id.name;
  }

  fetch(request) {
    this._namespace._record(`fetch:${request.method} ${request.url}`);
    const rejectMessage = this._namespace._state.rejectMessage;
    if (rejectMessage !== undefined) {
      return Promise.reject(new Error(rejectMessage));
    }
    return Promise.resolve(
      new Response(`${request.method} ${request.url}`, { status: 200 }),
    );
  }
}

export function fakeNamespace() {
  return new FakeDurableObjectNamespace(createState(undefined));
}

export function rejectingNamespace(message) {
  return new FakeDurableObjectNamespace(createState(message));
}

export function fakeEnv(name, binding) {
  return { [name]: binding };
}

export function doCalls(namespace) {
  return List.fromArray(namespace._state.calls);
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
