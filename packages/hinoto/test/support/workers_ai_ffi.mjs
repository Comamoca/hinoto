import { Error as GleamError, List, Ok } from "../gleam.mjs";

function createAi(rejectWith) {
  const calls = [];
  return {
    calls,
    async run(model, inputs) {
      calls.push({ model, inputs });
      if (rejectWith !== null) {
        throw rejectWith;
      }
      if (
        inputs !== null &&
        typeof inputs === "object" &&
        inputs.stream === true
      ) {
        const body = JSON.stringify({ model, inputs });
        return new ReadableStream({
          start(controller) {
            controller.enqueue(new TextEncoder().encode(body));
            controller.close();
          },
        });
      }
      return { model, inputs };
    },
  };
}

export function fakeAi() {
  return createAi(null);
}

export function rejectingAi(message) {
  return createAi(new Error(message));
}

export function fakeEnv(name, binding) {
  return { [name]: binding };
}

export function aiCalls(ai) {
  return List.fromArray(
    ai.calls.map((call) =>
      JSON.stringify({ model: call.model, inputs: call.inputs }),
    ),
  );
}

export function errorMessage(callback) {
  try {
    callback();
    return "";
  } catch (error) {
    return String(error?.message ?? error);
  }
}

export async function settle(task) {
  try {
    await task();
    return new Ok(undefined);
  } catch (error) {
    return new GleamError(String(error?.message ?? error));
  }
}

export async function streamText(stream) {
  return await new Response(stream).text();
}
