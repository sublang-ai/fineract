/*
 * Licensed to the Apache Software Foundation (ASF) under one
 * or more contributor license agreements. See the NOTICE file
 * distributed with this work for additional information
 * regarding copyright ownership. The ASF licenses this file
 * to you under the Apache License, Version 2.0 (the
 * "License"); you may not use this file except in compliance
 * with the License. You may obtain a copy of the License at
 *
 * http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing,
 * software distributed under the License is distributed on an
 * "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
 * KIND, either express or implied. See the License for the
 * specific language governing permissions and limitations
 * under the License.
 */

// The module of the guard binding maker-checker-approval (review.md).
// Each sequence runs in a fresh JVM: the Java driver, built by the
// binding's command from the copy's own Fineract sources, holds the
// production classes, a fresh store and fresh users. One event is one line
// of JSON in, one line of JSON out with the effect the driver observed.
import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, '..', '..', '..');
const classes = join(root, 'build', 'guard-maker-checker', 'classes');
const java = process.env.JAVA_HOME ? join(process.env.JAVA_HOME, 'bin', 'java') : 'java';
const FIELDS = ['refused', 'dispatched', 'applied', 'state', 'checker'];

export function start() {
  const child = spawn(java, ['-Xshare:auto', '-XX:TieredStopAtLevel=1', '-cp', classes,
    'org.apache.fineract.guard.makerchecker.Driver'], { stdio: ['pipe', 'pipe', 'pipe'] });
  const lines = createInterface({ input: child.stdout });
  const waiting = [];
  const ready = [];
  let stderr = '';
  let ended = false;
  child.stderr.on('data', (d) => { stderr = (stderr + d).slice(-4000); });
  lines.on('line', (line) => (waiting.length ? waiting.shift().resolve(line) : ready.push(line)));
  child.on('close', (code) => {
    ended = true;
    for (const w of waiting.splice(0)) w.reject(new Error(`driver ended (${code}): ${stderr}`));
  });
  const next = () => new Promise((resolve, reject) => {
    if (ready.length) resolve(ready.shift());
    else if (ended) reject(new Error(`driver ended: ${stderr}`));
    else waiting.push({ resolve, reject });
  });
  return { child, next };
}

async function cause(state, event) {
  state.child.stdin.write(`${JSON.stringify(event)}\n`);
  const reply = JSON.parse(await state.next());
  if ('failure' in reply) throw new Error(`driver failure: ${reply.failure}`);
  const effect = {};
  for (const f of FIELDS) effect[f] = reply[f];
  return effect;
}

export const events = {
  submit: (state, { maker, superUser }) => cause(state, { event: 'submit', maker, superUser }),
  approve: (state, { approver, resend, taskChecker, superUser, sameMaker }) =>
    cause(state, { event: 'approve', approver, resend, taskChecker, superUser, sameMaker }),
};

export function stop(state) {
  if (state && state.child.exitCode === null) {
    state.child.stdin.end();
    state.child.kill('SIGKILL');
  }
}
