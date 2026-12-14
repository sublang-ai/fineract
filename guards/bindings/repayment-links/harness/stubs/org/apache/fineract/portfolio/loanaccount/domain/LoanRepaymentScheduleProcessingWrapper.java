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

// Stub for the harness: a collaborator of the code under test. Paths the guard does not drive throw.
// The real wrapper sets each installment's fees and penalties from the loan's charges before a replay.
// The guard's loans carry fees on the installments and hold no charge objects (see LoanCharge), so the
// stub restores each installment's fee to the fee it was given, which is what the real wrapper gives
// for one specified-due-date fee charge due within that installment.
package org.apache.fineract.portfolio.loanaccount.domain;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.WeakHashMap;
import org.apache.fineract.organisation.monetary.domain.MonetaryCurrency;
import org.apache.fineract.organisation.monetary.domain.Money;

public class LoanRepaymentScheduleProcessingWrapper {

    public static final Map<LoanRepaymentScheduleInstallment, Money> FEES = new WeakHashMap<>();

    public void reprocess(MonetaryCurrency currency, LocalDate disbursementDate, List<LoanRepaymentScheduleInstallment> repaymentPeriods,
            Set<LoanCharge> loanCharges) {
        Money zero = Money.zero(currency);
        for (LoanRepaymentScheduleInstallment period : repaymentPeriods) {
            Money fee = FEES.getOrDefault(period, zero);
            period.updateChargePortion(fee, zero, zero, zero, zero, zero);
        }
    }

    public static int fetchFirstNormalInstallmentNumber(List<LoanRepaymentScheduleInstallment> installments) {
        return installments.stream().filter(i -> !i.isDownPayment()).mapToInt(LoanRepaymentScheduleInstallment::getInstallmentNumber).min()
                .orElseThrow();
    }
}
