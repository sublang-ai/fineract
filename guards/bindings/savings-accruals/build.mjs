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

// Build the binding in the copy, from the copy's own sources: the driver and every production source file it reaches,
// found through javac's -sourcepath over the copied module source roots and compiled unchanged with Lombok, against
// third-party jars only. Run from the copy's root. Jars come from the cache outside the copy, ~/.m2, or Maven Central,
// each checked against jars.sha256. SAVINGS_ACCRUALS_JARS names a folder holding them for offline use.
//
// javac runs annotation processors only on the files named on its command line, never on the ones it pulls in through
// -sourcepath. So the build names the files the previous round pulled in and compiles again, until a round pulls in no
// new file: then every production file was compiled with Lombok, from the copy.
import { spawnSync, execFile } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { basename, delimiter, join, resolve } from 'node:path';
import { promisify } from 'node:util';

const folder = 'guards/bindings/savings-accruals';
const work = 'build/spex-guard-savings-accruals';
// the module source roots the driver's closure reaches; each is listed under `files` in binding.yaml
const roots = ['fineract-core', 'fineract-savings', 'fineract-provider', 'fineract-accounting', 'fineract-charge', 'fineract-cob',
  'fineract-tax'].map(module => module + '/src/main/java');
const seeds = [folder + '/SavingsAccrualsDriver.java'];
const javac = process.env.JAVA_HOME ? join(process.env.JAVA_HOME, 'bin', 'javac') : 'javac';
const cache = join(process.env.XDG_CACHE_HOME || join(homedir(), '.cache'), 'fineract-guards', 'maven');
const download = promisify(execFile);

for (const root of roots) {
  if (!existsSync(root)) throw Error(`${root} is not in the copy: list it under files`);
}
rmSync(work, { recursive: true, force: true });
mkdirSync(join(work, 'deps'), { recursive: true });
if (!process.env.SAVINGS_ACCRUALS_JARS) mkdirSync(cache, { recursive: true });

async function materialize(line) {
  const [digest, artifact] = line.split(/\s+/);
  const file = basename(artifact);
  const verified = bytes => createHash('sha256').update(bytes).digest('hex') === digest;
  const cached = join(cache, digest + '-' + file);
  let bytes;
  if (process.env.SAVINGS_ACCRUALS_JARS) {
    bytes = readFileSync(join(process.env.SAVINGS_ACCRUALS_JARS, file));
  } else {
    for (const path of [cached, join(homedir(), '.m2/repository', artifact)]) {
      try {
        bytes = readFileSync(path);
        if (verified(bytes)) break;
      } catch (err) {
        if (err.code !== 'ENOENT') throw err;
      }
    }
    if (!bytes || !verified(bytes)) {
      const reply = await download('curl', ['-fsS', '--retry', '2', '--max-time', '120',
        'https://repo.maven.apache.org/maven2/' + artifact], { encoding: 'buffer', maxBuffer: 50_000_000 });
      bytes = reply.stdout;
      if (!verified(bytes)) throw Error('Download digest mismatch for ' + file);
      const pending = cached + '.' + process.pid + '.tmp';
      try {
        writeFileSync(pending, bytes, { flag: 'wx', mode: 0o600 });
        renameSync(pending, cached);
      } finally {
        rmSync(pending, { force: true });
      }
    }
  }
  if (!verified(bytes)) throw Error('Digest mismatch for ' + file);
  const dest = join(work, 'deps', file);
  writeFileSync(dest, bytes);
  return dest;
}

const lines = readFileSync(join(folder, 'jars.sha256'), 'utf8').split('\n').map(l => l.trim()).filter(l => l && !l.startsWith('#'));
const jars = [];
while (lines.length) jars.push(...await Promise.all(lines.splice(0, 6).map(materialize)));
const lombok = jars.find(jar => basename(jar).startsWith('lombok-'));
const classpath = jars.filter(jar => jar !== lombok);

const classes = join(work, 'classes');
const named = new Set(seeds.map(seed => resolve(seed)));
for (let round = 1; ; round++) {
  rmSync(classes, { recursive: true, force: true });
  mkdirSync(classes, { recursive: true });
  const run = spawnSync(javac, ['-J-Xmx2g', '-verbose', '-nowarn', '-encoding', 'UTF-8', '-Xmaxerrs', '100000', '-proc:full',
    '-processorpath', lombok, '-classpath', [lombok, ...classpath].join(delimiter), '-sourcepath', roots.map(r => resolve(r)).join(delimiter),
    '-implicit:class', '-d', classes, ...named], { encoding: 'utf8', maxBuffer: 1 << 30 });
  if (run.error) throw run.error;
  const output = run.stdout + run.stderr;
  const parsed = [...output.matchAll(/\[parsing started (Simple|Directory)FileObject\[(.*?)\]\]/g)]
    .map(m => resolve(m[1] === 'Simple' ? m[2] : m[2].replace(':', '/')));
  const pulled = parsed.filter(file => !named.has(file));
  if (pulled.length === 0) {
    if (run.status !== 0) {
      process.stderr.write(output.split('\n').filter(l => !l.startsWith('[')).join('\n') + '\n');
      throw Error(`javac failed on ${named.size} files`);
    }
    process.stderr.write(`savings-accruals: compiled ${named.size} files in ${round} rounds\n`);
    break;
  }
  if (round > 20) throw Error('the source closure did not settle');
  for (const file of pulled) named.add(file);
}

// Mockito's subclass mock maker: no agent attached to the driver's JVM
mkdirSync(join(classes, 'mockito-extensions'), { recursive: true });
writeFileSync(join(classes, 'mockito-extensions', 'org.mockito.plugins.MockMaker'), 'mock-maker-subclass\n');
writeFileSync(join(work, 'classpath.txt'), [resolve(classes), ...classpath.map(jar => resolve(jar))].join(delimiter) + '\n');
