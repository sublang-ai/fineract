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

package worker;

import java.lang.reflect.Proxy;
import java.time.LocalDate;
import java.util.*;
import java.util.concurrent.*;
import org.h2.jdbcx.JdbcDataSource;
import org.springframework.batch.core.BatchStatus;
import org.springframework.batch.core.ExitStatus;
import org.springframework.batch.core.job.parameters.JobParameters;
import org.springframework.batch.core.listener.StepExecutionListener;
import org.springframework.batch.core.repository.JobRepository;
import org.springframework.batch.core.repository.support.ResourcelessJobRepository;
import org.springframework.batch.core.scope.StepScope;
import org.springframework.batch.core.step.Step;
import org.springframework.batch.core.step.StepExecution;
import org.springframework.batch.core.step.builder.StepBuilder;
import org.springframework.batch.infrastructure.item.ExecutionContext;
import org.springframework.data.repository.CrudRepository;
import org.springframework.context.annotation.*;
import org.springframework.core.type.AnnotatedTypeMetadata;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

// One JVM and database per run. Only application-facing collaborators below
// are test doubles. The step, scope, scan, skip and transactions are real.
public class Run {
    static final JdbcDataSource ds = new JdbcDataSource();
    static final JdbcTemplate db = new JdbcTemplate(ds);
    static final CountDownLatch initialized = new CountDownLatch(1);
    static final CountDownLatch drained = new CountDownLatch(1);
    static final ThreadLocal<Boolean> first = new ThreadLocal<>();
    static final ThreadLocal<ResourcelessJobRepository> metadata =
        ThreadLocal.withInitial(ResourcelessJobRepository::new);
    static LocalDate date;
    static DataSourceTransactionManager txm;
    static boolean fails, skip;

    static void await(CountDownLatch gate) {
        try {
            if (!gate.await(15, TimeUnit.SECONDS)) throw new IllegalStateException("Worker stalled");
        } catch (InterruptedException ex) {
            throw new IllegalStateException(ex);
        }
    }

    // Stop the first worker after beforeStep and before the first read.
    // Let the other worker initialize and drain before resuming it.
    static class Gate extends DataSourceTransactionManager {
        Gate() { super(ds); }
        @Override protected void doBegin(Object tx, TransactionDefinition def) {
            if (first.get()) {
                initialized.countDown();
                await(drained);
            }
            super.doBegin(tx, def);
        }
    }

    static BatchStatus run(Step step, boolean large, boolean pause, List<String> configured) throws Exception {
        first.set(pause);
        var repo = metadata.get();
        var params = new JobParameters();
        var ctx = new ExecutionContext();
        ctx.putString(COBConstant.BUSINESS_DATE_PARAMETER_NAME, date.toString());
        var job = repo.createJobExecution(repo.createJobInstance("scheduled", params), params, ctx);
        var execution = repo.createStepExecution(large ? "large" : "small", job);
        execution.getExecutionContext().put(COBConstant.COB_PARAMETER,
            large ? new COBParameter(1L, 3L) : new COBParameter(4L, 4L));
        var steps = new LinkedHashSet<BusinessStepNameAndOrder>();
        for (String name : configured) steps.add(new BusinessStepNameAndOrder(name, steps.size() + 1L));
        execution.getExecutionContext().put(COBConstant.BUSINESS_STEPS, steps);
        // Batch requires a positive limit. Set the number of skips already
        // consumed on entry to the assigned range to give a budget of 0 or 1.
        execution.setWriteSkipCount(skip ? 0 : 1);
        step.execute(execution);
        if (Boolean.getBoolean("trace")) {
            System.err.println(execution);
            execution.getFailureExceptions().forEach(Throwable::printStackTrace);
        }
        return execution.getStatus();
    }

    record Effect(boolean completed, boolean worked, boolean advanced, boolean unlocked) {
        String json() {
            return "{\"completed\":%b,\"worked\":%b,\"advanced\":%b,\"unlocked\":%b}".formatted(completed, worked, advanced, unlocked);
        }
    }

    public static void main(String[] args) throws Exception {
        var effect = closeDay(LocalDate.parse(args[0]), Boolean.parseBoolean(args[1]), Boolean.parseBoolean(args[2]),
            Boolean.parseBoolean(args[3]), List.of("daily"));
        System.out.println(effect.json());
    }

    static Effect closeDay(LocalDate scheduled, boolean failSecond, boolean skipAvailable, boolean reverse, List<String> configured)
            throws Exception {
        date = scheduled;
        fails = failSecond;
        skip = skipAvailable;
        ds.setURL("jdbc:h2:mem:worker;DB_CLOSE_DELAY=-1");
        db.execute("create table loans(id bigint primary key, closed date, locked boolean)");
        db.execute("create table work(id bigint, worked date, step_name varchar)");
        for (long id=1; id<=4; id++) db.update("insert into loans values(?,?,true)", id, date.minusDays(1));
        try (var ctx = new AnnotationConfigApplicationContext()) {
            var beans = ctx.getBeanFactory();
            beans.registerScope("step", new StepScope());
            var tx = new Gate(); txm = tx;
            beans.registerSingleton("transactions", tx);
            beans.registerSingleton("template", new TransactionTemplate(tx));
            beans.registerSingleton("properties", new PropertyService());
            beans.registerSingleton("jobRepository", RemotePartitioningWorkerStepBuilderFactory.metadata());
            for (var c : List.of(RemotePartitioningWorkerStepBuilderFactory.class, MessageChannel.class,
                    LockingService.class, FineractProperties.class, WorkingCapitalLoanRetrieveIdService.class,
                    WorkingCapitalLoanRepository.class, InitialisationTasklet.class, ResetContextTasklet.class,
                    COBBusinessStepService.class, WorkingCapitalLoanModelProcessingService.class)) {
                beans.registerSingleton(c.getSimpleName(), c.getDeclaredConstructor().newInstance());
            }
            ctx.register(WorkingCapitalLoanCOBWorkerConfiguration.class);
            ctx.refresh();
            var step = ctx.getBean(Step.class);
            var future = new FutureTask<>(() -> run(step, !reverse, true, configured));
            new Thread(future).start();
            BatchStatus other;
            try {
                await(initialized);
                other = run(step, reverse, false, configured);
            } finally {
                drained.countDown();
            }
            BatchStatus paused = future.get();
            boolean completed = paused == BatchStatus.COMPLETED && other == BatchStatus.COMPLETED;
            boolean worked = true, advanced = true, unlocked = true;
            for (long id=1; id<=4; id++) {
                if (id == 2 && fails) continue;
                for (String name : configured) {
                    worked &= db.queryForObject("select count(*) from work where id=? and worked=? and step_name=?",
                        Integer.class, id, date, name) > 0;
                }
                advanced &= date.equals(db.queryForObject("select closed from loans where id=?", LocalDate.class, id));
                unlocked &= !db.queryForObject("select locked from loans where id=?", Boolean.class, id);
            }
            if (Boolean.getBoolean("trace")) {
                System.err.println(db.queryForList("select * from loans"));
                System.err.println(db.queryForList("select * from work"));
            }
            return new Effect(completed, worked, advanced, unlocked);
        }
    }
}

// Replace remote message delivery by a local Spring Batch step builder.
// Metadata stays local to the worker thread, unlike the shared loan database.
class RemotePartitioningWorkerStepBuilderFactory {
    RemotePartitioningWorkerStepBuilderFactory get(String name) { return this; }
    StepBuilder inputChannel(MessageChannel ignored) {
        return new StepBuilder("worker", metadata());
    }
    static JobRepository metadata() {
        return (JobRepository) Proxy.newProxyInstance(RemotePartitioningWorkerStepBuilderFactory.class.getClassLoader(),
            new Class<?>[]{JobRepository.class}, (proxy, method, args) -> method.invoke(Run.metadata.get(), args));
    }
}

class AbstractPersistableCustom<T> { T id; T getId() { return id; } }
class WorkingCapitalLoan extends AbstractPersistableCustom<Long> {
    LocalDate closed;
    WorkingCapitalLoan(Long id, LocalDate closed) { this.id = id; this.closed = closed; }
    void setLastClosedBusinessDate(LocalDate date) { closed = date; }
}
// The reader loads each loan in the chunk transaction. RepositoryItemWriter saves
// the chunk there; the JDBC update stands in for the JPA merge and flush.
class WorkingCapitalLoanRepository implements CrudRepository<WorkingCapitalLoan, Long> {
    public Optional<WorkingCapitalLoan> findById(Long id) {
        return Optional.of(Run.db.queryForObject("select closed from loans where id=?",
            (rs,n) -> new WorkingCapitalLoan(id,rs.getObject(1,LocalDate.class)), id));
    }
    public <S extends WorkingCapitalLoan> S save(S loan) {
        Run.db.update("update loans set closed=? where id=?", loan.closed, loan.id);
        return loan;
    }
    public <S extends WorkingCapitalLoan> Iterable<S> saveAll(Iterable<S> loans) {
        loans.forEach(this::save);
        return loans;
    }
    public boolean existsById(Long id) { throw new UnsupportedOperationException(); }
    public Iterable<WorkingCapitalLoan> findAll() { throw new UnsupportedOperationException(); }
    public Iterable<WorkingCapitalLoan> findAllById(Iterable<Long> ids) { throw new UnsupportedOperationException(); }
    public long count() { throw new UnsupportedOperationException(); }
    public void deleteById(Long id) { throw new UnsupportedOperationException(); }
    public void delete(WorkingCapitalLoan loan) { throw new UnsupportedOperationException(); }
    public void deleteAllById(Iterable<? extends Long> ids) { throw new UnsupportedOperationException(); }
    public void deleteAll(Iterable<? extends WorkingCapitalLoan> loans) { throw new UnsupportedOperationException(); }
    public void deleteAll() { throw new UnsupportedOperationException(); }
}
class LoanNotFoundException extends RuntimeException { LoanNotFoundException(Long id) { super("Loan " + id); } }
class LockedReadException extends RuntimeException { LockedReadException(Long id, Throwable t) { super(t); } }
class COBBusinessStepService {
    // Stands in for @Transactional (REQUIRED) on COBBusinessStepServiceImpl.run: a failure marks the chunk transaction rollback-only.
    <I extends AbstractPersistableCustom<Long>> I run(SortedMap<Long,String> steps, I loan) {
        return new TransactionTemplate(Run.txm).execute(s -> run0(steps, loan));
    }
    <I extends AbstractPersistableCustom<Long>> I run0(SortedMap<Long,String> steps, I loan) {
        for (String step : steps.values()) {
            if (Run.fails && loan.getId() == 2L && step.equals("daily")) throw new BusinessStepException("Loan 2 failed");
            Run.db.update("insert into work values(?,?,?)", loan.getId(), ThreadLocalContextUtil.getBusinessDate(), step);
        }
        return loan;
    }
}
enum LockOwner { LOAN_COB_CHUNK_PROCESSING }
class LockingService {
    List<Long> findLockIdsByLoanIdInAndLockOwner(List<Long> ids, LockOwner owner) {
        return ids.stream().filter(id -> Run.db.queryForObject("select locked from loans where id=?", Boolean.class, id)).toList();
    }
    void deleteByLoanIdInAndLockOwner(List<Long> ids, LockOwner owner) {
        if (owner == LockOwner.LOAN_COB_CHUNK_PROCESSING)
            ids.forEach(id -> Run.db.update("update loans set locked=false where id=?", id));
    }
}
record COBParameter(Long getMinAccountId, Long getMaxAccountId) {}
class COBParameterConverter { static COBParameter convert(Object x) { return (COBParameter)x; } }
class CatchUpFlagResolver { static boolean resolve(StepExecution execution) { return false; } }
class RetrieveIdService {
    List<Long> retrieveAllNonClosedLoansByLastClosedBusinessDateAndMinAndMaxLoanId(COBParameter p, boolean catchUp) {
        return Run.db.queryForList("select id from loans where closed<? and id between ? and ? order by id",
            Long.class, Run.date, p.getMinAccountId(), p.getMaxAccountId());
    }
}
class WorkingCapitalLoanRetrieveIdService extends RetrieveIdService {}
class WorkingCapitalLoanModelProcessingService {
    boolean requiresModelRecalculation(Long id) { return false; }
    void recalculateModelAndSave(Long id) { throw new UnsupportedOperationException(); }
}
class WorkingCapitalLoanCOBConstant {
    static final String WORKING_CAPITAL_JOB_NAME="daily", WORKING_CAPITAL_LOAN_COB_WORKER_STEP="worker";
}
class COBConstant {
    // AbstractItemProcessor reads the business steps under the literal key "businessSteps".
    static final String BUSINESS_STEPS="businessSteps", BUSINESS_DATE_PARAMETER_NAME="date", COB_PARAMETER="range";
}
class PropertyService {
    int getChunkSize(String name) { return 3; }
    int getSkipLimit(String name) { return 1; }
    // WC_LOAN_COB_RETRY_LIMIT default in application.properties.
    int getRetryLimit(String name) { return 5; }
}
class BusinessStepException extends RuntimeException { BusinessStepException(String s) { super(s); } }
class COBAccountFailedException extends RuntimeException { COBAccountFailedException(Long id, Throwable t) { super(t); } }
class BatchWorkerCondition implements Condition {
    public boolean matches(ConditionContext c, AnnotatedTypeMetadata m) { return true; }
}
class AfterTransactionWork { static void runReadyWork() {} }
class InitialisationTasklet {}
class ResetContextTasklet {}
class MessageChannel {}
class FineractProperties {}
class ApplyWorkingCapitalLoanLockTasklet { ApplyWorkingCapitalLoanLockTasklet(Object... args) {} }
// The scheduled InitialisationTasklet captures both dates once per worker.
// Business steps run with ActionContext.COB, independently of the writer's date.
enum BusinessDateType { COB_DATE, BUSINESS_DATE }
class ThreadLocalContextUtil {
    private static final ThreadLocal<Map<BusinessDateType, LocalDate>> dates = new ThreadLocal<>();
    static void setBusinessDates(Map<BusinessDateType, LocalDate> value) { dates.set(value); }
    static Map<BusinessDateType, LocalDate> getBusinessDates() { return Objects.requireNonNull(dates.get()); }
    static LocalDate getBusinessDate() { return Objects.requireNonNull(getBusinessDates().get(BusinessDateType.COB_DATE)); }
    static void reset() { dates.remove(); }
}
class CobWorkerStepListener implements StepExecutionListener {
    CobWorkerStepListener(Object... args) {}
    @Override public void beforeStep(StepExecution execution) {
        var context = execution.getJobExecution().getExecutionContext();
        var day = LocalDate.parse(context.getString(COBConstant.BUSINESS_DATE_PARAMETER_NAME));
        var dates = new EnumMap<BusinessDateType, LocalDate>(BusinessDateType.class);
        dates.put(BusinessDateType.COB_DATE, day);
        dates.put(BusinessDateType.BUSINESS_DATE, day.plusDays(1));
        ThreadLocalContextUtil.setBusinessDates(dates);
    }
    @Override public ExitStatus afterStep(StepExecution execution) {
        ThreadLocalContextUtil.reset();
        return execution.getExitStatus();
    }
}
class WorkingCapitalLoanCOBWorkerItemListener implements StepExecutionListener {
    WorkingCapitalLoanCOBWorkerItemListener(Object... args) {}
}
