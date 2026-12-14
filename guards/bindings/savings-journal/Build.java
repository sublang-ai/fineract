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
import javax.tools.ToolProvider;

// Compile entire production methods against the fixture. Never rewrite a copied input.
class Build {
    public static void main(String[] args) throws Exception {
        Path folder = Path.of("guards/bindings/savings-journal");
        String fixture = Files.readString(folder.resolve("Journal.java.in"));
        var compiler = ToolProvider.getSystemJavaCompiler();
        try (var files = compiler.getStandardFileManager(null, null, null)) {
            for (String line : Files.readAllLines(folder.resolve("binding.yaml"))) {
                if (line.equals("code:")) break;
                if (!line.startsWith("  - fineract-") || !line.endsWith(".java")) continue;
                Path source = Path.of(line.strip().substring(2));
                String code = Files.readString(source);
                var task = (JavacTask) compiler.getTask(null, files, null, List.of("-proc:none"), null,
                        files.getJavaFileObjects(source));
                var unit = task.parse().iterator().next();
                var positions = Trees.instance(task).getSourcePositions();
                var owner = (ClassTree) unit.getTypeDecls().getFirst();
                for (var member : owner.getMembers()) {
                    String key = switch (member) {
                        case MethodTree m -> m.getName() + "/" + m.getParameters().size();
                        case VariableTree v -> v.getName().toString();
                        case ClassTree c -> c.getSimpleName().toString();
                        default -> "";
                    };
                    String marker = "@" + owner.getSimpleName() + "." + key + "@";
                    if (fixture.contains(marker)) {
                        fixture = fixture.replace(marker, code.substring((int) positions.getStartPosition(unit, member),
                                (int) positions.getEndPosition(unit, member)));
                    }
                }
            }
        }
        Files.createDirectory(Path.of("compiled"));
        Files.writeString(Path.of("compiled/Journal.java"), fixture);
        if (compiler.run(null, null, null, "-proc:none", "-classpath", "compiled", "-d", "compiled",
                "fineract-core/src/main/java/org/apache/fineract/accounting/journalentry/domain/JournalEntryType.java",
                "compiled/Journal.java") != 0)
            throw new IllegalStateException("Journal fixture failed to compile");
    }
}
