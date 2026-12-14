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
import org.apache.fineract.infrastructure.core.domain.ExternalId;
import spex.ProbeRecords;

/** Follow the domain calls of LoanAdjustmentServiceImpl.adjustExistingTransaction for a reversal. */
public final class AdjustmentReplayTest {

    private static void pay(Harness loan, ProbeRecords trace, int amount, boolean late) throws IOException {
        String params = "{\"amount\":%d,\"late\":%b}".formatted(amount, late);
        trace.record("pay", params, loan.pay(amount, late));
    }

    private static void adjust(String name, int laterAmount, boolean expectReplacement) throws IOException {
        var loan = new Harness();
        loan.start();
        try (var trace = new ProbeRecords("AdjustmentReplayTest." + name)) {
            pay(loan, trace, 2, false);
            pay(loan, trace, laterAmount, true);
            var first = loan.posted.getFirst();
            var later = loan.posted.getLast();
            var reversalId = new ExternalId("adjustment-1");
            String result = loan.undo(1, transaction -> {
                transaction.reverse(reversalId);
                transaction.manuallyAdjustedOrReversed();
            });
            trace.record("undo", "{\"which\":1}", result);

            if (!first.isReversed() || !reversalId.equals(first.getReversalExternalId())) {
                throw new AssertionError("Adjustment did not reverse the first payment under its reversal ID");
            }
            var live = loan.live();
            if (live.size() != 1 || later.isReversed() != expectReplacement || (live.getFirst() != later) != expectReplacement) {
                throw new AssertionError("Unexpected replay of the later payment");
            }
        }
    }

    public static void main(String[] args) throws IOException {
        adjust("moveLinksInPlace", 2, false);
        adjust("replaceOverpayment", 3, true);
    }
}
