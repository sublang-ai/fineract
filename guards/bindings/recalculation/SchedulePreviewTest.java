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

import java.io.IOException;
import java.time.LocalDate;
import java.util.List;
import spex.ProbeRecords;

/** The preview reads the periods of the returned schedule. Approval reads its installments. */
public final class SchedulePreviewTest {

    private record Preview(List<LocalDate> periods, List<LocalDate> installments) {
        boolean agreesWith(List<LocalDate> expected) {
            return periods.equals(expected) && periods.equals(installments);
        }
    }

    private static Preview preview(String name, int advances, int cutoff, int change) throws IOException {
        try (var trace = new ProbeRecords("SchedulePreviewTest." + name)) {
            var result = Fixture.rebuild(advances, cutoff, change, true);
            String params = "{\"advances\":%d,\"cutoff\":%d,\"change\":%d}".formatted(advances, cutoff, change);
            if (result.dto() == null) {
                // The generator refused the rebuild: there is no preview to read.
                trace.record("rebuild", params, result.effect(List.of()));
                return new Preview(List.of(), List.of());
            }
            var periods = result.dto().schedule().getPeriods().stream().filter(p -> p.isRepaymentPeriod()).toList();
            // Only skip periods corresponding to the original advances that Fixture checked by identity.
            for (int i = 0; i < advances; i++) {
                var advance = result.dto().rows().get(i);
                if (i >= periods.size() || !periods.get(i).isRecalculatedInterestComponent()
                        || !advance.getDueDate().equals(periods.get(i).periodDueDate())) {
                    throw new AssertionError("Missing or misplaced preview advance for " + advance.getDueDate());
                }
            }
            var dates = periods.stream().skip(advances)
                    .map(p -> p.isRecalculatedInterestComponent() ? null : p.periodDueDate()).toList();
            trace.record("rebuild", params, result.effect(dates));
            return new Preview(dates, result.installmentDates());
        }
    }

    public static void main(String[] args) throws IOException {
        var firstDueToday = preview("firstDueToday", 2, 1, 0);
        var single = preview("moveAfterRetainedJanuary", 1, 2, 1);
        var recurring = preview("recurringMoveAfterRetainedJanuary", 1, 2, 2);
        var january = LocalDate.of(2022, 1, 3);
        var february = january.plusMonths(1);
        var march = january.plusMonths(2);
        if (!firstDueToday.agreesWith(List.of(january, february, march))
                || !single.agreesWith(List.of(january, february.plusDays(1), march))
                || !recurring.agreesWith(List.of(january, february.plusDays(1), march.plusDays(1)))) {
            throw new AssertionError("Unexpected previews: " + firstDueToday + ", " + single + ", " + recurring);
        }
    }
}
