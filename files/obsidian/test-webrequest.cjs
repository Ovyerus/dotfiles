const assert = require("node:assert/strict");
const { readFileSync } = require("node:fs");
const { test } = require("node:test");
const { runInNewContext } = require("node:vm");

const source = readFileSync(process.argv[2], "utf8");
const prefix = 'f.onBeforeRequest({urls:[yt+"*/*"]},';
const start = source.indexOf(prefix);
const end = source.indexOf("),f.onBeforeSendHeaders", start);
assert(
  start >= 0 && end > start,
  "Obsidian's request handler changed",
);
assert.equal(
  source.lastIndexOf(prefix),
  start,
  "Expected exactly one handler",
);
const handler = runInNewContext(
  `(${source.slice(start + prefix.length, end)})`,
  { he: "app://obsidian.md/" },
);

function frame(origin, topLevel = true) {
  const value = { origin };
  value.top = topLevel ? value : {};
  return value;
}

const trusted = "app://obsidian.md";
const foreign = "https://example.org";
const cases = [
  ["trusted renderer", { frame: frame(trusted) }, false],
  [
    "trusted initiator",
    { initiatorOrigin: trusted, frame: frame(trusted) },
    false,
  ],
  ["trusted worker without frame", { initiatorOrigin: trusted }, false],
  [
    "trusted worker with null frame",
    { initiatorOrigin: trusted, frame: null },
    false,
  ],
  ["foreign renderer", { frame: frame(foreign) }, true],
  ["foreign worker", { initiatorOrigin: foreign }, true],
  [
    "foreign initiator cannot borrow trusted frame",
    { initiatorOrigin: foreign, frame: frame(trusted) },
    true,
  ],
  ["unknown origin without frame", {}, true],
  ["unknown origin with null frame", { frame: null }, true],
  ["opaque worker without frame", { initiatorOrigin: "null" }, true],
  [
    "opaque worker with null frame",
    { initiatorOrigin: "null", frame: null },
    true,
  ],
  [
    "opaque top-level entry",
    { initiatorOrigin: "null", frame: frame("null") },
    false,
  ],
  ["opaque subframe", { frame: frame("null", false) }, true],
  [
    "opaque top-level foreign target",
    { frame: frame("null"), url: "app://foreign/index.html" },
    true,
  ],
  ["lookalike origin", { initiatorOrigin: "app://obsidian.md.evil" }, true],
  [
    "opaque top-level lookalike target",
    { frame: frame("null"), url: "app://obsidian.md.evil/index.html" },
    true,
  ],
  [
    "empty initiator cannot borrow trusted frame",
    { initiatorOrigin: "", frame: frame(trusted) },
    true,
  ],
  [
    "request origin takes precedence over frame metadata",
    { initiatorOrigin: trusted, frame: frame(foreign) },
    false,
  ],
];

for (const [name, details, cancel] of cases) {
  test(name, () => {
    let calls = 0;
    handler({ url: "app://obsidian.md/asset", ...details }, (decision) => {
      calls++;
      assert.equal(decision.cancel, cancel);
    });
    assert.equal(calls, 1, "Every request must complete exactly once");
  });
}
