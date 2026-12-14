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

/*
 * Copies chosen members of the project's own Java sources, verbatim, into a small compilable tree.
 * It parses each source with the JDK's compiler API (JavacTask) and takes each kept field, constructor,
 * method and nested type whole, by its source positions: no method body is rewritten. Annotations of
 * types the tree does not hold (JPA, Spring, Jackson) are blanked; Lombok's stay and Lombok runs when
 * the tree is compiled. Imports of types the tree does not hold are dropped.
 *
 * Usage: java Extract.java <project root> <plan> <stub folder> <out folder>
 *
 * The plan holds one block per source file:
 *   file <path from root>
 *   extends <type>|-          (optional: replace the superclass, - for none)
 *   implements -              (optional: drop the implements clause)
 *   keep <name> <name> ...    (members by simple name; <init> keeps every constructor; * keeps all)
 *   drop <name> ...           (with keep *: members left out)
 *   append <file>             (members of a stub, from the plan's folder, added to the class: collaborators only)
 */

import com.sun.source.tree.AnnotationTree;
import com.sun.source.tree.ClassTree;
import com.sun.source.tree.CompilationUnitTree;
import com.sun.source.tree.ImportTree;
import com.sun.source.tree.MethodTree;
import com.sun.source.tree.ModifiersTree;
import com.sun.source.tree.Tree;
import com.sun.source.tree.VariableTree;
import com.sun.source.util.JavacTask;
import com.sun.source.util.SourcePositions;
import com.sun.source.util.TreeScanner;
import com.sun.source.util.Trees;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Stream;
import javax.tools.JavaCompiler;
import javax.tools.StandardJavaFileManager;
import javax.tools.ToolProvider;

public class Extract {

    static final class Block {
        String file;
        String superclass; // null: keep
        boolean dropImplements;
        final Set<String> keep = new LinkedHashSet<>();
        final Set<String> drop = new LinkedHashSet<>();
        String append; // a stub file whose members join the class
        String appendText = "";
    }

    public static void main(String[] args) throws IOException {
        Path root = Path.of(args[0]);
        List<Block> blocks = readPlan(Path.of(args[1]));
        Path stubs = Path.of(args[2]);
        Path out = Path.of(args[3]);

        // Every type the tree will hold: the stubs and the extracted classes.
        Set<String> available = new LinkedHashSet<>();
        try (Stream<Path> s = Files.walk(stubs)) {
            for (Path p : s.filter(p -> p.toString().endsWith(".java")).toList()) {
                String rel = stubs.relativize(p).toString().replace('\\', '/');
                available.add(rel.substring(0, rel.length() - 5).replace('/', '.'));
            }
        }
        Map<Block, String> packages = new LinkedHashMap<>();
        for (Block b : blocks) {
            if (b.append != null) {
                b.appendText = Files.readString(Path.of(args[1]).getParent().resolve(b.append), StandardCharsets.UTF_8);
            }
            String src = Files.readString(root.resolve(b.file), StandardCharsets.UTF_8);
            String pkg = src.replaceAll("(?s).*?\\bpackage\\s+([\\w.]+)\\s*;.*", "$1");
            String name = Path.of(b.file).getFileName().toString().replace(".java", "");
            available.add(pkg + "." + name);
            packages.put(b, pkg);
        }

        JavaCompiler jc = ToolProvider.getSystemJavaCompiler();
        try (StandardJavaFileManager fm = jc.getStandardFileManager(null, null, StandardCharsets.UTF_8)) {
            for (Block b : blocks) {
                Path file = root.resolve(b.file);
                JavacTask task = (JavacTask) jc.getTask(null, fm, null, List.of("-proc:none"), null, fm.getJavaFileObjects(file));
                CompilationUnitTree cu = task.parse().iterator().next();
                SourcePositions sp = Trees.instance(task).getSourcePositions();
                String src = cu.getSourceFile().getCharContent(true).toString();
                String text = extract(b, cu, sp, src, available);
                String pkg = packages.get(b);
                String name = file.getFileName().toString();
                Path target = out.resolve(pkg.replace('.', '/')).resolve(name);
                Files.createDirectories(target.getParent());
                Files.writeString(target, text, StandardCharsets.UTF_8);
            }
        }
    }

    static List<Block> readPlan(Path plan) throws IOException {
        List<Block> blocks = new ArrayList<>();
        Block cur = null;
        for (String raw : Files.readAllLines(plan)) {
            String line = raw.strip();
            if (line.isEmpty() || line.startsWith("#")) {
                continue;
            }
            String[] w = line.split("\\s+");
            switch (w[0]) {
                case "file" -> {
                    cur = new Block();
                    cur.file = w[1];
                    blocks.add(cur);
                }
                case "extends" -> cur.superclass = w[1];
                case "implements" -> cur.dropImplements = true;
                case "keep" -> cur.keep.addAll(List.of(w).subList(1, w.length));
                case "drop" -> cur.drop.addAll(List.of(w).subList(1, w.length));
                case "append" -> cur.append = w[1];
                default -> throw new IllegalArgumentException("plan: " + line);
            }
        }
        return blocks;
    }

    static final Set<String> KEPT_ANNOTATIONS = Set.of("Getter", "Setter", "Data", "AllArgsConstructor", "NoArgsConstructor",
            "RequiredArgsConstructor", "Override", "SuppressWarnings", "FunctionalInterface", "Deprecated", "SafeVarargs",
            "EqualsAndHashCode", "ToString", "Accessors");

    static String extract(Block b, CompilationUnitTree cu, SourcePositions sp, String src, Set<String> available) {
        StringBuilder sb = new StringBuilder();
        sb.append("// Extracted by guards/bindings/repayment-links/harness/Extract.java from ").append(b.file).append(".\n");
        sb.append("package ").append(cu.getPackageName()).append(";\n\n");
        for (ImportTree imp : cu.getImports()) {
            String q = imp.getQualifiedIdentifier().toString();
            String type = imp.isStatic() ? q.substring(0, q.lastIndexOf('.')) : q;
            boolean keep = type.startsWith("java.") || type.startsWith("lombok.") || available.contains(type)
                    || (type.endsWith(".*") && (type.startsWith("java.") || type.startsWith("lombok.")));
            if (keep) {
                sb.append(text(src, sp, cu, imp)).append('\n');
            }
        }
        sb.append('\n');
        for (Tree t : cu.getTypeDecls()) {
            if (t instanceof ClassTree ct) {
                sb.append(classText(b, ct, cu, sp, src, true)).append('\n');
            }
        }
        return sb.toString();
    }

    static String classText(Block b, ClassTree ct, CompilationUnitTree cu, SourcePositions sp, String src, boolean top) {
        long start = sp.getStartPosition(cu, ct);
        if (ct.getKind() == Tree.Kind.ENUM) {
            // An enum is taken whole: its constants are no members to choose from.
            return blankAllAnnotations(src, sp, cu, ct, start, sp.getEndPosition(cu, ct)) + "\n";
        }
        long bodyOpen = openBrace(ct, cu, sp, src);
        String header = blankAnnotations(src, sp, cu, ct.getModifiers(), start, bodyOpen);
        if (top && b.superclass != null && ct.getExtendsClause() != null) {
            String ext = text(src, sp, cu, ct.getExtendsClause());
            header = header.replace("extends " + ext, b.superclass.equals("-") ? "" : "extends " + b.superclass);
        }
        if (top && b.dropImplements && !ct.getImplementsClause().isEmpty()) {
            int i = header.indexOf(" implements ");
            header = header.substring(0, i) + " ";
        }
        StringBuilder sb = new StringBuilder(header).append("{\n");
        for (Tree m : ct.getMembers()) {
            String name = memberName(m);
            if (name == null) {
                continue;
            }
            boolean kept = top ? (b.keep.contains("*") ? !b.drop.contains(name) : b.keep.contains(name)) : true;
            if (!kept) {
                continue;
            }
            long ms = memberStart(m, cu, sp);
            long me = sp.getEndPosition(cu, m);
            sb.append("    ").append(blankAllAnnotations(src, sp, cu, m, ms, me)).append("\n\n");
        }
        if (top && b.append != null) {
            sb.append("    // Appended from ").append(b.append).append(" (a stub, not project code).\n");
            sb.append(b.appendText);
        }
        sb.append("}\n");
        return sb.toString();
    }

    static String memberName(Tree m) {
        if (m instanceof MethodTree mt) {
            return mt.getName().toString();
        }
        if (m instanceof VariableTree vt) {
            return vt.getName().toString();
        }
        if (m instanceof ClassTree ct) {
            return ct.getSimpleName().toString();
        }
        return null; // initializer blocks are left out
    }

    static long memberStart(Tree m, CompilationUnitTree cu, SourcePositions sp) {
        ModifiersTree mods = m instanceof MethodTree mt ? mt.getModifiers()
                : m instanceof VariableTree vt ? vt.getModifiers() : ((ClassTree) m).getModifiers();
        long s = sp.getStartPosition(cu, m);
        long ms = sp.getStartPosition(cu, mods);
        return ms >= 0 ? Math.min(s, ms) : s;
    }

    static long openBrace(ClassTree ct, CompilationUnitTree cu, SourcePositions sp, String src) {
        long after = sp.getStartPosition(cu, ct);
        List<Tree> parts = new ArrayList<>(ct.getTypeParameters());
        if (ct.getExtendsClause() != null) {
            parts.add(ct.getExtendsClause());
        }
        parts.addAll(ct.getImplementsClause());
        parts.addAll(ct.getPermitsClause());
        for (Tree p : parts) {
            after = Math.max(after, sp.getEndPosition(cu, p));
        }
        for (AnnotationTree a : ct.getModifiers().getAnnotations()) {
            after = Math.max(after, sp.getEndPosition(cu, a));
        }
        int i = src.indexOf('{', (int) after);
        return i;
    }

    static String blankAnnotations(String src, SourcePositions sp, CompilationUnitTree cu, ModifiersTree mods, long from, long to) {
        StringBuilder s = new StringBuilder(src.substring((int) from, (int) to));
        for (AnnotationTree a : mods.getAnnotations()) {
            blank(s, a, sp, cu, from);
        }
        return s.toString();
    }

    static String blankAllAnnotations(String src, SourcePositions sp, CompilationUnitTree cu, Tree m, long from, long to) {
        StringBuilder s = new StringBuilder(src.substring((int) from, (int) to));
        new TreeScanner<Void, Void>() {
            @Override
            public Void visitAnnotation(AnnotationTree a, Void v) {
                blank(s, a, sp, cu, from);
                return null;
            }
        }.scan(m, null);
        return s.toString();
    }

    static void blank(StringBuilder s, AnnotationTree a, SourcePositions sp, CompilationUnitTree cu, long from) {
        String simple = a.getAnnotationType().toString();
        simple = simple.substring(simple.lastIndexOf('.') + 1);
        if (KEPT_ANNOTATIONS.contains(simple)) {
            return;
        }
        int as = (int) (sp.getStartPosition(cu, a) - from);
        int ae = (int) (sp.getEndPosition(cu, a) - from);
        for (int i = as; i < ae; i++) {
            if (s.charAt(i) != '\n') {
                s.setCharAt(i, ' ');
            }
        }
    }

    static String text(String src, SourcePositions sp, CompilationUnitTree cu, Tree t) {
        return src.substring((int) sp.getStartPosition(cu, t), (int) sp.getEndPosition(cu, t));
    }
}
