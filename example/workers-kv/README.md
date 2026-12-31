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
| `GET /keys` | List keys |
| `GET /:key` | Read a value |
| `PUT /:key` | Store the request body as text |
| `DELETE /:key` | Delete a key |

## How it works

`wrangler.toml` declares the binding:

```toml
[[kv_namespaces]]
binding = "KV"
id = "00000000000000000000000000000000"
```

`src/workers_kv.gleam` reads it from `env` with `hinoto/workers/kv`:

```gleam
let ns = kv.from_env(env, "KV")
```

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
