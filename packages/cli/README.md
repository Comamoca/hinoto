<div align="center">

![Last commit](https://img.shields.io/github/last-commit/Comamoca/hinoto?style=flat-square)
![Repository Stars](https://img.shields.io/github/stars/Comamoca/hinoto?style=flat-square)
![Issues](https://img.shields.io/github/issues/Comamoca/hinoto?style=flat-square)
![Open Issues](https://img.shields.io/github/issues-raw/Comamoca/hinoto?style=flat-square)
![Bug Issues](https://img.shields.io/github/issues/Comamoca/hinoto/bug?style=flat-square)

<img src="https://emoji2svg.comamoca.dev/api/🔥" alt="fire" height="100">

# hinoto/cli

Setup tools for [hinoto](https://github.com/Comamoca/hinoto).

</div>

> [!NOTE]
> `hinoto_cli` was developed in a separate repository ([Comamoca/hinoto_cli](https://github.com/Comamoca/hinoto_cli)) until it was merged into this repository.
> It now lives in `packages/cli`.

## 🚀 How to use

Add hinoto and hinoto_cli as dependencies in your `gleam.toml` file:

```toml
hinoto = { git = "https://github.com/Comamoca/hinoto" }
hinoto_cli = { path = "../hinoto/packages/cli" }
```

```sh
gleam deps download
# Set up the project for a runtime
gleam run -m hinoto/cli -- <runtime> init
```

| Runtime | Command | Generates | Then run |
|---|---|---|---|
| Cloudflare Workers | `workers init` | `wrangler.toml`, `src/index.js`, `src/<project>.gleam` | `wrangler dev` |
| Deno | `deno init` | `src/<project>.gleam` | `gleam run` |
| Bun | `bun init` | `src/<project>.gleam` | `gleam run` |
| Node.js | `node init` | `src/<project>.gleam` | `npm install @hono/node-server ws`, `gleam run` |
| Mist (Erlang) | `mist init` | `src/<project>.gleam` | `gleam run` |

Each command also updates `gleam.toml` when needed: it sets
`target = "javascript"` for the JavaScript runtimes and adds
`[javascript] runtime = "..."` for Deno, Bun and Node.js. Settings that
conflict with the runtime are never rewritten; the command prints what to
change instead. Missing Gleam dependencies are printed as a `gleam add`
command.

Existing files are only changed after confirmation; pass `--yes` to change
them without asking (for example in CI).

`compatibility_date` in `wrangler.toml` defaults to today (UTC). Use
`workers init --compatibility-date=YYYY-MM-DD` to pin another date.

### Cloudflare Workers bindings

`workers bindings` reads `wrangler.toml` and writes `src/bindings.gleam` with a
`Bindings` record, so bindings are read with dot access:

```sh
gleam run -m hinoto/cli -- workers bindings
```

```gleam
import bindings

let env = bindings.from_env(hinoto.context.env)
use value <- promise.await(kv.get_text(env.kv, "greeting"))
```

Re-run the command after changing `wrangler.toml`.

Run `gleam run -m hinoto/cli -- --help` to list all commands. The CLI runs on
both the Erlang and JavaScript targets.

> [!IMPORTANT]
> Gleam 1.19.0 or later is required. Older compilers generate invalid
> JavaScript for the `glint` dependency.

## ⛏️   Development

Run the commands below in `packages/cli`.

```sh
gleam check
gleam test
gleam test --target erlang
# Review changed snapshots of the generated files
gleam run -m birdie
```

The files `init` writes come from `templates/`. After changing one, run
`gleam dev` (or `./dev/embed-templates` from the repository root) to embed it
in `src/hinoto/cli/templates.gleam`, and commit both. The tests fail if they
differ.

Placeholders are written as `{{name}}`. `.gleam` templates must stay valid
Gleam for `gleam format`, so they use a plain name such as `runtime_module`.

## 📜 License

MIT

### 🧩 Modules

- [argv](https://hexdocs.pm/argv)
- [filepath](https://hexdocs.pm/filepath)
- [snag](https://hexdocs.pm/snag)
- [gleam_community_ansi](https://hexdocs.pm/gleam_community_ansi)
- [glint](https://hexdocs.pm/glint)
- [simplifile](https://hexdocs.pm/simplifile)
- [tom](https://hexdocs.pm/tom)
- [gleam_stdlib](https://hexdocs.pm/gleam_stdlib)

## 👏 Affected projects

- [Lustre Dev Tools](https://github.com/lustre-labs/dev-tools)
