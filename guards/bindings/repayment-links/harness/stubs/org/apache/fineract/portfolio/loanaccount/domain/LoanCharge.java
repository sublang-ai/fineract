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
// The guard's loans hold no charge objects: the installments carry their fees directly, as in the
// project's own processor tests. Every method a charge-free run could reach answers for no charge.
package org.apache.fineract.portfolio.loanaccount.domain;

import java.time.LocalDate;
import java.util.List;
import org.apache.fineract.organisation.monetary.domain.MonetaryCurrency;
import org.apache.fineract.organisation.monetary.domain.Money;
import org.apache.fineract.portfolio.loanaccount.data.LoanChargePaidDetail;

public class LoanCharge {

    private LoanCharge() {}

    public java.util.Set<LoanInstallmentCharge> getLoanInstallmentCharge() { throw new UnsupportedOperationException(); }
    public boolean isDueInPeriod(LocalDate fromDate, LocalDate toDate, boolean isFirstPeriod) { throw new UnsupportedOperationException(); }
    public boolean isDownPaymentFeeOf(LoanDisbursementDetails tranche) { throw new UnsupportedOperationException(); }
    public boolean isTrancheDisbursementChargeOf(LoanDisbursementDetails tranche) { throw new UnsupportedOperationException(); }
    public Long getId() { throw new UnsupportedOperationException(); }
    public boolean isDueAtDisbursement() { throw new UnsupportedOperationException(); }
    public boolean isFeeCharge() { throw new UnsupportedOperationException(); }
    public boolean isPenaltyCharge() { throw new UnsupportedOperationException(); }
    public boolean isInstalmentFee() { throw new UnsupportedOperationException(); }
    public boolean isPaidOrPartiallyPaid(MonetaryCurrency currency) { throw new UnsupportedOperationException(); }
    public boolean isSpecifiedDueDate() { throw new UnsupportedOperationException(); }
    public LocalDate getEffectiveDueDate() { throw new UnsupportedOperationException(); }
    public LocalDate getDueLocalDate() { throw new UnsupportedOperationException(); }
    public Money getAmount(MonetaryCurrency currency) { throw new UnsupportedOperationException(); }
    public Money getAmountOutstanding(MonetaryCurrency currency) { throw new UnsupportedOperationException(); }
    public LoanInstallmentCharge getUnpaidInstallmentLoanCharge() { throw new UnsupportedOperationException(); }
    public LoanInstallmentCharge getLastPaidOrPartiallyPaidInstallmentLoanCharge(MonetaryCurrency currency) { throw new UnsupportedOperationException(); }
    public List<LoanChargePaidDetail> fetchRepaymentInstallment(MonetaryCurrency currency) { throw new UnsupportedOperationException(); }
    public void resetPaidAmount(MonetaryCurrency currency) { throw new UnsupportedOperationException(); }
    public Money updatePaidAmountBy(Money amount, Integer installmentNumber, Money feeAmount) { throw new UnsupportedOperationException(); }
    public Money undoPaidOrPartiallyAmountBy(Money amount, Integer installmentNumber, Money feeAmount) { throw new UnsupportedOperationException(); }
}
