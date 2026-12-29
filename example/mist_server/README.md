# Hinoto Mist Server Example

This is a sample HTTP server using Hinoto with the Mist runtime on Erlang.

## Features

- **Erlang/OTP**: Runs on the Erlang VM for high concurrency and reliability
- **Mist HTTP Server**: Fast and efficient HTTP server for Erlang
- **Routing**: Demonstrates simple routing with multiple endpoints
- **Synchronous Handlers**: Uses Erlang's synchronous model (no Promises needed)
- **WebSocket**: Echoes text messages

## Endpoints

- `GET /` - Home page
- `GET /greet/:name` - Greeting
- `GET /ws` - WebSocket echo
- Any other path - 404 Not Found

## Running the Server

```sh
# Install dependencies
gleam deps download

# Build and run
gleam run --target erlang

# Or build and run separately
gleam build --target erlang
gleam run --target erlang
```

The server will start on `http://localhost:3000` (default port).

## Testing

```sh
# Run tests
gleam test --target erlang

# Make requests
curl http://localhost:3000
curl http://localhost:3000/greet/lucy
```

## Code Structure

The server uses Hinoto's Mist runtime module (`hinoto/runtime/mist`):

- `app_handler()` turns a Hinoto handler into a Mist handler
- `app_upgrade_websocket()` upgrades a request to a WebSocket
- `start_server()` starts the HTTP server

Handlers have the same shape as on JavaScript, but return their result directly
instead of a `Promise`. Read the request body with `body.read_text`,
`body.read_bits` or `body.read_json`. To stream a large upload, get Mist's own
request with `to_mist_request`.
