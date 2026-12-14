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

import java.util.ArrayList;
import java.util.List;
import java.util.function.Supplier;
import org.springframework.transaction.support.TransactionSynchronization;

/**
 * The transaction emulation of the guard binding maker-checker-approval: Spring's propagation REQUIRED over one
 * resource, {@link Store}, on one thread.
 * <ul>
 * <li>A call with no transaction active begins one. When the call returns, the synchronizations registered during it
 * see {@code beforeCommit}, the store commits what the transaction wrote, and they see {@code afterCommit}. When the
 * call throws, the store discards what the transaction wrote and the exception goes on, as Spring's default rollback
 * rule does for unchecked exceptions and errors.</li>
 * <li>A call with a transaction active joins it. When the joined call throws, the transaction is marked rollback-only,
 * so that the outer transaction rolls back even where its caller catches the exception; Spring then throws
 * {@code UnexpectedRollbackException}, here {@link UnexpectedRollback}.</li>
 * </ul>
 * Spring's own rule is that a {@code @Transactional} method called through its proxy runs in a transaction; the
 * binding's build puts {@link #required} wherever the source carries {@code @Transactional}, and the store runs each
 * repository call through it, as Spring Data's repositories are transactional.
 */
public final class Tx {

    /** Thrown where an outer transaction was marked rollback-only by a joined call that failed. */
    public static final class UnexpectedRollback extends RuntimeException {

        UnexpectedRollback() {
            super("Transaction silently rolled back because it has been marked as rollback-only");
        }
    }

    static final class Active {

        final List<TransactionSynchronization> synchronizations = new ArrayList<>();
        final Store.Unit unit;
        boolean rollbackOnly;

        Active(Store.Unit unit) {
            this.unit = unit;
        }
    }

    private static Store store;
    private static Active active;
    private static int commits;
    private static int rollbacks;

    private Tx() {}

    static void reset(Store newStore) {
        store = newStore;
        active = null;
        commits = 0;
        rollbacks = 0;
    }

    public static boolean active() {
        return active != null;
    }

    static Store.Unit unit() {
        return active == null ? null : active.unit;
    }

    public static void register(TransactionSynchronization synchronization) {
        if (active == null) {
            throw new IllegalStateException("Transaction synchronization is not active");
        }
        active.synchronizations.add(synchronization);
    }

    static int commits() {
        return commits;
    }

    static int rollbacks() {
        return rollbacks;
    }

    /**
     * Propagation REQUIRES_NEW where no transaction is active, which is every such call the binding's sequences make: it
     * then begins a transaction as REQUIRED does. With one active it would have to suspend it, which this emulation
     * cannot, so it stops the driver.
     */
    public static <T> T requiresNew(Supplier<T> body) {
        if (active != null) {
            throw new IllegalStateException("REQUIRES_NEW inside an active transaction is not emulated");
        }
        return required(body);
    }

    public static <T> T required(Supplier<T> body) {
        if (active != null) {
            try {
                return body.get();
            } catch (RuntimeException | Error e) {
                active.rollbackOnly = true;
                throw e;
            }
        }
        Active tx = new Active(store.begin());
        active = tx;
        T result;
        try {
            result = body.get();
        } catch (RuntimeException | Error e) {
            active = null;
            store.rollback(tx.unit);
            rollbacks++;
            throw e;
        }
        if (tx.rollbackOnly) {
            active = null;
            store.rollback(tx.unit);
            rollbacks++;
            throw new UnexpectedRollback();
        }
        try {
            for (TransactionSynchronization s : List.copyOf(tx.synchronizations)) {
                s.beforeCommit(false);
            }
        } catch (RuntimeException | Error e) {
            active = null;
            store.rollback(tx.unit);
            rollbacks++;
            throw e;
        }
        active = null;
        store.commit(tx.unit);
        commits++;
        for (TransactionSynchronization s : List.copyOf(tx.synchronizations)) {
            s.afterCommit();
        }
        return result;
    }
}
