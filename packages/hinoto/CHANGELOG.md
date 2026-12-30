# hinoto changelog

## Unreleased

### Breaking changes

- `workers.serve` now returns a function that takes `(req, env, ctx)` instead of `(req, ctx)`. Update the call in `src/index.js`. The compiler cannot detect the old call, because it is written in JavaScript:

  ```diff
  - return await handler(req, ctx);
  + return await handler(req, env, ctx);
  ```

- `workers.WorkersContext` is now a record with the fields `env` and `execution`. Type annotations stay the same. Code that passes `hinoto.context` to its own FFI as the Workers `ctx` object must pass `hinoto.context.execution` instead.

### Added

- `hinoto.context.env` gives access to the Workers `env` object, which holds bindings, variables and secrets.
