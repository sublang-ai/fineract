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
import { mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, join } from 'node:path';
import { createInterface } from 'node:readline';

// Reuse the JVM only. The reset barrier joins outstanding calls and empties
// every database, including identity counters. No history lives in Node.
let worker;
function open() {
  const root = mkdtempSync(join(tmpdir(), 'receipts-'));
  const child = spawn('java', ['-cp', ['classes', 'deps/*'].join(delimiter), 'Attempt', root],
    { stdio: ['pipe', 'pipe', 'inherit'] });
  const output = createInterface({ input: child.stdout })[Symbol.asyncIterator]();
  child.unref();
  return async line => {
    child.stdout.ref();
    child.stdin.ref();
    try {
      child.stdin.write(line + '\n');
      const reply = await output.next();
      if (reply.done) throw Error('Java observer exited during ' + line);
      return reply.value;
    } finally {
      child.stdout.unref();
      child.stdin.unref();
    }
  };
}
export async function start() {
  worker ??= open();
  if (await worker('reset') !== 'ready') throw Error('Observer reset failed');
  return { run: async line => JSON.parse(await worker(line)) };
}
export const events = {
  submit: ({run}, {target, failure}) => run(target + ' ' + failure),
  retry: ({run}) => run('retry'),
  elapse: ({run}) => run('elapse'),
  purge: ({run}) => run('purge'),
};
