# AGENTS.md

Hinoto is a web framework written in Gleam. One API runs on Node.js, Deno, Bun, Cloudflare Workers (JavaScript target) and Mist (Erlang target).

`CLAUDE.md` is a symlink to this file, so edit `AGENTS.md` only.

## Commands

Tool versions come from the Nix `ci` shell. The repository root is a trellis workspace, not a Gleam package, so run `gleam` inside a package.

From `packages/hinoto`:

```sh
nix develop ../..#ci --command gleam format --check
nix develop ../..#ci --command gleam test --target erlang
nix develop ../..#ci --command gleam test --target javascript --runtime node  # also: deno, bun
```

From `packages/cli`:

```sh
nix develop ../..#ci --command gleam format --check src test
nix develop ../..#ci --command gleam test --target javascript
nix develop ../..#ci --command gleam test --target erlang
```

From `packages/hinoto_lustre`:

```sh
nix develop ../..#ci --command gleam format --check src test
nix develop ../..#ci --command gleam test --target erlang
nix develop ../..#ci --command gleam test --target javascript --runtime node  # also: deno, bun
```

To fix formatting, run `gleam format` without `--check`.

From the repository root:

```sh
nix develop .#ci --command trellis doctor
nix develop .#ci --command trellis run lint
```

## Before you finish

- Add or update tests for the behavior you change.
- `packages/hinoto` changed: run the format check and the tests on Erlang, Node.js, Deno and Bun. A pass on one of them does not cover the others.
- `packages/cli` changed: run its format check and its tests on both targets. CI runs only the JavaScript target.
- `packages/hinoto_lustre` changed: run its format check and its tests on Erlang, Node.js, Deno and Bun. Its Mist test opens a real TCP connection.
- Any Gleam source changed: run lint. It exits 0 even with warnings, so read the output and add no new ones.
- `hinoto/runtime/node` has no conversion tests because it needs npm packages. After you change it, run `npm ci` and `gleam run` in `example/node_server`, then request `http://localhost:3000/`.

## Conventions

- Handlers return a `Promise` on JavaScript and a plain value on Erlang. Split them with `@target(javascript)` and `@target(erlang)`, as `handle` does in `packages/hinoto/src/hinoto.gleam`.
- `@target` applies only to the next definition or import. Repeat it on each one.
- Runtime FFI lives in `runtime/ffi.<runtime>.mjs`. Other FFI lives in `<module>_ffi.mjs` or a `.erl` file.
- In JavaScript FFI, return Gleam values, not raw JavaScript ones:
  - HTTP method: use `parse_method(req.method.toUpperCase())`, never the string. A string breaks `case req.method`.
  - `List`: use `List.fromArray()`. `Option`: use `Some` or `None`, never `null` or `undefined`.
- More FFI rules are in `.coderabbit/rules/`. Read them before you edit FFI.

## Files that change together

- A fix in one `ffi.<runtime>.mjs` usually applies to the bun, deno, node and workers files. Check all four.
- A public API change also affects `README.md`, `example/*` and the code that `packages/cli` generates.
- Generated CLI code is covered by snapshots in `packages/cli/test/birdie_snapshots/`. Review the diff, then run `gleam run -m birdie accept` in `packages/cli`. Plain `gleam run -m birdie` is interactive.

## Traps

- `runtime/winterjs.gleam` is an empty placeholder. WinterJS is not supported.
- `packages/hinoto/TEST_DOCUMENTATION.md` is out of date. Trust the test files.

## Git

- Use Conventional Commits, for example `fix(mist): keep repeated headers`.
- CI runs on pull requests to `main` and `dev`.

## Boundaries

- Ask first: adding a dependency, publishing to Hex, running `wrangler deploy`.
- Never: hand-edit `manifest.toml` or `build/`, or commit secrets.
