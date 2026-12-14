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
// The harness's loan holds the installments, the transactions and the currency the processor reads.
package org.apache.fineract.portfolio.loanaccount.domain;

import java.util.ArrayList;
import java.util.List;
import org.apache.fineract.organisation.monetary.domain.MonetaryCurrency;
import org.apache.fineract.organisation.office.domain.Office;
import org.apache.fineract.portfolio.loanproduct.domain.LoanProductRelatedDetail;

public class Loan {

    private final MonetaryCurrency currency;
    private final List<LoanRepaymentScheduleInstallment> installments = new ArrayList<>();
    private final List<LoanTransaction> transactions = new ArrayList<>();

    public Loan(MonetaryCurrency currency) {
        this.currency = currency;
    }

    public MonetaryCurrency getCurrency() {
        return currency;
    }

    public List<LoanTermVariations> getActiveLoanTermVariations() {
        return new ArrayList<>();
    }

    public List<LoanRepaymentScheduleInstallment> getRepaymentScheduleInstallments() {
        return installments;
    }

    public List<LoanTransaction> getLoanTransactions() {
        return transactions;
    }

    public void addLoanRepaymentScheduleInstallment(LoanRepaymentScheduleInstallment installment) {
        throw new UnsupportedOperationException("charge-only installments are outside the guard");
    }

    public Office getOffice() {
        return null;
    }

    public LoanProductRelatedDetail getLoanProductRelatedDetail() {
        throw new UnsupportedOperationException("charge-off is outside the guard");
    }
}
