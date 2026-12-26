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

import java.lang.reflect.*;
import java.math.BigDecimal;
import java.time.*;
import java.util.*;
import java.util.function.Predicate;
import java.util.stream.*;
import org.apache.fineract.accounting.common.AccountingRuleType;
import org.apache.fineract.infrastructure.businessdate.domain.BusinessDateType;
import org.apache.fineract.infrastructure.configuration.service.BackdatedTransactionValidationService;
import org.apache.fineract.infrastructure.core.api.JsonCommand;
import org.apache.fineract.infrastructure.core.domain.*;
import org.apache.fineract.infrastructure.core.service.ThreadLocalContextUtil;
import org.apache.fineract.organisation.monetary.domain.*;
import org.apache.fineract.organisation.office.domain.Office;
import org.apache.fineract.portfolio.account.PortfolioAccountType;
import org.apache.fineract.portfolio.account.data.AccountTransferDTO;
import org.apache.fineract.portfolio.account.domain.*;
import org.apache.fineract.portfolio.account.service.*;
import org.apache.fineract.portfolio.accountdetails.domain.AccountType;
import org.apache.fineract.portfolio.client.domain.*;
import org.apache.fineract.portfolio.savings.*;
import org.apache.fineract.portfolio.savings.data.SavingsAccountTransactionDataValidator;
import org.apache.fineract.portfolio.savings.domain.*;
import org.apache.fineract.portfolio.savings.service.*;

/**
 * Runs the unmodified undo service on two live equal transfers. Only the edges are stand-ins: the repositories keep
 * rows in memory (ids and creation times are given on save, as the database does), journal entries and events are
 * dropped, configuration returns the shipped defaults. A stand-in asked for anything it does not list throws.
 */
public class Undo {
    // ---- the in-memory rows
    static final Map<Long, SavingsAccount> accounts = new TreeMap<>();
    static final Map<Long, AccountTransferTransaction> transfers = new TreeMap<>();
    static long nextMovement = 411, nextDetails = 9001, nextTransfer = 301;
    static OffsetDateTime clock = OffsetDateTime.of(2026, 1, 1, 8, 0, 0, 0, ZoneOffset.UTC);
    static final List<String> requests = new ArrayList<>();

    static Object field(Object o, String name) throws Exception { return find(o.getClass(), name).get(o); }
    static void set(Object o, String name, Object v) throws Exception { find(o.getClass(), name).set(o, v); }
    static Field find(Class<?> c, String name) throws Exception {
        for (; c != null; c = c.getSuperclass())
            for (Field f : c.getDeclaredFields()) if (f.getName().equals(name)) { f.setAccessible(true); return f; }
        throw new NoSuchFieldException(name);
    }

    static void store(SavingsAccountTransaction t) {
        if (t.getId() == null) {
            t.setId(nextMovement); nextMovement += 2;
            clock = clock.plusSeconds(1); t.setCreatedDate(clock);
        }
    }
    static SavingsAccount store(SavingsAccount a) { a.getTransactions().forEach(Undo::store); return a; }
    static List<SavingsAccountTransaction> movements() {
        return accounts.values().stream().flatMap(a -> a.getTransactions().stream()).filter(t -> t.getId() != null)
                .sorted(Comparator.comparing(SavingsAccountTransaction::getId)).toList();
    }

    interface Reply { Object to(Method m, Object[] a) throws Throwable; }
    static final Object UNKNOWN = new Object();
    @SuppressWarnings("unchecked")
    static <T> T stand(Class<T> type, Reply reply) {
        return (T) Proxy.newProxyInstance(Undo.class.getClassLoader(), new Class<?>[] { type }, (p, m, a) -> {
            if (m.getDeclaringClass() == Object.class) return switch (m.getName()) {
                case "toString" -> type.getSimpleName(); case "hashCode" -> System.identityHashCode(p); default -> p == a[0]; };
            Object r = reply.to(m, a);
            if (r == UNKNOWN) throw new AssertionError("stand-in " + type.getSimpleName() + " has no " + m.getName());
            return r;
        });
    }
    static List<Object> all(Object iterable) {
        List<Object> out = new ArrayList<>(); ((Iterable<?>) iterable).forEach(out::add); return out;
    }
    /** Builds a real class by its widest constructor: the given collaborators by type, null for the rest. */
    @SuppressWarnings("unchecked")
    static <T> T make(Class<T> type, Object... parts) throws Exception {
        var c = Arrays.stream(type.getDeclaredConstructors()).max(Comparator.comparingInt(Constructor::getParameterCount)).get();
        c.setAccessible(true);
        return (T) c.newInstance(Arrays.stream(c.getParameterTypes())
                .map(p -> Arrays.stream(parts).filter(p::isInstance).findFirst().orElse(null)).toArray());
    }

    static AccountTransfersWritePlatformService transferService;
    static SavingsAccountPostInterestService posting;
    static SavingsAccountDomainService domain;

    static void wire() throws Exception {
        var config = stand(org.apache.fineract.infrastructure.configuration.domain.ConfigurationDomainService.class, (m, a) -> switch (m.getName()) {
            case "isSavingsInterestPostingAtCurrentPeriodEnd", "isReversalTransactionAllowed", "retrievePivotDateConfig",
                    "isRelaxingDaysConfigForPivotDateEnabled", "isBackdatedTransactionsDisallowed",
                    "isForceWithdrawalOnSavingsAccountEnabled", "isNextDayFixedDepositInterestTransferEnabledForPeriodEnd" -> false;
            case "retrieveFinancialYearBeginningMonth" -> 1;
            case "retrieveRelaxingDaysConfigForPivotDate", "getForceWithdrawalOnSavingsAccountLimit" -> 0L;
            default -> UNKNOWN; });
        var context = stand(org.apache.fineract.infrastructure.security.service.PlatformSecurityContext.class, (m, a) -> switch (m.getName()) {
            case "authenticatedUser", "getAuthenticatedUserIfPresent", "validateAccessRights" -> null; default -> UNKNOWN; });
        var accountRows = stand(SavingsAccountRepository.class, (m, a) -> switch (m.getName()) {
            case "findById" -> Optional.ofNullable(accounts.get(a[0]));
            case "findOneLocked" -> accounts.get(a[0]);
            case "findAllLockedOrderedById" -> all(a[0]).stream().map(accounts::get).toList();
            case "findVersionsById" -> all(a[0]).stream().map(i -> new Object[] { i, accounts.get(i).getVersion() }).toList();
            case "save", "saveAndFlush" -> store((SavingsAccount) a[0]);
            default -> UNKNOWN; });
        var movementRows = stand(SavingsAccountTransactionRepository.class, (m, a) -> switch (m.getName()) {
            case "findOneByIdAndSavingsAccountId" -> movements().stream()
                    .filter(t -> t.getId().equals(a[0]) && t.getSavingsAccount().getId().equals(a[1])).findFirst().orElse(null);
            case "findByRefNo" -> movements().stream().filter(t -> a[0].equals(t.getRefNo())).toList();
            case "save", "saveAndFlush" -> { store((SavingsAccountTransaction) a[0]); yield a[0]; }
            default -> UNKNOWN; });
        var transferRows = stand(AccountTransferRepository.class, (m, a) -> switch (m.getName()) {
            case "findById" -> Optional.ofNullable(transfers.get(a[0]));
            // the repository's query: live executions whose from or to movement is one of the ids
            case "findBySavingsTransactionIds" -> { var ids = (Collection<?>) a[0]; yield transfers.values().stream().filter(t -> !t.isReversed()
                    && (ids.contains(t.getFromSavingsTransaction().getId()) || ids.contains(t.getToSavingsTransaction().getId()))).toList(); }
            case "saveAll" -> all(a[0]);
            default -> UNKNOWN; });
        var detailRows = stand(AccountTransferDetailRepository.class, (m, a) -> { if (!m.getName().equals("saveAndFlush")) return UNKNOWN;
            var d = (AccountTransferDetails) a[0]; if (d.getId() == null) d.setId(nextDetails++);
            for (var t : d.getAccountTransferTransactions()) if (t.getId() == null) { t.setId(nextTransfer); nextTransfer += 8; transfers.put(t.getId(), t); }
            return d; });
        var journal = stand(org.apache.fineract.accounting.journalentry.service.JournalEntryWritePlatformService.class,
                (m, a) -> m.getName().equals("createJournalEntriesForSavings") ? null : UNKNOWN);
        var events = stand(org.apache.fineract.infrastructure.event.business.service.BusinessEventNotifierService.class,
                (m, a) -> m.getName().startsWith("notify") ? null : UNKNOWN);
        // the ids of interest moved out by an interest transfer: none here
        var transferReads = stand(AccountTransfersReadPlatformService.class,
                (m, a) -> m.getName().startsWith("fetchPostInterestTransactionIds") ? List.of() : UNKNOWN);

        // ---- the real services
        var wrapper = make(SavingsAccountRepositoryWrapper.class, accountRows, movementRows, context);
        var helper = new SavingsHelper(transferReads);
        var calculation = new SavingsAccountInterestCalculationServiceImpl(helper);
        posting = make(SavingsAccountPostInterestServiceImpl.class, calculation);
        var assembler = make(SavingsAccountAssembler.class, helper, wrapper, config);
        var links = new SavingsAccountTransfersServiceImpl(transferRows);
        domain = make(SavingsAccountDomainServiceJpa.class, wrapper, movementRows, journal, config, context, events, links, posting, calculation);
        var validator = make(SavingsAccountTransactionDataValidator.class, config, new BackdatedTransactionValidationService(config));
        var savings = make(SavingsAccountWritePlatformServiceJpaRepositoryImpl.class, context, wrapper, movementRows, assembler, calculation,
                validator, domain, config, events, posting);
        // records each savings undo request, then passes it to the real service
        var recorded = stand(SavingsAccountWritePlatformService.class, (m, a) -> {
            if (m.getName().equals("undoTransaction")) requests.add("account " + a[0] + " movement " + a[1] + " authorized " + a[2]);
            try { return m.invoke(savings, a); } catch (InvocationTargetException e) { throw e.getCause(); } });
        var transferAssembler = new AccountTransferAssembler(make(AccountTransferDetailAssembler.class, assembler));
        transferService = make(AccountTransfersWritePlatformServiceImpl.class, transferAssembler, transferRows, assembler, domain, recorded,
                detailRows, config, context);
    }

    static void today(LocalDate d) {
        ThreadLocalContextUtil.setBusinessDates(new HashMap<>(Map.of(BusinessDateType.BUSINESS_DATE, d, BusinessDateType.COB_DATE, d.minusDays(1))));
    }
    static BigDecimal n(String s) { return new BigDecimal(s); }

    static SavingsAccount open(long id, String rate, boolean overdraft) throws Exception {
        var day = LocalDate.of(2026, 1, 1);
        var office = Office.headOffice("Head", day, ExternalId.empty()); office.setId(1L); set(office, "hierarchy", ".");
        var ctor = Client.class.getDeclaredConstructor(); ctor.setAccessible(true);
        var client = ctor.newInstance(); client.setId(id + 100); set(client, "office", office);
        set(client, "status", ClientStatus.ACTIVE.getValue()); set(client, "officeJoiningDate", day); set(client, "activationDate", day);
        var usd = new MonetaryCurrency("USD", 2, null);
        var limit = overdraft ? n("1000") : null;
        var product = SavingsProduct.createNew("Savings", "S", "", usd, n(rate), SavingsCompoundingInterestPeriodType.DAILY,
                SavingsPostingInterestPeriodType.MONTHLY, SavingsInterestCalculationType.DAILY_BALANCE,
                SavingsInterestCalculationDaysInYearType.DAYS_365, null, null, null, false, AccountingRuleType.NONE, new HashSet<>(),
                overdraft, limit, false, null, false, null, null, null, null, false, null, false, null, null, null);
        product.setId(5L);
        var a = SavingsAccount.createNewApplicationForSubmittal(client, null, product, null, "SA" + id, ExternalId.empty(), AccountType.INDIVIDUAL,
                day, null, n(rate), SavingsCompoundingInterestPeriodType.DAILY, SavingsPostingInterestPeriodType.MONTHLY,
                SavingsInterestCalculationType.DAILY_BALANCE, SavingsInterestCalculationDaysInYearType.DAYS_365, null, null, null, false,
                new HashSet<>(), overdraft, limit, false, null, null, false, null, null, false);
        a.setId(id);
        set(a, "status", SavingsAccountStatusType.ACTIVE.getValue()); set(a, "approvedOnDate", day); set(a, "activatedOnDate", day);
        accounts.put(id, a);
        return a;
    }
    static void deposit(long account, String amount, LocalDate d) {
        domain.handleDeposit(accounts.get(account), null, d, n(amount), null, false, true, false);
    }
    static void withdraw(long account, String amount, LocalDate d) {
        domain.handleWithdrawal(accounts.get(account), null, d, n(amount), null, new SavingsTransactionBooleanValues(false, true, false, false, false), false);
    }
    /** One transfer, by the method the standing-instruction job calls. Returns the public execution id. */
    static Long transfer(String amount, LocalDate d) {
        var before = new HashSet<>(transfers.keySet());
        transferService.transferFunds(new AccountTransferDTO(d, n(amount), PortfolioAccountType.SAVINGS, PortfolioAccountType.SAVINGS, 801L, 802L,
                "recurring", Locale.ENGLISH, null, null, null, null, null, null, AccountTransferType.ACCOUNT_TRANSFER.getValue(), null, null,
                null, null, null, true, false));
        return transfers.keySet().stream().filter(i -> !before.contains(i)).findFirst().orElseThrow();
    }

    record Row(Long id, Long account, String type, LocalDate date, String amount, String share, String balance, boolean reversed) {}
    record Link(Long id, Long details, Long from, Long to, boolean reversed) {}
    static String s(BigDecimal b) { return b == null ? "-" : b.stripTrailingZeros().toPlainString(); }
    static Map<Long, Row> rows() {
        var m = new TreeMap<Long, Row>();
        for (var t : movements()) m.put(t.getId(), new Row(t.getId(), t.getSavingsAccount().getId(), t.getTransactionType().name(),
                t.getTransactionDate(), s(t.getAmount()), s(t.getOverdraftAmount()), s(t.getRunningBalance()), t.isReversed()));
        return m;
    }
    static Map<Long, Link> links() {
        var m = new TreeMap<Long, Link>();
        for (var t : transfers.values()) m.put(t.getId(), new Link(t.getId(), t.getAccountTransferDetails().getId(),
                t.getFromSavingsTransaction().getId(), t.getToSavingsTransaction().getId(), t.isReversed()));
        return m;
    }
    static void show(String title) {
        System.out.println(title);
        rows().values().forEach(r -> System.out.printf("  movement %d  account %d  %-16s %s amount %-6s overdraft share %-4s balance %-7s%s%n",
                r.id, r.account, r.type, r.date, r.amount, r.share, r.balance, r.reversed ? " REVERSED" : ""));
        links().values().forEach(l -> System.out.printf("  execution %d  details %d  withdrawal %d  deposit %d%s%n", l.id, l.details, l.from, l.to,
                l.reversed ? " REVERSED" : ""));
    }

    public static void main(String[] args) throws Exception {
        ThreadLocalContextUtil.setTenant(new FineractPlatformTenant(1L, "default", "default", "UTC", null));
        MoneyHelper.initializeTenantRoundingMode("default", 6);
        wire();
        String history = args[0], which = args[1];
        LocalDate d1 = LocalDate.of(2026, 1, 5), d2 = LocalDate.of(2026, 1, 7), end = d2;
        today(d1);
        String rate = history.endsWith("-no-interest") ? "0" : "5";
        boolean overdraft = history.startsWith("overdraft");
        open(801L, rate, overdraft); open(802L, rate, overdraft);
        switch (history) {
            case "overdraft-source", "overdraft-source-no-interest" -> deposit(801L, "100", d1);
            case "overdraft-source-funded" -> deposit(801L, "500", d1); // control: the balance never goes below zero
            case "overdraft-destination" -> { deposit(801L, "500", d1); withdraw(802L, "100", d1); }
            case "interest-posted", "interest-not-posted" -> { deposit(801L, "1000", d1); deposit(802L, "1000", d1); }
            default -> throw new IllegalArgumentException(history);
        }
        today(d2);
        Long first = transfer("60", d2), second = transfer("60", d2);
        if (history.equals("interest-posted")) {
            end = LocalDate.of(2026, 2, 2); today(end);
            for (var a : accounts.values()) {
                posting.postInterest(a, new java.math.MathContext(15, MoneyHelper.getRoundingMode()), end, false, false, 1, null, false, false);
                store(a);
            }
        }
        for (var a : accounts.values()) if (!((List<?>) field(a, "transactionReplacements")).isEmpty()) throw new AssertionError("setup replaced a movement");
        show("BEFORE (business date " + end + ")");
        var rows = rows(); var links = links();
        Long target = which.equals("first") ? first : second, other = which.equals("first") ? second : first;
        System.out.println("UNDO execution " + target + " (" + which + ")");
        transferService.undo(new JsonCommand(target, null));
        requests.forEach(r -> System.out.println("  request: " + r));
        show("AFTER");

        var own = Set.of(links.get(target).from, links.get(target).to);
        var reversed = rows().values().stream().filter(r -> r.reversed && rows.containsKey(r.id) && !rows.get(r.id).reversed).map(Row::id)
                .collect(Collectors.toCollection(TreeSet::new));
        var extra = new TreeSet<>(reversed); extra.removeAll(own);
        System.out.println("CHECK only the target execution reversed: " + (links().get(target).reversed && !links().get(other).reversed));
        System.out.println("CHECK movements of the target execution: " + new TreeSet<>(own) + "  movements reversed by the undo: " + reversed);
        System.out.println("CHECK reversed beyond the target's two: " + (extra.isEmpty() ? "none"
                : extra.stream().map(i -> i + " " + rows.get(i).type + (links.get(other).from.equals(i) || links.get(other).to.equals(i)
                        ? " (owned by live execution " + other + ")" : "")).collect(Collectors.joining(", "))));
        for (Long id : List.of(target, other)) {
            Link was = links.get(id), is = links().get(id);
            System.out.println("CHECK links of execution " + id + ": " + (was.from.equals(is.from) && was.to.equals(is.to) && was.details.equals(is.details)
                    ? "unchanged" : "CHANGED withdrawal " + was.from + " -> " + is.from + ", deposit " + was.to + " -> " + is.to));
        }
        boolean literal = extra.isEmpty() && reversed.equals(own)
                && Stream.of(target, other).allMatch(i -> links.get(i).from.equals(links().get(i).from) && links.get(i).to.equals(links().get(i).to));
        System.out.println("RESULT " + history + " undo " + which + ": " + (literal ? "as the rule requires" : "differs from the rule's words"));
    }
}
