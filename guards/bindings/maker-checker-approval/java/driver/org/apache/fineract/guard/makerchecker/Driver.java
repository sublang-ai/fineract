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
package org.apache.fineract.guard.makerchecker;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.io.PrintStream;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;
import org.apache.fineract.commands.domain.CommandProcessingResultType;
import org.apache.fineract.commands.domain.CommandSource;
import org.apache.fineract.commands.domain.CommandWrapper;
import org.apache.fineract.commands.handler.NewCommandSourceHandler;
import org.apache.fineract.commands.provider.CommandHandlerProvider;
import org.apache.fineract.commands.service.CommandSourceService;
import org.apache.fineract.commands.service.CommandSourceServiceTxProxy;
import org.apache.fineract.commands.service.IdempotencyKeyGenerator;
import org.apache.fineract.commands.service.IdempotencyKeyResolver;
import org.apache.fineract.commands.service.PortfolioCommandSourceWritePlatformService;
import org.apache.fineract.commands.service.PortfolioCommandSourceWritePlatformServiceImpl;
import org.apache.fineract.commands.service.PortfolioCommandSourceWritePlatformServiceImplTxProxy;
import org.apache.fineract.commands.service.SynchronousCommandProcessingService;
import org.apache.fineract.commands.service.SynchronousCommandProcessingServiceTxProxy;
import org.apache.fineract.infrastructure.configuration.domain.ConfigurationDomainServiceJpa;
import org.apache.fineract.infrastructure.configuration.domain.GlobalConfigurationRepositoryWrapper;
import org.apache.fineract.infrastructure.core.api.JsonCommand;
import org.apache.fineract.infrastructure.core.data.CommandProcessingResult;
import org.apache.fineract.infrastructure.core.data.CommandProcessingResultBuilder;
import org.apache.fineract.infrastructure.core.domain.FineractRequestContextHolder;
import org.apache.fineract.infrastructure.core.exception.ErrorHandler;
import org.apache.fineract.infrastructure.core.serialization.FromJsonHelper;
import org.apache.fineract.infrastructure.jobs.service.SchedulerJobRunnerReadService;
import org.apache.fineract.infrastructure.core.serialization.ToApiJsonSerializer;
import org.apache.fineract.infrastructure.security.service.PlatformSecurityContext;
import org.apache.fineract.useradministration.domain.AppUser;
import org.apache.fineract.useradministration.domain.Permission;
import org.apache.fineract.useradministration.domain.Role;

/**
 * The driver of the guard binding maker-checker-approval. One process follows one sequence: it reads one event a line
 * from standard input, as JSON, causes it on the code under test and writes the effect it observed as one line of JSON
 * to standard output. Nothing else is written to standard output; a failure of the driver itself is written as
 * {@code {"failure": "..."}} and ends the process.
 * <p>
 * The world of a sequence: users ana (id 1) and ben (id 2); one client, id 7, whose first name is "Before"; the task
 * UPDATE_CLIENT, with maker-checker enabled on its permission and the global setting maker-checker enabled; the change
 * sets the client's first name to "After". See review.md.
 */
public final class Driver {

    static final long CLIENT_ID = 7L;
    static final String BODY = "{\"firstname\":\"After\"}";
    /** The names of the two rows of c_configuration, as ConfigurationDomainServiceJpa reads them at this revision. */
    static final String MAKER_CHECKER = "maker-checker";
    static final String ENABLE_SAME_MAKER_CHECKER = "enable-same-maker-checker";
    /** The exceptions the API answers as a failure that an approval or a resend can end with (review.md). */
    static final Set<String> REFUSALS = Set.of("CommandNotAwaitingApprovalException", "NoAuthorizationException",
            "UnsupportedCommandException");

    private final Store store = new Store();
    private final Map<String, AppUser> users = new LinkedHashMap<>();
    private final Map<String, Permission> permissions = new LinkedHashMap<>();
    private final GlobalConfigurationRepositoryWrapper globalConfiguration = new GlobalConfigurationRepositoryWrapper();
    private final FineractRequestContextHolder requestContext = new FineractRequestContextHolder();
    private final PortfolioCommandSourceWritePlatformService entry;
    private AppUser current;
    private int dispatches;

    Driver() {
        Tx.reset(store);
        signIn("ana", 1L);
        signIn("ben", 2L);
        // As the rows of m_permission that Fineract's seed data holds for these codes.
        Permission task = permission("portfolio", "UPDATE_CLIENT", "CLIENT", "UPDATE");
        task.enableMakerChecker(true);
        permissions.put(task.getCode(), task);
        permissions.put("UPDATE_CLIENT_CHECKER", permission("portfolio", "UPDATE_CLIENT_CHECKER", "CLIENT", "UPDATE_CHECKER"));
        permissions.put("CHECKER_SUPER_USER", permission("special", "CHECKER_SUPER_USER", null, null));
        globalConfiguration.setEnabled(MAKER_CHECKER, true);
        globalConfiguration.setEnabled(ENABLE_SAME_MAKER_CHECKER, false);

        PlatformSecurityContext context = new PlatformSecurityContext() {

            @Override
            public AppUser authenticatedUser() {
                return current;
            }

            @Override
            public AppUser authenticatedUser(CommandWrapper commandWrapper) {
                return current;
            }
        };
        ConfigurationDomainServiceJpa configuration = new ConfigurationDomainServiceJpa(permissions::get, globalConfiguration);
        FromJsonHelper json = new FromJsonHelper();
        CommandHandlerProvider handlers = new CommandHandlerProvider();
        handlers.register("CLIENT", "UPDATE", new NewCommandSourceHandler() {

            @Override
            public CommandProcessingResult processCommand(JsonCommand command) {
                // The client's update, as UpdateClientCommandHandler.processCommand runs it: the method is
                // @Transactional, so its write joins the transaction the pipeline has open, or commits in one of its
                // own where the pipeline has none open.
                return Tx.required(() -> {
                    dispatches++;
                    store.writeClientFirstname("After");
                    return new CommandProcessingResultBuilder().withCommandId(command.commandId()).withEntityId(CLIENT_ID)
                            .withClientId(CLIENT_ID).build();
                });
            }
        });
        ToApiJsonSerializer<Object> serializer = new ToApiJsonSerializer<>() {

            @Override
            public String serialize(Object object) {
                return "{}";
            }

            @Override
            public String serializeResult(Object object) {
                return "{}";
            }
        };
        // Each service is built through its one constructor, as Spring builds the bean, from the collaborators below; a
        // parameter no collaborator fits, or that two fit, stops the driver.
        Object[] collaborators = { context, store, json, configuration, handlers, serializer, requestContext, new ErrorHandler(),
                new IdempotencyKeyGenerator(), (SchedulerJobRunnerReadService) () -> true,
                new org.springframework.context.ApplicationContext() {

                    @Override
                    public <T> T getBean(String name, Class<T> type) {
                        throw new IllegalStateException("no bean " + name + " in the guard's world");
                    }
                } };
        CommandSourceService commandSources = new CommandSourceServiceTxProxy(wire(CommandSourceService.class, collaborators));
        IdempotencyKeyResolver resolver = wire(IdempotencyKeyResolver.class, collaborators);
        SynchronousCommandProcessingService processing = new SynchronousCommandProcessingServiceTxProxy(
                wire(SynchronousCommandProcessingService.class, with(collaborators, commandSources, resolver)));
        entry = new PortfolioCommandSourceWritePlatformServiceImplTxProxy(
                wire(PortfolioCommandSourceWritePlatformServiceImpl.class, with(collaborators, processing)));
    }

    private static Object[] with(Object[] collaborators, Object... more) {
        Object[] all = java.util.Arrays.copyOf(collaborators, collaborators.length + more.length);
        System.arraycopy(more, 0, all, collaborators.length, more.length);
        return all;
    }

    /** Builds a bean through its one public constructor, each parameter from the one collaborator of its type. */
    private static <T> T wire(Class<T> type, Object[] collaborators) {
        var constructors = type.getConstructors();
        if (constructors.length != 1) {
            throw new IllegalStateException(type.getSimpleName() + ": expected one public constructor, found " + constructors.length);
        }
        Class<?>[] wanted = constructors[0].getParameterTypes();
        Object[] args = new Object[wanted.length];
        for (int i = 0; i < wanted.length; i++) {
            Object match = null;
            for (Object c : collaborators) {
                if (wanted[i].isInstance(c)) {
                    if (match != null) {
                        throw new IllegalStateException(type.getSimpleName() + ": two collaborators for " + wanted[i].getName());
                    }
                    match = c;
                }
            }
            if (match == null) {
                throw new IllegalStateException(type.getSimpleName() + ": no collaborator for " + wanted[i].getName());
            }
            args[i] = match;
        }
        try {
            return type.cast(constructors[0].newInstance(args));
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException(e);
        }
    }

    private static Permission permission(String grouping, String code, String entityName, String actionName) {
        Permission p = new Permission(grouping, entityName, actionName);
        try {
            java.lang.reflect.Field f = Permission.class.getDeclaredField("code");
            f.setAccessible(true);
            f.set(p, code);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException(e);
        }
        if (!p.getCode().equals(code)) {
            throw new IllegalStateException("permission " + code);
        }
        return p;
    }

    private Role role(boolean task, boolean checker, boolean superUser) {
        Role role = new Role("guard role", "the actor's permissions at this event");
        if (task) {
            role.updatePermission(permissions.get("UPDATE_CLIENT"), true);
        }
        if (checker) {
            role.updatePermission(permissions.get("UPDATE_CLIENT_CHECKER"), true);
        }
        if (superUser) {
            role.updatePermission(permissions.get("CHECKER_SUPER_USER"), true);
        }
        return role;
    }

    /** The change: an update of client 7's first name, as the client API sends it to logCommandSource. */
    private static CommandWrapper change() {
        return new CommandWrapper(null, null, CLIENT_ID, null, null, "UPDATE", "CLIENT", CLIENT_ID, null, "/clients/" + CLIENT_ID, BODY,
                null, null, null, null, null, null, null);
    }

    Map<String, Object> submit(String maker, boolean superUser) {
        AppUser user = user(maker);
        user.replaceRolesForGuard(Set.of(role(true, false, superUser)));
        return cause(user, () -> entry.logCommandSource(change()));
    }

    Map<String, Object> approve(String approver, boolean resend, boolean checker, boolean superUser, boolean sameMaker) {
        AppUser user = user(approver);
        user.replaceRolesForGuard(Set.of(role(false, checker, superUser)));
        globalConfiguration.setEnabled(ENABLE_SAME_MAKER_CHECKER, sameMaker);
        if (resend) {
            return cause(user, () -> entry.logCommandSource(change()));
        }
        CommandSource row = changeRow();
        if (row == null) {
            throw new IllegalStateException("approve from the inbox with no change submitted");
        }
        long id = row.getId();
        return cause(user, () -> entry.approveEntry(id));
    }

    private Map<String, Object> cause(AppUser actor, Runnable call) {
        requestContext.startRequestForGuard();
        current = actor;
        int before = dispatches;
        boolean refused = false;
        String outcome = "returned";
        try {
            call.run();
        } catch (RuntimeException e) {
            // By name: which of these classes exist depends on the revision the copy holds.
            String name = e.getClass().getSimpleName();
            if (name.equals("RollbackTransactionNotApprovedException")) {
                outcome = "waits for approval";
            } else if (REFUSALS.contains(name)) {
                refused = true;
                outcome = name + ": " + e.getMessage();
            } else {
                throw e;
            }
        } finally {
            current = null;
        }
        if (Tx.active()) {
            throw new IllegalStateException("a transaction was left open");
        }
        CommandSource row = changeRow();
        Map<String, Object> effect = new LinkedHashMap<>();
        effect.put("refused", refused);
        effect.put("dispatched", dispatches > before);
        effect.put("applied", "After".equals(store.committedClientFirstname()));
        effect.put("state", row == null ? null : statusName(row.getStatus()));
        AppUser checker = row == null ? null : checkerOf(row);
        effect.put("checker", checker == null ? null : checker.getUsername());
        effect.put("outcome", outcome);
        return effect;
    }

    /** The field CommandSource.checker of a committed row; the entity has no getter for it before FINERACT-1977. */
    private static AppUser checkerOf(CommandSource row) {
        try {
            java.lang.reflect.Field f = CommandSource.class.getDeclaredField("checker");
            f.setAccessible(true);
            return (AppUser) f.get(row);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException(e);
        }
    }

    /** The declared name of a command source status, read through CommandProcessingResultType. */
    private static String statusName(Integer status) {
        return switch (CommandProcessingResultType.fromInt(status)) {
            case AWAITING_APPROVAL -> "awaiting";
            case ERROR -> "error";
            case PROCESSED -> "processed";
            case UNDER_PROCESSING -> "processing";
            case REJECTED -> "rejected";
            default -> throw new IllegalStateException("a status outside the declaration: " + status);
        };
    }

    /** The committed row the submission created: the change's row, the first in the sequence. */
    private CommandSource changeRow() {
        return store.committedRow(1L);
    }

    AppUser signIn(String name, long id) {
        var principal = new AppUser(id, name, Set.of());
        users.put(name, principal);
        return principal;
    }

    private AppUser user(String name) {
        AppUser user = users.get(name);
        if (user == null) {
            throw new IllegalArgumentException("unknown user " + name);
        }
        return user;
    }

    // ---------------------------------------------------------------- the line protocol

    public static void main(String[] args) throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(java.io.FileDescriptor.out), true, StandardCharsets.UTF_8);
        // Nothing the code under test prints reaches the protocol.
        System.setOut(System.err);
        Driver driver = new Driver();
        BufferedReader in = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.UTF_8));
        String line;
        while ((line = in.readLine()) != null) {
            if (line.isBlank()) {
                continue;
            }
            try {
                Map<String, Object> e = Json.parse(line);
                Map<String, Object> effect = switch ((String) e.get("event")) {
                    case "submit" -> driver.submit((String) e.get("maker"), (Boolean) e.get("superUser"));
                    case "approve" -> driver.approve((String) e.get("approver"), (Boolean) e.get("resend"), (Boolean) e.get("taskChecker"),
                            (Boolean) e.get("superUser"), (Boolean) e.get("sameMaker"));
                    default -> throw new IllegalArgumentException("unknown event " + e.get("event"));
                };
                out.println(Json.write(effect));
            } catch (RuntimeException | Error failure) {
                failure.printStackTrace(System.err);
                Map<String, Object> f = new LinkedHashMap<>();
                f.put("failure", failure.toString());
                out.println(Json.write(f));
                System.exit(2);
            }
        }
    }
}
