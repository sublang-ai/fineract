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
import java.io.*;
import java.nio.file.*;
import java.util.*;
import javax.tools.*;

// Only parse and select source here. The compiler checks the joined program.
class Build {
    static final String DOMAIN = "fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/";
    static final String CORE = "fineract-core/src/main/java/org/apache/fineract/portfolio/";
    static final JavaCompiler JAVAC = ToolProvider.getSystemJavaCompiler();

    static String extract(String path, String selection) throws Exception {
        File file = new File(path + ".java");
        String source = Files.readString(file.toPath());
        try (var manager = JAVAC.getStandardFileManager(null, null, null)) {
            var task = (JavacTask) JAVAC.getTask(null, manager, null, null, null, manager.getJavaFileObjects(file));
            var unit = task.parse().iterator().next();
            var positions = Trees.instance(task).getSourcePositions();
            ClassTree type = (ClassTree) unit.getTypeDecls().get(0);
            var names = new HashSet<>(List.of(selection.strip().split("\\s+")));
            var missing = new HashSet<>(names);
            var result = new StringBuilder();
            for (Tree part : selection.equals("*") ? List.of(type) : type.getMembers()) {
                if (!selection.equals("*")) {
                    if (!(part instanceof MethodTree method)) continue;
                    String name = method.getName().toString();
                    String signature = name + "/" + method.getParameters().size();
                    if (!(names.contains(name) || names.contains(signature))) continue;
                    missing.remove(name);
                    missing.remove(signature);
                } else missing.remove("*");
                result.append(source, (int) positions.getStartPosition(unit, part),
                        (int) positions.getEndPosition(unit, part)).append("\n");
            }
            if (!missing.isEmpty()) throw new IllegalStateException(path + " missing " + missing);
            // Supply Lombok accessors for the unrelated enum display methods.
            if (path.equals(CORE + "TransactionEntryType")) {
                result.insert(result.lastIndexOf("}"), """
                    Integer getValue() { return value; }
                    String getCode() { return code; }
                    String getDescription() { return description; }
                    """);
            }
            return result.toString();
        }
    }

    public static void main(String[] args) throws Exception {
        String program = Files.readString(Path.of(args[0], "Replay.java.in"))
            .replace("// TYPES", extract(CORE+"TransactionEntryType", "*")
                + extract(CORE+"savings/SavingsAccountTransactionType", "*")
                + extract(DOMAIN+"SavingsAccountSummaryTotals", "*")
                + extract(DOMAIN+"SavingsAccountPivotSummaryTotals", "*")
                + "static " + extract(DOMAIN+"SavingsAccountTransactionSummaryWrapper", "*")
                + "static " + extract(DOMAIN+"SavingsAccountTransactionComparator", "*"))
            .replace("// ACCOUNT", extract(DOMAIN+"SavingsAccount", """
                recalculateDailyBalances retrieveSortedTransactions retrieveListOfTransactions
                resetAccountTransactionsEndOfDayBalances hasInterestCalculation hasOverdraftInterestCalculation
                isAllowOverdraft getOverdraftLimit getAccountBalance getOnHoldFunds holdAmount
                getSavingsHoldAmount getWithdrawableBalanceWithoutMinimumBalance updateSavingsAccountSummary
                """))
            .replace("// SUMMARY", extract(DOMAIN+"SavingsAccountSummary",
                "updateSummary updateSummaryWithPivotConfig/1 getAccountBalance"))
            .replace("// LINK", extract(DOMAIN+"SavingsAccountChargePaidBy",
                "<init> instance isFeeCharge isPenaltyCharge getSavingsAccountCharge getAmount"))
            .replace("// ROW", extract(DOMAIN+"SavingsAccountTransaction", """
                <init> deposit withdrawal charge holdAmount copyTransaction reversal reverse setReversalTransaction
                getTransactionDate getTransactionTime setTransactionTime isReversed getAmount getRunningBalance
                setRunningBalance getOverdraftAmount setOverdraftAmount getSavingsAccountChargesPaid getTransactionType
                isReversalTransaction isDepositAndNotReversed isDividendPayoutAndNotReversed isWithdrawal isAccrual
                isInterestPostingAndNotReversed isWithdrawalFeeAndNotReversed isAnnualFeeAndNotReversed isAnnualFee
                isNotReversed zeroBalanceFields updateCumulativeBalanceAndDates isCredit isCreditType isDebit isDebitType
                isWithHoldTaxAndNotReversed isOverdraftInterestAndNotReversed isPayCharge isChargeTransaction
                isWaiveCharge isAmountOnHold isFeeCharge isPenaltyCharge isFeeChargeAndNotReversed
                isPenaltyChargeAndNotReversed isWaiveFeeCharge isWaivePenaltyCharge isWaiveFeeChargeAndNotReversed
                isWaivePenaltyChargeAndNotReversed getSavingsAccountChargePaidBy
                """));
        Path output = Path.of("Replay.java");
        Files.writeString(output, program);
        if (JAVAC.run(null, null, null, "-proc:none", "-classpath", ".", output.toString()) != 0)
            throw new IllegalStateException("Replay compilation failed");
    }
}
