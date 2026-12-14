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
import java.math.MathContext;
import java.util.List;
import spex.ProbeRecords;

// Retain the returned DTO, including reversed transactions, for the next correction.
final class InterestProbe implements AutoCloseable {
    private final ProbeRecords trace;
    private final Driver service = new Driver();
    private Driver.SavingsAccountData account;

    InterestProbe(String name, String product) throws IOException {
        account = new Driver.SavingsAccountData(product);
        trace = new ProbeRecords(name);
    }

    // A product whose receivable GL account is supplied as given, null included.
    InterestProbe(String name, String product, Long glAccountIdForInterestReceivable) throws IOException {
        account = new Driver.SavingsAccountData(product, glAccountIdForInterestReceivable);
        trace = new ProbeRecords(name);
    }

    void net(boolean negative) throws IOException {
        account.negative = negative;
        post("net", "{\"negative\":" + negative + "}");
    }

    void split(boolean earns, boolean owes) throws IOException {
        account.earns = earns;
        account.owes = owes;
        post("split", "{\"earns\":" + earns + ",\"owes\":" + owes + "}");
    }

    private void post(String event, String params) throws IOException {
        if (!event.equals(account.product)) throw new IllegalArgumentException("Product changed");
        // Each run is the scheduler job, which loads the account through its reader first.
        Driver.readAsJob(account);
        account = service.postInterest(MathContext.DECIMAL64, Driver.MARCH.withDayOfMonth(31), false, true, 1, null, false, account);
        trace.record(event, params, Driver.observe(account));
    }

    List<Integer> liveAmounts() {
        return account.rows.stream().filter(row -> row.kind != Driver.Kind.ACTIVITY && !row.reversed)
                .map(row -> row.kind == Driver.Kind.CREDIT ? row.amount.units() : -row.amount.units()).sorted().toList();
    }

    public void close() throws IOException {
        trace.close();
    }
}
