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

    public static void main(String[] args) throws Exception {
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
        int status = ToolProvider.getSystemJavaCompiler().run(null, null, null, "-proc:none", "-classpath", ".", "Driver.java");
        if (status != 0) System.exit(status);
    }
}
