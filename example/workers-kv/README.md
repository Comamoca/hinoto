# Workers KV example

A minimal KV-backed key-value store on Cloudflare Workers.
It uses a single binding (`KV`), so the setup is short.

## Setup

```sh
cd example/workers-kv
gleam deps download
wrangler dev
```

`wrangler dev` runs locally with a placeholder namespace id, so no Cloudflare
account is needed to try it.

## Try it

```sh
curl -X PUT -d "hello" http://localhost:8787/greeting
curl http://localhost:8787/greeting
curl http://localhost:8787/keys
curl -X DELETE http://localhost:8787/greeting
```

| Route | Description |
| --- | --- |
| `GET /` | Usage |
| `GET /keys` | List all keys (reserved path) |
| `GET /:key` | Read a value |
| `PUT /:key` | Store the request body as text |
| `DELETE /:key` | Delete a key |

`/keys` is reserved, so it cannot be used as a key name, and only `GET` is
accepted on it.

## How it works

`wrangler.toml` declares the binding:

```toml
[[kv_namespaces]]
binding = "KV"
id = "00000000000000000000000000000000"
```

`src/bindings.gleam` is generated from it by `hinoto/cli`:

```sh
gleam run -m hinoto/cli workers bindings
```

The generated module wraps `env` in a record, so binding names live in one
place and are read with dot access:

```gleam
let env = bindings.from_env(hinoto.context.env)
kv.get_text(env.kv, "greeting")
```

Gleam cannot read arbitrary properties of the JavaScript `env` object, so the
binding name is passed to `kv.from_env` inside the generated module. Re-run the
command after changing `wrangler.toml`.

## Deploy

Create a KV namespace and replace the placeholder id in `wrangler.toml` with
the id it prints, then deploy:

```sh
wrangler kv namespace create KV
wrangler deploy
```

## Development

```sh
gleam test
```
