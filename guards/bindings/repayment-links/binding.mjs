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

// The guard's module: causes each declared event on the project's own Java code, as the binding's
// command built it in the copy (harness/Build.java), and returns what that code did (harness/Harness.java).
import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..', '..');
const classes = join(root, 'build', 'repayment-links-guard', 'classes');
const java = process.env.JAVA_HOME ? join(process.env.JAVA_HOME, 'bin', 'java') : 'java';

let child = null;
let replies = null;
let waiting = [];

// One Java process serves every sequence; `start` gives it a fresh loan.
function harness() {
  if (child) return;
  child = spawn(java, ['-cp', classes, 'Harness'], { cwd: root, stdio: ['pipe', 'pipe', 'inherit'] });
  replies = createInterface({ input: child.stdout });
  replies.on('line', (line) => waiting.shift()?.resolve(line));
  child.on('error', (error) => {
    for (const w of waiting.splice(0)) w.reject(error);
    child = null;
  });
  child.on('exit', (code) => {
    for (const w of waiting.splice(0)) w.reject(new Error(`the harness ended with status ${code}`));
    child = null;
  });
  process.on('exit', () => child?.kill());
  idle();
}

function idle() {
  child?.unref();
  child?.stdout.unref();
  child?.stdin.unref?.();
}

function ask(command) {
  harness();
  child.ref();
  child.stdout.ref();
  return new Promise((resolve, reject) => {
    waiting.push({ resolve, reject });
    child.stdin.write(`${command}\n`);
  }).then((line) => {
    idle();
    const reply = JSON.parse(line);
    if (reply.error) throw new Error(`${command}: ${reply.error}`);
    return reply.ok;
  });
}

export async function start() {
  await ask('start');
  return {};
}

export const events = {
  async pay(_state, { amount, late }) {
    return ask(`pay ${amount} ${late}`);
  },
  async undo(_state, { which }) {
    return ask(`undo ${which}`);
  },
};

export function stop() {}
