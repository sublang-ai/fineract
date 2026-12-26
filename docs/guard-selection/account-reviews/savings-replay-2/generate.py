# Licensed to the Apache Software Foundation (ASF) under one
# or more contributor license agreements. See the NOTICE file
# distributed with this work for additional information
# regarding copyright ownership. The ASF licenses this file
# to you under the Apache License, Version 2.0 (the
# "License"); you may not use this file except in compliance
# with the License. You may obtain a copy of the License at
#
# http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing,
# software distributed under the License is distributed on an
# "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
# KIND, either express or implied. See the License for the
# specific language governing permissions and limitations
# under the License.

from pathlib import Path
import sys
s,out=map(Path,sys.argv[1:])
h=s/'guards/bindings/savings-replay'
l,j,w,b,_=(s/p for p in Path('paths').read_text().splitlines())
build=(h/'Build.java').read_text().replace('new File(path +','new File(System.getenv("R"), path +')
build=build.replace('recalculateDailyBalances retrieve','''withdraw/6 payWithdrawalFee resetFreeChargeDaysCount countValidation discountCharge payCharge/5 handlePayChargeTransactions handleChargeTransactions
                addTransaction addTransactionToExisting setSavingsAccountTransactions getSavingsAccountTransactionsWithPivotConfig
                undoTransaction validateAttemptToUndoTransferRelatedTransactions reverseAccrualsFrom accrualsForSavingsReverse
                setStartInterestCalculationDate getCurrency getTransactions getSummary releaseOnHoldAmount hasActiveOverdraftFee
                recalculateDailyBalances retrieve''').replace('updateSummaryWithPivotConfig/1','updateSummaryWithPivotConfig getInterestPostedTillDate getRunningBalanceOnPivotDate setRunningBalanceOnPivotDate').replace('<init> deposit','''<init> releaseAmount updateReleaseId getReleaseIdOfHoldAmountTransaction getSavingsAccount withdrawalFee annualFee
                isPostInterestCalculationRequired isDeposit isDividendPayout isInterestPosting isIdentifiedBy isTransferRelatedTransaction isTransferInitiation isTransferApproval isTransferRejection isTransferWithdrawal
                deposit''')
extra={'GROUP':('"'+str(w.relative_to(s))[:-5]+'"','gsimDeposit validateGsimDeposit isReadableAsLong'),
'CALC':('DOMAIN+"../service/SavingsAccountInterestCalculationServiceImpl"','calculateInterestUsing'),
'LOAD':('"'+str(l.relative_to(s))[:-5]+'"','loadTransactionsToSavingsAccount'),
'VALID':('"'+str(b.relative_to(s))[:-5]+'"','validateReleaseAmountAndAssembleForm throwExceptionIfValidationWarningsExist'),
'REV':('"'+str(j.relative_to(s))[:-5]+'"','handleReversal'),
'PAY':('DOMAIN+"SavingsAccountCharge"','pay determineIfFullyPaid calculateOutstanding updateWithdralFeeAmount updateNoWithdrawalFee')}
for k,(path,methods) in extra.items():
 build=build.replace('.replace("// TYPES",',f'.replace("// {k}",extract({path},"{methods}"))\n            .replace("// TYPES",')
(out/'Build.java').write_text(build)
t=(h/'Replay.java.in').read_text().replace('import java.math.BigDecimal;', 'import java.math.*;')
t=t[:t.index('    static SavingsAccountTransaction fee')]+Path('driver').read_text()+t[t.index('    // TYPES'):]
t=t[:t.index('        void addTransaction(')]+Path('account').read_text()+t[t.index('        // ACCOUNT'):]
t=t.replace('record SavingsAccountCharge() {','static class SavingsAccountCharge {\n'+Path('charge').read_text()).replace('// SUMMARY','''BigDecimal runningBalanceOnInterestPostingTillDate;
        void updateFromInterestPeriodSummaries(Object... x){throw new AssertionError();}
        // SUMMARY''').replace('// ROW','''Long releaseIdOfHoldAmountTransaction;
        LocalDate getDateOf(){return dateOf;}
        static void updateTaxDetails(Object... x){throw new AssertionError();}
        void markAsForceTransaction(){throw new AssertionError();}
        // ROW''').replace('record PaymentDetail() {}','record PaymentDetail(){PaymentDetail getPaymentType(){return null;} String getName(){return "";}}').replace('static class DateUtils {','static class DateUtils { static boolean isDateInTheFuture(LocalDate d){return d.isAfter(getBusinessLocalDate());}')
for start,end in [(2192,2201),(2139,2140)]:
 t=t.replace('BLOCK'+str(start),''.join(w.read_text().splitlines(True)[start-1:end]))
(out/'Replay.java.in').write_text(t)
