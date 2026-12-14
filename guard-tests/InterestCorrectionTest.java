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

class InterestCorrectionTest {
    static List<Integer> restoreNetDebit() throws IOException {
        try (var ledger = new InterestProbe("restoreNetDebit", "net")) {
            ledger.net(true);
            ledger.net(false);
            ledger.net(true);
            ledger.net(true);
            return ledger.liveAmounts();
        }
    }

    static List<Integer> restoreSplitAfterZero() throws IOException {
        try (var ledger = new InterestProbe("restoreSplitAfterZero", "split")) {
            ledger.split(true, true);
            ledger.split(false, false);
            ledger.split(true, true);
            ledger.split(true, true);
            return ledger.liveAmounts();
        }
    }

    // An overdraft product without the receivable mapping whose GL account is null, not the 0 the job's reader gives.
    static List<Integer> repeatNetDebitWithNullGlAccount() throws IOException {
        try (var ledger = new InterestProbe("repeatNetDebitWithNullGlAccount", "net", null)) {
            ledger.net(true);
            ledger.net(true);
            return ledger.liveAmounts();
        }
    }

    public static void main(String[] args) throws IOException {
        var net = restoreNetDebit();
        var split = restoreSplitAfterZero();
        if (!net.equals(List.of(-5))) throw new AssertionError("Net correction left " + net);
        if (!split.equals(List.of(-5, 7))) throw new AssertionError("Split correction left " + split);
        var unmapped = repeatNetDebitWithNullGlAccount();
        if (!unmapped.equals(List.of(-5))) throw new AssertionError("Null GL account left " + unmapped);
    }
}
