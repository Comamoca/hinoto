//// Bindings generated from wrangler.toml by `hinoto/cli workers bindings`.
//// Re-run the command after changing wrangler.toml.

import hinoto/runtime/workers.{type Env}
import hinoto/workers/kv

pub type Bindings {
  Bindings(kv: kv.KVNamespace)
}

pub fn from_env(env: Env) -> Bindings {
  Bindings(kv: kv.from_env(env, "KV"))
}
