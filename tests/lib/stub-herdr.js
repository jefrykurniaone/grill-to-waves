// Stand-in for the herdr runtimes' CLIs: hc (herdr-core), herdr (the herdr TUI) and herdr-app.
//
//   node stub-herdr.js NAME [arguments]
//
// The runners put one wrapper per name on PATH, each running this script with its own name. Every
// call appends one line, the name and its arguments joined by spaces, to the file G2W_STUB_LOG
// names, as tests/lib/stub-cli.js does, so a case reads back exactly what a script ran.
//
// Each call is answered from the fixture file G2W_STUB_FIXTURE names, a JSON object written by the
// case:
//
//   {"calls": [
//     {"program": "hc", "args": ["get", "t5", "--json"], "stdout": {"address": "t5"}},
//     {"program": "hc", "argsPrefix": ["read", "t5"], "stdout": "screen text"},
//     {"program": "hc", "args": ["get", "t6", "--json"],
//      "stderr": {"error": {"kind": "not_found"}}, "exit": 3},
//     {"program": "hc", "args": ["get", "t7", "--json"],
//      "replies": [{"stdout": {"turn": 1}}, {"stdout": {"turn": 2}}]}
//   ]}
//
// The first entry whose `program` equals NAME and whose `args` equal the arguments exactly, or
// whose `argsPrefix` starts them, answers. `stdout` and `stderr` are printed as they are when they
// are strings, and as one line of JSON when they are anything else; a newline is added where the
// text does not end with one. `exit` is the exit code, 0 when absent. An entry with `replies`
// answers its first matching call with the first reply, its second with the second, and every
// later call with the last; the count of calls each entry has answered is kept in the file
// G2W_STUB_STATE names, or beside the fixture as <fixture>.state. A call no entry matches prints
// `stub-herdr: no fixture entry for <call>` on stderr and exits 97.
'use strict';

const fs = require('fs');

const UNMATCHED_EXIT = 97;
const [name, ...args] = process.argv.slice(2);
const call = [name, ...args].join(' ');
fs.appendFileSync(process.env.G2W_STUB_LOG, call + '\n');

const fixturePath = process.env.G2W_STUB_FIXTURE;
const statePath = process.env.G2W_STUB_STATE || `${fixturePath}.state`;

function readJson(path, fallback) {
  if (!fs.existsSync(path)) return fallback;
  return JSON.parse(fs.readFileSync(path, 'utf8'));
}

function startsWith(words, prefix) {
  return prefix.length <= words.length && prefix.every((word, i) => word === words[i]);
}

function matches(entry) {
  if (entry.program !== name) return false;
  if (Array.isArray(entry.args)) return entry.args.length === args.length && startsWith(args, entry.args);
  return Array.isArray(entry.argsPrefix) && startsWith(args, entry.argsPrefix);
}

function replyOf(entry, index) {
  if (!Array.isArray(entry.replies)) return entry;
  const state = readJson(statePath, {});
  const seen = state[index] || 0;
  state[index] = seen + 1;
  fs.writeFileSync(statePath, JSON.stringify(state));
  return entry.replies[Math.min(seen, entry.replies.length - 1)];
}

function print(stream, value) {
  if (value === undefined || value === '') return;
  const text = typeof value === 'string' ? value : JSON.stringify(value);
  stream.write(text.endsWith('\n') ? text : text + '\n');
}

const entries = readJson(fixturePath, { calls: [] }).calls || [];
const index = entries.findIndex(matches);
if (index < 0) {
  process.stderr.write(`stub-herdr: no fixture entry for ${call}\n`);
  process.exitCode = UNMATCHED_EXIT;
} else {
  const reply = replyOf(entries[index], index);
  print(process.stdout, reply.stdout);
  print(process.stderr, reply.stderr);
  process.exitCode = reply.exit || 0;
}
