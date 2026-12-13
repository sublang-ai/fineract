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

import java.lang.reflect.Field;
import java.lang.reflect.Modifier;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.TreeMap;
import java.util.function.Predicate;
import org.apache.fineract.commands.domain.CommandSource;
import org.apache.fineract.commands.domain.CommandSourceRepository;
import org.apache.fineract.infrastructure.core.domain.AbstractPersistableCustom;
import org.springframework.dao.OptimisticLockingFailureException;

/**
 * The database of the guard binding maker-checker-approval, as JPA with open-in-view off (Fineract's
 * {@code spring.jpa.open-in-view=false}) presents it to the code under test:
 * <ul>
 * <li>the committed rows of m_portfolio_command_source, each a copy of every field of {@link CommandSource}, and the
 * committed first name of the one client the change updates;</li>
 * <li>a persistence context per transaction, {@link Unit}: an entity read or saved in a transaction is that
 * transaction's managed instance, and what the managed instances hold is written to the committed rows when the
 * transaction commits and dropped when it rolls back; an instance held after its transaction ended is detached;</li>
 * <li>the repository methods the code under test calls, each run in a transaction of {@link Tx}, joining one that is
 * active, as Spring Data's repositories are transactional: {@code saveAndFlush} persists a new entity (the same
 * instance, given the next id) and merges a detached one into the managed instance, checking its {@code @Version};
 * a query sees the rows as the current transaction would after its automatic flush.</li>
 * </ul>
 * The unique key on (action, entity, idempotency key) is not emulated: every request has a fresh key here, and a
 * commit that would break it stops the driver.
 */
public final class Store implements CommandSourceRepository {

    /** One transaction's persistence context. */
    static final class Unit {

        final Map<Long, CommandSource> managed = new LinkedHashMap<>();
        String clientFirstname;
    }

    private static final List<Field> FIELDS = fields();

    private final Map<Long, Map<String, Object>> rows = new TreeMap<>();
    private String clientFirstname = "Before";
    private long nextId = 1;

    Unit begin() {
        return new Unit();
    }

    void commit(Unit unit) {
        for (CommandSource entity : unit.managed.values()) {
            Map<String, Object> now = snapshot(entity);
            Map<String, Object> before = rows.get(entity.getId());
            if (before != null && !sameIgnoringVersion(before, now)) {
                Long version = (Long) before.get("version");
                set(entity, "version", version == null ? 0L : version + 1);
                now = snapshot(entity);
            }
            rows.put(entity.getId(), now);
        }
        checkIdempotencyKeysUnique();
        if (unit.clientFirstname != null) {
            clientFirstname = unit.clientFirstname;
        }
    }

    void rollback(Unit unit) {
        // Nothing the transaction wrote reaches the committed rows; its managed instances are now detached.
    }

    // ---------------------------------------------------------------- the client the change updates

    /** The handler's write of the client, in the transaction active, or in one of its own. */
    void writeClientFirstname(String firstname) {
        Tx.required(() -> {
            Tx.unit().clientFirstname = firstname;
            return null;
        });
    }

    /** The client's first name as committed: what a fresh read outside any transaction shows. */
    String committedClientFirstname() {
        return clientFirstname;
    }

    // ---------------------------------------------------------------- committed rows, for the effects

    /** The committed row of the given id, as a detached entity, or null. */
    CommandSource committedRow(long id) {
        Map<String, Object> row = rows.get(id);
        return row == null ? null : fromSnapshot(row);
    }

    // ---------------------------------------------------------------- CommandSourceRepository

    @Override
    public Optional<CommandSource> findById(Long id) {
        return Tx.required(() -> Optional.ofNullable(load(Tx.unit(), id)));
    }

    @Override
    public CommandSource save(CommandSource entity) {
        return saveAndFlush(entity);
    }

    @Override
    public CommandSource saveAndFlush(CommandSource entity) {
        return Tx.required(() -> {
            Unit unit = Tx.unit();
            if (entity.isNew()) {
                set(entity, "id", nextId++);
                if (entity.getVersion() == null) {
                    set(entity, "version", 0L);
                }
                markNotNew(entity);
                unit.managed.put(entity.getId(), entity);
                return entity;
            }
            CommandSource managed = load(unit, entity.getId());
            if (managed == null) {
                throw new IllegalStateException("merge of a command source with no row: " + entity.getId());
            }
            if (managed == entity) {
                return managed;
            }
            if (!Objects.equals(managed.getVersion(), entity.getVersion())) {
                throw new OptimisticLockingFailureException("Row was updated or deleted by another transaction: command source "
                        + entity.getId() + " at version " + entity.getVersion() + ", now " + managed.getVersion());
            }
            for (Field f : FIELDS) {
                set(managed, f, get(entity, f));
            }
            return managed;
        });
    }

    @Override
    public void deleteById(Long id) {
        throw new UnsupportedOperationException("deleteEntry is outside the guard binding maker-checker-approval");
    }

    @Override
    public CommandSource findByActionNameAndEntityNameAndIdempotencyKey(String actionName, String entityName, String idempotencyKey) {
        List<CommandSource> found = query(c -> Objects.equals(c.getActionName(), actionName) && Objects.equals(c.getEntityName(), entityName)
                && Objects.equals(c.getIdempotencyKey(), idempotencyKey));
        if (found.size() > 1) {
            throw new IllegalStateException("query did not return a unique result: " + found.size());
        }
        return found.isEmpty() ? null : found.get(0);
    }

    @Override
    public Optional<CommandSource> findFirstByActionNameAndEntityNameAndResourceIdAndSubResourceIdAndCommandAsJsonAndStatusOrderByIdDesc(
            String actionName, String entityName, Long resourceId, Long subResourceId, String commandAsJson, Integer status) {
        return query(c -> Objects.equals(c.getActionName(), actionName) && Objects.equals(c.getEntityName(), entityName)
                && Objects.equals(c.getResourceId(), resourceId) && Objects.equals(c.getSubResourceId(), subResourceId)
                && Objects.equals(c.getCommandAsJson(), commandAsJson) && Objects.equals(c.getStatus(), status)).stream().findFirst();
    }

    @Override
    public Optional<CommandSource> findFirstByActionNameAndEntityNameAndLoanIdAndTransactionIdAndCommandAsJsonAndStatusOrderByIdDesc(
            String actionName, String entityName, Long loanId, String transactionId, String commandAsJson, Integer status) {
        return query(c -> Objects.equals(c.getActionName(), actionName) && Objects.equals(c.getEntityName(), entityName)
                && Objects.equals(c.getLoanId(), loanId) && Objects.equals(c.getTransactionId(), transactionId)
                && Objects.equals(c.getCommandAsJson(), commandAsJson) && Objects.equals(c.getStatus(), status)).stream().findFirst();
    }

    /** The rows that match, highest id first, as managed instances of the transaction (a derived query with null-safe equality). */
    private List<CommandSource> query(Predicate<CommandSource> matches) {
        return Tx.required(() -> {
            Unit unit = Tx.unit();
            List<Long> ids = new ArrayList<>(rows.keySet());
            for (Long id : unit.managed.keySet()) {
                if (!ids.contains(id)) {
                    ids.add(id);
                }
            }
            ids.sort(Comparator.reverseOrder());
            List<CommandSource> found = new ArrayList<>();
            for (Long id : ids) {
                CommandSource c = load(unit, id);
                if (c != null && matches.test(c)) {
                    found.add(c);
                }
            }
            return found;
        });
    }

    private CommandSource load(Unit unit, Long id) {
        if (id == null) {
            throw new IllegalArgumentException("The given id must not be null");
        }
        CommandSource managed = unit.managed.get(id);
        if (managed != null) {
            return managed;
        }
        Map<String, Object> row = rows.get(id);
        if (row == null) {
            return null;
        }
        CommandSource loaded = fromSnapshot(row);
        unit.managed.put(id, loaded);
        return loaded;
    }

    // ---------------------------------------------------------------- copies of entities

    private void checkIdempotencyKeysUnique() {
        Map<String, Long> seen = new LinkedHashMap<>();
        for (Map.Entry<Long, Map<String, Object>> row : rows.entrySet()) {
            String key = row.getValue().get("actionName") + "|" + row.getValue().get("entityName") + "|"
                    + row.getValue().get("idempotencyKey");
            Long other = seen.put(key, row.getKey());
            if (other != null) {
                throw new IllegalStateException("the unique key on the idempotency key is not emulated, and rows " + other + " and "
                        + row.getKey() + " share one");
            }
        }
    }

    private static List<Field> fields() {
        List<Field> fields = new ArrayList<>();
        for (Class<?> c = CommandSource.class; c != Object.class; c = c.getSuperclass()) {
            for (Field f : c.getDeclaredFields()) {
                if (!Modifier.isStatic(f.getModifiers())) {
                    f.setAccessible(true);
                    fields.add(f);
                }
            }
            if (c == AbstractPersistableCustom.class) {
                break;
            }
        }
        return fields;
    }

    private static Map<String, Object> snapshot(CommandSource entity) {
        Map<String, Object> row = new LinkedHashMap<>();
        for (Field f : FIELDS) {
            row.put(f.getName(), get(entity, f));
        }
        return row;
    }

    private static CommandSource fromSnapshot(Map<String, Object> row) {
        CommandSource entity = new CommandSource();
        for (Field f : FIELDS) {
            set(entity, f, row.get(f.getName()));
        }
        markNotNew(entity);
        return entity;
    }

    private static boolean sameIgnoringVersion(Map<String, Object> a, Map<String, Object> b) {
        for (String k : a.keySet()) {
            if (!k.equals("version") && !Objects.equals(a.get(k), b.get(k))) {
                return false;
            }
        }
        return true;
    }

    /** As JPA's @PrePersist and @PostLoad call it: AbstractPersistableCustom.markNotNew. */
    private static void markNotNew(CommandSource entity) {
        try {
            java.lang.reflect.Method m = AbstractPersistableCustom.class.getDeclaredMethod("markNotNew");
            m.setAccessible(true);
            m.invoke(entity);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException(e);
        }
    }

    private static Object get(Object entity, Field f) {
        try {
            return f.get(entity);
        } catch (IllegalAccessException e) {
            throw new IllegalStateException(e);
        }
    }

    private static void set(Object entity, Field f, Object value) {
        try {
            f.set(entity, value);
        } catch (IllegalAccessException e) {
            throw new IllegalStateException(e);
        }
    }

    private static void set(CommandSource entity, String name, Object value) {
        for (Field f : FIELDS) {
            if (f.getName().equals(name)) {
                set(entity, f, value);
                return;
            }
        }
        throw new IllegalStateException("CommandSource has no field " + name);
    }
}
