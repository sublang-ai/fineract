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

/*
 * The guard's driver on the Java side. It reads one command a line on stdin and writes one JSON line a command on stdout:
 *
 *   start            a fresh loan (review.md: the fixture)
 *   pay <amount> <late>   post a repayment of <amount> units, dated after installment 1 is due when <late> is true
 *   undo <which>     undo the <which>th repayment posted (1 or 2) and replay the loan's remaining repayments
 *
 * Every number it writes is read from the project's own objects: the transactions' portions and overpayment, the
 * installments' paid amounts and each transaction's links (LoanTransactionToRepaymentScheduleMapping) with their owner.
 * It decides nothing about the rule: it posts, undoes and reads, as the loan services do, through the processor.
 */

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.io.PrintStream;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.function.Consumer;
import org.apache.fineract.infrastructure.core.domain.ExternalId;
import org.apache.fineract.infrastructure.core.service.DateUtils;
import org.apache.fineract.infrastructure.core.service.ExternalIdFactory;
import org.apache.fineract.organisation.monetary.domain.MonetaryCurrency;
import org.apache.fineract.organisation.monetary.domain.Money;
import org.apache.fineract.portfolio.loanaccount.data.TransactionChangeData;
import org.apache.fineract.portfolio.loanaccount.domain.ChangedTransactionDetail;
import org.apache.fineract.portfolio.loanaccount.domain.Loan;
import org.apache.fineract.portfolio.loanaccount.domain.LoanCharge;
import org.apache.fineract.portfolio.loanaccount.domain.LoanRepaymentScheduleInstallment;
import org.apache.fineract.portfolio.loanaccount.domain.LoanRepaymentScheduleProcessingWrapper;
import org.apache.fineract.portfolio.loanaccount.domain.LoanTransaction;
import org.apache.fineract.portfolio.loanaccount.domain.LoanTransactionComparator;
import org.apache.fineract.portfolio.loanaccount.domain.LoanTransactionToRepaymentScheduleMapping;
import org.apache.fineract.portfolio.loanaccount.domain.transactionprocessor.MoneyHolder;
import org.apache.fineract.portfolio.loanaccount.domain.transactionprocessor.TransactionCtx;
import org.apache.fineract.portfolio.loanaccount.domain.transactionprocessor.impl.RBILoanRepaymentScheduleTransactionProcessor;
import org.apache.fineract.portfolio.loanaccount.serialization.LoanChargeValidator;
import org.apache.fineract.portfolio.loanaccount.service.LoanBalanceService;

public class Harness {

    static final MonetaryCurrency USD = new MonetaryCurrency("USD", 2, 1);
    static final LocalDate DISBURSED = LocalDate.of(2023, 7, 1);
    static final LocalDate DUE1 = LocalDate.of(2023, 7, 31);
    static final LocalDate DUE2 = LocalDate.of(2023, 8, 31);
    static final LocalDate EARLY = LocalDate.of(2023, 7, 15); // before installment 1 is due
    static final LocalDate LATE = LocalDate.of(2023, 8, 15); // after installment 1 is due, before installment 2

    Loan loan;
    RBILoanRepaymentScheduleTransactionProcessor processor;
    final List<LoanTransaction> posted = new ArrayList<>(); // the repayments as posted, in order: 1, 2
    long nextId;

    void start() {
        processor = new RBILoanRepaymentScheduleTransactionProcessor(new ExternalIdFactory(), new LoanChargeValidator(),
                new LoanBalanceService());
        loan = new Loan(USD);
        posted.clear();
        LoanRepaymentScheduleProcessingWrapper.FEES.clear();
        nextId = 100;
        DateUtils.businessDate = DUE2.plusDays(15);
        // Two installments, each of principal 1 and fee 1, with no interest or penalty; saved, so each has its id.
        for (int n = 1; n <= 2; n++) {
            LocalDate from = n == 1 ? DISBURSED : DUE1;
            LocalDate due = n == 1 ? DUE1 : DUE2;
            LoanRepaymentScheduleInstallment i = new LoanRepaymentScheduleInstallment(loan, n, from, due, BigDecimal.ONE, BigDecimal.ZERO,
                    BigDecimal.ONE, BigDecimal.ZERO, false, null, BigDecimal.ZERO);
            i.setId((long) n);
            LoanRepaymentScheduleProcessingWrapper.FEES.put(i, i.getFeeChargesCharged(USD));
            loan.getRepaymentScheduleInstallments().add(i);
        }
    }

    List<LoanTransaction> live() {
        List<LoanTransaction> l = new ArrayList<>();
        for (LoanTransaction t : loan.getLoanTransactions()) {
            if (t.isNotReversed()) {
                l.add(t);
            }
        }
        l.sort(LoanTransactionComparator.INSTANCE);
        return l;
    }

    // As LoanDownPaymentHandlerServiceImpl.handleRepaymentOrRecoveryOrWaiverTransaction for a loan without interest
    // recalculation: the latest repayment is processed alone, with the overpaid total the loan holds.
    String pay(int amount, boolean late) {
        LoanTransaction t = LoanTransaction.repayment(null, Money.of(USD, BigDecimal.valueOf(amount)), null, late ? LATE : EARLY,
                ExternalId.empty());
        t.updateLoan(loan);
        LoanTransaction prior = live().stream().findFirst().orElse(null);
        if (prior != null && DateUtils.isAfter(prior.getTransactionDate(), t.getTransactionDate())) {
            throw new IllegalStateException("a backdated repayment is outside the binding");
        }
        // At most one earlier repayment can be live. The pay effect describes only the latest one.
        String priorAmounts = prior == null ? null : links(prior) + "," + receipt(prior);
        Snapshot before = new Snapshot(loan);
        loan.getLoanTransactions().add(t);
        processor.processLatestTransaction(t, new TransactionCtx(USD, loan.getRepaymentScheduleInstallments(), new HashSet<LoanCharge>(),
                new MoneyHolder(totalOverpaid()), null, loan.getActiveLoanTermVariations()));
        save(t);
        posted.add(t);
        if (prior != null && (prior.isReversed() || !loan.getLoanTransactions().contains(prior)
                || !priorAmounts.equals(links(prior) + "," + receipt(prior)))) {
            throw new IllegalStateException("latest-payment processing also changed an earlier repayment");
        }
        Snapshot after = new Snapshot(loan);
        return "{" + links(t) + "," + after.minus(before) + "," + receipt(t) + "}";
    }

    // As an adjustment to zero (undo): the repayment is reversed and the loan's remaining repayments are replayed
    // (ReprocessLoanTransactionsServiceImpl.reprocessTransactions); a replayed repayment whose portions change is
    // replaced by a new live one, which joins the loan.
    String undo(int which) {
        return undo(which, LoanTransaction::reverse);
    }

    String undo(int which, Consumer<LoanTransaction> reverse) {
        LoanTransaction undone = posted.get(which - 1);
        reverse.accept(undone);
        List<LoanTransaction> replay = live();
        ChangedTransactionDetail changed = processor.reprocessLoanTransactions(DISBURSED, replay, USD,
                loan.getRepaymentScheduleInstallments(), new HashSet<LoanCharge>());
        for (TransactionChangeData change : changed.getTransactionChanges()) {
            LoanTransaction n = change.getNewTransaction();
            n.updateLoan(loan);
            if (n.isNotReversed() && !loan.getLoanTransactions().contains(n)) {
                loan.getLoanTransactions().add(n);
                save(n);
            }
        }
        List<LoanTransaction> survivors = live();
        if (survivors.size() > 1) {
            throw new IllegalStateException("more than one live repayment after an undo");
        }
        LoanTransaction s = survivors.isEmpty() ? null : survivors.get(0);
        Snapshot after = new Snapshot(loan);
        // Every reversed repayment: the undone one and any the replay replaced.
        boolean reversedLinked = false;
        for (LoanTransaction t : loan.getLoanTransactions()) {
            if (t.isReversed()) {
                reversedLinked |= !t.getLoanTransactionToRepaymentScheduleMappings().isEmpty();
            }
        }
        return "{" + links(s) + "," + after.paid() + "," + receipt(s) + ",\"reversedLinked\":" + reversedLinked + "}";
    }

    void save(LoanTransaction t) {
        if (t.getId() == null) {
            t.setId(nextId++);
        }
    }

    Money totalOverpaid() {
        Money total = Money.zero(USD);
        for (LoanTransaction t : live()) {
            total = total.plus(t.getOverPaymentPortion(USD));
        }
        return total;
    }

    // The repayment's links, summed by installment and component; the interest and penalty of a link must be zero.
    String links(LoanTransaction t) {
        boolean foreign = false;
        boolean duplicate = false;
        Set<Integer> seen = new HashSet<>();
        BigDecimal[][] sum = new BigDecimal[3][2];
        for (BigDecimal[] row : sum) {
            row[0] = BigDecimal.ZERO;
            row[1] = BigDecimal.ZERO;
        }
        if (t != null) {
            for (LoanTransactionToRepaymentScheduleMapping m : t.getLoanTransactionToRepaymentScheduleMappings()) {
                LoanRepaymentScheduleInstallment installment = m.getLoanRepaymentScheduleInstallment();
                int n = installment.getInstallmentNumber();
                if (loan.getRepaymentScheduleInstallments().get(n - 1) != installment) {
                    throw new IllegalStateException("link to an installment outside the schedule");
                }
                foreign |= m.getLoanTransaction() != t;
                duplicate |= !seen.add(n);
                sum[n][0] = sum[n][0].add(m.getPrincipalPortion(USD).getAmount());
                sum[n][1] = sum[n][1].add(m.getFeeChargesPortion(USD).getAmount());
                if (!m.getInterestPortion(USD).isZero() || !m.getPenaltyChargesPortion(USD).isZero()) {
                    throw new IllegalStateException("a link holds interest or penalty, which the binding does not declare");
                }
            }
        }
        return "\"principal1\":" + n(sum[1][0]) + ",\"fee1\":" + n(sum[1][1]) + ",\"principal2\":" + n(sum[2][0]) + ",\"fee2\":"
                + n(sum[2][1]) + ",\"foreignLinks\":" + foreign + ",\"duplicateLinks\":" + duplicate;
    }

    static String receipt(LoanTransaction t) {
        if (t == null) {
            return "\"principal\":0,\"fee\":0,\"excess\":0";
        }
        if (!t.getInterestPortion(USD).isZero() || !t.getPenaltyChargesPortion(USD).isZero()) {
            throw new IllegalStateException("a repayment holds interest or penalty, which the binding does not declare");
        }
        return "\"principal\":" + n(t.getPrincipalPortion(USD).getAmount()) + ",\"fee\":" + n(t.getFeeChargesPortion(USD).getAmount())
                + ",\"excess\":" + n(t.getOverPaymentPortion(USD).getAmount());
    }

    static String n(BigDecimal v) {
        return v.stripTrailingZeros().toPlainString();
    }

    // The installments' paid principal and fee, as the installments hold them.
    record Snapshot(BigDecimal p1, BigDecimal f1, BigDecimal p2, BigDecimal f2) {

        Snapshot(Loan loan) {
            this(paid(loan, 1, true), paid(loan, 1, false), paid(loan, 2, true), paid(loan, 2, false));
        }

        static BigDecimal paid(Loan loan, int n, boolean principal) {
            for (LoanRepaymentScheduleInstallment i : loan.getRepaymentScheduleInstallments()) {
                if (i.getInstallmentNumber() == n) {
                    if (!i.getInterestPaid(USD).isZero() || !i.getPenaltyChargesPaid(USD).isZero()) {
                        throw new IllegalStateException("an installment was paid interest or penalty");
                    }
                    return principal ? i.getPrincipalCompleted(USD).getAmount() : i.getFeeChargesPaid(USD).getAmount();
                }
            }
            throw new IllegalStateException("no installment " + n);
        }

        String minus(Snapshot b) {
            return "\"addedPrincipal1\":" + n(p1.subtract(b.p1)) + ",\"addedFee1\":" + n(f1.subtract(b.f1)) + ",\"addedPrincipal2\":"
                    + n(p2.subtract(b.p2)) + ",\"addedFee2\":" + n(f2.subtract(b.f2));
        }

        String paid() {
            return "\"paidPrincipal1\":" + n(p1) + ",\"paidFee1\":" + n(f1) + ",\"paidPrincipal2\":" + n(p2) + ",\"paidFee2\":" + n(f2);
        }
    }

    public static void main(String[] args) throws Exception {
        PrintStream out = new PrintStream(System.out, true, StandardCharsets.UTF_8);
        BufferedReader in = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.UTF_8));
        Harness h = new Harness();
        String line;
        while ((line = in.readLine()) != null) {
            String[] w = line.trim().split("\\s+");
            try {
                String reply = switch (w[0]) {
                    case "start" -> {
                        h.start();
                        yield "{}";
                    }
                    case "pay" -> h.pay(Integer.parseInt(w[1]), Boolean.parseBoolean(w[2]));
                    case "undo" -> h.undo(Integer.parseInt(w[1]));
                    default -> throw new IllegalArgumentException("unknown command " + w[0]);
                };
                out.println("{\"ok\":" + reply + "}");
            } catch (Throwable e) {
                out.println("{\"error\":\"" + (e + "").replace("\\", "\\\\").replace("\"", "'") + "\"}");
            }
        }
    }
}
