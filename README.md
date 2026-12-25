# Dassi sandbox

[Dassi](https://dassi.ai) is a browser agent: you give it a task in plain words and it works in a real Chromium tab until the task is done. This repository runs it headless in a container, on your own model, with no Dassi account.

```sh
docker build -t dassi-sandbox https://github.com/omnify-labs/dassi-sandbox.git

docker run --rm \
  -e DASSI_MODEL_ENDPOINT=https://your-model-host/v1 \
  -e DASSI_MODEL_API_KEY=your-key \
  -e DASSI_MODEL=your-model-name \
  dassi-sandbox "Open https://news.ycombinator.com and list the five top story titles"
```

The container prints the task's result as JSON (`status`, `answer`, the conversation, and the screenshots and files it produced) and exits.

## What is in the image

| Part | Source | Licence |
|---|---|---|
| Chromium | Debian's `chromium` package | BSD and others |
| `dassi` command line tool | [`@dassi_ai/cli`](https://www.npmjs.com/package/@dassi_ai/cli) on npm | MIT |
| Dassi standalone build (the browser extension) | [this repository's releases](https://github.com/omnify-labs/dassi-sandbox/releases) | Free to use, not open source: [DASSI-STANDALONE-LICENSE](DASSI-STANDALONE-LICENSE) |
| `bin/dassi-sandbox`, the Dockerfile, the tests | this repository | [MIT](LICENSE) |

The standalone build is the same agent as the [Chrome Web Store extension](https://chromewebstore.google.com/detail/dassi-ai-browser-agent-fo/bjcngahpcjeililljmfegmlanlpgibdi), built for running unattended:

- **No account.** It never asks for a sign-in, and there is nothing to pay Dassi.
- **Your model.** It calls the OpenAI-compatible chat completions API you point it at, with your key, and nothing else.
- **No requests to Dassi.** It has no analytics, and a rule in its manifest blocks every request the extension itself could make to `dassi.ai`. Dassi's release pipeline runs a task behind a proxy that records every host, and fails the release if a Dassi host appears. You can do the same: start the container with `CHROME_FLAGS=--proxy-server=...`.

The files are the compiled extension. The source is not published.

## Settings

| Variable | |
|---|---|
| `DASSI_MODEL_ENDPOINT` | Base URL of an OpenAI-compatible API. Required. |
| `DASSI_MODEL_API_KEY` | The key for it. Required. |
| `DASSI_MODEL` | The model name to send. Required. |
| `DASSI_MODEL_CONTEXT_WINDOW` | The model's context window in tokens. Without it a long task is never shortened to fit. |
| `DASSI_MODEL_MAX_TOKENS` | Most tokens in one reply. Default 4096. |
| `DASSI_START_URL` | The page the browser opens on. Default `about:blank`. |
| `DASSI_WAIT` | How long a task may take, such as `90s` or `10m`. Default `10m`. |
| `DASSI_OUTPUT_DIR` | Where the task report is written. Default `./result`. |
| `CHROME_FLAGS` | Extra Chromium flags. |

The report folder holds `report.html`, `result.json`, `screenshots/` and `files/`. Mount it to keep it: `-v "$PWD/result:/home/dassi/result"`. The container runs as user 1000, so the folder you mount must be writable by that user.

## Several tasks in one browser

Start the container without a task and it keeps the browser up. Then use the `dassi` tool inside it:

```sh
docker run -d --name dassi -e DASSI_MODEL_ENDPOINT=... -e DASSI_MODEL_API_KEY=... -e DASSI_MODEL=... dassi-sandbox

docker exec dassi dassi list-tabs --all                      # find a tab ID
docker exec dassi dassi run "..." --tab <tab-id> --wait 10m --json --output-dir result
docker exec dassi dassi run "..." --task <task-id> --wait 10m --json   # continue that conversation
docker exec dassi dassi stop <task-id>
```

To change the model between tasks:

```sh
docker exec dassi dassi raw '{"action":"standalone_configure","endpoint":"https://your-model-host/v1","apiKey":"your-key","model":"another-model"}'
```

`docker exec dassi dassi --help` lists the rest.

## Pinning a version

Every release here is one archive, `dassi-standalone-v<version>.tgz`, with its sha256 in the release notes. `release.json` beside it names the `@dassi_ai/cli` version it was built with; use that CLI version, because the two must speak the same protocol.

The Dockerfile pins all three as build arguments and checks the digest. `main` always points at the newest release that ran a task in this container: Dassi's release pipeline hands each new version to the [release workflow](.github/workflows/release.yml), which tests the archive before publishing it. A published release is never replaced.

To install it somewhere else, download the archive from a release, check its sha256, and unpack it. Do not copy the archive to another download location: its licence does not allow redistribution.

## Without Docker

You need Chromium 148 or later, Node 20.11 or later, the CLI (`npm install -g @dassi_ai/cli@<version>`) and an archive unpacked into a folder the browser's user can write to: Chromium writes an index of the build's block rule there when it loads the build, and refuses to load it otherwise. Then:

```sh
DASSI_EXTENSION_DIR=/path/to/unpacked/archive CHROME_BIN=/path/to/chromium \
DASSI_MODEL_ENDPOINT=... DASSI_MODEL_API_KEY=... DASSI_MODEL=... \
bin/dassi-sandbox "your task"
```

Use Chromium or Chrome for Testing. Google Chrome ignores `--load-extension`, which is how the build is loaded.

## Limits

- One browser per container, headless, started with `--no-sandbox` because most containers cannot run Chromium's own sandbox. Treat the container as the boundary.
- A PDF opened in a tab is shown by Chromium's own viewer, which screenshots cannot see. The store extension uses a viewer hosted by Dassi; this build does not load it.
- Anything that needs Dassi's servers does not work in this build, such as the Dassi-provided model and the Telegram, WhatsApp and web app connections. MCP servers are among them: their list is kept in a Dassi account, so here it is empty.
- The test in this repository uses a stand-in model. It shows that the build, the browser and the CLI work together; how well a task goes depends on the model you choose.

## Testing a change here

```sh
docker build -t dassi-sandbox .
docker run --rm -v "$PWD/test:/test:ro" --entrypoint /test/smoke.sh dassi-sandbox
```

## Licence

The files in this repository are MIT licensed. The Dassi standalone build they download is free to use, including commercially, under [DASSI-STANDALONE-LICENSE](DASSI-STANDALONE-LICENSE); it may not be redistributed or modified.
