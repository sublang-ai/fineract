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
import static org.assertj.core.api.Assertions.tuple;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.startsWith;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.spy;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.apache.fineract.accounting.journalentry.domain.JournalEntryType;
import org.apache.fineract.infrastructure.businessdate.domain.BusinessDateType;
import org.apache.fineract.infrastructure.core.domain.ActionContext;
import org.apache.fineract.infrastructure.core.domain.FineractPlatformTenant;
import org.apache.fineract.infrastructure.core.service.ThreadLocalContextUtil;
import org.apache.fineract.infrastructure.security.service.PlatformSecurityContext;
import org.apache.fineract.organisation.monetary.data.CurrencyData;
import org.apache.fineract.organisation.monetary.domain.MoneyHelper;
import org.apache.fineract.portfolio.account.service.AccountTransfersReadPlatformService;
import org.apache.fineract.portfolio.savings.DepositAccountType;
import org.apache.fineract.portfolio.savings.SavingsAccountTransactionType;
import org.apache.fineract.portfolio.savings.SavingsCompoundingInterestPeriodType;
import org.apache.fineract.portfolio.savings.SavingsInterestCalculationDaysInYearType;
import org.apache.fineract.portfolio.savings.SavingsInterestCalculationType;
import org.apache.fineract.portfolio.savings.SavingsPostingInterestPeriodType;
import org.apache.fineract.portfolio.savings.data.SavingsAccountData;
import org.apache.fineract.portfolio.savings.data.SavingsAccountSummaryData;
import org.apache.fineract.portfolio.savings.data.SavingsAccountTransactionData;
import org.apache.fineract.portfolio.savings.domain.SavingsAccountTransactionDataSummaryWrapper;
import org.apache.fineract.portfolio.savings.domain.SavingsHelper;
import org.apache.fineract.useradministration.domain.AppUser;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.jdbc.core.JdbcTemplate;

@ExtendWith(MockitoExtension.class)
class SavingsSchedularInterestPosterReversalTest {

    private static final LocalDate DATE = LocalDate.of(2026, 9, 30);
    private static final CurrencyData CURRENCY = new CurrencyData("USD", 2, null);
    private static final Long DEBIT = JournalEntryType.DEBIT.getValue().longValue();
    private static final Long CREDIT = JournalEntryType.CREDIT.getValue().longValue();

    @Mock
    private SavingsAccountWritePlatformService writeService;
    @Mock
    private SavingsAccountReadPlatformService readService;
    @Mock
    private JdbcTemplate jdbcTemplate;
    @Mock
    private PlatformSecurityContext securityContext;

    @BeforeEach
    void setUp() {
        ThreadLocalContextUtil.setTenant(new FineractPlatformTenant(1L, "default", "Default", "Asia/Kolkata", null));
        MoneyHelper.initializeTenantRoundingMode("default", 6); // HALF_EVEN
        ThreadLocalContextUtil.setActionContext(ActionContext.DEFAULT);
        ThreadLocalContextUtil.setBusinessDates(new HashMap<>(Map.of(BusinessDateType.BUSINESS_DATE, DATE.plusDays(1))));
        final AppUser user = mock(AppUser.class);
        when(user.getId()).thenReturn(1L);
        when(securityContext.authenticatedUser()).thenReturn(user);
    }

    @AfterEach
    void tearDown() {
        MoneyHelper.clearCacheForTenant("default");
        ThreadLocalContextUtil.reset();
    }

    @Test
    void mirrorsEachStoredPortionUnderTheOldIdAndBooksTheReplacementUnderItsFetchedId() throws Exception {
        final SavingsAccountData account = correctedAccount(1L, 17L, interest(1L, null, 8));
        prepareNewPosting(account);
        // The original split used different accounts. Its two debits to the same expense account must stay separate.
        when(jdbcTemplate.queryForList(anyString(), eq("S17")))
                .thenReturn(List.of(booked(101L, DEBIT, 5), booked(106L, CREDIT, 5), booked(101L, DEBIT, 2), booked(102L, CREDIT, 2)));

        post(List.of(account), 1);

        final List<Object[]> entries = journalRows();
        // Both transaction identifiers, the original GL account, the opposite side and the full amount of each row.
        assertThat(entries).extracting(row -> row[4], row -> row[5], row -> row[0], row -> row[11], row -> row[12])
                .containsExactlyInAnyOrder(tuple("S17", 17L, 101L, CREDIT, BigDecimal.valueOf(5)),
                        tuple("S17", 17L, 106L, DEBIT, BigDecimal.valueOf(5)), tuple("S17", 17L, 101L, CREDIT, BigDecimal.valueOf(2)),
                        tuple("S17", 17L, 102L, DEBIT, BigDecimal.valueOf(2)), tuple("S18", 18L, 201L, DEBIT, BigDecimal.valueOf(8)),
                        tuple("S18", 18L, 202L, CREDIT, BigDecimal.valueOf(8)));
        assertThat(entries).filteredOn(row -> "S17".equals(row[4])).extracting(row -> row[1], row -> row[3], row -> row[14], row -> row[15])
                .containsOnly(tuple(3L, "USD", 2, 1L));
    }

    @ParameterizedTest
    @ValueSource(booleans = { false, true })
    void recalculatingBelowTheMinimumReversesOnlyTheStoredInterest(boolean wasSplit) throws Exception {
        final LocalDate start = DATE.withDayOfMonth(1);
        final SavingsHelper helper = new SavingsHelper(mock(AccountTransfersReadPlatformService.class));
        final SavingsAccountData account = spy(
                SavingsAccountData.lookup(1L, "1", SavingsEnumerations.depositType(DepositAccountType.SAVINGS_DEPOSIT)));
        when(account.getActivationLocalDate()).thenReturn(start);
        when(account.getCurrency()).thenReturn(CURRENCY);
        when(account.getInterestPostingPeriodTypeId()).thenReturn(SavingsPostingInterestPeriodType.MONTHLY.getValue());
        when(account.getInterestCompoundingPeriodTypeId()).thenReturn(SavingsCompoundingInterestPeriodType.DAILY.getValue());
        when(account.getInterestCalculationDaysInYearTypeId()).thenReturn(SavingsInterestCalculationDaysInYearType.DAYS_365.getValue());
        when(account.getInterestCalculationTypeId()).thenReturn(SavingsInterestCalculationType.DAILY_BALANCE.getValue());
        when(account.getNominalAnnualInterestRate()).thenReturn(BigDecimal.valueOf(5));
        when(account.getMinBalanceForInterestCalculation()).thenReturn(BigDecimal.valueOf(100));
        when(account.getSummary()).thenReturn(new SavingsAccountSummaryData(CURRENCY, null, null, null, null, null, BigDecimal.valueOf(7),
                BigDecimal.valueOf(17), null, null, null, null, null, DATE, null, DATE));
        account.setHelpers(new SavingsAccountTransactionDataSummaryWrapper(), helper);

        // After a deposit correction only 10 remains for September. The previous 7 of interest is still booked.
        account.updateTransactions(
                SavingsAccountTransactionData.create(16L, SavingsEnumerations.transactionType(SavingsAccountTransactionType.DEPOSIT), null,
                        1L, null, start, CURRENCY, BigDecimal.TEN, null, BigDecimal.TEN, false, start, false, null, DATE, false));
        final SavingsAccountTransactionData original = interest(1L, 17L, 7);
        if (wasSplit) {
            // Reallocating the 5 that used to repay overdraft creates a temporary copy of the posting.
            // The same calculation then cancels that copy because the interest due is now zero.
            original.updateOverdraftAmount(BigDecimal.valueOf(5));
        }
        account.updateTransactions(original);
        final SavingsAccountInterestPostingServiceImpl engine = new SavingsAccountInterestPostingServiceImpl(helper);
        when(writeService.postInterest(account, false, null, false)).thenAnswer(invocation -> {
            // The provider collects the opening IDs before the engine mutates the same account.
            final Set<Long> existing = Set.copyOf(account.findCurrentTransactionIdsWithPivotDateConfig());
            final Set<Long> reversed = Set.copyOf(account.findCurrentReversedTransactionIdsWithPivotDateConfig());
            final SavingsAccountData result = engine.postInterest(MoneyHelper.getMathContext(), DATE, false, true, 1, null, false, account);
            result.setExistingTransactionIds(existing);
            result.setExistingReversedTransactionIds(reversed);
            return result;
        });
        when(jdbcTemplate.queryForList(anyString(), eq("S17"))).thenReturn(
                wasSplit ? List.of(booked(101L, DEBIT, 5), booked(106L, CREDIT, 5), booked(101L, DEBIT, 2), booked(102L, CREDIT, 2))
                        : List.of(booked(101L, DEBIT, 7), booked(102L, CREDIT, 7)));
        when(jdbcTemplate.batchUpdate(anyString(), anyList())).thenAnswer(invocation -> {
            final String sql = invocation.getArgument(0);
            assertThat(sql).doesNotStartWith("INSERT INTO m_savings_account_transaction");
            return new int[] { 1 };
        });
        final SavingsSchedularInterestPoster poster = new SavingsSchedularInterestPoster(writeService, jdbcTemplate, readService,
                securityContext);
        poster.setSavingAccounts(List.of(account));
        poster.postInterest();

        assertThat(original.isReversed()).isTrue();
        assertThat(account.getSummary().getAccountBalance()).isEqualByComparingTo(BigDecimal.TEN);
        verifyNoInteractions(readService);
        final List<Object[]> entries = journalRows();
        if (wasSplit) {
            assertThat(entries).extracting(row -> row[4], row -> row[0], row -> row[11], row -> row[12]).containsExactlyInAnyOrder(
                    tuple("S17", 101L, CREDIT, BigDecimal.valueOf(5)), tuple("S17", 106L, DEBIT, BigDecimal.valueOf(5)),
                    tuple("S17", 101L, CREDIT, BigDecimal.valueOf(2)), tuple("S17", 102L, DEBIT, BigDecimal.valueOf(2)));
        } else {
            assertThat(entries).extracting(row -> row[4], row -> row[0], row -> row[11], row -> row[12]).containsExactlyInAnyOrder(
                    tuple("S17", 101L, CREDIT, BigDecimal.valueOf(7)), tuple("S17", 102L, DEBIT, BigDecimal.valueOf(7)));
        }
    }

    @ParameterizedTest
    @ValueSource(booleans = { true, false })
    void correctionToZeroPersistsTheReversalWithoutANewPosting(boolean zeroPlaceholder) throws Exception {
        final SavingsAccountData corrected = correctedAccount(1L, 17L, zeroPlaceholder ? interest(1L, null, 0) : null);
        when(corrected.getCurrency()).thenReturn(CURRENCY);
        when(jdbcTemplate.queryForList(anyString(), eq("S17"))).thenReturn(List.of(booked(101L, DEBIT, 7), booked(102L, CREDIT, 7)));

        post(List.of(corrected), 1);

        verifyNoInteractions(readService);
        verify(jdbcTemplate, never()).batchUpdate(startsWith("INSERT INTO m_savings_account_transaction"), anyList());
        final ArgumentCaptor<List<Object[]>> updates = ArgumentCaptor.captor();
        verify(jdbcTemplate).batchUpdate(startsWith("UPDATE m_savings_account_transaction "), updates.capture());
        assertThat(updates.getValue()).extracting(row -> row[0], row -> row[10]).containsExactly(tuple(true, 17L));
        assertThat(journalRows()).extracting(row -> row[4], row -> row[0], row -> row[11], row -> row[12]).containsExactlyInAnyOrder(
                tuple("S17", 101L, CREDIT, BigDecimal.valueOf(7)), tuple("S17", 102L, DEBIT, BigDecimal.valueOf(7)));
    }

    @Test
    void skipsUnchangedAccountsAndAppliesOnlyCorrectionsThatPassTheVersionCheck() throws Exception {
        final SavingsAccountData stale = correctedAccount(2L, 27L, interest(2L, null, 8));
        final SavingsAccountData unchanged = mock(SavingsAccountData.class);
        when(unchanged.getSavingsAccountTransactionData()).thenReturn(List.of(interest(3L, 37L, 7)));
        when(writeService.postInterest(unchanged, false, null, false)).thenReturn(unchanged);
        final SavingsAccountData corrected = correctedAccount(1L, 17L, null);
        when(corrected.getCurrency()).thenReturn(CURRENCY);
        when(jdbcTemplate.queryForList(anyString(), eq("S17"))).thenReturn(List.of(booked(101L, DEBIT, 7), booked(102L, CREDIT, 7)));

        post(List.of(stale, unchanged, corrected), 0, 1);

        final ArgumentCaptor<List<Object[]>> summaries = ArgumentCaptor.captor();
        verify(jdbcTemplate).batchUpdate(startsWith("update m_savings_account set "), summaries.capture());
        assertThat(summaries.getValue()).extracting(row -> row[15]).containsExactly(2L, 1L);
        verifyNoInteractions(readService);
        verify(jdbcTemplate, never()).queryForList(anyString(), eq("S27"));
        assertThat(journalRows()).extracting(row -> row[4]).containsExactly("S17", "S17");
    }

    @Test
    void rerunWithAnotherPostingDoesNotMirrorAlreadyReversedInterestAgain() throws Exception {
        final SavingsAccountData account = correctedAccount(1L, 17L, interest(1L, null, 8));
        when(account.getExistingReversedTransactionIds()).thenReturn(Set.of(17L));
        prepareNewPosting(account);

        post(List.of(account), 1);

        verify(jdbcTemplate, never()).queryForList(anyString(), eq("S17"));
        assertThat(journalRows()).extracting(row -> row[4]).containsExactly("S18", "S18");
    }

    private SavingsAccountData correctedAccount(long accountId, long oldId, SavingsAccountTransactionData replacement) {
        final SavingsAccountTransactionData original = interest(accountId, oldId, 7);
        original.reverse();
        final SavingsAccountData account = mock(SavingsAccountData.class);
        when(account.getId()).thenReturn(accountId);
        when(account.getSummary()).thenReturn(mock(SavingsAccountSummaryData.class));
        when(account.getExistingTransactionIds()).thenReturn(Set.of(oldId));
        when(account.getSavingsAccountTransactionData())
                .thenReturn(replacement == null ? List.of(original) : List.of(original, replacement));
        when(writeService.postInterest(account, false, null, false)).thenReturn(account);
        return account;
    }

    private void prepareNewPosting(SavingsAccountData account) {
        when(account.getCurrency()).thenReturn(CURRENCY);
        when(account.isCashBasedAccountingEnabledOnSavingsProduct()).thenReturn(true);
        when(account.getGlAccountIdForInterestOnSavings()).thenReturn(201L);
        when(account.getGlAccountIdForSavingsControl()).thenReturn(202L);
        when(readService.retrieveAllTransactionData(anyList())).thenAnswer(invocation -> {
            final List<String> refs = invocation.getArgument(0);
            final SavingsAccountTransactionData fetched = SavingsAccountTransactionData.create(18L);
            fetched.setRefNo(refs.get(0));
            return List.of(fetched);
        });
    }

    private void post(List<SavingsAccountData> accounts, int... updateCounts) throws Exception {
        when(jdbcTemplate.batchUpdate(anyString(), anyList())).thenReturn(updateCounts);
        final SavingsSchedularInterestPoster poster = new SavingsSchedularInterestPoster(writeService, jdbcTemplate, readService, securityContext);
        poster.setSavingAccounts(accounts);
        poster.postInterest();
    }

    private List<Object[]> journalRows() {
        final ArgumentCaptor<List<Object[]>> rows = ArgumentCaptor.captor();
        verify(jdbcTemplate).batchUpdate(startsWith("INSERT INTO acc_gl_journal_entry"), rows.capture());
        return rows.getValue();
    }

    private static Map<String, Object> booked(long accountId, long type, long amount) {
        return Map.of("account_id", accountId, "type_enum", type, "amount", BigDecimal.valueOf(amount), "currency_code", "USD", "office_id",
                3L, "entity_type_enum", 2, "entity_id", 1L, "transaction_id", "S17", "savings_transaction_id", 17L);
    }

    private static SavingsAccountTransactionData interest(long accountId, Long id, long amount) {
        return SavingsAccountTransactionData.create(id, SavingsEnumerations.transactionType(SavingsAccountTransactionType.INTEREST_POSTING),
                null, accountId, null, DATE, CURRENCY, BigDecimal.valueOf(amount), null, null, false, DATE, false, null, DATE, false);
    }
}
