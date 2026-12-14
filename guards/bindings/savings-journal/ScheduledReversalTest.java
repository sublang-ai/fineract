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
import java.util.List;
import spex.ProbeRecords;

/** Corrections to zero have an old movement to reverse and no new posting to insert. */
final class ScheduledReversalTest extends ScheduledJournal {

    private boolean check(boolean split, int stage, boolean changedAllocation) throws IOException {
        String test = changedAllocation ? "scheduledReversedTransientCopy"
                : (stage == 2 ? "scheduledCorrection" : "scheduledRerun") + (split ? "Split" : "Regular");
        try (var trace = new ProbeRecords(test)) {
            var account = new SavingsAccount();
            account.addInterest(split ? 5 : 0);
            transactions.saveAndFlush(account);
            var credit = account.interest;
            seedCredit(credit.id, split, false);
            var posting = new SavingsAccountTransactionData(credit);
            if (stage == 3) {
                seedCredit(credit.id, split, true);
                posting.reverse();
            }
            var snapshot = new SavingsAccountData(posting);
            var delta = new Delta();
            if (stage == 2) posting.reverse();
            if (changedAllocation) {
                // Balance replay removes the overdraft allocation. The period then earns zero, so
                // the engine reverses this revised 7 before the writer has ever seen it.
                var copy = new SavingsAccountTransactionData(posting.getAmount());
                copy.reverse();
                snapshot.setUpdatedTransactions(List.of(posting, copy));
            }
            post(snapshot);
            delta.observe();

            int regular = delta.pairs(credit, OLD_SAVINGS, OLD_EXPENSE, 7);
            int debt = delta.pairs(credit, OLD_OVERDRAFT, OLD_EXPENSE, 5);
            int remainder = delta.pairs(credit, OLD_SAVINGS, OLD_EXPENSE, 2);
            trace.record("reconcile", "{\"split\":" + split + ",\"stage\":" + stage + "}",
                    "{\"regular\":%d,\"debt\":%d,\"remainder\":%d,\"other\":%b}".formatted(regular, debt, remainder, delta.other()));
            return regular == (stage == 2 && !split ? 1 : 0) && debt == (stage == 2 && split ? 1 : 0)
                    && remainder == debt && !delta.other();
        }
    }

    public static void main(String[] args) {
        boolean ok = true;
        try {
            for (int stage : List.of(2, 3)) {
                for (boolean split : List.of(false, true)) ok &= new ScheduledReversalTest().check(split, stage, false);
            }
            ok &= new ScheduledReversalTest().check(true, 2, true);
        } catch (IOException e) {
            throw new java.io.UncheckedIOException(e);
        }
        InterestReversalTest.main(args);
        if (!ok) throw new AssertionError("Incorrect scheduled interest reversal");
    }
}
