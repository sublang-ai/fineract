/**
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
package org.apache.fineract.portfolio.savings.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import java.math.BigDecimal;
import java.sql.Connection;
import java.time.LocalDate;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.apache.fineract.accounting.journalentry.domain.JournalEntryType;
import org.apache.fineract.infrastructure.businessdate.domain.BusinessDateType;
import org.apache.fineract.infrastructure.core.domain.ActionContext;
import org.apache.fineract.infrastructure.core.domain.FineractPlatformTenant;
import org.apache.fineract.infrastructure.core.service.ThreadLocalContextUtil;
import org.apache.fineract.infrastructure.jobs.exception.JobExecutionException;
import org.apache.fineract.infrastructure.security.service.PlatformSecurityContext;
import org.apache.fineract.organisation.monetary.data.CurrencyData;
import org.apache.fineract.portfolio.savings.SavingsAccountTransactionType;
import org.apache.fineract.portfolio.savings.data.SavingsAccountData;
import org.apache.fineract.portfolio.savings.data.SavingsAccountSummaryData;
import org.apache.fineract.portfolio.savings.data.SavingsAccountTransactionData;
import org.apache.fineract.useradministration.domain.AppUser;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

/** Tests the poster's SQL against H2. The recalculation inputs and GL selection are supplied by the test. */
class SavingsScheduledJournalDatabaseTest {

    private static final LocalDate DATE = LocalDate.of(2026, 9, 30);
    private static final CurrencyData USD = new CurrencyData("USD", 2, null);
    private static final int CREDIT = JournalEntryType.CREDIT.getValue();
    private static final int DEBIT = JournalEntryType.DEBIT.getValue();

    private Connection observerConnection;
    private JdbcTemplate committed;
    private JdbcTemplate jdbc;
    private TransactionTemplate tx;

    private record Leg(String key, long transactionId, long account, int side, int amount) {
        Leg(long id, long account, int side, int amount) {
            this("S" + id, id, account, side, amount);
        }
    }

    @BeforeEach
    void setup() throws Exception {
        ThreadLocalContextUtil.setTenant(new FineractPlatformTenant(1L, "default", "Default", "Asia/Kolkata", null));
        ThreadLocalContextUtil.setActionContext(ActionContext.DEFAULT);
        ThreadLocalContextUtil.setBusinessDates(new HashMap<>(Map.of(BusinessDateType.BUSINESS_DATE, DATE.plusDays(1))));
        var data = new DriverManagerDataSource("jdbc:h2:mem:" + UUID.randomUUID());
        observerConnection = data.getConnection();
        committed = new JdbcTemplate(new SingleConnectionDataSource(observerConnection, true));
        jdbc = new JdbcTemplate(data);
        tx = new TransactionTemplate(new DataSourceTransactionManager(data));
        tx.setIsolationLevel(TransactionDefinition.ISOLATION_READ_UNCOMMITTED);

        jdbc.execute("""
                create table m_savings_account (
                  id bigint primary key, version int not null, account_balance_derived numeric(19,6),
                  total_deposits_derived numeric, total_withdrawals_derived numeric, total_interest_earned_derived numeric,
                  total_interest_posted_derived numeric, total_withdrawal_fees_derived numeric, total_fees_charge_derived numeric,
                  total_penalty_charge_derived numeric, total_annual_fees_derived numeric, total_overdraft_interest_derived numeric,
                  total_withhold_tax_derived numeric, last_interest_calculation_date date, interest_posted_till_date date,
                  last_modified_on_utc timestamp with time zone, last_modified_by bigint
                )
                """);
        jdbc.execute("""
                create table m_savings_account_transaction (
                  id bigint generated always as identity primary key, savings_account_id bigint references m_savings_account(id),
                  office_id bigint, is_reversed boolean not null, transaction_type_enum int, transaction_date date, transaction_time time,
                  transaction_time_offset int, amount numeric(19,6), balance_end_date_derived date, balance_number_of_days_derived int,
                  running_balance_derived numeric, cumulative_balance_derived numeric, created_on_utc timestamp with time zone,
                  created_by bigint, last_modified_on_utc timestamp with time zone, last_modified_by bigint,
                  is_manual boolean, ref_no varchar(100) unique, is_reversal boolean, is_force_transaction boolean,
                  overdraft_amount_derived numeric(19,6), submitted_on_date date
                )
                """);
        jdbc.execute("""
                create table acc_gl_journal_entry (
                  id bigint generated always as identity primary key, account_id bigint not null, office_id bigint, reversal_id bigint,
                  currency_code varchar(3), transaction_id varchar(100) not null,
                  savings_transaction_id bigint references m_savings_account_transaction(id), client_transaction_id bigint,
                  reversed boolean, ref_num varchar, manual_entry boolean, entry_date date, type_enum int, amount numeric(19,6),
                  description varchar, entity_type_enum int, entity_id bigint, created_on_utc timestamp with time zone,
                  last_modified_on_utc timestamp with time zone, is_running_balance_calculated boolean, office_running_balance numeric,
                  organization_running_balance numeric, payment_details_id bigint, transaction_date date, share_transaction_id bigint,
                  created_by bigint, last_modified_by bigint, submitted_on_date date
                )
                """);
        jdbc.update("insert into m_savings_account(id,version,account_balance_derived) values (1,0,2)");
    }

    @AfterEach
    void tearDown() throws Exception {
        ThreadLocalContextUtil.reset();
        if (observerConnection != null) observerConnection.close();
    }

    @Test
    void failedReplacementRollsBackReversalAndFreshRetryBooksEachLegOnce() {
        post(7, 100);
        long old = activeId();
        assertSummary(1, -5);
        assertThat(journal()).containsExactlyInAnyOrder(new Leg(old, 106, DEBIT, 5), new Leg(old, 102, DEBIT, 2),
                new Leg(old, 105, CREDIT, 5), new Leg(old, 105, CREDIT, 2));
        List<Leg> original = journal();

        // Change the product accounts, then fail on a replacement leg after the old reversal is prepared.
        jdbc.execute("alter table acc_gl_journal_entry add constraint reject_replacement check (account_id <> 202)");
        var failure = assertThrows(IllegalStateException.class, () -> post(8, 200));
        var job = assertInstanceOf(JobExecutionException.class, failure.getCause());
        assertThat(job.getCauses()).hasSize(1);
        assertThat(job.getCauses().getFirst()).isInstanceOf(DataAccessException.class).hasStackTraceContaining("REJECT_REPLACEMENT");

        // This connection was never part of the posting transaction.
        assertSummary(1, -5);
        assertThat(activeId()).isEqualTo(old);
        assertThat(committed.queryForObject("select count(*) from m_savings_account_transaction", Integer.class)).isEqualTo(1);
        assertThat(journal()).containsExactlyElementsOf(original);

        jdbc.execute("alter table acc_gl_journal_entry drop constraint reject_replacement");
        post(8, 200);
        long replacement = activeId();
        assertThat(replacement).isNotEqualTo(old);
        assertSummary(2, -6);
        assertThat(committed.queryForList("select id from m_savings_account_transaction where is_reversed", Long.class)).containsExactly(old);
        assertThat(journal()).containsExactlyInAnyOrder(
                new Leg(old, 106, DEBIT, 5), new Leg(old, 102, DEBIT, 2), new Leg(old, 105, CREDIT, 5), new Leg(old, 105, CREDIT, 2),
                new Leg(old, 106, CREDIT, 5), new Leg(old, 102, CREDIT, 2), new Leg(old, 105, DEBIT, 5), new Leg(old, 105, DEBIT, 2),
                new Leg(replacement, 206, DEBIT, 6), new Leg(replacement, 202, DEBIT, 2),
                new Leg(replacement, 205, CREDIT, 6), new Leg(replacement, 205, CREDIT, 2));
        List<Leg> corrected = journal();

        post(8, 200);
        assertSummary(2, -6);
        assertThat(activeId()).isEqualTo(replacement);
        assertThat(committed.queryForObject("select count(*) from m_savings_account_transaction", Integer.class)).isEqualTo(2);
        assertThat(journal()).containsExactlyElementsOf(corrected);
    }

    private void post(int charge, long mapping) {
        tx.executeWithoutResult(status -> {
            var account = snapshot(charge, mapping);
            var writes = mock(SavingsAccountWritePlatformService.class);
            when(writes.postInterest(account, false, null, false)).thenReturn(account);
            var reads = mock(SavingsAccountReadPlatformService.class);
            when(reads.retrieveAllTransactionData(anyList())).thenAnswer(call -> {
                List<String> refs = call.getArgument(0);
                assertThat(refs).hasSize(1);
                return jdbc.query("select id, ref_no from m_savings_account_transaction where ref_no=?", (rs, n) -> {
                    var saved = SavingsAccountTransactionData.create(rs.getLong("id"));
                    saved.setRefNo(rs.getString("ref_no"));
                    return saved;
                }, refs.getFirst());
            });
            var security = mock(PlatformSecurityContext.class);
            var maker = mock(AppUser.class);
            when(maker.getId()).thenReturn(1L);
            when(security.authenticatedUser()).thenReturn(maker);
            var poster = new SavingsSchedularInterestPoster(writes, jdbc, reads, security);
            poster.setSavingAccounts(List.of(account));
            try {
                poster.postInterest();
            } catch (JobExecutionException failure) {
                // The transaction has already updated the account and reversed the original before the journal insert fails.
                if (failure.getMessage().contains("REJECT_REPLACEMENT")) {
                    assertThat(jdbc.queryForObject("select version from m_savings_account where id=1", Integer.class)).isEqualTo(2);
                    assertThat(jdbc.queryForObject("select count(*) from m_savings_account_transaction", Integer.class)).isEqualTo(2);
                    assertThat(jdbc.queryForObject("select count(*) from m_savings_account_transaction where is_reversed", Integer.class))
                            .isEqualTo(1);
                }
                // Match the writer's rollbackFor = Exception.class despite TransactionTemplate's unchecked callback.
                throw new IllegalStateException(failure);
            }
        });
    }

    private SavingsAccountData snapshot(int amount, long mapping) {
        var rows = jdbc.query("""
                select id, amount, overdraft_amount_derived, is_reversed, transaction_type_enum, transaction_date
                from m_savings_account_transaction where savings_account_id=1 order by id
                """, (rs, n) -> {
            var txn = SavingsAccountTransactionData.create(rs.getLong("id"),
                    SavingsEnumerations.transactionType(SavingsAccountTransactionType.fromInt(rs.getInt("transaction_type_enum"))),
                    null, 1L, null, rs.getObject("transaction_date", LocalDate.class), USD, rs.getBigDecimal("amount"),
                    null, null, rs.getBoolean("is_reversed"), DATE, false, null, DATE, false);
            txn.setOverdraftAmount(rs.getBigDecimal("overdraft_amount_derived"));
            return txn;
        });
        var account = mock(SavingsAccountData.class);
        when(account.getId()).thenReturn(1L);
        when(account.getOfficeId()).thenReturn(3L);
        when(account.getVersion()).thenReturn(jdbc.queryForObject("select version from m_savings_account where id=1", Integer.class));
        when(account.getExistingTransactionIds()).thenReturn(rows.stream().map(SavingsAccountTransactionData::getId).collect(Collectors.toSet()));
        when(account.getExistingReversedTransactionIds()).thenReturn(rows.stream().filter(SavingsAccountTransactionData::isReversed)
                .map(SavingsAccountTransactionData::getId).collect(Collectors.toSet()));
        when(account.getCurrency()).thenReturn(USD);
        when(account.getGlAccountIdForInterestOnSavings()).thenReturn(mapping + 1);
        when(account.getGlAccountIdForSavingsControl()).thenReturn(mapping + 2);
        when(account.getGlAccountIdForOverdraftPorfolio()).thenReturn(mapping + 6);
        var summary = mock(SavingsAccountSummaryData.class);
        when(summary.getAccountBalance()).thenReturn(BigDecimal.valueOf(2L - amount));
        when(summary.getTotalOverdraftInterestDerived()).thenReturn(BigDecimal.valueOf(amount));
        when(account.getSummary()).thenReturn(summary);

        // Supply only the recalculation result. Each call gets new DTOs and both pre-reversal ID sets from the database.
        if (rows.stream().noneMatch(t -> !t.isReversed() && t.getAmount().intValueExact() == amount)) {
            rows.stream().filter(t -> !t.isReversed()).forEach(SavingsAccountTransactionData::reverse);
            var charge = SavingsAccountTransactionData.create(null,
                    SavingsEnumerations.transactionType(SavingsAccountTransactionType.OVERDRAFT_INTEREST), null, 1L, null, DATE,
                    USD, BigDecimal.valueOf(amount), null, BigDecimal.valueOf(2L - amount), false, DATE, false, null, DATE, false);
            charge.setOverdraftAmount(BigDecimal.valueOf(amount - 2L));
            charge.setAccountDebit(mapping + 6);
            charge.setAccountCredit(mapping + 5);
            rows.add(charge);
        }
        when(account.getSavingsAccountTransactionData()).thenReturn(rows);
        return account;
    }

    private void assertSummary(int version, int balance) {
        assertThat(committed.queryForObject("select version from m_savings_account where id=1", Integer.class)).isEqualTo(version);
        assertThat(committed.queryForObject("select account_balance_derived from m_savings_account where id=1", BigDecimal.class))
                .isEqualByComparingTo(BigDecimal.valueOf(balance));
        assertThat(committed.queryForObject("select total_overdraft_interest_derived from m_savings_account where id=1", BigDecimal.class))
                .isEqualByComparingTo(BigDecimal.valueOf(2L - balance));
    }

    private long activeId() {
        return committed.queryForObject("select id from m_savings_account_transaction where is_reversed=false", Long.class);
    }

    private List<Leg> journal() {
        return committed.query("""
                select transaction_id,savings_transaction_id,account_id,type_enum,amount
                from acc_gl_journal_entry order by id
                """, (rs, n) -> new Leg(rs.getString(1), rs.getLong(2), rs.getLong(3), rs.getInt(4), rs.getBigDecimal(5).intValueExact()));
    }
}
