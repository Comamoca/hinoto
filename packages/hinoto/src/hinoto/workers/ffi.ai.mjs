import { bindingFromEnv } from "./ffi.mjs";

export function fromEnv(env, name) {
  return bindingFromEnv(env, name);
}

export async function run(ai, model, inputsJson) {
  const inputs = JSON.parse(inputsJson);
  return await ai.run(model, inputs);
}

export async function runStream(ai, model, inputsJson) {
  const inputs = JSON.parse(inputsJson);
  if (inputs === null || typeof inputs !== "object" || Array.isArray(inputs)) {
    throw new TypeError(
      "Workers AI streaming inputs must be a JSON object",
    );
  }
  return await ai.run(model, { ...inputs, stream: true });
}
