import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { getPublicHealth } from "../../apps/web/src/lib/foundation.ts";

test("public health contract is minimal and contains no private fields", () => {
  assert.deepEqual(getPublicHealth(), { status: "ok", application: "Núcleo" });
});

test("workspace cannot be published as an npm package", () => {
  const root = JSON.parse(readFileSync(new URL("../../package.json", import.meta.url), "utf8"));
  assert.equal(root.private, true);
});
