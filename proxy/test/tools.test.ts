import { readFileSync } from "node:fs";
import test from "node:test";
import assert from "node:assert/strict";
import { tools, validateArgs, dateInIndia } from "../src/tools.js";
const { good, bad, today } = JSON.parse(
  readFileSync("test/tool-cases.json", "utf8"),
);
test("the 105B tool definition identifies the target as the requested reduction", () => {
  const savings = tools.find(
    (tool) => tool.function.name === "propose_savings",
  )!;
  const parameters = savings.function.parameters;
  assert.match(
    JSON.stringify(parameters.properties?.targetPaise),
    /requested spending reduction in integer paise/i,
  );
});
test("canonical tool schemas and shared validation fixtures", () => {
  assert.deepEqual(
    tools.map((t) => t.function.name),
    Object.keys(good),
  );
  for (const tool of tools) {
    assert.equal(tool.function.parameters.additionalProperties, false);
    const name = tool.function.name;
    assert.deepEqual(
      validateArgs(name, JSON.stringify(good[name]), today),
      good[name],
    );
  }
  for (const { name, args } of bad)
    assert.throws(() => validateArgs(name, JSON.stringify(args), today), name);
  assert.equal(dateInIndia(Date.parse("2026-12-24T20:00:00Z")), today);
  const draft = good.propose_expenses;
  assert.throws(() =>
    validateArgs(
      "propose_expenses",
      JSON.stringify({ ...draft, items: Array(11).fill(draft.items[0]) }),
      today,
    ),
  );
});
