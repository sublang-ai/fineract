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

package org.apache.fineract.portfolio.savings.data;

import java.math.BigDecimal;
import java.time.LocalDate;
import lombok.Getter;
import lombok.RequiredArgsConstructor;
import lombok.Setter;

/** The job's new charge or its transaction id fetched after insert. Neither is a tax or reversal. */
@Getter
@RequiredArgsConstructor
public class SavingsAccountTransactionData {

    private final String refNo;
    private final SavingsAccountTransactionEnumData transactionType;
    private final LocalDate transactionDate;
    private final BigDecimal amount;
    private final BigDecimal overdraftAmount;
    private final BigDecimal runningBalance;
    @Setter
    private Long id;
    @Setter
    private Long accountDebit;
    @Setter
    private Long accountCredit;

    public boolean isWithHoldTaxAndNotReversed() {
        return false;
    }

    public boolean isWithHoldTaxAndReversed() {
        return false;
    }

    public boolean isReversed() {
        return false;
    }

    public boolean isReversalTransaction() {
        return false;
    }

    public boolean isInterestPosting() {
        return transactionType.isInterestPosting() || transactionType.isOverDraftInterestPosting();
    }
}
