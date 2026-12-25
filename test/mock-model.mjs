// A stand-in for an OpenAI-compatible model, for the smoke test.
// GET serves a page for the browser to look at. The first POST asks for a
// screenshot of the task's tab; later ones answer. Every request's key and
// model are appended to the file named by MOCK_MODEL_LOG.
import { appendFileSync } from 'node:fs';
import { createServer } from 'node:http';

const ANSWER = 'Invoice #1042 is saved.';
let calls = 0;

createServer(async (request, response) => {
  if (request.method === 'GET') {
    response.writeHead(200, { 'Content-Type': 'text/html' });
    response.end('<!doctype html><title>Invoice fixture</title><h1>Invoice #1042</h1><p>Saved</p>');
    return;
  }
  let raw = '';
  for await (const chunk of request) raw += chunk;
  const body = JSON.parse(raw);
  calls += 1;
  appendFileSync(
    process.env.MOCK_MODEL_LOG,
    `${JSON.stringify({ authorization: request.headers.authorization, model: body.model })}\n`,
  );
  response.writeHead(200, { 'Content-Type': 'text/event-stream' });
  const send = (delta, finish_reason = null) =>
    response.write(
      `data: ${JSON.stringify({ id: `mock-${calls}`, object: 'chat.completion.chunk', created: 0, model: body.model, choices: [{ index: 0, delta, finish_reason }] })}\n\n`,
    );
  send({ role: 'assistant', content: '' });
  const tabId = Number(/Anchor tab ID: (\d+)/.exec(raw)?.[1]);
  if (calls === 1 && tabId) {
    send({
      tool_calls: [
        {
          index: 0,
          id: 'capture',
          type: 'function',
          function: {
            name: 'browser_screenshot',
            arguments: JSON.stringify({ tabId, ifChanged: null, threshold: null }),
          },
        },
      ],
    });
    send({}, 'tool_calls');
  } else {
    send({ content: ANSWER });
    send({}, 'stop');
  }
  response.end('data: [DONE]\n\n');
}).listen(Number(process.env.MOCK_MODEL_PORT), '127.0.0.1');
