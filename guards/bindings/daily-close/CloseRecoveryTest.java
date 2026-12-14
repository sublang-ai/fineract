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

package worker;

import java.nio.file.Path;
import java.time.LocalDate;
import java.util.List;
import spex.ProbeRecords;

/** A second configured step fails after a write in the same chunk transaction. */
public final class CloseRecoveryTest {
    public static void main(String[] args) throws Exception {
        if (args.length == 0) {
            // Run owns process-wide latches and an in-memory database. Give each date a fresh worker pair.
            int october = runScenario("multiStepRecovery", "2026-10-07");
            int leapDay = runScenario("multiStepLeapDayRecovery", "2028-02-29");
            if (october != 0 || leapDay != 0) {
                throw new AssertionError("Worker exit codes for October and leap day were " + october + " and " + leapDay);
            }
            return;
        }
        var day = LocalDate.parse(args[1]);
        boolean fails = true, skip = true, reverse = true;
        try (var trace = new ProbeRecords("CloseRecoveryTest." + args[0])) {
            var effect = Run.closeDay(day, fails, skip, reverse, List.of("prepare", "daily"));
            var params = "{\"day\":\"%s\",\"fails\":%b,\"skip\":%b,\"reverse\":%b}".formatted(day, fails, skip, reverse);
            trace.record("closeDay", params, effect.json());
            if (!effect.completed() || !effect.worked() || !effect.advanced() || !effect.unlocked()) {
                throw new AssertionError(effect);
            }
            if (Run.db.queryForObject("select count(*) from work where id=2", Integer.class) != 0) {
                throw new AssertionError("Loan 2 retained a partial write from the failed transaction");
            }
        }
    }

    private static int runScenario(String name, String date) throws Exception {
        var java = Path.of(System.getProperty("java.home"), "bin", "java");
        return new ProcessBuilder(java.toString(), "-XX:TieredStopAtLevel=1", "-cp", System.getProperty("java.class.path"),
                CloseRecoveryTest.class.getName(), name, date).inheritIO().start().waitFor();
    }
}
