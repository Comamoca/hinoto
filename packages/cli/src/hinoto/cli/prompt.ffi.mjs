import { readSync, writeSync } from "node:fs";

const newline = 0x0a;
const carriageReturn = 0x0d;

/**
 * Reads one line from stdin after printing `message`.
 * Returns "" on EOF or when the user cancels.
 */
export function prompt(message) {
  // node:fs works on Node, Bun and Deno, and unlike Deno's global
  // prompt() it also reads from a non-interactive stdin.
  writeSync(1, message);
  const { line, eof } = readLine(0);
  // Without input the cursor would stay after the question.
  if (eof) writeSync(1, "\n");
  return line.trim();
}

// Collects raw bytes until a newline and decodes them once, so multi-byte
// UTF-8 characters are not split.
function readLine(fd) {
  const bytes = [];
  let eof = false;
  const buffer = Buffer.alloc(1);

  while (true) {
    let bytesRead;
    try {
      bytesRead = readSync(fd, buffer, 0, 1, null);
    } catch (error) {
      if (error.code === "EAGAIN") {
        // stdin is non-blocking (e.g. a pipe on some platforms); wait a bit
        // instead of spinning.
        Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 10);
        continue;
      }
      if (error.code === "EOF") {
        eof = true;
        break;
      }
      throw error;
    }
    if (bytesRead === 0) {
      eof = true;
      break;
    }

    const byte = buffer[0];
    if (byte === newline) break;
    if (byte !== carriageReturn) bytes.push(byte);
  }

  return { line: Buffer.from(bytes).toString("utf8"), eof };
}
