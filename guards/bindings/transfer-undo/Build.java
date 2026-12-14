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

// Compile whole method declarations from the copy, including any applied fault.
// JPA metadata and Lombok are unnecessary for the in-memory call.
class Build {
    static final Set<String> methods = Set.of("undo", "validateAccessRights", "throwUnsupported",
            "isLoanToSavingsAccountTransfer", "isSavingsToLoanAccountTransfer", "isSavingsToSavingsAccountTransfer");
    static boolean include(String type, MethodTree method) {
        String name = method.getName().toString();
        return switch (type) {
            case "AccountTransfersWritePlatformServiceImpl" -> methods.contains(name);
            case "SavingsAccount" -> Set.of("validateAttemptToUndoTransferRelatedTransactions", "reverseAccrualsFrom").contains(name)
                    || (name.equals("undoTransaction") && method.getParameters().size() == 1);
            case "SavingsAccountTransaction" -> Set.of("getSavingsAccount", "getTransactionDate",
                    "getDateOf", "isAccrual", "isIdentifiedBy", "isReversed", "reverse").contains(name);
            default -> true;
        };
    }
    public static void main(String[] args) throws Exception {
        Path dir = Path.of("guards/bindings/transfer-undo");
        String template = Files.readString(dir.resolve("Driver.java.in"));
        JavaCompiler compiler = ToolProvider.getSystemJavaCompiler();
        try (var manager = compiler.getStandardFileManager(null, null, null)) {
            var files = manager.getJavaFileObjectsFromStrings(List.of(
                "fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java",
                "fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/domain/AccountTransferDetails.java",
                "fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/domain/AccountTransferTransaction.java",
                "fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java",
                "fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountTransaction.java"));
            JavacTask task = (JavacTask) compiler.getTask(null, manager, null, List.of("-proc:none"), null, files);
            var positions = Trees.instance(task).getSourcePositions();
            for (var unit : task.parse()) {
                var text = unit.getSourceFile().getCharContent(false);
                var type = (ClassTree)unit.getTypeDecls().get(0);
                String name = type.getSimpleName().toString();
                boolean copyFields = name.equals("AccountTransferDetails") || name.equals("AccountTransferTransaction");
                StringBuilder body = new StringBuilder();
                for (var member : type.getMembers()) {
                    if (member instanceof MethodTree m && include(name, m)) {
                        body.append(text, (int)positions.getStartPosition(unit, member),
                                (int)positions.getEndPosition(unit, member)).append("\n");
                    } else if (copyFields && member instanceof VariableTree v) {
                        // Preserve the declaration and initializer after its annotations.
                        int start = (int)positions.getStartPosition(unit, v);
                        for (var annotation : v.getModifiers().getAnnotations())
                            start = (int)positions.getEndPosition(unit, annotation);
                        body.append(text, start, (int)positions.getEndPosition(unit, v)).append("\n");
                    }
                }
                template = template.replace("/*" + name + "*/", body.toString());
            }
        }
        Files.createDirectory(Path.of("out"));
        Files.writeString(Path.of("out/Driver.java"), template);
        if (compiler.run(null, null, null, "-proc:none", "-classpath", "out", "out/Driver.java") != 0)
            throw new IllegalStateException("Transfer service build failed");
    }
}
