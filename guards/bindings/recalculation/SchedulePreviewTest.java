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

    private static List<LocalDate> preview(String name, int advances, int cutoff, int change) throws IOException {
        try (var trace = new ProbeRecords("SchedulePreviewTest." + name)) {
            var result = Fixture.rebuild(advances, cutoff, change, true);
            var periods = result.dto().schedule().getPeriods().stream().filter(p -> p.isRepaymentPeriod()).toList();
            var dates = periods.stream().skip(advances)
                    .map(p -> p.isRecalculatedInterestComponent() ? null : p.periodDueDate()).toList();
            String params = "{\"advances\":%d,\"cutoff\":%d,\"change\":%d}".formatted(advances, cutoff, change);
            trace.record("rebuild", params, result.effect(dates));
            return dates;
        }
    }

    public static void main(String[] args) throws IOException {
        var firstDueToday = preview("firstDueToday", 2, 1, 0);
        var single = preview("moveAfterRetainedJanuary", 1, 2, 1);
        var recurring = preview("recurringMoveAfterRetainedJanuary", 1, 2, 2);
        var january = LocalDate.of(2022, 1, 3);
        var february = january.plusMonths(1);
        var march = january.plusMonths(2);
        if (!firstDueToday.equals(List.of(january, february, march))
                || !single.equals(List.of(january, february.plusDays(1), march))
                || !recurring.equals(List.of(january, february.plusDays(1), march.plusDays(1)))) {
            throw new AssertionError("Unexpected previews: " + firstDueToday + ", " + single + ", " + recurring);
        }
    }
}
