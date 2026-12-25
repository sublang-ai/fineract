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

import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';
import { once } from 'node:events';
import { fileURLToPath } from 'node:url';
import { delimiter } from 'node:path';

export function start() {
  const child = spawn('java', ['-classpath', '.' + delimiter + 'interest-libraries/*', 'Driver'], {
    cwd: fileURLToPath(new URL('../../../', import.meta.url)),
    stdio: ['pipe', 'pipe', 'inherit'],
  });
  const closed = once(child, 'close');
  const replies = createInterface({ input: child.stdout })[Symbol.asyncIterator]();
  return { child, closed, replies };
}

async function post({ child, replies }, action, { negative = false, earns = false, owes = false } = {}) {
  child.stdin.write([action, negative, earns, owes].join(' ') + '\n');
  const line = await replies.next();
  if (line.done) throw Error('No ledger returned');
  return JSON.parse(line.value);
}

export const events = {
  manual: state => post(state, 'manual'),
  monthly: state => post(state, 'monthly'),
  net: (state, params) => post(state, 'net', params),
  split: (state, params) => post(state, 'split', params),
  async jobRead(state) { await post(state, 'jobRead'); },
  postByHand: state => post(state, 'postByHand'),
  jobStore: state => post(state, 'jobStore'),
};

export async function stop(state) {
  if (!state) return;
  state.child.stdin.end();
  const [code] = await state.closed;
  if (code !== 0) throw Error('Ledger process exited with ' + code);
}
