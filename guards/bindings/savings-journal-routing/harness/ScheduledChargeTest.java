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

import static org.apache.fineract.accounting.common.AccountingConstants.AccrualAccountsForSavings.INCOME_FROM_INTEREST;
import static org.apache.fineract.accounting.common.AccountingConstants.AccrualAccountsForSavings.INTEREST_ON_SAVINGS;
import static org.apache.fineract.accounting.common.AccountingConstants.AccrualAccountsForSavings.INTEREST_PAYABLE;
import static org.apache.fineract.accounting.common.AccountingConstants.AccrualAccountsForSavings.INTEREST_RECEIVABLE;
import static org.apache.fineract.accounting.common.AccountingConstants.AccrualAccountsForSavings.OVERDRAFT_PORTFOLIO_CONTROL;
import static org.apache.fineract.accounting.common.AccountingConstants.AccrualAccountsForSavings.SAVINGS_CONTROL;

import java.lang.reflect.Method;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.apache.fineract.accounting.common.AccountingConstants.AccrualAccountsForSavings;
import org.apache.fineract.accounting.glaccount.domain.GLAccount;
import org.apache.fineract.accounting.journalentry.domain.JournalEntry;
import org.apache.fineract.accounting.journalentry.domain.JournalEntryType;
import org.apache.fineract.portfolio.savings.SavingsAccountTransactionType;
import org.apache.fineract.portfolio.savings.data.SavingsAccountData;
import org.apache.fineract.portfolio.savings.data.SavingsAccountTransactionData;
import org.apache.fineract.portfolio.savings.service.SavingsAccountWritePlatformServiceJpaRepositoryImpl;
import org.apache.fineract.portfolio.savings.service.SavingsEnumerations;
import org.apache.fineract.portfolio.savings.service.SavingsSchedularInterestPoster;
import org.springframework.jdbc.core.JdbcTemplate;
import spex.ProbeRecords;

/** Exercise the job's GL selector and JDBC writer with several accounts sharing one insert. */
public final class ScheduledChargeTest {

    record Charge(boolean settlement, int amount, int overdrawn, int closingBalance) {

        long product() {
            return settlement ? Driver.ACCRUAL_PRODUCT : Driver.CASH_PRODUCT;
        }

        String params() {
            return "{\"accrual\":" + settlement + ",\"settlement\":" + settlement + ",\"amount\":" + amount
                    + ",\"overdrawn\":" + overdrawn + "}";
        }
    }

    /** Interest the job posts to an account that was overdrawn by {@code overdrawn} before it. */
    record Interest(boolean accrual, int amount, int overdrawn) {

        String params() {
            return "{\"accrual\":" + accrual + ",\"amount\":" + amount + ",\"overdrawn\":" + overdrawn + "}";
        }
    }

    public static void main(String[] args) throws Exception {
        // Opening balances +2, +6.
        check("scheduled settlement crosses zero", new Charge(true, 7, 5, -5), new Charge(false, 4, 0, 2));
        // Opening balances +7, +4. Both charges exhaust the savings balance exactly.
        check("scheduled charges exhaust savings", new Charge(false, 7, 0, 0), new Charge(true, 4, 0, 0));
        // Opening balances +2, -5.
        check("scheduled cash charges cross or stay below zero", new Charge(false, 7, 5, -5), new Charge(false, 3, 3, -8));
        // The job's own writer for the interest it posts. Opening balances -5, +1.
        checkInterest("scheduled accrual interest pays down part of an overdraft", new Interest(true, 7, 5), new Interest(true, 7, 0));
        // Opening balances -5, -3.
        checkInterest("scheduled cash interest pays down part of an overdraft", new Interest(false, 7, 5), new Interest(false, 3, 3));
    }

    private static void checkInterest(String test, Interest... postings) throws Exception {
        final Driver driver = new Driver();
        driver.wire();
        try (var trace = new ProbeRecords(test)) {
            final List<String> effects = postInterest(driver, postings);
            for (int i = 0; i < postings.length; i++) {
                trace.record("postInterest", postings[i].params(), effects.get(i));
            }
        }
    }

    static List<String> postInterest(Driver driver, Interest... postings) throws Exception {
        final var selector = new SavingsAccountWritePlatformServiceJpaRepositoryImpl();
        final List<SavingsAccountData> accounts = new ArrayList<>();
        final Map<String, SavingsAccountTransactionData> fetched = new LinkedHashMap<>();
        final Map<Long, List<JournalEntry>> entries = new LinkedHashMap<>();
        for (int i = 0; i < postings.length; i++) {
            final Interest posting = postings[i];
            final long accountId = Driver.SAVINGS_ACCOUNT + i;
            final long transactionId = Driver.TRANSACTION + i;
            final var mapped = driver.productAccounts.get(posting.accrual() ? Driver.ACCRUAL_PRODUCT : Driver.CASH_PRODUCT);
            // SavingsAccountInterestPostingServiceImpl.recalculateDailyBalances sets the part that pays down the overdraft
            // and leaves it null where there is none; the closing balance is the opening one plus the interest
            final var tx = new SavingsAccountTransactionData("interest-" + transactionId,
                    SavingsEnumerations.transactionType(SavingsAccountTransactionType.INTEREST_POSTING), Driver.DATE,
                    Driver.money(posting.amount()), posting.overdrawn() == 0 ? null : Driver.money(posting.overdrawn()),
                    Driver.money(posting.overdrawn() == 0 ? posting.amount() + 1 : posting.amount() - posting.overdrawn()));
            final var account = new SavingsAccountData(accountId, Driver.OFFICE, new SavingsAccountData.CurrencyData(Driver.CURRENCY),
                    !posting.accrual(), id(mapped, SAVINGS_CONTROL), id(mapped, OVERDRAFT_PORTFOLIO_CONTROL),
                    id(mapped, INTEREST_ON_SAVINGS), id(mapped, INTEREST_PAYABLE), id(mapped, INCOME_FROM_INTEREST),
                    id(mapped, INTEREST_RECEIVABLE), List.of(tx));
            selector.selectAccountId(tx, account);
            accounts.add(account);
            final var inserted = new SavingsAccountTransactionData(tx.getRefNo(), null, null, null, null, null);
            inserted.setId(transactionId);
            fetched.put(tx.getRefNo(), inserted);
            entries.put(transactionId, new ArrayList<>());
        }
        write(driver, accounts, fetched, entries);
        final List<String> effects = new ArrayList<>();
        for (int i = 0; i < postings.length; i++) {
            effects.add(driver.effect(postings[i].accrual() ? Driver.ACCRUAL_PRODUCT : Driver.CASH_PRODUCT,
                    entries.get(Driver.TRANSACTION + i), false));
        }
        return effects;
    }

    private static void check(String test, Charge... charges) throws Exception {
        final Driver driver = new Driver();
        driver.wire();
        try (var trace = new ProbeRecords(test)) {
            final List<String> effects = post(driver, charges);
            for (int i = 0; i < charges.length; i++) {
                trace.record("chargeOverdraftInterest", charges[i].params(), effects.get(i));
            }
        }
    }

    static List<String> post(Driver driver, Charge... charges) throws Exception {
        final var selector = new SavingsAccountWritePlatformServiceJpaRepositoryImpl();
        final List<SavingsAccountData> accounts = new ArrayList<>();
        final Map<String, SavingsAccountTransactionData> fetched = new LinkedHashMap<>();
        final Map<Long, List<JournalEntry>> entries = new LinkedHashMap<>();
        for (int i = 0; i < charges.length; i++) {
            final Charge charge = charges[i];
            final long accountId = Driver.SAVINGS_ACCOUNT + i;
            final long transactionId = Driver.TRANSACTION + i;
            final var mapped = driver.productAccounts.get(charge.product());
            if (charge.settlement()) {
                // SavingsAccrualWritePlatformServiceImpl carries the sign in overdraftAmount, the absolute value in amount.
                driver.bridge(SavingsAccountTransactionType.ACCRUAL, true, false, charge.amount(), -charge.amount(), accountId);
                requireRecognition(driver.saved, mapped, charge.amount());
            }
            final var tx = new SavingsAccountTransactionData("charge-" + transactionId,
                    SavingsEnumerations.transactionType(SavingsAccountTransactionType.OVERDRAFT_INTEREST), Driver.DATE,
                    Driver.money(charge.amount()), charge.overdrawn() == 0 ? null : Driver.money(charge.overdrawn()),
                    Driver.money(charge.closingBalance()));
            final var account = new SavingsAccountData(accountId, Driver.OFFICE, new SavingsAccountData.CurrencyData(Driver.CURRENCY),
                    !charge.settlement(), id(mapped, SAVINGS_CONTROL), id(mapped, OVERDRAFT_PORTFOLIO_CONTROL),
                    id(mapped, INTEREST_ON_SAVINGS), id(mapped, INTEREST_PAYABLE), id(mapped, INCOME_FROM_INTEREST),
                    id(mapped, INTEREST_RECEIVABLE), List.of(tx));
            selector.selectAccountId(tx, account);
            accounts.add(account);
            final var inserted = new SavingsAccountTransactionData(tx.getRefNo(), null, null, null, null, null);
            inserted.setId(transactionId);
            fetched.put(tx.getRefNo(), inserted);
            entries.put(transactionId, new ArrayList<>());
        }
        write(driver, accounts, fetched, entries);
        final List<String> effects = new ArrayList<>();
        for (int i = 0; i < charges.length; i++) {
            effects.add(driver.effect(charges[i].product(), entries.get(Driver.TRANSACTION + i), true));
        }
        return effects;
    }

    /** Runs the job's journal writer of the copy over the accounts and collects every row it inserts by transaction. */
    private static void write(Driver driver, List<SavingsAccountData> accounts, Map<String, SavingsAccountTransactionData> fetched,
            Map<Long, List<JournalEntry>> entries) throws Exception {
        final JdbcTemplate jdbc = (sql, rows) -> {
            if (!sql.startsWith("INSERT INTO acc_gl_journal_entry(")) {
                throw new IllegalArgumentException("unexpected statement " + sql);
            }
            final List<String> columns = Arrays.stream(sql.substring(sql.indexOf('(') + 1, sql.indexOf(')')).split(","))
                    .map(String::strip).toList();
            for (Object[] row : rows) {
                final Long id = (Long) row[columns.indexOf("savings_transaction_id")];
                final Long accountId = (Long) row[columns.indexOf("entity_id")];
                final String reference = (String) row[columns.indexOf("transaction_id")];
                if (!entries.containsKey(id) || !reference.equals("S" + id)
                        || accountId != Driver.SAVINGS_ACCOUNT + (id - Driver.TRANSACTION)) {
                    throw new AssertionError("unexpected posting identity " + reference + " on " + accountId);
                }
                final Long glId = (Long) row[columns.indexOf("account_id")];
                final GLAccount gl = driver.productAccounts.values().stream().flatMap(m -> m.values().stream())
                        .filter(a -> a.getId().equals(glId)).findFirst().orElseThrow();
                final JournalEntryType side = JournalEntryType.fromInt(((Number) row[columns.indexOf("type_enum")]).intValue());
                entries.get(id).add(JournalEntry.createNew(null, null, gl, (String) row[columns.indexOf("currency_code")],
                        reference, false, Driver.DATE, side, (BigDecimal) row[columns.indexOf("amount")], null, null, accountId,
                        null, null, id, null, null));
            }
            return new int[rows.size()];
        };
        final var poster = new SavingsSchedularInterestPoster(jdbc, () -> () -> 1L);
        // this revision declares the fetched map as a HashMap; the LinkedHashMap passed is one
        final Method batch = SavingsSchedularInterestPoster.class.getDeclaredMethod("batchUpdateJournalEntries", List.class,
                HashMap.class);
        batch.setAccessible(true);
        batch.invoke(poster, accounts, fetched);
    }

    private static Long id(Map<Integer, GLAccount> mapped, AccrualAccountsForSavings type) {
        final GLAccount gl = mapped.get(type.getValue());
        return gl == null ? 0L : gl.getId();
    }

    private static void requireRecognition(List<JournalEntry> entries, Map<Integer, GLAccount> mapped, int amount) {
        if (entries.size() != 2 || entries.stream().anyMatch(e -> Driver.whole(e.getAmount()) != amount)
                || entries.stream().noneMatch(e -> e.isDebitEntry() && e.getGlAccount() == mapped.get(INTEREST_RECEIVABLE.getValue()))
                || entries.stream().noneMatch(e -> e.isCreditEntry() && e.getGlAccount() == mapped.get(INCOME_FROM_INTEREST.getValue()))) {
            throw new AssertionError("the prior accrual did not recognize the charge");
        }
    }
}
