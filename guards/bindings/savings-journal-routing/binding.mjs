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

// The module of the binding savings-journal-routing: it causes each movement on Fineract's savings accounting, as
// harness/Build.java compiled it in the copy, through harness/Driver.java, and returns what the booked journal entries
// did to each GL account. One Java process serves the run; `start` gives each sequence a fresh wiring in it.
import { spawn } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { createInterface } from 'node:readline';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..', '..');
const work = join(root, 'build', 'spex-guard-savings-journal-routing');
const java = process.env.JAVA_HOME ? join(process.env.JAVA_HOME, 'bin', 'java') : 'java';

let driver = null;

function open() {
  const child = spawn(java, ['-cp', readFileSync(join(work, 'classpath.txt'), 'utf8').trim(), 'Driver'], {
    cwd: root,
    stdio: ['pipe', 'pipe', 'inherit'],
  });
  const waiting = [];
  // the process and its output hold the run open only while a reply is awaited: between requests the run may end, and
  // the driver ends when its input closes
  const hold = (on) => {
    for (const handle of [child, child.stdin, child.stdout]) on ? handle.ref?.() : handle.unref?.();
  };
  const lines = createInterface({ input: child.stdout });
  lines.on('line', (line) => {
    waiting.shift()?.resolve(line);
    if (waiting.length === 0) hold(false);
  });
  child.on('exit', (code) => {
    for (const w of waiting.splice(0)) w.reject(new Error(`the driver ended with status ${code}`));
    driver = null;
  });
  const ask = (request) =>
    new Promise((resolve, reject) => {
      waiting.push({ resolve, reject });
      hold(true);
      child.stdin.write(`${request}\n`);
    });
  return { ask };
}

async function ask(request) {
  driver ??= open();
  const reply = await driver.ask(request);
  if (reply.startsWith('error ')) throw new Error(`the driver: ${reply.slice(6)}`);
  return reply;
}

export async function start() {
  await ask('start');
  return {};
}

async function book(event, { accrual, transfer = false, amount, overdrawn, settlement = false }) {
  return JSON.parse(await ask(`event ${event} ${accrual} ${transfer} ${amount} ${overdrawn} ${settlement}`));
}

export const events = {
  postInterest: (_state, params) => book('postInterest', params),
  chargeOverdraftInterest: (_state, params) => book('chargeOverdraftInterest', params),
  deposit: (_state, params) => book('deposit', params),
  withdraw: (_state, params) => book('withdraw', params),
};
