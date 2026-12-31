// An in-memory Workers env with a KV namespace that records writes.
export function fakeEnv() {
  const store = new Map();
  const writes = [];
  return {
    KV: {
      async get(key) {
        return store.has(key) ? store.get(key) : null;
      },
      async put(key, value) {
        writes.push(key);
        store.set(key, value);
      },
    },
    writes,
  };
}

export function kvWriteCount(env) {
  return env.writes.length;
}
