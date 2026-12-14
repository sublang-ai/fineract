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

import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

export function start() {
  return fileURLToPath(new URL('../../../compiled/', import.meta.url));
}

function run(classes, ...args) {
  return JSON.parse(execFileSync('java', ['-cp', classes, 'Journal', ...args.map(String)], { encoding: 'utf8' }));
}

export const events = {
  close: (classes, { interest }) => run(classes, 'close', interest),
  reconcile: (classes, { split, stage }) => run(classes, 'reconcile', split, stage),
};

export function stop() {} // Each event already ended its JVM.
