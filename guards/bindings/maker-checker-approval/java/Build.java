/**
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
import com.sun.source.tree.ImportTree;
import com.sun.source.tree.MethodTree;
import com.sun.source.tree.ModifiersTree;
import com.sun.source.tree.Tree;
import com.sun.source.tree.VariableTree;
import com.sun.source.util.JavacTask;
import com.sun.source.util.SourcePositions;
import com.sun.source.util.Trees;
import java.io.IOException;
import java.io.StringWriter;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import javax.lang.model.element.Modifier;
import javax.tools.Diagnostic;
import javax.tools.DiagnosticCollector;
import javax.tools.JavaCompiler;
import javax.tools.JavaFileObject;
import javax.tools.StandardJavaFileManager;
import javax.tools.ToolProvider;

/**
 * Builds the code under test for the guard binding maker-checker-approval, from the copy's own sources, without
 * Gradle, Lombok or Spring, none of which this machine holds.
 *
 * <ul>
 * <li>Each file of {@link #WHOLE} is compiled whole, its text unchanged, with the members Lombok would generate for its
 * Lombok annotations appended before its closing brace ({@link #lombok}). Any Lombok annotation or form this class does
 * not handle stops the build.</li>
 * <li>Of AppUser.java and ConfigurationDomainServiceJpa.java, too large and too bound to JPA, Spring Security and the
 * database to compile whole here, the members in {@link #APP_USER_MEMBERS} and {@link #CONFIGURATION_MEMBERS} are
 * copied verbatim into a class of the same name; each must be found exactly once, or the build stops.</li>
 * <li>For each class of {@link #PROXIED}, a subclass stands for the proxy Spring puts in front of the bean: it delegates
 * every public method to the target and runs each method the source marks {@code @Transactional} in a transaction of
 * the driver's emulation, so that a fault that removes the annotation changes what runs in a transaction.</li>
 * <li>Everything is compiled with the binding's stand-ins for the collaborators ({@code java/stubs.txt}) and its driver
 * ({@code java/driver}). Any compile error stops the build: the binding fails closed when the code drifts.</li>
 * </ul>
 *
 * Usage: {@code java Build.java <copy root> <output folder> <binding java folder>}.
 */
public final class Build {

    static final String CORE = "fineract-core/src/main/java/org/apache/fineract/";
    static final String PROVIDER = "fineract-provider/src/main/java/org/apache/fineract/";

    static final List<String> WHOLE = List.of( //
            CORE + "commands/service/PortfolioCommandSourceWritePlatformServiceImpl.java", //
            CORE + "commands/service/SynchronousCommandProcessingService.java", //
            CORE + "commands/service/CommandSourceService.java", //
            CORE + "commands/service/IdempotencyKeyResolver.java", //
            CORE + "commands/domain/CommandSource.java", //
            CORE + "commands/domain/CommandWrapper.java", //
            CORE + "commands/domain/CommandProcessingResultType.java", //
            CORE + "commands/exception/CommandNotAwaitingApprovalException.java", //
            CORE + "commands/exception/CommandNotFoundException.java", //
            CORE + "commands/exception/UnsupportedCommandException.java", //
            CORE + "infrastructure/core/data/CommandProcessingResult.java", //
            CORE + "infrastructure/core/data/CommandProcessingResultBuilder.java", //
            CORE + "infrastructure/security/exception/NoAuthorizationException.java", //
            CORE + "useradministration/api/PasswordPreferencesApiConstants.java", //
            CORE + "useradministration/domain/Role.java", //
            CORE + "useradministration/domain/Permission.java", //
            PROVIDER + "useradministration/exception/PermissionNotFoundException.java", //
            CORE + "infrastructure/core/domain/AbstractPersistableCustom.java", //
            CORE + "infrastructure/core/exception/AbstractPlatformException.java", //
            CORE + "infrastructure/core/exception/AbstractPlatformDomainRuleException.java", //
            CORE + "infrastructure/core/exception/AbstractPlatformResourceNotFoundException.java", //
            CORE + "infrastructure/core/exception/GeneralPlatformDomainRuleException.java", //
            CORE + "infrastructure/core/exception/IdempotentCommandProcessFailedException.java", //
            CORE + "infrastructure/core/exception/IdempotentCommandProcessSucceedException.java", //
            CORE + "infrastructure/core/exception/IdempotentCommandProcessUnderProcessingException.java", //
            CORE + "infrastructure/core/exception/AbstractIdempotentCommandException.java", //
            CORE + "commands/service/CommandProcessingService.java", //
            CORE + "commands/service/PortfolioCommandSourceWritePlatformService.java");

    /**
     * Compiled whole where the copy holds them: the exception that reports a held change, which FINERACT-1977 replaced.
     * Exactly one of the two must be present.
     */
    static final List<String> HELD_CHANGE_EXCEPTIONS = List.of( //
            CORE + "commands/exception/RollbackTransactionAsCommandIsNotApprovedByCheckerException.java", //
            CORE + "commands/exception/RollbackTransactionNotApprovedException.java");

    static final String APP_USER = CORE + "useradministration/domain/AppUser.java";
    /** Name and number of parameters of each member of AppUser copied verbatim. */
    static final List<String> APP_USER_MEMBERS = List.of("hasNotPermissionForAnyOf/1", "hasNotPermissionTo/1", "hasPermissionTo/1",
            "hasAllFunctionsPermission/0", "validateHasPermissionTo/1", "validateHasCheckerPermissionTo/1");
    /** Members FINERACT-1977 added: copied verbatim where the copy's source holds them, each at most once. */
    static final List<String> APP_USER_LATER_MEMBERS = List.of("isCheckerSuperUser/0");

    static final String CONFIGURATION = PROVIDER + "infrastructure/configuration/domain/ConfigurationDomainServiceJpa.java";
    static final List<String> CONFIGURATION_MEMBERS = List.of("isMakerCheckerEnabledForTask/1", "getGlobalConfigurationPropertyData/1");
    static final List<String> CONFIGURATION_LATER_MEMBERS = List.of("isSameMakerCheckerEnabled/0");

    static final List<String> PROXIED = List.of( //
            CORE + "commands/service/PortfolioCommandSourceWritePlatformServiceImpl.java", //
            CORE + "commands/service/SynchronousCommandProcessingService.java", //
            CORE + "commands/service/CommandSourceService.java");

    static final Set<String> LOMBOK_HANDLED = Set.of("Getter", "Setter", "Builder", "NoArgsConstructor", "AllArgsConstructor",
            "RequiredArgsConstructor", "Slf4j", "ToString");

    private final Path root;
    private final Path gen;
    private final StringBuilder manifest = new StringBuilder();

    private Build(Path root, Path gen) {
        this.root = root;
        this.gen = gen;
    }

    public static void main(String[] args) throws Exception {
        if (args.length != 3) {
            throw new IllegalArgumentException("usage: Build <copy root> <output folder> <binding java folder>");
        }
        Path root = Path.of(args[0]).toAbsolutePath().normalize();
        Path out = Path.of(args[1]).toAbsolutePath().normalize();
        Path harness = Path.of(args[2]).toAbsolutePath().normalize();
        deleteTree(out);
        Path gen = out.resolve("gen");
        Path classes = out.resolve("classes");
        Files.createDirectories(gen);
        Files.createDirectories(classes);
        Build build = new Build(root, gen);
        for (String path : WHOLE) {
            build.whole(path);
        }
        int held = 0;
        for (String path : HELD_CHANGE_EXCEPTIONS) {
            if (Files.exists(root.resolve(path))) {
                build.whole(path);
                held++;
            }
        }
        if (held != 1) {
            throw new IllegalStateException("expected one of " + HELD_CHANGE_EXCEPTIONS + ", found " + held);
        }
        build.appUser();
        build.configuration();
        for (String path : PROXIED) {
            build.proxy(path);
        }
        Files.writeString(out.resolve("members.txt"), build.manifest.toString());
        // Keep the small collaborator types together. Each public Java type needs a separate compiler input.
        String stubs = Files.readString(harness.resolve("stubs.txt"));
        for (String section : stubs.split("(?m)^// File ")) {
            int end = section.indexOf('\n');
            if (end < 0 || !section.substring(0, end).endsWith(".java")) {
                continue;
            }
            Path file = gen.resolve(section.substring(0, end)).normalize();
            if (!file.startsWith(gen) || Files.exists(file)) {
                throw new IOException("Unexpected stub path " + file);
            }
            Files.createDirectories(file.getParent());
            Files.writeString(file, section.substring(end + 1));
        }
        List<Path> sources = new ArrayList<>();
        sources.add(root.resolve("guard-tests/spex/ProbeRecords.java"));
        for (Path dir : List.of(gen, harness.resolve("driver"))) {
            try (Stream<Path> walk = Files.walk(dir)) {
                walk.filter(p -> p.toString().endsWith(".java")).sorted().forEach(sources::add);
            }
        }
        compile(sources, classes);
    }

    // ---------------------------------------------------------------- parsing

    private record Parsed(String text, CompilationUnitTree unit, ClassTree type, SourcePositions positions) {

        String source(Tree tree) {
            return text.substring((int) positions.getStartPosition(unit, tree), (int) positions.getEndPosition(unit, tree));
        }
    }

    private Parsed parse(String path) throws IOException {
        Path file = root.resolve(path);
        String text = Files.readString(file, StandardCharsets.UTF_8);
        JavaCompiler compiler = ToolProvider.getSystemJavaCompiler();
        StandardJavaFileManager files = compiler.getStandardFileManager(null, Locale.ROOT, StandardCharsets.UTF_8);
        JavacTask task = (JavacTask) compiler.getTask(null, files, null, List.of("-proc:none"), null, files.getJavaFileObjects(file));
        CompilationUnitTree unit = task.parse().iterator().next();
        String simple = file.getFileName().toString().replace(".java", "");
        ClassTree type = unit.getTypeDecls().stream().filter(t -> t instanceof ClassTree c && c.getSimpleName().contentEquals(simple))
                .map(t -> (ClassTree) t).findFirst().orElseThrow(() -> new IllegalStateException(path + ": no type " + simple));
        return new Parsed(text, unit, type, Trees.instance(task).getSourcePositions());
    }

    private Path target(CompilationUnitTree unit, String simpleName) throws IOException {
        String pkg = unit.getPackageName().toString();
        Path dir = gen.resolve(pkg.replace('.', '/'));
        Files.createDirectories(dir);
        return dir.resolve(simpleName + ".java");
    }

    // ---------------------------------------------------------------- whole files

    private void whole(String path) throws IOException {
        Parsed p = parse(path);
        Set<String> lombokImports = p.unit().getImports().stream().map(i -> i.getQualifiedIdentifier().toString())
                .filter(n -> n.startsWith("lombok.")).collect(Collectors.toSet());
        for (String imported : lombokImports) {
            String simple = imported.substring(imported.lastIndexOf('.') + 1);
            if (!LOMBOK_HANDLED.contains(simple) && !simple.equals("AccessLevel")) {
                throw new IllegalStateException(path + ": Lombok " + imported + " is not handled by this build");
            }
        }
        String generated = lombok(path, p, lombokImports);
        int close = (int) p.positions().getEndPosition(p.unit(), p.type()) - 1;
        if (p.text().charAt(close) != '}') {
            throw new IllegalStateException(path + ": class does not end with }");
        }
        String text = p.text().substring(0, close) + generated + p.text().substring(close);
        Files.writeString(target(p.unit(), p.type().getSimpleName().toString()), text);
        manifest.append("whole ").append(path).append(generated.isEmpty() ? "" : " + Lombok members").append('\n');
    }

    private static boolean isLombok(AnnotationTree a, Set<String> lombokImports) {
        String name = a.getAnnotationType().toString();
        if (name.startsWith("lombok.")) {
            return true;
        }
        return lombokImports.stream().anyMatch(i -> i.endsWith("." + name));
    }

    private static String simpleName(AnnotationTree a) {
        String name = a.getAnnotationType().toString();
        return name.substring(name.lastIndexOf('.') + 1);
    }

    private static List<AnnotationTree> lombokAnnotations(ModifiersTree mods, Set<String> lombokImports) {
        return mods.getAnnotations().stream().map(a -> (AnnotationTree) a).filter(a -> isLombok(a, lombokImports)).toList();
    }

    private record Field(String name, String type, boolean isFinal, boolean initialized, boolean getter, boolean setterNone) {
    }

    /** The members Lombok generates for the annotations it handles, as source text. */
    private String lombok(String path, Parsed p, Set<String> lombokImports) {
        ClassTree type = p.type();
        String name = type.getSimpleName().toString();
        boolean isEnum = type.getKind() == Tree.Kind.ENUM;
        Set<String> onClass = new HashSet<>();
        for (AnnotationTree a : lombokAnnotations(type.getModifiers(), lombokImports)) {
            if (!a.getArguments().isEmpty()) {
                throw new IllegalStateException(path + ": @" + a + " with arguments is not handled");
            }
            onClass.add(simpleName(a));
        }
        List<Field> fields = new ArrayList<>();
        Map<String, Set<Integer>> methods = new LinkedHashMap<>();
        for (Tree member : type.getMembers()) {
            if (member instanceof MethodTree m) {
                methods.computeIfAbsent(m.getName().toString().toLowerCase(Locale.ROOT), k -> new HashSet<>()).add(m.getParameters().size());
            }
            if (member instanceof VariableTree v) {
                Set<Modifier> flags = v.getModifiers().getFlags();
                List<AnnotationTree> la = lombokAnnotations(v.getModifiers(), lombokImports);
                if (flags.contains(Modifier.STATIC)) {
                    if (!la.isEmpty()) {
                        throw new IllegalStateException(path + ": Lombok on static field " + v.getName());
                    }
                    continue;
                }
                boolean getter = false;
                boolean setterNone = false;
                for (AnnotationTree a : la) {
                    String s = simpleName(a);
                    String args = a.getArguments().toString();
                    if (s.equals("Getter") && (a.getArguments().isEmpty() || args.replace(" ", "").equals("onMethod=@__(@Override)"))) {
                        getter = true;
                    } else if (s.equals("Setter") && args.contains("AccessLevel.NONE")) {
                        setterNone = true;
                    } else {
                        throw new IllegalStateException(path + ": field " + v.getName() + ": @" + a + " is not handled");
                    }
                }
                fields.add(new Field(v.getName().toString(), v.getType().toString(), flags.contains(Modifier.FINAL), v.getInitializer() != null,
                        getter, setterNone));
            }
        }
        StringBuilder out = new StringBuilder();
        out.append("\n    // ---- Generated by the guard binding maker-checker-approval in place of Lombok: ").append(onClass).append('\n');
        if (onClass.contains("Slf4j")) {
            out.append("    private static final org.slf4j.Logger log = org.slf4j.LoggerFactory.getLogger(").append(name).append(".class);\n");
        }
        for (Field f : fields) {
            boolean bool = f.type().equals("boolean");
            String cap = f.name().substring(0, 1).toUpperCase(Locale.ROOT) + f.name().substring(1);
            String base = bool && f.name().matches("is[A-Z].*") ? f.name().substring(2) : cap;
            String getterName = bool ? (f.name().matches("is[A-Z].*") ? f.name() : "is" + cap) : "get" + cap;
            if ((onClass.contains("Getter") || f.getter()) && !has(methods, getterName, 0)) {
                out.append("    public ").append(f.type()).append(' ').append(getterName).append("() { return this.").append(f.name())
                        .append("; }\n");
            }
            if (onClass.contains("Setter") && !f.isFinal() && !f.setterNone() && !has(methods, "set" + base, 1)) {
                out.append("    public void set").append(base).append("(final ").append(f.type()).append(' ').append(f.name())
                        .append(") { this.").append(f.name()).append(" = ").append(f.name()).append("; }\n");
            }
        }
        String visibility = isEnum ? "" : "public ";
        if (onClass.contains("RequiredArgsConstructor")) {
            out.append(constructor(visibility, name, fields.stream().filter(f -> f.isFinal() && !f.initialized()).toList()));
        }
        List<Field> all = fields.stream().filter(f -> !(f.isFinal() && f.initialized())).toList();
        if (onClass.contains("AllArgsConstructor")) {
            out.append(constructor(visibility, name, all));
        }
        if (onClass.contains("NoArgsConstructor")) {
            out.append("    ").append(visibility).append(name).append("() { }\n");
        }
        if (onClass.contains("Builder")) {
            if (!onClass.contains("AllArgsConstructor")) {
                throw new IllegalStateException(path + ": @Builder without @AllArgsConstructor is not handled");
            }
            String b = name + "Builder";
            out.append("    public static ").append(b).append(" builder() { return new ").append(b).append("(); }\n");
            out.append("    public static class ").append(b).append(" {\n");
            for (Field f : all) {
                out.append("        private ").append(f.type()).append(' ').append(f.name()).append(";\n");
                out.append("        public ").append(b).append(' ').append(f.name()).append("(final ").append(f.type()).append(' ')
                        .append(f.name()).append(") { this.").append(f.name()).append(" = ").append(f.name()).append("; return this; }\n");
            }
            out.append("        public ").append(name).append(" build() { return new ").append(name).append('(')
                    .append(all.stream().map(Field::name).collect(Collectors.joining(", "))).append("); }\n");
            out.append("    }\n");
        }
        if (onClass.contains("ToString") && !has(methods, "toString", 0)) {
            out.append("    @Override public String toString() { return \"").append(name).append("(\" + ")
                    .append(fields.isEmpty() ? "\"\"" : fields.stream().map(f -> "\"" + f.name() + "=\" + this." + f.name())
                            .collect(Collectors.joining(" + \", \" + ")))
                    .append(" + \")\"; }\n");
        }
        if (out.toString().endsWith(onClass + "\n") && onClass.isEmpty()) {
            return "";
        }
        return out.toString();
    }

    private static boolean has(Map<String, Set<Integer>> methods, String name, int params) {
        return methods.getOrDefault(name.toLowerCase(Locale.ROOT), Set.of()).contains(params);
    }

    private static String constructor(String visibility, String name, List<Field> fields) {
        StringBuilder out = new StringBuilder("    ").append(visibility).append(name).append('(');
        out.append(fields.stream().map(f -> "final " + f.type() + " " + f.name()).collect(Collectors.joining(", "))).append(") {");
        for (Field f : fields) {
            out.append(" this.").append(f.name()).append(" = ").append(f.name()).append(';');
        }
        return out.append(" }\n").toString();
    }

    // ---------------------------------------------------------------- members copied verbatim

    private String members(String path, Parsed p, List<String> wanted) {
        return members(path, p, wanted, false);
    }

    private String members(String path, Parsed p, List<String> wanted, boolean mayBeAbsent) {
        StringBuilder out = new StringBuilder();
        for (String w : wanted) {
            String name = w.substring(0, w.indexOf('/'));
            int params = Integer.parseInt(w.substring(w.indexOf('/') + 1));
            List<MethodTree> found = p.type().getMembers().stream().filter(m -> m instanceof MethodTree).map(m -> (MethodTree) m)
                    .filter(m -> m.getName().contentEquals(name) && m.getParameters().size() == params).toList();
            if (mayBeAbsent && found.isEmpty()) {
                manifest.append("absent ").append(path).append(' ').append(w).append('\n');
                continue;
            }
            if (found.size() != 1) {
                throw new IllegalStateException(path + ": expected one member " + w + ", found " + found.size());
            }
            out.append("    // verbatim from ").append(path).append('\n');
            out.append("    ").append(p.source(found.get(0))).append("\n\n");
            manifest.append("member ").append(path).append(' ').append(w).append('\n');
        }
        return out.toString();
    }

    private static void requireField(String path, Parsed p, String name, String type) {
        boolean ok = p.type().getMembers().stream().anyMatch(m -> m instanceof VariableTree v && v.getName().contentEquals(name)
                && v.getType().toString().equals(type) && !v.getModifiers().getFlags().contains(Modifier.STATIC));
        if (!ok) {
            throw new IllegalStateException(path + ": expected field " + type + " " + name);
        }
    }

    private static String license() {
        return "/* Generated by the guard binding maker-checker-approval (Build.java); see review.md. */\n";
    }

    private void appUser() throws IOException {
        Parsed p = parse(APP_USER);
        requireField(APP_USER, p, "roles", "Set<Role>");
        String text = license() + "package org.apache.fineract.useradministration.domain;\n\n" //
                + "import java.util.Set;\n" //
                + "import org.apache.fineract.infrastructure.core.domain.AbstractPersistableCustom;\n" //
                + "import org.apache.fineract.infrastructure.security.exception.NoAuthorizationException;\n\n" //
                + "/** AppUser: the permission members of AppUser.java, verbatim, over its field roles. */\n" //
                + "public class AppUser extends AbstractPersistableCustom" + (persistableIsGeneric() ? "<Long>" : "") + " {\n\n" //
                + "    // as AppUser.roles\n" //
                + "    private Set<Role> roles;\n" //
                + "    // the driver's: the user's name, which the hook payload reads\n" //
                + "    private final String username;\n\n" //
                + "    public AppUser(final Long id, final String username, final Set<Role> roles) {\n" //
                + "        setId(id);\n        this.username = username;\n        this.roles = roles;\n    }\n\n" //
                + "    public void replaceRolesForGuard(final Set<Role> roles) {\n        this.roles = roles;\n    }\n\n" //
                + "    public String getUsername() {\n        return this.username;\n    }\n\n" //
                + "    public String getDisplayName() {\n        return this.username;\n    }\n\n" //
                + members(APP_USER, p, APP_USER_MEMBERS) + members(APP_USER, p, APP_USER_LATER_MEMBERS, true) + "}\n";
        Files.writeString(target(p.unit(), "AppUser"), text);
    }

    /** Whether the copy's AbstractPersistableCustom takes the id's type as a parameter, as it does from a later revision on. */
    private boolean persistableIsGeneric() throws IOException {
        return !parse(CORE + "infrastructure/core/domain/AbstractPersistableCustom.java").type().getTypeParameters().isEmpty();
    }

    private void configuration() throws IOException {
        Parsed p = parse(CONFIGURATION);
        requireField(CONFIGURATION, p, "permissionRepository", "PermissionRepository");
        requireField(CONFIGURATION, p, "globalConfigurationRepository", "GlobalConfigurationRepositoryWrapper");
        String text = license() + "package org.apache.fineract.infrastructure.configuration.domain;\n\n" //
                + "import jakarta.validation.constraints.NotNull;\n" //
                + "import org.apache.commons.lang3.StringUtils;\n" //
                + "import org.apache.fineract.infrastructure.configuration.data.GlobalConfigurationPropertyData;\n" //
                + "import org.apache.fineract.useradministration.domain.Permission;\n" //
                + "import org.apache.fineract.useradministration.domain.PermissionRepository;\n" //
                + "import org.apache.fineract.useradministration.exception.PermissionNotFoundException;\n\n" //
                + "/** ConfigurationDomainServiceJpa: the maker-checker members of ConfigurationDomainServiceJpa.java, verbatim. */\n" //
                + "public class ConfigurationDomainServiceJpa implements ConfigurationDomainService {\n\n" //
                + "    private final PermissionRepository permissionRepository;\n" //
                + "    private final GlobalConfigurationRepositoryWrapper globalConfigurationRepository;\n\n" //
                + "    public ConfigurationDomainServiceJpa(final PermissionRepository permissionRepository,\n" //
                + "            final GlobalConfigurationRepositoryWrapper globalConfigurationRepository) {\n" //
                + "        this.permissionRepository = permissionRepository;\n" //
                + "        this.globalConfigurationRepository = globalConfigurationRepository;\n    }\n\n" //
                + members(CONFIGURATION, p, CONFIGURATION_MEMBERS) + members(CONFIGURATION, p, CONFIGURATION_LATER_MEMBERS, true) + "}\n";
        Files.writeString(target(p.unit(), "ConfigurationDomainServiceJpa"), text);
    }

    // ---------------------------------------------------------------- the transactional proxy Spring puts in front

    private void proxy(String path) throws IOException {
        Parsed p = parse(path);
        String name = p.type().getSimpleName().toString();
        String proxy = name + "TxProxy";
        List<VariableTree> ctorFields = p.type().getMembers().stream().filter(m -> m instanceof VariableTree).map(m -> (VariableTree) m)
                .filter(v -> v.getModifiers().getFlags().contains(Modifier.FINAL) && !v.getModifiers().getFlags().contains(Modifier.STATIC)
                        && v.getInitializer() == null)
                .toList();
        StringBuilder out = new StringBuilder(license());
        out.append("package ").append(p.unit().getPackageName()).append(";\n\n");
        for (ImportTree i : p.unit().getImports()) {
            out.append(p.source(i)).append('\n');
        }
        out.append("\n/** Stands for the proxy Spring puts in front of the bean ").append(name).append(". */\n");
        out.append("public class ").append(proxy).append(" extends ").append(name).append(" {\n\n");
        out.append("    private final ").append(name).append(" target;\n\n");
        out.append("    public ").append(proxy).append("(final ").append(name).append(" target) {\n        super(")
                .append(ctorFields.stream().map(v -> "(" + v.getType() + ") null").collect(Collectors.joining(", "))).append(");\n");
        out.append("        this.target = target;\n    }\n");
        for (Tree member : p.type().getMembers()) {
            if (!(member instanceof MethodTree m) || m.getReturnType() == null) {
                continue;
            }
            Set<Modifier> flags = m.getModifiers().getFlags();
            if (!flags.contains(Modifier.PUBLIC) || flags.contains(Modifier.STATIC) || flags.contains(Modifier.FINAL)) {
                continue;
            }
            AnnotationTree txAnnotation = m.getModifiers().getAnnotations().stream().map(a -> (AnnotationTree) a)
                    .filter(a -> simpleName(a).equals("Transactional")).findFirst().orElse(null);
            boolean tx = txAnnotation != null;
            // REQUIRES_NEW suspends an active transaction; the emulation has none to suspend, and stops where one is active.
            boolean requiresNew = tx && txAnnotation.getArguments().toString().contains("REQUIRES_NEW");
            if (tx && !m.getThrows().isEmpty()) {
                throw new IllegalStateException(path + ": @Transactional " + m.getName() + " declares exceptions");
            }
            // Resilience4j's @Retry(fallbackMethod = ...): the fallback is called on the target with the exception the
            // call ended with. One attempt: the guard's world raises none of the failures the configured retry repeats.
            String fallback = null;
            for (var a : m.getModifiers().getAnnotations()) {
                if (simpleName((AnnotationTree) a).equals("Retry")) {
                    java.util.regex.Matcher fm = java.util.regex.Pattern.compile("fallbackMethod\\s*=\\s*\"(\\w+)\"")
                            .matcher(((AnnotationTree) a).getArguments().toString());
                    if (!fm.find()) {
                        throw new IllegalStateException(path + ": @Retry on " + m.getName() + " without fallbackMethod is not handled");
                    }
                    fallback = fm.group(1);
                }
            }
            if (fallback != null && tx) {
                throw new IllegalStateException(path + ": @Retry with @Transactional on " + m.getName() + " is not handled");
            }
            String ret = m.getReturnType().toString();
            String params = m.getParameters().stream().map(v -> "final " + v.getType() + " " + v.getName()).collect(Collectors.joining(", "));
            String args = m.getParameters().stream().map(v -> v.getName().toString()).collect(Collectors.joining(", "));
            String call = "target." + m.getName() + "(" + args + ")";
            out.append("\n    @Override\n    public ").append(ret).append(' ').append(m.getName()).append('(').append(params).append(')');
            if (!m.getThrows().isEmpty()) {
                out.append(" throws ").append(m.getThrows().stream().map(Object::toString).collect(Collectors.joining(", ")));
            }
            out.append(" {\n");
            String txCall = requiresNew ? "org.apache.fineract.guard.makerchecker.Tx.requiresNew" : "org.apache.fineract.guard.makerchecker.Tx.required";
            if (tx) {
                if (ret.equals("void")) {
                    out.append("        ").append(txCall).append("(() -> { ").append(call).append("; return null; });\n");
                } else {
                    out.append("        return ").append(txCall).append("(() -> ").append(call).append(");\n");
                }
                manifest.append(requiresNew ? "transactional-new " : "transactional ").append(name).append('.').append(m.getName()).append('\n');
            } else if (fallback != null) {
                if (ret.equals("void")) {
                    throw new IllegalStateException(path + ": @Retry on void " + m.getName() + " is not handled");
                }
                out.append("        try {\n            return ").append(call).append(";\n        } catch (Exception e) {\n            return target.")
                        .append(fallback).append("(e);\n        }\n");
                manifest.append("retry-fallback ").append(name).append('.').append(m.getName()).append(" -> ").append(fallback).append('\n');
            } else {
                out.append("        ").append(ret.equals("void") ? "" : "return ").append(call).append(";\n");
            }
            out.append("    }\n");
        }
        out.append("}\n");
        Files.writeString(target(p.unit(), proxy), out.toString());
    }

    // ---------------------------------------------------------------- compile

    private static void compile(List<Path> sources, Path classes) throws IOException {
        JavaCompiler compiler = ToolProvider.getSystemJavaCompiler();
        DiagnosticCollector<JavaFileObject> diagnostics = new DiagnosticCollector<>();
        try (StandardJavaFileManager files = compiler.getStandardFileManager(diagnostics, Locale.ROOT, StandardCharsets.UTF_8)) {
            StringWriter text = new StringWriter();
            boolean ok = compiler.getTask(text, files, diagnostics,
                    List.of("-d", classes.toString(), "-proc:none", "-encoding", "UTF-8", "-nowarn", "-Xlint:none", "-g"), null,
                    files.getJavaFileObjectsFromPaths(sources)).call();
            if (!ok) {
                for (Diagnostic<? extends JavaFileObject> d : diagnostics.getDiagnostics()) {
                    if (d.getKind() == Diagnostic.Kind.ERROR) {
                        System.err.println(d);
                    }
                }
                System.err.println(text);
                throw new IllegalStateException("the code under test does not compile in the binding's environment");
            }
        }
    }

    private static void deleteTree(Path dir) throws IOException {
        if (!Files.exists(dir)) {
            return;
        }
        try (Stream<Path> walk = Files.walk(dir)) {
            for (Path p : walk.sorted(Comparator.reverseOrder()).toList()) {
                Files.delete(p);
            }
        }
    }
}
