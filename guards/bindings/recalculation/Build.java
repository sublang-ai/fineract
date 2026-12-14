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
import java.nio.file.*;
import java.util.*;
import javax.tools.*;

// Pick complete methods by signature, and nested classes by "class:<Name>". Omit only class-level wiring and @Override.
class Build {
    static final Path LOAN = Path.of("fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount");
    static final Path BINDING = Path.of("guards/bindings/recalculation");

    static String members(String file, String... selectors) throws Exception {
        var requested = new HashSet<>(List.of(selectors));
        Path path = LOAN.resolve(file + ".java");
        String text = Files.readString(path);
        var compiler = ToolProvider.getSystemJavaCompiler();
        try (var manager = compiler.getStandardFileManager(null, null, null)) {
            var task = (JavacTask) compiler.getTask(null, manager, null, List.of("-proc:none"), null,
                    manager.getJavaFileObjects(path));
            var unit = task.parse().iterator().next();
            var locations = Trees.instance(task).getSourcePositions();
            var result = new StringBuilder();
            for (Tree node : ((ClassTree)unit.getTypeDecls().getFirst()).getMembers()) {
                if (selectors.length != 0 && !(node instanceof MethodTree m
                        && requested.remove(m.getName() + "/" + m.getParameters().size()))
                        && !(node instanceof ClassTree c && requested.remove("class:" + c.getSimpleName()))) continue;
                int start = (int)locations.getStartPosition(unit, node);
                int end = (int)locations.getEndPosition(unit, node);
                result.append(text.substring(start, end).replaceFirst("^@Override\\s+", "")).append('\n');
            }
            if (!requested.isEmpty()) throw new IllegalStateException(requested.toString());
            return result.toString();
        }
    }

    public static void main(String[] args) throws Exception {
        String generated = Files.readString(BINDING.resolve("Fixture.java.in"))
                .replace("/* generator */", members("loanschedule/domain/AbstractLoanScheduleGenerator",
                        "rescheduleNextInstallments/6", "rescheduleNextInstallments/7", "fetchRetainedInstallments/3",
                        "createLoanScheduleModelPeriod/2", "generate/5", "getApplicableTransactionsForPeriod/3", "updateEarlyPaidAmountsToMap/9",
                        "applyLoanTermVariations/7", "applyLoanVariationsForPartialScheduleGenerate/4",
                        "applyExceptionLoanTermVariations/7", "addLoanRepaymentScheduleInstallment/2",
                        "updatePrincipalPortionBasedOnPreviousEarlyPayments/3", "updateAmountsBasedOnCurrentEarlyPayments/4",
                        "class:LoanTermVariationParams", "class:ScheduleCurrentPeriodParams"))
                .replace("/* dates */", members("loanschedule/domain/DefaultScheduledDateGenerator",
                        "getRepaymentPeriodDate/3", "generateNextRepaymentDate/3", "getLastRepaymentDate/2",
                        "adjustRepaymentDate/3", "getAdjustedDateDetailsDTO/4",
                        "checkAndUpdateWorkingDayIfRepaymentDateIsHolidayDay/4", "checkAndUpdateWorkingDayIfRepaymentDateIsNonWorkingDay/4",
                        "recursivelyCheckNonWorkingDaysAndHolidaysAndWorkingDaysExemptionToGenerateNextRepaymentPeriodDate/4"))
                .replace("/* variations */", members("data/LoanTermVariationsDataWrapper"));
        Path out = Files.createDirectory(Path.of("schedule-build"));
        Files.writeString(out.resolve("Fixture.java"), generated);
    }
}
