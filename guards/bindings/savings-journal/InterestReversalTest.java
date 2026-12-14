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
import java.math.BigDecimal;
import java.util.Set;
import spex.ProbeRecords;

/** A prior reversal is a different movement, even when the two share an account and posting day. */
final class InterestReversalTest extends Journal {

    private boolean reverseAfterDepositCancellation(boolean split, ProbeRecords records) throws IOException {
        var account = new SavingsAccount();
        var deposit = new SavingsAccountTransaction(SavingsAccountTransactionEnumData.DEPOSIT, BigDecimal.TEN, 0);
        deposit.reversed = true;
        account.transactions.add(deposit);
        account.addInterest(split ? 5 : 0);
        transactions.saveAndFlush(account);
        var credit = account.interest;
        seed(deposit.id, 1, 2, 10);
        seed(deposit.id, 2, 1, 10);
        seedCredit(credit.id, split, false);

        var existing = Set.copyOf(account.findExistingTransactionIds());
        var reversed = Set.copyOf(account.findExistingReversedTransactionIds());
        var delta = new Delta();
        credit.reversed = true;
        writer.createJournalEntriesForSavings(account.deriveAccountingBridgeData(USD, existing, reversed, false, false));
        delta.observe();

        int regular = delta.pairs(credit, OLD_SAVINGS, OLD_EXPENSE, 7);
        int debt = delta.pairs(credit, OLD_OVERDRAFT, OLD_EXPENSE, 5);
        int remainder = delta.pairs(credit, OLD_SAVINGS, OLD_EXPENSE, 2);
        records.record("reconcile", "{\"split\":" + split + ",\"stage\":2}",
                "{\"regular\":%d,\"debt\":%d,\"remainder\":%d,\"other\":%b}".formatted(regular, debt, remainder, delta.other()));
        return regular == (split ? 0 : 1) && debt == (split ? 1 : 0) && remainder == debt && !delta.other();
    }

    private static boolean check(boolean split) throws IOException {
        try (var records = new ProbeRecords(split ? "reverseSplitAfterDepositCancellation" : "reverseAfterDepositCancellation")) {
            return new InterestReversalTest().reverseAfterDepositCancellation(split, records);
        }
    }

    public static void main(String[] args) {
        try {
            boolean regular = check(false);
            boolean split = check(true);
            if (!regular || !split) throw new AssertionError("Incorrect interest reversal after deposit cancellation");
        } catch (IOException e) {
            throw new java.io.UncheckedIOException(e);
        }
    }
}
