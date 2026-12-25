#!/usr/bin/env bash
# Runs one task in the sandbox against a stand-in model and checks the result.
# Run inside the image: docker run --rm -v "$PWD/test:/test" --entrypoint /test/smoke.sh dassi-sandbox
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
export MOCK_MODEL_PORT="${MOCK_MODEL_PORT:-18080}" MOCK_MODEL_LOG="$work/model-calls.jsonl"
node "$here/mock-model.mjs" &
mock_pid=$!
trap 'kill "$mock_pid" 2>/dev/null || true' EXIT

export DASSI_MODEL_ENDPOINT="http://127.0.0.1:$MOCK_MODEL_PORT" DASSI_MODEL_API_KEY=smoke-key DASSI_MODEL=smoke-model
export DASSI_OUTPUT_DIR="$work/result" DASSI_WAIT=90s DASSI_START_URL="$DASSI_MODEL_ENDPOINT/"
dassi-sandbox "Confirm the invoice is saved." | tee "$work/run.json"

node -e '
const fs = require("fs");
const run = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
const calls = fs.readFileSync(process.argv[2], "utf8").trim().split("\n").map((line) => JSON.parse(line));
const check = (ok, message) => { if (!ok) { console.error("FAIL " + message); process.exit(1); } };
check(run.success && run.data.status === "completed", "the task did not complete");
check(JSON.stringify(run.data).includes("Invoice #1042 is saved."), "the answer is missing");
check(run.data.assets.some((asset) => asset.kind === "screenshot"), "the browser took no screenshot");
check(calls.length >= 2, "expected a tool turn and an answer turn");
check(calls.every((call) => call.authorization === "Bearer smoke-key" && call.model === "smoke-model"), "a model call did not carry the configured key and model");
console.log("PASS");
' "$work/run.json" "$MOCK_MODEL_LOG"
