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

import jakarta.persistence.Column;
import jakarta.persistence.Embedded;
import jakarta.persistence.PostLoad;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Transient;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.io.PrintStream;
import java.lang.reflect.Constructor;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.lang.reflect.Modifier;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.IdentityHashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.apache.fineract.infrastructure.businessdate.domain.BusinessDateType;
import org.apache.fineract.infrastructure.configuration.domain.ConfigurationDomainService;
import org.apache.fineract.infrastructure.core.data.ApiParameterError;
import org.apache.fineract.infrastructure.core.domain.ExternalId;
import org.apache.fineract.infrastructure.core.domain.FineractPlatformTenant;
import org.apache.fineract.infrastructure.core.exception.AbstractPlatformDomainRuleException;
import org.apache.fineract.infrastructure.core.exception.PlatformApiDataValidationException;
import org.apache.fineract.infrastructure.core.service.ThreadLocalContextUtil;
import org.apache.fineract.organisation.monetary.domain.MonetaryCurrency;
import org.apache.fineract.organisation.monetary.domain.MoneyHelper;
import org.apache.fineract.organisation.office.domain.Office;
import org.apache.fineract.portfolio.account.service.AccountTransfersReadPlatformService;
import org.apache.fineract.portfolio.accountdetails.domain.AccountType;
import org.apache.fineract.portfolio.client.domain.Client;
import org.apache.fineract.portfolio.savings.SavingsAccountTransactionType;
import org.apache.fineract.portfolio.savings.SavingsCompoundingInterestPeriodType;
import org.apache.fineract.portfolio.savings.SavingsInterestCalculationDaysInYearType;
import org.apache.fineract.portfolio.savings.SavingsInterestCalculationType;
import org.apache.fineract.portfolio.savings.SavingsPostingInterestPeriodType;
import org.apache.fineract.portfolio.savings.SavingsTransactionBooleanValues;
import org.apache.fineract.portfolio.savings.data.SavingsAccrualData;
import org.apache.fineract.portfolio.savings.domain.SavingsAccount;
import org.apache.fineract.portfolio.savings.domain.SavingsAccountAssembler;
import org.apache.fineract.portfolio.savings.domain.SavingsAccountDomainServiceJpa;
import org.apache.fineract.portfolio.savings.domain.SavingsAccountRepositoryWrapper;
import org.apache.fineract.portfolio.savings.domain.SavingsAccountStatusType;
import org.apache.fineract.portfolio.savings.domain.SavingsAccountTransaction;
import org.apache.fineract.portfolio.savings.domain.SavingsAccountTransactionRepository;
import org.apache.fineract.portfolio.savings.domain.SavingsHelper;
import org.apache.fineract.portfolio.savings.domain.SavingsProduct;
import org.apache.fineract.portfolio.savings.service.SavingsAccountDomainService;
import org.apache.fineract.portfolio.savings.service.SavingsAccountInterestCalculationService;
import org.apache.fineract.portfolio.savings.service.SavingsAccountInterestCalculationServiceImpl;
import org.apache.fineract.portfolio.savings.service.SavingsAccountPostInterestService;
import org.apache.fineract.portfolio.savings.service.SavingsAccountReadPlatformService;
import org.apache.fineract.portfolio.savings.service.SavingsAccrualWritePlatformServiceImpl;
import org.mockito.Mockito;
import org.mockito.stubbing.Answer;

/**
 * The driver of the binding savings-accruals. One process serves a whole run; each line on stdin is one request and gets
 * one line on stdout:
 *
 * <pre>
 * reset                                         -> ok          (forget everything)
 * open &lt;average&gt;                                -> ok          (a fresh account, business date day 1)
 * deposit &lt;effective&gt; &lt;units&gt; &lt;restricted&gt; &lt;nextDay&gt;  -> effect JSON
 * withdraw &lt;effective&gt; &lt;units&gt; &lt;restricted&gt; &lt;nextDay&gt; -> effect JSON
 * accrue &lt;nextDay&gt;                               -> effect JSON
 * </pre>
 *
 * Any failure answers {@code error <text>}. Deposits and withdrawals go through the real
 * {@link SavingsAccountDomainServiceJpa}, accrual runs through the real {@link SavingsAccrualWritePlatformServiceImpl}, both
 * on one real {@link SavingsAccount}. Only their collaborators are stand-ins (review.md). The driver keeps the account's
 * persistent state as a database would between requests: ids and creation times given at save, rows saved apart from the
 * account added to its transactions, transient fields reset and lifecycle callbacks run at each load.
 */
public final class SavingsAccrualsDriver {

    static final LocalDate DAY1 = LocalDate.of(2026, 1, 12);
    static final BigDecimal UNIT = new BigDecimal("500.00");
    static final BigDecimal INTEREST_UNIT = new BigDecimal("0.50");
    static final DateTimeFormatter FMT = DateTimeFormatter.ofPattern("dd MMMM yyyy");
    static final OffsetDateTime AUDIT_START = OffsetDateTime.of(2026, 1, 12, 9, 0, 0, 0, ZoneOffset.UTC);
    static final Answer<Object> UNEXPECTED = invocation -> {
        throw new IllegalStateException("unexpected call of a stand-in: " + invocation.getMethod());
    };

    // the sequence's state
    private LocalDate businessDate;
    private SavingsAccount account;
    private long nextId;
    private long auditSeconds;
    /** rows saved through the transaction repository; a reload of the account's transactions finds them */
    private final Map<SavingsAccountTransaction, Boolean> savedApart = new IdentityHashMap<>();

    private SavingsAccountDomainServiceJpa domainService;
    private SavingsAccrualWritePlatformServiceImpl accrualService;

    public static void main(String[] args) throws Exception {
        final PrintStream out = new PrintStream(new java.io.FileOutputStream(java.io.FileDescriptor.out), true, StandardCharsets.UTF_8);
        // production logging and library chatter must not reach the reply stream
        System.setOut(System.err);
        final SavingsAccrualsDriver driver = new SavingsAccrualsDriver();
        final BufferedReader in = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.UTF_8));
        String line;
        while ((line = in.readLine()) != null) {
            String reply;
            try {
                reply = driver.handle(line.trim().split(" "));
            } catch (Throwable e) {
                reply = "error " + describe(e).replace('\n', ' ');
            }
            out.println(reply);
        }
    }

    private String handle(String[] words) throws Exception {
        switch (words[0]) {
            case "reset":
                reset();
                return "ok";
            case "open":
                open(Boolean.parseBoolean(words[1]));
                return "ok";
            case "deposit":
            case "withdraw":
                requireOpen();
                move(words[0].equals("deposit"), Integer.parseInt(words[1]), Integer.parseInt(words[2]), Boolean.parseBoolean(words[3]),
                        Boolean.parseBoolean(words[4]));
                return effect();
            case "accrue":
                requireOpen();
                accrue(Boolean.parseBoolean(words[1]));
                return effect();
            default:
                throw new IllegalArgumentException("unknown request " + String.join(" ", words));
        }
    }

    private void requireOpen() {
        if (account == null) {
            throw new IllegalStateException("no account: open must come first");
        }
    }

    private void reset() {
        account = null;
        domainService = null;
        accrualService = null;
        savedApart.clear();
        nextId = 0;
        auditSeconds = 0;
        businessDate = DAY1;
        ThreadLocalContextUtil.reset();
    }

    // ---------------------------------------------------------------- the fixture

    private void open(boolean average) throws Exception {
        if (account != null) {
            throw new IllegalStateException("open twice in one sequence");
        }
        reset();
        ThreadLocalContextUtil.setTenant(new FineractPlatformTenant(1L, "default", "Default", "UTC", null));
        setBusinessDate(DAY1);
        MoneyHelper.initializeTenantRoundingMode("default", RoundingMode.HALF_EVEN.ordinal());

        final MonetaryCurrency currency = new MonetaryCurrency("USD", 2, 0);
        final SavingsProduct product = construct(SavingsProduct.class);
        set(product, "currency", currency);
        set(product, "accountingRule", 3); // AccountingRuleType.ACCRUAL_PERIODIC
        set(product, "allowOverdraft", false);
        set(product, "withHoldTax", false);
        set(product, "id", 1L);

        // the account's holder: an active client of the head office, both opened before day 1
        final Office office = Office.headOffice("Head Office", DAY1.minusYears(1), ExternalId.empty());
        set(office, "id", 1L);
        final Client client = Mockito.mock(Client.class);
        Mockito.doReturn(1L).when(client).getId();
        Mockito.doReturn(1L).when(client).officeId();
        Mockito.doReturn(office).when(client).getOffice();
        Mockito.doReturn(true).when(client).isActive();
        Mockito.doReturn(DAY1.minusYears(1)).when(client).getActivationDate();
        Mockito.doReturn(null).when(client).getOfficeJoiningDate();

        final SavingsInterestCalculationType calculation = average ? SavingsInterestCalculationType.AVERAGE_DAILY_BALANCE
                : SavingsInterestCalculationType.DAILY_BALANCE;
        // the product's terms copied into the account, as the account assembler does on submission
        final SavingsAccount created = SavingsAccount.createNewApplicationForSubmittal(client, null, product, null, "000000001",
                ExternalId.empty(), AccountType.INDIVIDUAL, DAY1, null, new BigDecimal("36.5"), SavingsCompoundingInterestPeriodType.DAILY,
                SavingsPostingInterestPeriodType.MONTHLY, calculation, SavingsInterestCalculationDaysInYearType.DAYS_365, null, null, null,
                false, Set.of(), false, null, false, null, null, false, null, null, false);
        // approval and activation on day 1, as the approve and activate commands leave the account
        set(created, "status", SavingsAccountStatusType.ACTIVE.getValue());
        set(created, "approvedOnDate", DAY1);
        set(created, "activatedOnDate", DAY1);
        set(created, "lockedInUntilDate", null);
        set(created, "depositType", 100); // the discriminator column of a savings deposit
        account = created;
        nextId = 0;
        save(account); // the account row, id 1
        afterCommit();

        wire();
    }

    /** The production services with stand-ins for their collaborators, matched to each constructor by parameter type. */
    private void wire() throws Exception {
        final SavingsAccountRepositoryWrapper accounts = Mockito.mock(SavingsAccountRepositoryWrapper.class, UNEXPECTED);
        Mockito.doAnswer(i -> save(i.getArgument(0))).when(accounts).saveAndFlush(Mockito.any());
        Mockito.doAnswer(i -> save(i.getArgument(0))).when(accounts).save(Mockito.any());

        final SavingsAccountTransactionRepository transactions = Mockito.mock(SavingsAccountTransactionRepository.class, UNEXPECTED);
        Mockito.doAnswer(i -> saveApart(i.getArgument(0))).when(transactions).saveAndFlush(Mockito.any());
        Mockito.doAnswer(i -> saveApart(i.getArgument(0))).when(transactions).save(Mockito.any());
        Mockito.doAnswer(i -> {
            final List<SavingsAccountTransaction> saved = new ArrayList<>();
            for (Object t : (Iterable<?>) i.getArgument(0)) {
                saved.add(saveApart((SavingsAccountTransaction) t));
            }
            return saved;
        }).when(transactions).saveAllAndFlush(Mockito.any());

        final ConfigurationDomainService configuration = Mockito.mock(ConfigurationDomainService.class, UNEXPECTED);
        // the values of a freshly seeded tenant
        Mockito.doReturn(1).when(configuration).retrieveFinancialYearBeginningMonth();
        Mockito.doReturn(false).when(configuration).isSavingsInterestPostingAtCurrentPeriodEnd();
        Mockito.doReturn(0L).when(configuration).retrieveRelaxingDaysConfigForPivotDate();
        Mockito.doReturn(false).when(configuration).isRelaxingDaysConfigForPivotDateEnabled();
        Mockito.doReturn(false).when(configuration).isReversalTransactionAllowed();
        Mockito.doReturn(false).when(configuration).isForceWithdrawalOnSavingsAccountEnabled();
        Mockito.doReturn(0L).when(configuration).getForceWithdrawalOnSavingsAccountLimit();

        final AccountTransfersReadPlatformService transfersRead = Mockito.mock(AccountTransfersReadPlatformService.class, UNEXPECTED);
        Mockito.doReturn(List.of()).when(transfersRead).fetchPostInterestTransactionIds(Mockito.any());
        final SavingsHelper savingsHelper = wireConstructor(SavingsHelper.class, Map.of(AccountTransfersReadPlatformService.class, transfersRead));

        final SavingsAccountInterestCalculationService interest = new SavingsAccountInterestCalculationServiceImpl(savingsHelper);

        final Map<Class<?>, Object> parts = new HashMap<>();
        parts.put(SavingsAccountRepositoryWrapper.class, accounts);
        parts.put(SavingsAccountTransactionRepository.class, transactions);
        parts.put(ConfigurationDomainService.class, configuration);
        parts.put(SavingsAccountInterestCalculationService.class, interest);
        parts.put(SavingsHelper.class, savingsHelper);
        // never reached while no interest was posted: a call would be a path this binding does not drive
        parts.put(SavingsAccountPostInterestService.class, Mockito.mock(SavingsAccountPostInterestService.class, UNEXPECTED));
        domainService = wireConstructor(SavingsAccountDomainServiceJpa.class, parts);

        final SavingsAccountReadPlatformService reads = Mockito.mock(SavingsAccountReadPlatformService.class, UNEXPECTED);
        Mockito.doAnswer(i -> accrualCandidates(i.getArgument(0))).when(reads).retrievePeriodicAccrualData(Mockito.any(), Mockito.any());
        final SavingsAccountAssembler assembler = Mockito.mock(SavingsAccountAssembler.class, UNEXPECTED);
        Mockito.doAnswer(i -> {
            if (!account.getId().equals(i.getArgument(0)) || (Boolean) i.getArgument(1)) {
                throw new IllegalStateException("assembleFrom" + List.of(i.getArguments()) + " is not emulated");
            }
            return account;
        }).when(assembler).assembleFrom(Mockito.any(), Mockito.anyBoolean());
        final SavingsAccountDomainService journal = Mockito.mock(SavingsAccountDomainService.class, UNEXPECTED);
        Mockito.doNothing().when(journal).postJournalEntries(Mockito.any(), Mockito.any(), Mockito.any(), Mockito.anyBoolean());

        final Map<Class<?>, Object> accrualParts = new HashMap<>();
        accrualParts.put(SavingsAccountReadPlatformService.class, reads);
        accrualParts.put(SavingsAccountAssembler.class, assembler);
        accrualParts.put(SavingsAccountRepositoryWrapper.class, accounts);
        accrualParts.put(SavingsHelper.class, savingsHelper);
        accrualParts.put(ConfigurationDomainService.class, configuration);
        accrualParts.put(SavingsAccountDomainService.class, journal);
        accrualService = wireConstructor(SavingsAccrualWritePlatformServiceImpl.class, accrualParts);
    }

    /**
     * What SavingsAccountRepository.findAccrualData selects for this account: an active account with a positive rate on a
     * periodic accrual product (fixed here) whose accrued-till date is not after the run's date, with that date as stored.
     */
    private List<SavingsAccrualData> accrualCandidates(LocalDate tillDate) throws Exception {
        final LocalDate accruedTill = (LocalDate) get(account, "accruedTillDate");
        final boolean eligible = account.getStatus() == SavingsAccountStatusType.ACTIVE
                && account.getNominalAnnualInterestRate().signum() > 0 && (accruedTill == null || !accruedTill.isAfter(tillDate));
        if (!eligible) {
            return List.of();
        }
        // no interest receivable mapping (financial account type 18) is needed by a product without overdraft
        return List.of(new SavingsAccrualData(account.getId(), account.getAccountNumber(), accruedTill, false, false, 100));
    }

    // ---------------------------------------------------------------- events

    private void move(boolean deposit, int effective, int units, boolean restricted, boolean nextDay) throws Exception {
        if (nextDay) {
            setBusinessDate(businessDate.plusDays(1));
        }
        final LocalDate date = DAY1.plusDays(effective - 1L);
        final BigDecimal amount = UNIT.multiply(BigDecimal.valueOf(units));
        load(restricted);
        if (deposit) {
            // as SavingsAccountWritePlatformServiceJpaRepositoryImpl.deposit calls it: a regular deposit, not a transfer
            domainService.handleDeposit(account, FMT, date, amount, null, false, true, restricted);
        } else {
            // as SavingsAccountWritePlatformServiceJpaRepositoryImpl.withdrawal calls it
            final SavingsTransactionBooleanValues flags = new SavingsTransactionBooleanValues(false, true, true, false, false);
            domainService.handleWithdrawal(account, FMT, date, amount, null, flags, restricted);
        }
        afterCommit();
    }

    private void accrue(boolean nextDay) throws Exception {
        if (nextDay) {
            setBusinessDate(businessDate.plusDays(1));
        }
        load(false); // assembleFrom(id, false): the full history, no transient list
        // the job and the close-of-business step both pass the business date
        accrualService.addAccrualEntries(account, businessDate);
        afterCommit();
    }

    private void setBusinessDate(LocalDate date) {
        businessDate = date;
        final HashMap<BusinessDateType, LocalDate> dates = new HashMap<>();
        dates.put(BusinessDateType.BUSINESS_DATE, date);
        dates.put(BusinessDateType.COB_DATE, date.minusDays(1));
        ThreadLocalContextUtil.setBusinessDates(dates);
    }

    // ---------------------------------------------------------------- persistence as a database round trip

    private Object save(SavingsAccount saved) {
        if (saved != account) {
            throw new IllegalStateException("save of another account");
        }
        if (account.getId() == null) {
            persist(account);
        }
        // CascadeType.ALL on SavingsAccount.transactions
        for (SavingsAccountTransaction t : account.getTransactions()) {
            if (t.getId() == null) {
                persist(t);
            }
        }
        return account;
    }

    private SavingsAccountTransaction saveApart(SavingsAccountTransaction t) {
        if (t.getId() == null) {
            persist(t);
        }
        savedApart.put(t, Boolean.TRUE);
        return t;
    }

    /** What an insert does: an identity id, the auditing fields and the @PrePersist callbacks. */
    private void persist(Object entity) {
        try {
            final Method setId = findMethod(entity.getClass(), "setId", java.io.Serializable.class);
            setId.invoke(entity, ++nextId);
            final OffsetDateTime now = AUDIT_START.plusSeconds(++auditSeconds);
            findMethod(entity.getClass(), "setCreatedDate", OffsetDateTime.class).invoke(entity, now);
            findMethod(entity.getClass(), "setLastModifiedDate", OffsetDateTime.class).invoke(entity, now);
            findMethod(entity.getClass(), "setCreatedBy", Long.class).invoke(entity, 1L);
            findMethod(entity.getClass(), "setLastModifiedBy", Long.class).invoke(entity, 1L);
            callbacks(entity, PrePersist.class);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException(e);
        }
    }

    /**
     * After a request commits, the next request reads the rows back: the account's transactions are every row saved for it,
     * in the @OrderBy("dateOf, createdDate, id") order.
     */
    private void afterCommit() {
        final List<SavingsAccountTransaction> rows = account.getTransactions();
        for (SavingsAccountTransaction t : savedApart.keySet()) {
            if (rows.stream().noneMatch(r -> r == t)) {
                rows.add(t);
            }
        }
        savedApart.clear();
        for (SavingsAccountTransaction t : rows) {
            if (t.getId() == null) {
                throw new IllegalStateException("a transaction of the account was never saved: " + t.getTransactionType());
            }
        }
        rows.sort(Comparator.comparing(SavingsAccountTransaction::getTransactionDate)
                .thenComparing(t -> t.getCreatedDate().orElse(null), Comparator.nullsLast(Comparator.naturalOrder()))
                .thenComparing(SavingsAccountTransaction::getId));
    }

    /**
     * A fresh load of the account for a request: transient fields as a new instance has them, numbers at their column
     * scale, the @PostLoad callbacks run; with restricted reading, the assembler's loading of the transient list.
     */
    private void load(boolean restricted) throws Exception {
        reload(account);
        reload(account.getSummary());
        for (SavingsAccountTransaction t : account.getTransactions()) {
            reload(t);
        }
        if (restricted) {
            // SavingsAccountAssembler.loadTransactionsToSavingsAccount with backdatedTxnsAllowedTill true
            if (account.getSummary().getInterestPostedTillDate() != null) {
                throw new IllegalStateException("loading after the pivot date is not emulated: interest was posted");
            }
            // findAllTransactions -> SavingsAccountTransactionRepository.findBySavingsAccount: every row, in id order
            final List<SavingsAccountTransaction> all = new ArrayList<>(account.getTransactions());
            all.sort(Comparator.comparing(SavingsAccountTransaction::getId));
            account.setSavingsAccountTransactions(all);
        }
    }

    private static void reload(Object entity) throws Exception {
        final Object fresh = construct(entity.getClass());
        for (Class<?> c = entity.getClass(); c != Object.class; c = c.getSuperclass()) {
            for (Field f : c.getDeclaredFields()) {
                if (Modifier.isStatic(f.getModifiers())) {
                    continue;
                }
                f.setAccessible(true);
                if (f.isAnnotationPresent(Transient.class)) {
                    f.set(entity, f.get(fresh));
                } else if (f.getType() == BigDecimal.class && f.isAnnotationPresent(Column.class) && f.get(entity) != null) {
                    final Column column = f.getAnnotation(Column.class);
                    if (column.scale() > 0) {
                        f.set(entity, ((BigDecimal) f.get(entity)).setScale(column.scale(), RoundingMode.HALF_EVEN));
                    }
                } else if (f.isAnnotationPresent(Embedded.class) && f.get(entity) == null) {
                    throw new IllegalStateException("null embedded " + f);
                }
            }
        }
        callbacks(entity, PostLoad.class);
    }

    // ---------------------------------------------------------------- the effect

    private String effect() {
        final Map<LocalDate, List<BigDecimal>> live = new LinkedHashMap<>();
        boolean odd = false;
        int otherDays = 0;
        for (SavingsAccountTransaction t : account.getTransactions()) {
            if (t.getTransactionType() != SavingsAccountTransactionType.ACCRUAL || t.isReversed()) {
                continue;
            }
            final BigDecimal amount = t.getAmount();
            if (amount.remainder(INTEREST_UNIT).signum() != 0) {
                odd = true;
            }
            final long day = t.getTransactionDate().toEpochDay() - DAY1.toEpochDay() + 1;
            if (day < 1 || day > 3) {
                otherDays++;
            } else {
                live.computeIfAbsent(t.getTransactionDate(), d -> new ArrayList<>()).add(amount);
            }
        }
        final StringBuilder json = new StringBuilder("{");
        int extra = otherDays;
        for (int day = 1; day <= 3; day++) {
            final List<BigDecimal> rows = live.getOrDefault(DAY1.plusDays(day - 1L), List.of());
            final BigDecimal total = rows.stream().reduce(BigDecimal.ZERO, BigDecimal::add);
            final int units = total.divide(INTEREST_UNIT, 0, RoundingMode.FLOOR).intValueExact();
            extra += Math.max(0, rows.size() - 1);
            json.append("\"day").append(day).append("\":").append(within(units, 20, "day" + day)).append(',');
        }
        json.append("\"extra\":").append(within(extra, 6, "extra")).append(",\"odd\":").append(odd).append('}');
        return json.toString();
    }

    private String within(int value, int max, String name) {
        if (value < 0 || value > max) {
            throw new IllegalStateException(name + " " + value + " is outside 0.." + max + "; live accruals " + accruals());
        }
        return Integer.toString(value);
    }

    private String accruals() {
        final StringBuilder s = new StringBuilder();
        for (SavingsAccountTransaction t : account.getTransactions()) {
            if (t.getTransactionType() == SavingsAccountTransactionType.ACCRUAL) {
                s.append(t.getTransactionDate()).append('=').append(t.getAmount().stripTrailingZeros().toPlainString())
                        .append(t.isReversed() ? "(reversed) " : " ");
            }
        }
        return s.toString().trim();
    }

    // ---------------------------------------------------------------- reflection for the fixture and the stand-ins

    /** Build a production service through its one constructor, giving each parameter a prepared part or a passive mock. */
    @SuppressWarnings("unchecked")
    static <T> T wireConstructor(Class<T> type, Map<Class<?>, Object> parts) throws Exception {
        final Constructor<?>[] constructors = type.getConstructors();
        if (constructors.length != 1) {
            throw new IllegalStateException(type + " has " + constructors.length + " public constructors");
        }
        final Class<?>[] params = constructors[0].getParameterTypes();
        final Object[] args = new Object[params.length];
        for (int i = 0; i < params.length; i++) {
            args[i] = parts.containsKey(params[i]) ? parts.get(params[i]) : Mockito.mock(params[i]);
        }
        return (T) constructors[0].newInstance(args);
    }

    static <T> T construct(Class<T> type) throws Exception {
        final Constructor<T> c = type.getDeclaredConstructor();
        c.setAccessible(true);
        return c.newInstance();
    }

    static void set(Object target, String name, Object value) throws Exception {
        final Field f = field(target.getClass(), name);
        f.setAccessible(true);
        f.set(target, value);
    }

    static Object get(Object target, String name) throws Exception {
        final Field f = field(target.getClass(), name);
        f.setAccessible(true);
        return f.get(target);
    }

    static Field field(Class<?> type, String name) throws NoSuchFieldException {
        for (Class<?> c = type; c != null; c = c.getSuperclass()) {
            try {
                return c.getDeclaredField(name);
            } catch (NoSuchFieldException e) {
                // look further up
            }
        }
        throw new NoSuchFieldException(type.getName() + "." + name);
    }

    static Method findMethod(Class<?> type, String name, Class<?> parameter) throws NoSuchMethodException {
        for (Class<?> c = type; c != null; c = c.getSuperclass()) {
            for (Method m : c.getDeclaredMethods()) {
                if (m.getName().equals(name) && m.getParameterCount() == 1 && m.getParameterTypes()[0].isAssignableFrom(parameter)) {
                    m.setAccessible(true);
                    return m;
                }
            }
        }
        throw new NoSuchMethodException(type.getName() + "." + name + "(" + parameter.getName() + ")");
    }

    static void callbacks(Object entity, Class<? extends java.lang.annotation.Annotation> annotation) {
        final List<Class<?>> hierarchy = new ArrayList<>();
        for (Class<?> c = entity.getClass(); c != Object.class; c = c.getSuperclass()) {
            hierarchy.add(0, c);
        }
        try {
            for (Class<?> c : hierarchy) {
                for (Method m : c.getDeclaredMethods()) {
                    if (m.isAnnotationPresent(annotation)) {
                        m.setAccessible(true);
                        m.invoke(entity);
                    }
                }
            }
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException(e);
        }
    }

    static String describe(Throwable e) {
        Throwable cause = e;
        while (cause instanceof java.lang.reflect.InvocationTargetException && cause.getCause() != null) {
            cause = cause.getCause();
        }
        final StringBuilder s = new StringBuilder(cause.getClass().getSimpleName()).append(": ").append(cause.getMessage());
        if (cause instanceof PlatformApiDataValidationException validation) {
            for (ApiParameterError error : validation.getErrors()) {
                s.append(" [").append(error.getUserMessageGlobalisationCode()).append(": ").append(error.getDefaultUserMessage())
                        .append(']');
            }
        } else if (cause instanceof AbstractPlatformDomainRuleException rule) {
            s.append(" [").append(rule.getGlobalisationMessageCode()).append(": ").append(rule.getDefaultUserMessage()).append(']');
        }
        final StackTraceElement[] trace = cause.getStackTrace();
        for (int i = 0; i < Math.min(6, trace.length); i++) {
            s.append(" at ").append(trace[i]);
        }
        if (cause.getCause() != null && cause.getCause() != cause) {
            s.append(" caused by ").append(describe(cause.getCause()));
        }
        return s.toString();
    }
}
