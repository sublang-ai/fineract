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

// The module of the binding savings-accruals: it causes each deposit, withdrawal and accrual run on one savings account
// through Fineract's own services, as build.mjs compiled them in the copy, by SavingsAccrualsDriver.java, and returns
// the live accruals it reads back after each call. One Java process serves the whole run; `start` makes it forget the
// previous sequence, and `open` gives the sequence a fresh account.
import { spawn } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { createInterface } from 'node:readline';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..', '..');
const work = join(root, 'build', 'spex-guard-savings-accruals');
const java = process.env.JAVA_HOME ? join(process.env.JAVA_HOME, 'bin', 'java') : 'java';

let driver = null;

function open() {
  const classpath = readFileSync(join(work, 'classpath.txt'), 'utf8').trim();
  const child = spawn(java, ['-XX:+UseSerialGC', '-cp', classpath, 'SavingsAccrualsDriver'], {
    cwd: root,
    stdio: ['pipe', 'pipe', 'inherit'],
  });
  const waiting = [];
  // the process and its pipes hold Node open only while a reply is awaited; the driver ends when its input closes
  const hold = (on) => {
    for (const handle of [child, child.stdin, child.stdout]) on ? handle.ref?.() : handle.unref?.();
  };
  hold(false);
  const lines = createInterface({ input: child.stdout });
  lines.on('line', (line) => {
    waiting.shift()?.resolve(line);
    if (waiting.length === 0) hold(false);
  });
  child.on('error', (err) => {
    for (const w of waiting.splice(0)) w.reject(err);
    driver = null;
  });
  child.on('exit', (code, signal) => {
    for (const w of waiting.splice(0)) w.reject(new Error(`the driver ended with status ${code ?? signal}`));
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
  if (reply.startsWith('error ')) throw new Error(`${request}: ${reply.slice(6)}`);
  return reply;
}

export async function start() {
  await ask('reset');
  return {};
}

async function observe(request) {
  return JSON.parse(await ask(request));
}

export const events = {
  open: async (_state, { average }) => {
    await ask(`open ${average}`);
  },
  deposit: (_state, { effective, units, restricted, nextDay }) =>
    observe(`deposit ${effective} ${units} ${restricted} ${nextDay}`),
  withdraw: (_state, { effective, units, restricted, nextDay }) =>
    observe(`withdraw ${effective} ${units} ${restricted} ${nextDay}`),
  accrue: (_state, { nextDay }) => observe(`accrue ${nextDay}`),
};
