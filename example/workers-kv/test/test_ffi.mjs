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
      async list(options) {
        // A page size of 2 exercises cursor handling like a real namespace.
        const opts = options ?? {};
        const limit = opts.limit ?? 2;
        const start = opts.cursor === undefined ? 0 : Number(opts.cursor);
        const names = [...store.keys()].sort();
        const end = start + limit;
        const keys = names.slice(start, end).map((name) => ({ name }));
        return end >= names.length
          ? { keys, list_complete: true, cursor: null }
          : { keys, list_complete: false, cursor: String(end) };
      },
    },
  };
}
