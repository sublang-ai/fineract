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
import java.util.List;
import java.util.Map;
import org.apache.fineract.infrastructure.core.domain.FineractRequestContextHolder;
import org.apache.fineract.infrastructure.core.service.DateUtils;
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
        // At this revision the handler's transaction commits before the result is saved.
        var unreceipted = new Attempt.Effect(true, true, false);
        var refused = new Attempt.Effect(false, false, false);
        var committed = new Attempt.Effect(true, true, true);
        var replay = new Attempt.Effect(false, false, true);

        check(submit(Scope.original, 2), unreceipted);
        // The business write is committed. The retry must not run the handler again.
        check(retry(), refused);
        check(submit(Scope.south, 2), unreceipted);
        // Abandon the failed call. Its under-processing row now coexists with committed receipts.
        check(submit(Scope.update, 1), committed);
        check(retry(), replay);
        check(submit(Scope.group, 0), committed);
        check(submit(Scope.other, 0), committed);
        check(submit(Scope.south, 0), refused);
        check(submit(Scope.original, 0), refused);
        for (Scope scope : new Scope[]{Scope.update, Scope.group, Scope.other}) {
            check(submit(scope, 0), replay);
        }
        if (attempt.count("select count(*) from entries") != 5 || attempt.count("select count(*) from receipts") != 5) {
            throw new AssertionError("Expected one initial row and one durable write per scope");
        }
    }

    private void cleanupAfterRetry() throws Exception {
        var committed = new Attempt.Effect(true, true, true);
        var replay = new Attempt.Effect(false, false, true);
        check(submit(Scope.original, 0), committed);
        long old = attempt.row;
        check(submit(Scope.update, 2), new Attempt.Effect(true, true, false));
        long unfinished = attempt.row;
        Attempt.elapse(List.of(attempt));
        trace.record("elapse", "{}", "{}");
        check(submit(Scope.original, 0), replay);

        // The younger command lost its acknowledgement. Its internal retry must preserve the claim.
        check(submit(Scope.other, 1), committed);
        long recent = attempt.row;
        check(retry(), replay);
        attempt.purge();
        trace.record("purge", "{}", "{}");
        long writes = attempt.count("select count(*) from entries");
        long oldRemaining = attempt.count("select count(*) from receipts where id=" + old);
        long kept = attempt.count("select count(*) from receipts where id in (" + recent + "," + unfinished + ")");
        // Observe a replay even if cleanup released a young key early.
        check(submit(Scope.other, 0), replay);
        check(submit(Scope.update, 0), new Attempt.Effect(false, false, false));
        if (writes != 3 || oldRemaining != 0 || kept != 2) {
            throw new AssertionError("Cleanup must remove only the eligible processed record and preserve all three writes");
        }
        check(submit(Scope.original, 0), committed);
        check(submit(Scope.original, 0), replay);
        if (attempt.count("select count(*) from entries") != 4 || attempt.count("select count(*) from receipts") != 3) {
            throw new AssertionError("Expected one new business write and one new receipt after cleanup");
        }
    }

    @FunctionalInterface
    private interface Scenario {
        void run(RetryHistoryTest test) throws Exception;
    }

    private static void run(String name, Scenario scenario) throws Exception {
        DateUtils.reset();
        var root = Files.createTempDirectory(Path.of(".").toAbsolutePath(), "history-");
        var attempt = new Attempt(0, root.toString());
        try (var observer = attempt.observer; var trace = new ProbeRecords("RetryHistoryTest." + name)) {
            try {
                scenario.run(new RetryHistoryTest(attempt, trace));
            } finally {
                attempt.finish();
            }
        }
    }

    public static void main(String[] args) throws Exception {
        // Keep both histories observable on a faulty copy even if the first assertion fails.
        var failures = new AssertionError("Command retry history failed");
        try {
            run("retryWithoutRequestAttributes", RetryHistoryTest::retryWithoutRequestAttributes);
        } catch (Exception | AssertionError failure) {
            failures.addSuppressed(failure);
        }
        try {
            run("cleanupAfterRetry", RetryHistoryTest::cleanupAfterRetry);
        } catch (Exception | AssertionError failure) {
            failures.addSuppressed(failure);
        }
        if (failures.getSuppressed().length != 0) throw failures;
    }
}
