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
package spex;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;

/** One fresh test instance per sequence. Only the guard test process loads this helper. */
public final class ProbeRecords implements AutoCloseable {

    private static final String DIRECTORY = System.getenv("SPEX_RECORDS");
    private static final Path FILE = DIRECTORY == null || DIRECTORY.isEmpty() ? null
            : Path.of(DIRECTORY, ProcessHandle.current().pid() + ".jsonl");
    private static long sequences;

    private final long sequence;
    private int next;
    private boolean closed;

    public ProbeRecords(String test) throws IOException {
        synchronized (ProbeRecords.class) {
            sequence = ++sequences;
            append("start", ",\"test\":" + quote(test));
        }
    }

    /** The test supplies the event's observed JSON objects, including any refusal. */
    public void record(String event, String params, String effect) throws IOException {
        synchronized (ProbeRecords.class) {
            append("record", ",\"event\":" + quote(event) + ",\"params\":" + params + ",\"effect\":" + effect);
        }
    }

    @Override
    public void close() throws IOException {
        synchronized (ProbeRecords.class) {
            if (FILE != null && next == 1) {
                throw new IllegalStateException("No observed events for sequence " + sequence);
            }
            append("end", "");
            closed = true;
        }
    }

    private void append(String kind, String fields) throws IOException {
        if (FILE == null) {
            return;
        }
        if (closed) {
            throw new IllegalStateException("Sequence " + sequence + " is closed");
        }
        String line = "{\"spex\":\"" + kind + "\",\"seq\":\"" + sequence + "\",\"n\":" + next + fields + "}\n";
        Files.writeString(FILE, line, StandardOpenOption.CREATE, StandardOpenOption.APPEND);
        next++;
    }

    private static String quote(String name) {
        if (name.isBlank() || name.chars().anyMatch(ch -> ch < 32)) {
            throw new IllegalArgumentException("A test or event needs a single-line name");
        }
        return "\"" + name.replace("\\", "\\\\").replace("\"", "\\\"") + "\"";
    }
}
