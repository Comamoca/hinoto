// An in-memory KV namespace that matches the shape of the Workers KV binding.
export function fakeEnv() {
  const store = new Map();
  return {
    KV: {
      async get(key) {
        return store.has(key) ? store.get(key) : null;
      },
      async put(key, value) {
        store.set(key, value);
      },
      async delete(key) {
        store.delete(key);
      },
      async list() {
        return {
          keys: [...store.keys()].map((name) => ({ name })),
          list_complete: true,
          cursor: null,
        };
      },
    },
  };
}
