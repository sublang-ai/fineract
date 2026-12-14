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

import java.beans.Introspector;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.io.PrintStream;
import java.lang.reflect.Constructor;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.apache.fineract.accounting.closure.domain.GLClosureRepository;
import org.apache.fineract.accounting.common.AccountingConstants.AccrualAccountsForSavings;
import org.apache.fineract.accounting.common.AccountingConstants.CashAccountsForSavings;
import org.apache.fineract.accounting.common.AccountingConstants.FinancialActivity;
import org.apache.fineract.accounting.financialactivityaccount.domain.FinancialActivityAccount;
import org.apache.fineract.accounting.financialactivityaccount.domain.FinancialActivityAccountRepositoryWrapper;
import org.apache.fineract.accounting.glaccount.domain.GLAccount;
import org.apache.fineract.accounting.journalentry.domain.JournalEntry;
import org.apache.fineract.accounting.journalentry.domain.JournalEntryRepository;
import org.apache.fineract.accounting.journalentry.service.AccountingProcessorForSavingsFactory;
import org.apache.fineract.accounting.journalentry.service.AccountingProcessorHelperImpl;
import org.apache.fineract.accounting.journalentry.service.AccrualBasedAccountingProcessorForSavings;
import org.apache.fineract.accounting.journalentry.service.CashBasedAccountingProcessorForSavings;
import org.apache.fineract.accounting.journalentry.service.JournalEntryWritePlatformServiceImpl;
import org.apache.fineract.accounting.producttoaccountmapping.domain.ProductToGLAccountMapping;
import org.apache.fineract.accounting.producttoaccountmapping.domain.ProductToGLAccountMappingRepository;
import org.apache.fineract.infrastructure.core.persistence.FlushModeHandler;
import org.apache.fineract.infrastructure.event.business.service.BusinessEventNotifierService;
import org.apache.fineract.organisation.office.domain.Office;
import org.apache.fineract.organisation.office.domain.OfficeRepository;
import org.apache.fineract.portfolio.PortfolioProductType;
import org.apache.fineract.portfolio.account.service.AccountTransfersReadPlatformService;
import org.apache.fineract.portfolio.client.domain.ClientTransactionRepository;
import org.apache.fineract.portfolio.savings.SavingsAccountTransactionType;
import org.apache.fineract.portfolio.savings.service.SavingsEnumerations;
import org.springframework.context.ApplicationContext;

/**
 * Causes the guard's events on Fineract's savings accounting, as the harness compiled it, and reports the journal entries
 * it booked. One request a line on standard input, one reply a line on standard output:
 *
 * <pre>
 * start                                       a fresh wiring: products, GL accounts, repositories, services
 * event &lt;type&gt; &lt;accrual&gt; &lt;transfer&gt; &lt;amount&gt; &lt;overdrawn&gt; &lt;settlement&gt;
 *     books one movement through the accounting bridge or scheduled writer and replies
 *     {"overdraftControl":n,"savingsControl":n,"contra":n,"contraAmount":n}
 * </pre>
 *
 * Every reply that is no effect starts with "error ".
 */
public final class Driver {

    static final long OFFICE = 1L;
    static final long SAVINGS_ACCOUNT = 7L;
    static final long TRANSACTION = 11L;
    static final long CASH_PRODUCT = 1L;
    static final long ACCRUAL_PRODUCT = 2L;
    static final String CURRENCY = "USD";
    static final LocalDate DATE = LocalDate.of(2026, 1, 15);

    /** The GL account each product maps to each of its account types, and the organization to each financial activity. */
    final Map<Long, Map<Integer, GLAccount>> productAccounts = new LinkedHashMap<>();
    final Map<Integer, GLAccount> activityAccounts = new LinkedHashMap<>();
    final List<JournalEntry> saved = new ArrayList<>();
    JournalEntryWritePlatformServiceImpl service;

    public static void main(final String[] args) throws Exception {
        final BufferedReader in = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.UTF_8));
        final PrintStream out = new PrintStream(System.out, true, StandardCharsets.UTF_8);
        Driver driver = null;
        for (String line = in.readLine(); line != null; line = in.readLine()) {
            final String[] w = line.trim().split(" ");
            try {
                if (w[0].equals("start")) {
                    driver = new Driver();
                    driver.wire();
                    out.println("ok");
                } else if (w[0].equals("event") && driver != null && w.length == 7) {
                    out.println(driver.book(w[1], Boolean.parseBoolean(w[2]), Boolean.parseBoolean(w[3]), Integer.parseInt(w[4]),
                            Integer.parseInt(w[5]), Boolean.parseBoolean(w[6])));
                } else {
                    out.println("error unknown request: " + line);
                }
            } catch (Throwable t) {
                Throwable cause = t;
                while (cause.getCause() != null) {
                    cause = cause.getCause();
                }
                out.println("error " + (cause.getClass().getSimpleName() + ": " + cause.getMessage()).replace('\n', ' '));
            }
        }
    }

    void wire() throws Exception {
        // a cash product maps the cash account types and an accrual product the accrual ones, each to a GL account of its own
        final Map<Integer, GLAccount> cash = new LinkedHashMap<>();
        for (CashAccountsForSavings type : CashAccountsForSavings.values()) {
            cash.put(type.getValue(), new GLAccount(CASH_PRODUCT * 100 + type.getValue(), "cash " + type));
        }
        productAccounts.put(CASH_PRODUCT, cash);
        final Map<Integer, GLAccount> accrual = new LinkedHashMap<>();
        for (AccrualAccountsForSavings type : AccrualAccountsForSavings.values()) {
            accrual.put(type.getValue(), new GLAccount(ACCRUAL_PRODUCT * 100 + type.getValue(), "accrual " + type));
        }
        productAccounts.put(ACCRUAL_PRODUCT, accrual);
        for (FinancialActivity activity : FinancialActivity.values()) {
            activityAccounts.put(activity.getValue(), new GLAccount(9000L + activity.getValue(), "activity " + activity));
        }

        final ProductToGLAccountMappingRepository mappings = new ProductToGLAccountMappingRepository() {

            @Override
            public ProductToGLAccountMapping findByProductIdAndProductTypeAndFinancialAccountTypeAndPaymentTypeId(final Long productId,
                    final int productType, final int financialAccountType, final Long paymentType) {
                return null; // no product maps a payment type
            }

            @Override
            public ProductToGLAccountMapping findCoreProductToFinAccountMapping(final Long productId, final int productType,
                    final int financialAccountType) {
                if (productType != PortfolioProductType.SAVING.getValue()) {
                    return null;
                }
                final GLAccount account = productAccounts.getOrDefault(productId, Map.of()).get(financialAccountType);
                return account == null ? null : new ProductToGLAccountMapping(account);
            }
        };
        final FinancialActivityAccountRepositoryWrapper activities = type -> {
            final GLAccount account = activityAccounts.get(type);
            if (account == null) {
                throw new IllegalStateException("no GL account mapped to financial activity " + type);
            }
            return new FinancialActivityAccount(account);
        };
        final JournalEntryRepository journal = new JournalEntryRepository() {

            @Override
            public JournalEntry save(final JournalEntry entry) {
                saved.add(entry);
                return entry;
            }

            @Override
            public void flush() {}
        };
        final GLClosureRepository closures = officeId -> null;
        final OfficeRepository offices = Office::new;
        final AccountTransfersReadPlatformService transfers = (transactionId, type) -> false;
        final ClientTransactionRepository clientTransactions = (Collection<Long> ids) -> Set.of();

        final Map<Class<?>, Object> beans = new LinkedHashMap<>();
        beans.put(JournalEntryRepository.class, journal);
        beans.put(ProductToGLAccountMappingRepository.class, mappings);
        beans.put(FinancialActivityAccountRepositoryWrapper.class, activities);
        beans.put(GLClosureRepository.class, closures);
        beans.put(OfficeRepository.class, offices);
        beans.put(AccountTransfersReadPlatformService.class, transfers);
        beans.put(ClientTransactionRepository.class, clientTransactions);
        beans.put(FlushModeHandler.class, new FlushModeHandler());
        // this revision's helper notifies only for loan entries; a savings movement reaching it is a wrong wiring
        beans.put(BusinessEventNotifierService.class, (BusinessEventNotifierService) event -> {
            throw new IllegalStateException("a savings movement raised a loan journal entry event");
        });
        final AccountingProcessorHelperImpl helper = construct(AccountingProcessorHelperImpl.class, beans);
        beans.put(org.apache.fineract.accounting.journalentry.service.AccountingProcessorHelper.class, helper);

        // Spring names a component bean after its class, first letter in lower case
        final Map<String, Object> context = new LinkedHashMap<>();
        for (Class<?> processor : List.of(CashBasedAccountingProcessorForSavings.class, AccrualBasedAccountingProcessorForSavings.class)) {
            context.put(Introspector.decapitalize(processor.getSimpleName()), construct(processor, beans));
        }
        beans.put(ApplicationContext.class, new ApplicationContext() {

            @Override
            public <T> T getBean(final String name, final Class<T> type) {
                final Object bean = context.get(name);
                if (bean == null) {
                    throw new IllegalStateException("no bean named " + name);
                }
                return type.cast(bean);
            }
        });
        beans.put(AccountingProcessorForSavingsFactory.class, construct(AccountingProcessorForSavingsFactory.class, beans));
        this.service = construct(JournalEntryWritePlatformServiceImpl.class, beans);
    }

    String book(final String event, final boolean accrual, final boolean transfer, final int amount, final int overdrawn,
            final boolean settlement) throws Exception {
        final SavingsAccountTransactionType type = switch (event) {
            case "postInterest" -> SavingsAccountTransactionType.INTEREST_POSTING;
            case "chargeOverdraftInterest" -> SavingsAccountTransactionType.OVERDRAFT_INTEREST;
            case "deposit" -> SavingsAccountTransactionType.DEPOSIT;
            case "withdraw" -> SavingsAccountTransactionType.WITHDRAWAL;
            default -> throw new IllegalArgumentException("unknown event " + event);
        };
        if (settlement) {
            if (!accrual || type != SavingsAccountTransactionType.OVERDRAFT_INTEREST) {
                throw new IllegalArgumentException("only an accrual product's overdraft interest can settle a receivable");
            }
            return ScheduledChargeTest.post(this, new ScheduledChargeTest.Charge(true, amount, overdrawn, -overdrawn)).getFirst();
        }
        bridge(type, accrual, transfer, amount, overdrawn, SAVINGS_ACCOUNT);
        return effect(accrual ? ACCRUAL_PRODUCT : CASH_PRODUCT, saved, type == SavingsAccountTransactionType.OVERDRAFT_INTEREST);
    }

    /** Builds one movement's bridge data as SavingsAccount.deriveAccountingBridgeData and SavingsAccountTransaction.toMapData do. */
    void bridge(final SavingsAccountTransactionType type, final boolean accrual, final boolean transfer, final int amount,
            final int overdrawn, final long accountId) {
        final boolean recognition = type == SavingsAccountTransactionType.ACCRUAL;
        final Map<String, Object> transaction = new LinkedHashMap<>();
        transaction.put("id", recognition ? TRANSACTION - 1 : TRANSACTION);
        transaction.put("officeId", OFFICE);
        transaction.put("type", SavingsEnumerations.transactionType(type));
        transaction.put("reversed", false);
        transaction.put("date", recognition ? DATE.minusDays(1) : DATE);
        transaction.put("currencyCode", CURRENCY);
        transaction.put("amount", money(amount));
        transaction.put("overdraftAmount", money(overdrawn));

        final Map<String, Object> bridge = new LinkedHashMap<>();
        bridge.put("savingsId", accountId);
        bridge.put("savingsProductId", accrual ? ACCRUAL_PRODUCT : CASH_PRODUCT);
        bridge.put("currencyCode", CURRENCY);
        bridge.put("officeId", OFFICE);
        bridge.put("cashBasedAccountingEnabled", !accrual);
        bridge.put("accrualBasedAccountingEnabled", accrual);
        bridge.put("isAccountTransfer", transfer);
        bridge.put("accountTransferTransactionIds", Set.of());
        bridge.put("newSavingsTransactions", List.of(transaction));

        saved.clear();
        service.createJournalEntriesForSavings(bridge);
    }

    /** What the booked entries did to each GL account, read at the repository or the JDBC insert. */
    String effect(final long product, final List<JournalEntry> entries, final boolean charge) {
        final Map<Integer, GLAccount> mapped = productAccounts.get(product);
        final GLAccount overdraftControl = mapped.get(CashAccountsForSavings.OVERDRAFT_PORTFOLIO_CONTROL.getValue());
        final GLAccount savingsControl = mapped.get(CashAccountsForSavings.SAVINGS_CONTROL.getValue());
        final Map<GLAccount, BigDecimal> net = new LinkedHashMap<>();
        for (JournalEntry entry : entries) {
            if (entry.isDebitEntry() == entry.isCreditEntry()) {
                throw new IllegalStateException("an entry that is neither one debit nor one credit");
            }
            if (!CURRENCY.equals(entry.getCurrencyCode()) || entry.getAmount() == null || entry.getAmount().signum() <= 0) {
                throw new IllegalStateException("invalid journal currency or amount: " + entry.getCurrencyCode() + " " + entry.getAmount());
            }
            final BigDecimal signed = entry.isDebitEntry() ? entry.getAmount() : entry.getAmount().negate();
            // Never hide offsetting entries inside a net balance.
            final BigDecimal previous = net.get(entry.getGlAccount());
            if (previous != null && previous.signum() != signed.signum()) {
                throw new IllegalStateException("both debit and credit on GL account " + entry.getGlAccount().getId());
            }
            net.merge(entry.getGlAccount(), signed, BigDecimal::add);
        }
        int contraAmount = 0;
        final List<GLAccount> others = new ArrayList<>();
        for (Map.Entry<GLAccount, BigDecimal> e : net.entrySet()) {
            if (e.getKey() != overdraftControl && e.getKey() != savingsControl) {
                others.add(e.getKey());
                contraAmount += whole(e.getValue());
            }
        }
        final int contra = others.isEmpty() ? 0 : others.size() > 1 ? 7 : role(others.get(0), mapped, charge);
        return "{\"overdraftControl\":" + whole(net.getOrDefault(overdraftControl, BigDecimal.ZERO)) + ",\"savingsControl\":"
                + whole(net.getOrDefault(savingsControl, BigDecimal.ZERO)) + ",\"contra\":" + contra + ",\"contraAmount\":"
                + contraAmount + "}";
    }

    /** The contra code of binding.yaml for one GL account other than the two control accounts. */
    int role(final GLAccount account, final Map<Integer, GLAccount> mapped, final boolean charge) {
        if (account == activityAccounts.get(FinancialActivity.LIABILITY_TRANSFER.getValue())) {
            return 2;
        }
        if (account == mapped.get(CashAccountsForSavings.SAVINGS_REFERENCE.getValue())) {
            return 1;
        }
        if (account == mapped.get(CashAccountsForSavings.INTEREST_ON_SAVINGS.getValue())) {
            return 3;
        }
        if (account == mapped.get(AccrualAccountsForSavings.INTEREST_PAYABLE.getValue())) {
            return 4;
        }
        if (account == mapped.get(CashAccountsForSavings.INCOME_FROM_INTEREST.getValue())) {
            return 5;
        }
        if (charge && account == mapped.get(AccrualAccountsForSavings.INTEREST_RECEIVABLE.getValue())) {
            return 8;
        }
        return 6;
    }

    static BigDecimal money(final int units) {
        return BigDecimal.valueOf(units).setScale(6);
    }

    static int whole(final BigDecimal value) {
        return value.stripTrailingZeros().intValueExact();
    }

    /** Calls the one constructor Lombok generated, with the bean of each parameter's type. */
    @SuppressWarnings("unchecked")
    static <T> T construct(final Class<T> type, final Map<Class<?>, Object> beans) throws Exception {
        final Constructor<?>[] constructors = type.getConstructors();
        if (constructors.length != 1) {
            throw new IllegalStateException(type.getSimpleName() + " has " + constructors.length + " public constructors");
        }
        final Class<?>[] params = constructors[0].getParameterTypes();
        final Object[] args = new Object[params.length];
        for (int i = 0; i < params.length; i++) {
            if (!beans.containsKey(params[i])) {
                throw new IllegalStateException(type.getSimpleName() + " needs a " + params[i].getName());
            }
            args[i] = beans.get(params[i]);
        }
        return (T) constructors[0].newInstance(args);
    }
}
