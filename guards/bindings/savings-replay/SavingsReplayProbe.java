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
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import spex.ProbeRecords;

final class SavingsReplayProbe extends Replay {
    private static SavingsAccountTransaction saved(SavingsAccountTransaction row, long id, int minute) {
        row.id = id;
        row.created = row.getTransactionDate().atTime(9, minute).atOffset(ZoneOffset.UTC);
        return row;
    }

    // Each view replays a fresh copy, with the same ordering and stale derived fields.
    static List<Integer> correctedRows(boolean pivot) throws IOException {
        var results = new ArrayList<Integer>();
        try (var trace = new ProbeRecords(pivot ? "correctedRowsFromPivot" : "correctedRowsFromZero")) {
            for (int view = 1; view <= 7; view++) {
                var account = new SavingsAccount();
                // Creation time puts 13 before 11. Only the ID orders 11 before 12.
                var first = saved(SavingsAccountTransaction.deposit(account, null, null, DAY, units(60), null), 13, 0);
                var second = saved(SavingsAccountTransaction.deposit(account, null, null, DAY, units(45), null), 11, 1);
                var debit = saved(SavingsAccountTransaction.withdrawal(account, null, null, DAY, units(30), null), 12, 1);
                var oldFee = saved(fee(account, 3, 15), 14, 0);
                var hold = saved(SavingsAccountTransaction.holdAmount(account, null, null, DAY.plusDays(5), units(10), false), 15, 0);
                account.holdAmount(hold.getAmount());

                // The saved hold and summary still reflect the original fee of 15.
                hold.setRunningBalance(units(pivot ? 70 : 60));
                account.summary.accountBalance = hold.getRunningBalance();
                oldFee.reverse();
                var reversal = saved(SavingsAccountTransaction.reversal(oldFee), 16, 1);
                var replacement = saved(fee(account, 4, 10), 17, 0);
                var rows = pivot ? account.savingsAccountTransactions : account.transactions;
                rows.addAll(List.of(hold, replacement, reversal, oldFee, debit, second, first));

                int balance = replay(account, List.of(first, second, debit, replacement, hold), pivot, view);
                trace.record("replay", "{\"pivot\":" + pivot + ",\"extra\":true,\"fee\":2,\"corrected\":true,\"view\":" + view + "}",
                        "{\"balance\":" + balance + "}");
                results.add(balance);
            }
        }
        return results;
    }
}
