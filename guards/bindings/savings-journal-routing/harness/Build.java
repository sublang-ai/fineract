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

import com.sun.source.tree.AnnotationTree;
import com.sun.source.tree.ClassTree;
import com.sun.source.tree.CompilationUnitTree;
import com.sun.source.tree.ExpressionTree;
import com.sun.source.tree.IdentifierTree;
import com.sun.source.tree.ImportTree;
import com.sun.source.tree.LiteralTree;
import com.sun.source.tree.MemberSelectTree;
import com.sun.source.tree.MethodInvocationTree;
import com.sun.source.tree.MethodTree;
import com.sun.source.tree.Tree;
import com.sun.source.tree.VariableTree;
import com.sun.source.util.JavacTask;
import com.sun.source.util.SourcePositions;
import com.sun.source.util.TreeScanner;
import com.sun.source.util.Trees;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import javax.tools.JavaCompiler;
import javax.tools.JavaFileObject;
import javax.tools.StandardJavaFileManager;
import javax.tools.ToolProvider;

/**
 * Builds the harness of the binding savings-journal-routing in a copy of the project, run from the copy's root as
 * {@code java guards/bindings/savings-journal-routing/harness/Build.java}.
 *
 * Fineract's own source text is taken from the copy and parsed with the JDK's compiler (JavacTask): classes the guard
 * reaches whole are compiled as they stand; of the classes that need far more than the guard reaches, the methods it
 * reaches are cut out of the syntax tree word for word, with every method of the same class they call, the fields those
 * use and the imports they name. Collaborators outside the guard (Spring, JPA repositories, the journal entry entity)
 * are the typed stand-ins under harness/stubs. Lombok 1.18.46, the version Fineract pins, runs as the annotation
 * processor with the project's lombok.config. Every extraction must find what it expects, else the build fails, so a
 * change to the code it reads stops the guard instead of passing unseen.
 */
public final class Build {

    static final Path ROOT = Path.of("").toAbsolutePath();
    static final Path HARNESS = ROOT.resolve("guards/bindings/savings-journal-routing/harness");
    static final Path WORK = ROOT.resolve("build/spex-guard-savings-journal-routing");
    static final Path GEN = WORK.resolve("gen");
    static final Path OUT = WORK.resolve("classes");

    static final String SERVICE = "fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/";
    static final String ACC_SERVICE = "fineract-accounting/src/main/java/org/apache/fineract/accounting/journalentry/service/";
    static final String DATA = "fineract-accounting/src/main/java/org/apache/fineract/accounting/journalentry/data/";
    static final String CORE = "fineract-core/src/main/java/org/apache/fineract/";
    static final String SAVINGS = "fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/";

    /** Classes compiled whole, as they stand in the copy. */
    static final List<String> WHOLE = List.of(SERVICE + "AccrualBasedAccountingProcessorForSavings.java",
            SERVICE + "CashBasedAccountingProcessorForSavings.java", SERVICE + "AccountingProcessorForSavings.java",
            SERVICE + "AccountingProcessorForSavingsFactory.java", CORE + "accounting/common/SavingsInterestPostingLegs.java",
            CORE + "accounting/common/AccountingConstants.java", CORE + "portfolio/PortfolioProductType.java",
            CORE + "portfolio/TransactionEntryType.java", CORE + "portfolio/account/PortfolioAccountType.java",
            CORE + "accounting/journalentry/domain/JournalEntryType.java", CORE + "accounting/glaccount/domain/GLAccountType.java",
            CORE + "portfolio/savings/SavingsAccountTransactionType.java",
            CORE + "portfolio/savings/data/SavingsAccountTransactionEnumData.java", DATA + "SavingsTransactionDTO.java",
            DATA + "SavingsDTO.java", DATA + "ChargePaymentDTO.java", DATA + "TaxPaymentDTO.java");

    /** The helper's methods the guard runs as they stand; every other method the processors call is a refusing stand-in. */
    static final Set<String> HELPER_REAL = Set.of("populateSavingsDtoFromMap", "createCashBasedJournalEntriesAndReversalsForSavings",
            "checkForBranchClosures", "getLatestClosureByBranch", "getOfficeById",
            "createAccrualBasedDebitJournalEntriesAndReversalsForSavings", "createAccrualBasedCreditJournalEntriesAndReversalsForSavings");

    /** The keys of the accounting bridge data the driver writes, which its producers in the savings domain must write too. */
    static final Set<String> BRIDGE_KEYS = Set.of("savingsId", "savingsProductId", "currencyCode", "officeId",
            "cashBasedAccountingEnabled", "accrualBasedAccountingEnabled", "isAccountTransfer", "accountTransferTransactionIds",
            "newSavingsTransactions");
    static final Set<String> TRANSACTION_KEYS = Set.of("id", "officeId", "type", "reversed", "date", "currencyCode", "amount",
            "overdraftAmount");

    static final Path M2 = Path.of(System.getenv().getOrDefault("ROUTING_JARS",
            Path.of(System.getProperty("user.home"), ".m2", "repository").toString()));
    static final Map<Path, String> JARS = Map.of( //
            M2.resolve("org/projectlombok/lombok/1.18.46/lombok-1.18.46.jar"),
            "01f7b1a015e33e2b62d5f5f37053306357ab1415fd181fcba7794f5d198c1126", //
            M2.resolve("org/apache/commons/commons-lang3/3.20.0/commons-lang3-3.20.0.jar"),
            "69e5c9fa35da7a51a5fd2099dfe56a2d8d32cf233e2f6d770e796146440263f4");

    static final JavaCompiler JAVAC = ToolProvider.getSystemJavaCompiler();
    static final List<String> NOTES = new ArrayList<>();

    public static void main(final String[] args) throws Exception {
        try {
            run();
        } catch (BuildFailure e) {
            System.err.println("harness build failed: " + e.getMessage());
            System.exit(1);
        }
    }

    static void run() throws Exception {
        deleteTree(WORK);
        Files.createDirectories(GEN);
        Files.createDirectories(OUT);
        for (var jar : JARS.entrySet()) {
            install(jar.getKey(), jar.getValue());
        }

        for (String path : WHOLE) {
            final Unit unit = Unit.parse(path);
            write(unit.packagePath().resolve(unit.className() + ".java"), unit.text);
            NOTES.add("whole " + path);
        }
        generateHelper();
        generateJournalEntryService();
        generateScheduledWriter();
        generatePartial(CORE + "infrastructure/core/service/MathUtil.java", "public final class MathUtil", mathUtilSeeds(),
                m -> !m.signature().contains("Money") && !m.signature().contains("Currency"));
        generatePartial(CORE + "portfolio/savings/service/SavingsEnumerations.java", "public final class SavingsEnumerations",
                Set.of("transactionType"), m -> true);
        checkProducers();
        compile();
        Files.writeString(WORK.resolve("notes.txt"), String.join("\n", NOTES) + "\n");
        System.out.println("harness built: " + NOTES.size() + " sources");
    }

    // ---------------------------------------------------------------- the helper and its interface

    static void generateHelper() throws IOException {
        final Unit cash = Unit.parse(SERVICE + "CashBasedAccountingProcessorForSavings.java");
        final Unit accrual = Unit.parse(SERVICE + "AccrualBasedAccountingProcessorForSavings.java");
        final Unit service = Unit.parse(SERVICE + "JournalEntryWritePlatformServiceImpl.java");
        final Set<String> called = new LinkedHashSet<>();
        called.addAll(cash.callsOn("helper"));
        called.addAll(accrual.callsOn("helper"));
        for (Member m : service.methods("createJournalEntriesForSavings")) {
            called.addAll(service.callsOn("helper", m.tree));
        }
        if (!called.containsAll(HELPER_REAL)) {
            throw new BuildFailure("the processors no longer call " + diff(HELPER_REAL, called));
        }

        final Unit api = Unit.parse(ACC_SERVICE + "AccountingProcessorHelper.java");
        final List<Member> apiMethods = new ArrayList<>();
        for (String name : called) {
            final List<Member> found = api.methods(name);
            if (found.isEmpty()) {
                throw new BuildFailure("AccountingProcessorHelper declares no " + name);
            }
            apiMethods.addAll(found);
        }
        final StringBuilder apiBody = new StringBuilder();
        for (Member m : apiMethods) {
            apiBody.append("    ").append(m.text.strip()).append("\n\n");
        }
        writeClass(api, "public interface AccountingProcessorHelper", apiBody.toString());
        NOTES.add("interface AccountingProcessorHelper: " + apiMethods.stream().map(Member::signature).toList());

        final Unit impl = Unit.parse(SERVICE + "AccountingProcessorHelperImpl.java");
        final List<Member> kept = new ArrayList<>();
        final StringBuilder stand = new StringBuilder();
        for (Member m : apiMethods) {
            if (HELPER_REAL.contains(m.name)) {
                final List<Member> real = impl.methods(m.name).stream().filter(r -> r.signature().equals(m.signature())).toList();
                if (real.size() != 1) {
                    throw new BuildFailure("AccountingProcessorHelperImpl has " + real.size() + " " + m.signature());
                }
                kept.addAll(real);
            } else {
                final MethodTree t = (MethodTree) m.tree;
                final String params = t.getParameters().stream().map(p -> p.getType() + " " + p.getName())
                        .collect(Collectors.joining(", "));
                stand.append("    public ").append(t.getReturnType()).append(' ').append(t.getName()).append('(').append(params)
                        .append(") {\n        throw new UnsupportedOperationException(\"").append(t.getName())
                        .append(" is not reached by the guard's events\");\n    }\n\n");
                NOTES.add("refusing stand-in AccountingProcessorHelperImpl." + m.signature());
            }
        }
        final List<Member> closure = impl.closure(kept, m -> true);
        writeClass(impl, "@RequiredArgsConstructor\npublic class AccountingProcessorHelperImpl implements AccountingProcessorHelper",
                impl.fieldsFor(closure) + body(closure) + stand, "RequiredArgsConstructor");
        NOTES.add("from AccountingProcessorHelperImpl: " + closure.stream().map(Member::signature).toList());
    }

    static void generateJournalEntryService() throws IOException {
        final Unit service = Unit.parse(SERVICE + "JournalEntryWritePlatformServiceImpl.java");
        final List<Member> seed = service.methods("createJournalEntriesForSavings").stream()
                .filter(m -> m.signature().equals("createJournalEntriesForSavings(Map<String,Object>)")).toList();
        if (seed.size() != 1) {
            throw new BuildFailure("JournalEntryWritePlatformServiceImpl has " + seed.size() + " createJournalEntriesForSavings(Map)");
        }
        final List<Member> closure = service.closure(seed, m -> true);
        writeClass(service, "@RequiredArgsConstructor\npublic class JournalEntryWritePlatformServiceImpl",
                service.fieldsFor(closure) + body(closure), "RequiredArgsConstructor");
        NOTES.add("from JournalEntryWritePlatformServiceImpl: " + closure.stream().map(Member::signature).toList());
    }

    static Set<String> mathUtilSeeds() throws IOException {
        final Set<String> names = new LinkedHashSet<>();
        for (Path file : javaFiles(GEN)) {
            final Unit unit = Unit.parse(file, Files.readString(file));
            names.addAll(unit.callsOn("MathUtil"));
        }
        return names;
    }

    static void generateScheduledWriter() throws IOException {
        final String provider = "fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/";
        final String selector = provider + "SavingsAccountWritePlatformServiceJpaRepositoryImpl.java";
        final Unit writeService = Unit.parse(selector);
        if (writeService.methods("postInterest").stream().noneMatch(m -> m.signature().startsWith("postInterest(SavingsAccountData,")
                && writeService.ownCalls(m.tree).contains("selectAccountId"))) {
            throw new BuildFailure("postInterest(SavingsAccountData,...) must invoke selectAccountId");
        }
        generatePartial(selector, "public class " + writeService.className(), Set.of("selectAccountId"), m -> true);
        final Unit poster = Unit.parse("fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/"
                + "SavingsSchedularInterestPoster.java");
        final String batch = "batchUpdateJournalEntries";
        if (poster.methods(batch).size() != 1 || poster.methods("batchUpdate").stream()
                .noneMatch(m -> poster.ownCalls(m.tree).contains(batch))) {
            throw new BuildFailure("SavingsSchedularInterestPoster.batchUpdate must invoke " + batch);
        }
        final List<String> excluded = List.of("addWithholdTaxJournalEntries", "addJournalEntryReversalsForWithholdTax",
                "addJournalEntryReversalsForInterest");
        final List<Member> closure = poster.closure(poster.methods(batch), m -> !excluded.contains(m.name));
        final String stand = excluded.stream().map(name -> "    private void " + name
                + "(Object... args) { throw new UnsupportedOperationException(\"" + name + "\"); }\n").collect(Collectors.joining());
        writeClass(poster, "@RequiredArgsConstructor\npublic class SavingsSchedularInterestPoster",
                poster.fieldsFor(closure) + body(closure) + stand, "RequiredArgsConstructor");
        NOTES.add("from SavingsSchedularInterestPoster: " + closure.stream().map(Member::signature).toList());
    }

    static void generatePartial(final String path, final String header, final Set<String> seeds,
            final java.util.function.Predicate<Member> usable) throws IOException {
        final Unit unit = Unit.parse(path);
        final List<Member> seed = new ArrayList<>();
        for (String name : seeds) {
            final List<Member> found = unit.methods(name).stream().filter(usable).toList();
            if (found.isEmpty()) {
                throw new BuildFailure(path + " has no usable " + name);
            }
            seed.addAll(found);
        }
        final List<Member> closure = unit.closure(seed, usable);
        writeClass(unit, header, unit.fieldsFor(closure) + body(closure));
        NOTES.add("from " + path + ": " + closure.stream().map(Member::signature).toList());
    }

    /** The producers of the bridge data must write every key the driver writes. */
    static void checkProducers() throws IOException {
        final Unit account = Unit.parse(SAVINGS + "SavingsAccount.java");
        final Set<String> bridge = new LinkedHashSet<>();
        for (Member m : account.methods("deriveAccountingBridgeData")) {
            bridge.addAll(account.putKeys("accountingBridgeData", m.tree));
        }
        if (!bridge.containsAll(BRIDGE_KEYS)) {
            throw new BuildFailure("SavingsAccount.deriveAccountingBridgeData no longer writes " + diff(BRIDGE_KEYS, bridge));
        }
        final Unit transaction = Unit.parse(SAVINGS + "SavingsAccountTransaction.java");
        final Set<String> keys = new LinkedHashSet<>();
        for (Member m : transaction.methods("toMapData")) {
            keys.addAll(transaction.putKeys("thisTransactionData", m.tree));
            if (!m.text.contains("SavingsEnumerations.transactionType(this.typeOf)")) {
                throw new BuildFailure("SavingsAccountTransaction.toMapData no longer takes its type from SavingsEnumerations");
            }
        }
        if (!keys.containsAll(TRANSACTION_KEYS)) {
            throw new BuildFailure("SavingsAccountTransaction.toMapData no longer writes " + diff(TRANSACTION_KEYS, keys));
        }
        NOTES.add("producer keys checked: " + bridge + " " + keys);
    }

    static void compile() throws IOException {
        final List<Path> sources = new ArrayList<>(javaFiles(GEN));
        sources.addAll(javaFiles(HARNESS.resolve("stubs")));
        sources.add(HARNESS.resolve("Driver.java"));
        sources.add(HARNESS.resolve("ScheduledChargeTest.java"));
        sources.add(ROOT.resolve("guard-tests/spex/ProbeRecords.java"));
        final String classPath = JARS.keySet().stream().map(Build::localJar).map(Path::toString).sorted().collect(Collectors.joining(java.io.File.pathSeparator));
        // Lombok reads lombok.config from the folders above each source; the generated sources sit under WORK
        Files.copy(ROOT.resolve("lombok.config"), WORK.resolve("lombok.config"));
        try (StandardJavaFileManager fm = JAVAC.getStandardFileManager(null, null, StandardCharsets.UTF_8)) {
            final Iterable<? extends JavaFileObject> units = fm.getJavaFileObjectsFromPaths(sources);
            final List<String> options = List.of("-d", OUT.toString(), "-cp", classPath, "-processorpath", classPath, "-proc:full",
                    "-implicit:none", "-nowarn", "-Xlint:none", "-encoding", "UTF-8", "--release", "21", "-parameters");
            final Boolean ok = JAVAC.getTask(null, fm, null, options, null, units).call();
            if (!Boolean.TRUE.equals(ok)) {
                throw new BuildFailure("compilation failed");
            }
        }
        // what the driver runs with: the classes and commons-lang3, whose StringUtils the helper calls
        final String runtime = OUT + java.io.File.pathSeparator
                + JARS.keySet().stream().map(Build::localJar).filter(p -> p.getFileName().toString().startsWith("commons-lang3-")).findFirst().orElseThrow();
        Files.writeString(WORK.resolve("classpath.txt"), runtime);
    }

    // ---------------------------------------------------------------- writing

    static String body(final List<Member> members) {
        final StringBuilder b = new StringBuilder();
        for (Member m : members) {
            b.append("    ").append(m.withoutAnnotations().strip()).append("\n\n");
        }
        return b.toString();
    }

    static void writeClass(final Unit unit, final String header, final String body, final String... lombok) throws IOException {
        final StringBuilder b = new StringBuilder();
        b.append("// Generated by the guard harness from ").append(unit.path).append(". Do not edit.\n");
        b.append("package ").append(unit.tree.getPackageName()).append(";\n\n");
        for (String annotation : lombok) {
            b.append("import lombok.").append(annotation).append(";\n");
        }
        for (ImportTree imp : unit.tree.getImports()) {
            final String name = imp.getQualifiedIdentifier().toString();
            final String simple = name.substring(name.lastIndexOf('.') + 1);
            if (Pattern.compile("\\b" + Pattern.quote(simple) + "\\b").matcher(body).find()) {
                b.append(unit.source(imp).strip()).append('\n');
            }
        }
        b.append('\n').append(header).append(" {\n\n").append(body).append("}\n");
        write(unit.packagePath().resolve(unit.className() + ".java"), b.toString());
    }

    static void write(final Path relative, final String text) throws IOException {
        final Path file = GEN.resolve(relative);
        Files.createDirectories(file.getParent());
        Files.writeString(file, text);
    }

    static List<Path> javaFiles(final Path dir) throws IOException {
        try (Stream<Path> s = Files.walk(dir)) {
            return s.filter(p -> p.toString().endsWith(".java")).sorted().toList();
        }
    }

    static void deleteTree(final Path tree) throws IOException {
        if (!Files.exists(tree)) {
            return;
        }
        try (Stream<Path> s = Files.walk(tree)) {
            for (Path p : s.sorted(Comparator.reverseOrder()).toList()) {
                Files.delete(p);
            }
        }
    }

    static Path localJar(Path jar) {
        return WORK.resolve(jar.getFileName());
    }

    // An explicit Maven repository is offline-only. Never write to the user's Maven repository.
    static void install(Path jar, String digest) throws Exception {
        Path cache = Path.of(System.getenv().getOrDefault("XDG_CACHE_HOME",
                Path.of(System.getProperty("user.home"), ".cache").toString()), "fineract-guards", "maven");
        Path cached = cache.resolve(digest + "-" + jar.getFileName());
        boolean offline = System.getenv("ROUTING_JARS") != null;
        boolean download = !offline && !Files.isRegularFile(jar) && !Files.isRegularFile(cached);
        byte[] bytes;
        if (download) {
            URI uri = URI.create("https://repo.maven.apache.org/maven2/" + M2.relativize(jar).toString().replace(java.io.File.separatorChar, '/'));
            var request = HttpRequest.newBuilder(uri).timeout(Duration.ofSeconds(60)).build();
            var response = HttpClient.newHttpClient().send(request, HttpResponse.BodyHandlers.ofByteArray());
            if (response.statusCode() != 200) throw new BuildFailure("HTTP " + response.statusCode() + " fetching " + uri);
            bytes = response.body();
        } else {
            bytes = Files.readAllBytes(offline || Files.isRegularFile(jar) ? jar : cached);
        }
        if (!HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes)).equals(digest)) {
            throw new BuildFailure("digest differs for " + jar.getFileName());
        }
        if (download) {
            Files.createDirectories(cache);
            Path pending = Files.createTempFile(cache, "routing-", ".tmp");
            try {
                Files.write(pending, bytes);
                Files.move(pending, cached, StandardCopyOption.ATOMIC_MOVE);
            } finally {
                Files.deleteIfExists(pending);
            }
        }
        Files.write(localJar(jar), bytes);
    }

    static Set<String> diff(final Set<String> wanted, final Set<String> found) {
        final Set<String> missing = new LinkedHashSet<>(wanted);
        missing.removeAll(found);
        return missing;
    }

    static final class BuildFailure extends RuntimeException {

        BuildFailure(final String message) {
            super(message);
        }
    }

    // ---------------------------------------------------------------- the syntax tree of one source

    /** A method or field of a class, with its source text. */
    record Member(String name, Tree tree, String text, Unit unit) {

        String signature() {
            if (tree instanceof MethodTree t) {
                return name + "(" + t.getParameters().stream().map(p -> p.getType().toString().replace(" ", ""))
                        .collect(Collectors.joining(",")) + ")";
            }
            return name;
        }

        /** The member's text without the annotations on its own declaration, which name types the harness does not have. */
        String withoutAnnotations() {
            final List<? extends AnnotationTree> annotations = tree instanceof MethodTree t ? t.getModifiers().getAnnotations()
                    : ((VariableTree) tree).getModifiers().getAnnotations();
            final long start = unit.positions.getStartPosition(unit.tree, tree);
            String result = text;
            for (int i = annotations.size() - 1; i >= 0; i--) {
                final AnnotationTree a = annotations.get(i);
                final int from = (int) (unit.positions.getStartPosition(unit.tree, a) - start);
                final int to = (int) (unit.positions.getEndPosition(unit.tree, a) - start);
                result = result.substring(0, from) + result.substring(to);
            }
            return result;
        }
    }

    static final class Unit {

        final String path;
        final String text;
        final CompilationUnitTree tree;
        final SourcePositions positions;
        final ClassTree type;

        private Unit(final String path, final String text, final CompilationUnitTree tree, final SourcePositions positions) {
            this.path = path;
            this.text = text;
            this.tree = tree;
            this.positions = positions;
            this.type = (ClassTree) tree.getTypeDecls().stream().filter(t -> t instanceof ClassTree).findFirst()
                    .orElseThrow(() -> new BuildFailure(path + " declares no type"));
        }

        static Unit parse(final String path) throws IOException {
            final Path file = ROOT.resolve(path);
            if (!Files.isRegularFile(file)) {
                throw new BuildFailure("not found: " + path);
            }
            return parse(file, Files.readString(file));
        }

        static Unit parse(final Path file, final String text) throws IOException {
            final StandardJavaFileManager fm = JAVAC.getStandardFileManager(null, null, StandardCharsets.UTF_8);
            final JavacTask task = (JavacTask) JAVAC.getTask(null, fm, null, List.of("-proc:none"), null,
                    fm.getJavaFileObjectsFromPaths(List.of(file)));
            final List<CompilationUnitTree> units = new ArrayList<>();
            task.parse().forEach(units::add);
            if (units.size() != 1) {
                throw new BuildFailure("cannot parse " + file);
            }
            return new Unit(ROOT.relativize(file.toAbsolutePath()).toString(), text, units.get(0), Trees.instance(task).getSourcePositions());
        }

        String className() {
            return type.getSimpleName().toString();
        }

        Path packagePath() {
            return Path.of(tree.getPackageName().toString().replace('.', '/'));
        }

        String source(final Tree t) {
            return text.substring((int) positions.getStartPosition(tree, t), (int) positions.getEndPosition(tree, t));
        }

        List<Member> members() {
            final List<Member> all = new ArrayList<>();
            for (Tree t : type.getMembers()) {
                if (t instanceof MethodTree m) {
                    all.add(new Member(m.getName().toString(), m, source(m), this));
                } else if (t instanceof VariableTree v) {
                    all.add(new Member(v.getName().toString(), v, source(v), this));
                }
            }
            return all;
        }

        List<Member> methods(final String name) {
            return members().stream().filter(m -> m.tree instanceof MethodTree && m.name.equals(name)).toList();
        }

        /** The names of the methods called on {@code receiver} or {@code this.receiver} anywhere in this source. */
        Set<String> callsOn(final String receiver) {
            return callsOn(receiver, tree);
        }

        Set<String> callsOn(final String receiver, final Tree within) {
            final Set<String> names = new LinkedHashSet<>();
            new TreeScanner<Void, Void>() {

                @Override
                public Void visitMethodInvocation(final MethodInvocationTree node, final Void p) {
                    if (node.getMethodSelect() instanceof MemberSelectTree s) {
                        final String on = s.getExpression().toString();
                        if (on.equals(receiver) || on.equals("this." + receiver)) {
                            names.add(s.getIdentifier().toString());
                        }
                    }
                    return super.visitMethodInvocation(node, p);
                }
            }.scan(within, null);
            return names;
        }

        /** The names of this class's own methods called from {@code within}: unqualified, or on {@code this}. */
        Set<String> ownCalls(final Tree within) {
            final Set<String> names = new LinkedHashSet<>();
            new TreeScanner<Void, Void>() {

                @Override
                public Void visitMethodInvocation(final MethodInvocationTree node, final Void p) {
                    final ExpressionTree select = node.getMethodSelect();
                    if (select instanceof IdentifierTree id) {
                        names.add(id.getName().toString());
                    } else if (select instanceof MemberSelectTree s
                            && (s.getExpression().toString().equals("this") || s.getExpression().toString().equals(className()))) {
                        names.add(s.getIdentifier().toString());
                    }
                    return super.visitMethodInvocation(node, p);
                }
            }.scan(within, null);
            return names;
        }

        /** The seeds with every method of this class they call, directly or through another, that is usable. */
        List<Member> closure(final List<Member> seeds, final java.util.function.Predicate<Member> usable) {
            final Map<String, Member> kept = new LinkedHashMap<>();
            final List<Member> queue = new ArrayList<>(seeds);
            while (!queue.isEmpty()) {
                final Member m = queue.remove(0);
                if (kept.putIfAbsent(m.signature(), m) != null) {
                    continue;
                }
                for (String name : ownCalls(m.tree)) {
                    methods(name).stream().filter(usable).forEach(queue::add);
                }
            }
            return new ArrayList<>(kept.values());
        }

        /** The field declarations the members name, as the class declares them, in its order. */
        String fieldsFor(final List<Member> members) {
            final String used = members.stream().map(Member::text).collect(Collectors.joining("\n"));
            final StringBuilder b = new StringBuilder();
            for (Member f : members()) {
                if (f.tree instanceof VariableTree && Pattern.compile("\\b" + Pattern.quote(f.name) + "\\b").matcher(used).find()) {
                    b.append("    ").append(f.withoutAnnotations().strip()).append("\n\n");
                }
            }
            return b.toString();
        }

        /** The string keys put into the map {@code map} within a member. */
        Set<String> putKeys(final String map, final Tree within) {
            final Set<String> keys = new LinkedHashSet<>();
            new TreeScanner<Void, Void>() {

                @Override
                public Void visitMethodInvocation(final MethodInvocationTree node, final Void p) {
                    if (node.getMethodSelect() instanceof MemberSelectTree s && s.getIdentifier().contentEquals("put")
                            && s.getExpression().toString().equals(map) && !node.getArguments().isEmpty()
                            && node.getArguments().get(0) instanceof LiteralTree l && l.getValue() instanceof String key) {
                        keys.add(key);
                    }
                    return super.visitMethodInvocation(node, p);
                }
            }.scan(within, null);
            return keys;
        }
    }
}
