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

import com.google.gson.Gson;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Map;
import org.apache.fineract.infrastructure.core.domain.FineractRequestContextHolder;
import spex.ProbeRecords;

/** A standalone caller without request attributes. All five scopes share one receipt table. */
public final class RetryHistoryTest {
    private enum Scope {
        original("north", "CREATE", "CLIENT", "one"),
        south("south", "CREATE", "CLIENT", "one"),
        update("north", "UPDATE", "CLIENT", "one"),
        group("north", "CREATE", "GROUP", "one"),
        other("north", "CREATE", "CLIENT", "two");

        final String tenant, action, entity, key;

        Scope(String tenant, String action, String entity, String key) {
            this.tenant = tenant;
            this.action = action;
            this.entity = entity;
            this.key = key;
        }
    }

    private final Gson json = new Gson();
    private final Attempt attempt;
    private final ProbeRecords trace;

    private RetryHistoryTest(Attempt attempt, ProbeRecords trace) {
        this.attempt = attempt;
        this.trace = trace;
    }

    private Attempt.Effect submit(Scope scope, int failure) throws Exception {
        // Outside a web or batch request, FineractRequestContextHolder drops writes and reads return null.
        var context = new FineractRequestContextHolder() {
            @Override public void setAttribute(String name, Object value) {}
        };
        attempt.submit(scope.tenant, scope.action, scope.entity, scope.key, failure, context);
        var effect = attempt.result();
        trace.record("submit", json.toJson(Map.of("target", scope.name(), "failure", failure)), json.toJson(effect));
        return effect;
    }

    private Attempt.Effect retry() throws Exception {
        attempt.retry();
        var effect = attempt.result();
        trace.record("retry", "{}", json.toJson(effect));
        return effect;
    }

    private static void check(Attempt.Effect actual, Attempt.Effect expected) {
        if (!expected.equals(actual)) throw new AssertionError("Expected " + expected + ", saw " + actual);
    }

    private void retryWithoutRequestAttributes() throws Exception {
        var rolledBack = new Attempt.Effect(true, false, false);
        var committed = new Attempt.Effect(true, true, true);
        var replay = new Attempt.Effect(false, false, true);

        check(submit(Scope.original, 2), rolledBack);
        check(retry(), committed);
        check(submit(Scope.south, 2), rolledBack);
        // Abandon the failed call. Its under-processing row now coexists with committed receipts.
        check(submit(Scope.update, 1), committed);
        check(retry(), replay);
        check(submit(Scope.group, 0), committed);
        check(submit(Scope.other, 0), committed);
        check(submit(Scope.south, 0), new Attempt.Effect(false, false, false));
        for (Scope scope : new Scope[]{Scope.original, Scope.update, Scope.group, Scope.other}) {
            check(submit(scope, 0), replay);
        }
        if (attempt.count("select count(*) from entries") != 4 || attempt.count("select count(*) from receipts") != 5) {
            throw new AssertionError("Expected one initial row per scope and four durable writes");
        }
    }

    public static void main(String[] args) throws Exception {
        var root = Files.createTempDirectory(Path.of(".").toAbsolutePath(), "history-");
        var attempt = new Attempt(0, root.toString());
        try (var observer = attempt.observer; var trace = new ProbeRecords("RetryHistoryTest.retryWithoutRequestAttributes")) {
            try {
                new RetryHistoryTest(attempt, trace).retryWithoutRequestAttributes();
            } finally {
                attempt.finish();
            }
        }
    }
}
