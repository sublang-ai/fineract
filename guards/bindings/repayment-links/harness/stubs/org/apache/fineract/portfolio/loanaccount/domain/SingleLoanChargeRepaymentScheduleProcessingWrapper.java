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
package org.apache.fineract.portfolio.loanaccount.domain;

import java.util.List;

public class SingleLoanChargeRepaymentScheduleProcessingWrapper {

    // With no charge objects there is no charge-only installment to add (the real method loops over the charges).
    // At this revision the processor picks the latest charge with a specific due date itself and passes it here;
    // with no charge objects it never has one to pass.
    public void addChargeOnlyRepaymentInstallmentIfRequired(LoanCharge latestCharge, List<LoanRepaymentScheduleInstallment> installments) {
        throw new UnsupportedOperationException();
    }
}
