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

import com.sun.source.tree.*;
import com.sun.source.util.*;
import javax.tools.*;
import java.net.URI;
import java.net.http.*;
import java.nio.file.*;
import java.security.MessageDigest;
import java.util.*;

class Build {
    static String methods(String file, String... names) throws Exception {
        var remaining = new LinkedHashSet<>(List.of(names));
        Path path = Path.of(file);
        String source = Files.readString(path);
        var compiler = ToolProvider.getSystemJavaCompiler();
        var out = new StringBuilder();
        try (var files = compiler.getStandardFileManager(null, null, null)) {
            var task = (JavacTask) compiler.getTask(null, files, null, List.of("-proc:none"), null,
                files.getJavaFileObjects(path));
            var unit = task.parse().iterator().next();
            var positions = Trees.instance(task).getSourcePositions();
            for (var type : unit.getTypeDecls()) {
                if (!(type instanceof ClassTree c)) continue;
                for (var member : c.getMembers()) {
                    if (member instanceof MethodTree m && remaining.remove(m.getName().toString())) {
                        out.append(source, (int) positions.getStartPosition(unit, m),
                            (int) positions.getEndPosition(unit, m)).append('\n');
                    }
                }
            }
        }
        if (!remaining.isEmpty()) throw new IllegalStateException("Missing methods " + remaining);
        return out.toString();
    }

    static final String SAVINGS = "fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/";
    static final String PROVIDER = "fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/";

    // Each library by its digest: from the cache the other bindings use, from the
    // local Maven repository, or once from Maven Central.
    static void library(String digest, String artifact) throws Exception {
        String home = System.getProperty("user.home");
        String xdg = System.getenv("XDG_CACHE_HOME");
        String file = artifact.substring(artifact.lastIndexOf('/') + 1);
        Path cache = (xdg == null || xdg.isEmpty() ? Path.of(home, ".cache") : Path.of(xdg)).resolve("fineract-guards/maven");
        Path cached = cache.resolve(digest + "-" + file);
        byte[] bytes = null;
        for (Path path : List.of(cached, Path.of(home, ".m2/repository", artifact))) {
            if (bytes == null && Files.exists(path) && digest.equals(sha256(Files.readAllBytes(path)))) bytes = Files.readAllBytes(path);
        }
        if (bytes == null) {
            try (var client = HttpClient.newHttpClient()) {
                var reply = client.send(HttpRequest.newBuilder(URI.create("https://repo.maven.apache.org/maven2/" + artifact)).build(),
                    HttpResponse.BodyHandlers.ofByteArray());
                bytes = reply.body();
            }
            if (!digest.equals(sha256(bytes))) throw new IllegalStateException("Digest mismatch for " + file);
            Files.createDirectories(cache);
            Path pending = Files.createTempFile(cache, file, ".tmp");
            Files.write(pending, bytes);
            Files.move(pending, cached, StandardCopyOption.REPLACE_EXISTING);
        }
        Files.write(Path.of("interest-libraries", file), bytes);
    }

    static String sha256(byte[] bytes) throws Exception {
        return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes));
    }

    public static void main(String[] args) throws Exception {
        Files.createDirectories(Path.of("interest-libraries"));
        for (String line : Files.readAllLines(Path.of("guards/bindings/interest/libraries.sha256"))) {
            if (!line.isBlank() && !line.startsWith("#")) library(line.split(" ")[0], line.split(" ")[1]);
        }
        String service = methods("fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountInterestPostingServiceImpl.java",
            "postInterest", "newPostingTransaction", "findTransactionFor", "appendPostingPeriodIfAny",
            "calculateInterestUsing", "getManualPostingDates", "findInterestPostingTransactionFor",
            "findInterestPostingTransactionForInterest", "depositAccountType", "isWithHoldTaxApplicableForInterestPosting",
            "withHoldTax", "getStartInterestCalculationDate", "getActivationLocalDate",
            "listForOverdraft", "listForInterestPosting", "isOverdraftAccount", "hasBalanceWithin",
            "retreiveOrderedNonInterestPostingTransactions", "retrieveListOfTransactions");
        String periods = methods("fineract-core/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsInterestCalculationUtil.java",
            "determineInterestPostingPeriods", "determineInterestPostingPeriodEndDateFrom", "adjustToAnniversaryDay");
        var fixture = Files.readString(Path.of("guards/bindings/interest/Fixture.java.in"));
        Files.writeString(Path.of("Driver.java"), fixture.replace("/* service */", service).replace("/* periods */", periods));
        // The job's read and store, and the way a posting by hand works out and adds
        // its postings, as they stand.
        var parts = new LinkedHashMap<String, String>();
        parts.put("read", methods(PROVIDER + "SavingsAccountInterestPostingReadServiceImpl.java", "retrieveAllSavingsDataForInterestPosting"));
        parts.put("mapper", methods(PROVIDER + "SavingAccountMapperForInterestPosting.java", "<init>", "schema", "extractData"));
        parts.put("store", methods(SAVINGS + "service/SavingsSchedularInterestPoster.java", "postInterest", "isNewPosting",
            "isNewlyReversedInterest", "fetchTransactionsFromIds", "batchUpdate", "batchQueryForTransactionInsertion",
            "batchQueryForSavingsSummaryUpdate", "batchQueryForTransactionsUpdate"));
        parts.put("byHand", methods(SAVINGS + "service/SavingsAccountPostInterestServiceImpl.java", "postInterest"));
        parts.put("calculation", methods(SAVINGS + "service/SavingsAccountInterestCalculationServiceImpl.java", "calculateInterestUsing"));
        parts.put("calculator", methods(SAVINGS + "domain/SavingsAccountInterestCalculator.java", "calculatePostingPeriods",
            "getEffectiveOverdraftInterestRateAsFraction"));
        parts.put("account", methods(SAVINGS + "domain/SavingsAccount.java", "findInterestPostingTransactionFor", "getManualPostingDates",
            "retreiveOrderedNonInterestPostingTransactions", "retrieveListOfTransactions", "getStartInterestCalculationDate",
            "findTransactionFor", "interestPostingUpToDate", "interestCalculationUpToDate", "getTransactions", "addTransaction"));
        String overlap = Files.readString(Path.of("guards/bindings/interest/Overlap.java.in"));
        for (var part : parts.entrySet()) overlap = overlap.replace("/* " + part.getKey() + " */", part.getValue());
        Files.writeString(Path.of("Overlap.java"), overlap);
        var classpath = new StringJoiner(java.io.File.pathSeparator).add(".");
        try (var libraries = Files.list(Path.of("interest-libraries"))) {
            libraries.sorted().forEach(jar -> classpath.add(jar.toString()));
        }
        int status = ToolProvider.getSystemJavaCompiler().run(null, null, null, "-proc:none", "-classpath", classpath.toString(), "Driver.java", "Overlap.java");
        if (status != 0) System.exit(status);
    }
}
