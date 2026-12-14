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
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.apache.fineract.commands.domain.CommandProcessingResultType;
import org.apache.fineract.commands.domain.CommandSource;
import org.apache.fineract.commands.domain.CommandWrapper;
import org.apache.fineract.commands.exception.CommandNotAwaitingApprovalException;
import org.apache.fineract.commands.exception.MakerCheckerCheckerOnlyInitiationException;
import org.apache.fineract.commands.exception.RollbackTransactionNotApprovedException;
import org.apache.fineract.commands.exception.UnsupportedCommandException;
import org.apache.fineract.commands.handler.NewCommandSourceHandler;
import org.apache.fineract.commands.provider.CommandHandlerProvider;
import org.apache.fineract.commands.service.CommandSourceService;
import org.apache.fineract.commands.service.CommandSourceServiceTxProxy;
import org.apache.fineract.commands.service.IdempotencyKeyGenerator;
import org.apache.fineract.commands.service.IdempotencyKeyResolver;
import org.apache.fineract.commands.service.PortfolioCommandSourceWritePlatformService;
import org.apache.fineract.commands.service.PortfolioCommandSourceWritePlatformServiceImpl;
import org.apache.fineract.commands.service.PortfolioCommandSourceWritePlatformServiceImplTxProxy;
import org.apache.fineract.commands.service.RecoverableErrorClassifier;
import org.apache.fineract.commands.service.SynchronousCommandProcessingService;
import org.apache.fineract.commands.service.SynchronousCommandProcessingServiceTxProxy;
import org.apache.fineract.commands.configuration.RetryConfigurationAssembler;
import org.apache.fineract.infrastructure.configuration.api.GlobalConfigurationConstants;
import org.apache.fineract.infrastructure.configuration.domain.ConfigurationDomainServiceJpa;
import org.apache.fineract.infrastructure.configuration.domain.GlobalConfigurationRepositoryWrapper;
import org.apache.fineract.infrastructure.core.api.JsonCommand;
import org.apache.fineract.infrastructure.core.data.CommandProcessingResult;
import org.apache.fineract.infrastructure.core.data.CommandProcessingResultBuilder;
import org.apache.fineract.infrastructure.core.domain.FineractRequestContextHolder;
import org.apache.fineract.infrastructure.core.exception.ErrorHandler;
import org.apache.fineract.infrastructure.core.serialization.FromJsonHelper;
import org.apache.fineract.infrastructure.core.serialization.ToApiJsonSerializer;
import org.apache.fineract.infrastructure.security.exception.NoAuthorizationException;
import org.apache.fineract.infrastructure.core.service.TransactionBoundApplicationEventPublisher;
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

    private final Store store = new Store();
    private final Map<String, AppUser> users = new LinkedHashMap<>();
    private final Map<String, Permission> permissions = new LinkedHashMap<>();
    private final GlobalConfigurationRepositoryWrapper globalConfiguration = new GlobalConfigurationRepositoryWrapper();
    private final FineractRequestContextHolder requestContext = new FineractRequestContextHolder();
    private final TransactionBoundApplicationEventPublisher events = new TransactionBoundApplicationEventPublisher();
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
        globalConfiguration.setEnabled(GlobalConfigurationConstants.MAKER_CHECKER, true);
        globalConfiguration.setEnabled(GlobalConfigurationConstants.ENABLE_SAME_MAKER_CHECKER, false);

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
                // The client's update: its write goes to the store in the transaction the handler runs in.
                dispatches++;
                store.writeClientFirstname("After");
                return new CommandProcessingResultBuilder().withCommandId(command.commandId()).withEntityId(CLIENT_ID)
                        .withClientId(CLIENT_ID).build();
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
        CommandSourceService commandSources = new CommandSourceServiceTxProxy(
                new CommandSourceService(configuration, store, new ErrorHandler(), json));
        @SuppressWarnings({ "unchecked", "rawtypes" })
        SynchronousCommandProcessingService processing = new SynchronousCommandProcessingServiceTxProxy(
                new SynchronousCommandProcessingService(context, new org.springframework.context.ApplicationContext() {

                    @Override
                    public <T> T getBean(String name, Class<T> type) {
                        throw new IllegalStateException("no bean " + name + " in the guard's world");
                    }
                }, events, (ToApiJsonSerializer) serializer, (ToApiJsonSerializer) serializer, configuration, handlers,
                        new IdempotencyKeyResolver(requestContext, new IdempotencyKeyGenerator()), commandSources,
                        new RetryConfigurationAssembler(), new RecoverableErrorClassifier(), requestContext));
        entry = new PortfolioCommandSourceWritePlatformServiceImplTxProxy(new PortfolioCommandSourceWritePlatformServiceImpl(context, store,
                json, processing, () -> true, configuration, List.of()));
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
                null, null, null, null, null, null, null, null, null);
    }

    Map<String, Object> submit(String maker, boolean superUser) {
        AppUser user = user(maker);
        user.replaceRolesForGuard(Set.of(role(true, false, superUser)));
        return cause(user, () -> entry.logCommandSource(change()));
    }

    Map<String, Object> approve(String approver, boolean resend, boolean checker, boolean superUser, boolean sameMaker) {
        AppUser user = user(approver);
        user.replaceRolesForGuard(Set.of(role(false, checker, superUser)));
        globalConfiguration.setEnabled(GlobalConfigurationConstants.ENABLE_SAME_MAKER_CHECKER, sameMaker);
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
        } catch (RollbackTransactionNotApprovedException e) {
            outcome = "waits for approval";
        } catch (CommandNotAwaitingApprovalException | MakerCheckerCheckerOnlyInitiationException | NoAuthorizationException
                | UnsupportedCommandException e) {
            refused = true;
            outcome = e.getClass().getSimpleName() + ": " + e.getMessage();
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
        effect.put("checker", row == null || row.getChecker() == null ? null : row.getChecker().getUsername());
        effect.put("outcome", outcome);
        return effect;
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
