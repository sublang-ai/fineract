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
import java.nio.file.*;
import java.util.*;

class Build {
    interface Select { boolean test(MethodTree m); }

    static String methods(String file, String... names) throws Exception {
        return methods(file, m -> true, names);
    }

    // Complete text of every method with one of the names, in any class of the file, that the filter accepts.
    static String methods(String file, Select select, String... names) throws Exception {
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
                    if (member instanceof MethodTree m && List.of(names).contains(m.getName().toString()) && select.test(m)) {
                        remaining.remove(m.getName().toString());
                        out.append(source, (int) positions.getStartPosition(unit, m),
                            (int) positions.getEndPosition(unit, m)).append('\n');
                    }
                }
            }
        }
        if (!remaining.isEmpty()) throw new IllegalStateException("Missing methods " + remaining);
        return out.toString();
    }

    // A method the FINERACT-2855 fix introduces: copied where the source has it, absent on the parent's shape.
    static String ifPresent(String file, String name) throws Exception {
        try {
            return methods(file, name);
        } catch (IllegalStateException missing) {
            return "";
        }
    }

    // The batch job's reader: in the row mapper class, the call of the transaction factory and the initializer of the
    // local variable it passes as the manual marker (the factory parameter with that position).
    static String readerManualFlag(String file, String mapper, String factory, int arity, int position) throws Exception {
        Path path = Path.of(file);
        String source = Files.readString(path);
        var compiler = ToolProvider.getSystemJavaCompiler();
        var found = new ArrayList<String>();
        try (var files = compiler.getStandardFileManager(null, null, null)) {
            var task = (JavacTask) compiler.getTask(null, files, null, List.of("-proc:none"), null,
                files.getJavaFileObjects(path));
            var unit = task.parse().iterator().next();
            var positions = Trees.instance(task).getSourcePositions();
            new TreePathScanner<Void, Void>() {
                final Map<String, ExpressionTree> locals = new HashMap<>();
                String inMapper;
                @Override public Void visitClass(ClassTree c, Void v) {
                    String outer = inMapper;
                    if (c.getSimpleName().contentEquals(mapper)) inMapper = mapper;
                    super.visitClass(c, v);
                    inMapper = outer;
                    return null;
                }
                @Override public Void visitVariable(VariableTree t, Void v) {
                    if (inMapper != null && t.getInitializer() != null) locals.put(t.getName().toString(), t.getInitializer());
                    return super.visitVariable(t, v);
                }
                @Override public Void visitMethodInvocation(MethodInvocationTree t, Void v) {
                    if (inMapper != null && t.getMethodSelect().toString().equals(factory) && t.getArguments().size() == arity) {
                        var argument = t.getArguments().get(position);
                        var expression = argument instanceof IdentifierTree id ? locals.get(id.getName().toString()) : argument;
                        if (expression == null) throw new IllegalStateException("No initializer for " + argument);
                        found.add(source.substring((int) positions.getStartPosition(unit, expression),
                            (int) positions.getEndPosition(unit, expression)));
                    }
                    return super.visitMethodInvocation(t, v);
                }
            }.scan(unit, null);
        }
        if (found.size() != 1) throw new IllegalStateException("Expected one " + factory + " call in " + mapper + ", found " + found);
        return found.getFirst();
    }

    // The column alias the reader's query gives tr.is_manual, read from the mapper class's schema text.
    static String manualAlias(String file, String mapper) throws Exception {
        Path path = Path.of(file);
        String source = Files.readString(path);
        var compiler = ToolProvider.getSystemJavaCompiler();
        var text = new ArrayList<String>();
        try (var files = compiler.getStandardFileManager(null, null, null)) {
            var task = (JavacTask) compiler.getTask(null, files, null, List.of("-proc:none"), null,
                files.getJavaFileObjects(path));
            var unit = task.parse().iterator().next();
            var positions = Trees.instance(task).getSourcePositions();
            new TreeScanner<Void, Void>() {
                @Override public Void visitClass(ClassTree c, Void v) {
                    if (c.getSimpleName().contentEquals(mapper)) text.add(source.substring((int) positions.getStartPosition(unit, c),
                        (int) positions.getEndPosition(unit, c)));
                    return super.visitClass(c, v);
                }
            }.scan(unit, null);
        }
        if (text.size() != 1) throw new IllegalStateException("No class " + mapper);
        var m = java.util.regex.Pattern.compile("tr\\.is_manual as (\\w+)").matcher(text.getFirst());
        if (!m.find()) throw new IllegalStateException("The reader does not select tr.is_manual");
        String alias = m.group(1);
        if (m.find()) throw new IllegalStateException("Several selections of tr.is_manual");
        return alias;
    }

    public static void main(String[] args) throws Exception {
        String service = methods("fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountInterestPostingServiceImpl.java",
            "postInterest", "findTransactionFor", "appendPostingPeriodIfAny",
            "calculateInterestUsing", "getManualPostingDates", "findInterestPostingTransactionFor",
            "findInterestPostingTransactionForInterest", "depositAccountType", "isWithHoldTaxApplicableForInterestPosting",
            "withHoldTax", "getStartInterestCalculationDate", "getActivationLocalDate",
            "listForOverdraft", "listForInterestPosting", "isOverdraftAccount", "hasBalanceWithin",
            "retreiveOrderedNonInterestPostingTransactions", "retrieveListOfTransactions");
        String file = "fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountInterestPostingServiceImpl.java";
        service += ifPresent(file, "newPostingTransaction");
        // The account's own reading of its receivable mapping, which the service calls since the fix.
        String mapping = ifPresent("fineract-core/src/main/java/org/apache/fineract/portfolio/savings/data/SavingsAccountData.java",
            "hasInterestReceivableMapping");
        // At this revision the period helpers are instance methods of SavingsHelper.
        String periods = methods("fineract-core/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsHelper.java",
            "determineInterestPostingPeriods", "determineInterestPostingPeriodEndDateFrom", "adjustToAnniversaryDay");
        // The factory the reader calls (the overload taking cumulativeBalance) and the createData overloads it delegates to.
        String data = "fineract-core/src/main/java/org/apache/fineract/portfolio/savings/data/SavingsAccountTransactionData.java";
        String factory = methods(data, m -> m.getParameters().stream().anyMatch(p -> p.getName().contentEquals("cumulativeBalance")), "create")
            + methods(data, "createData");
        String reader = "fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountReadPlatformServiceImpl.java";
        String manual = readerManualFlag(reader, "SavingAccountMapperForInterestPosting", "SavingsAccountTransactionData.create", 15, 12);
        String alias = manualAlias(reader, "SavingAccountMapperForInterestPosting");
        var fixture = Files.readString(Path.of("guards/bindings/interest/Fixture.java.in"));
        Files.writeString(Path.of("Driver.java"), fixture.replace("/* service */", service).replace("/* periods */", periods)
            .replace("/* mapping */", mapping)
            .replace("/* factory */", factory).replace("/* reader manual */", manual).replace("/* reader alias */", alias));
        int status = ToolProvider.getSystemJavaCompiler().run(null, null, null, "-proc:none", "-classpath", ".", "Driver.java");
        if (status != 0) System.exit(status);
    }
}
