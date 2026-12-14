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

// Compile the copied production sources unchanged. Only peripheral types are
// supplied here, in a separate output tree. No classpath from the checkout.
import { readFileSync, writeFileSync, mkdirSync, readdirSync, renameSync, rmSync } from 'node:fs';
import { homedir } from 'node:os';
import { promisify } from 'node:util';
import { join, basename, delimiter } from 'node:path';
import { createHash } from 'node:crypto';
import { execFile, execFileSync } from 'node:child_process';

const folder = 'guards/bindings/command-retries';
const cache = join(process.env.XDG_CACHE_HOME || join(homedir(), '.cache'), 'fineract-guards', 'maven');
const download = promisify(execFile);
mkdirSync('deps');
if (!process.env.RETRY_JARS) mkdirSync(cache, { recursive: true });

async function materialize(line) {
  const [digest, artifact] = line.split(' ');
  const file = basename(artifact);
  const verified = bytes => createHash('sha256').update(bytes).digest('hex') === digest;
  const cached = join(cache, digest + '-' + file);
  let bytes;
  if (process.env.RETRY_JARS) {
    bytes = readFileSync(join(process.env.RETRY_JARS, file));
  } else {
    for (const path of [cached, join(homedir(), '.m2/repository', artifact)]) {
      try {
        bytes = readFileSync(path);
        if (verified(bytes)) break;
      } catch (err) {
        if (err.code !== 'ENOENT') throw err;
      }
    }
    if (!bytes || !verified(bytes)) {
      const reply = await download('curl', ['-fsS', '--retry', '2', '--max-time', '60',
        'https://repo.maven.apache.org/maven2/' + artifact], { encoding: 'buffer', maxBuffer: 20_000_000 });
      bytes = reply.stdout;
      if (!verified(bytes)) throw Error('Download digest mismatch for ' + file);
      const pending = cached + '.' + process.pid + '.tmp';
      try {
        writeFileSync(pending, bytes, { flag: 'wx', mode: 0o600 });
        renameSync(pending, cached);
      } finally {
        rmSync(pending, {force: true});
      }
    }
  }
  if (!verified(bytes)) throw Error('Digest mismatch for ' + file);
  const dest = join('deps', file);
  writeFileSync(dest, bytes);
  return dest;
}

const jars = [];
const lines = readFileSync(folder + '/jars.sha256','utf8').trim().split('\n').filter(line => line && !line.startsWith('#'));
while (lines.length) jars.push(...await Promise.all(lines.splice(0,4).map(materialize)));

const fixtures = [];
function stub(name, body) {
  const pkg = name.slice(0, name.lastIndexOf('.'));
  const file = 'stubs/' + name.replaceAll('.', '/') + '.java';
  mkdirSync('stubs/' + pkg.replaceAll('.', '/'), { recursive: true });
  writeFileSync(file, 'package org.apache.fineract.' + pkg + ';\n' + body);
  fixtures.push(file);
}
const core = (suffix, body) => stub('infrastructure.core.' + suffix, body);
stub('useradministration.api.PasswordPreferencesApiConstants', 'public interface PasswordPreferencesApiConstants { String ENTITY_NAME="PASSWORDPREFERENCES"; }');
stub('useradministration.domain.AppUser', `
 public class AppUser {
   public void validateHasPermissionTo(String s) {}
   public boolean isCheckerSuperUser(){return false;}
   public Long getId(){return 1L;}
   public String getUsername(){return "maker";}
   public String getDisplayName(){return "Maker";}
 }`);
core('domain.AbstractPersistableCustom', '@lombok.Getter @lombok.Setter public class AbstractPersistableCustom<T> { private T id; }');
core('domain.ExternalId', 'public record ExternalId(String id) {}');
core('domain.BatchRequestContextHolder', 'public class BatchRequestContextHolder { public static boolean isEnclosingTransaction(){return false;} }');
core('domain.FineractRequestContextHolder', `
 public class FineractRequestContextHolder {
   private final java.util.Map<String,Object> fields = new java.util.HashMap<>();
   public Object getAttribute(String name){return fields.get(name);}
   public Object getAttribute(String name,Object def){return fields.getOrDefault(name,def);}
   public void setAttribute(String name,Object value){fields.put(name,value);}
 }`);
core('config.FineractProperties', `
 public record FineractProperties(Class<? extends Throwable> error) {
   public RetryProperties getRetry(){return new RetryProperties(error);}
   public record RetryProperties(Class<? extends Throwable> error) {
     public InstancesProperties getInstances(){return new InstancesProperties(error);}
     public record InstancesProperties(Class<? extends Throwable> error){
       public RetryInstanceProperties getExecuteCommand(){return new RetryInstanceProperties(error);}
       public RetryInstanceProperties getInlineCob(){throw new UnsupportedOperationException();}
       public record RetryInstanceProperties(Class<? extends Throwable> error) {
         public int getMaxAttempts(){return 2;}
         public Class<? extends Throwable>[] getRetryExceptions(){return new Class[]{error};}
         public java.time.Duration getWaitDuration(){return java.time.Duration.ZERO;}
         public Boolean getEnableExponentialBackoff(){return false;}
         public Double getExponentialBackoffMultiplier(){return null;}
       }
     }
   }
 }`);
const ids = 'private Long groupId, clientId, loanId, savingsId, productId; private String transactionId; private org.apache.fineract.infrastructure.core.domain.ExternalId loanExternalId;';
core('api.JsonCommand', `
 @lombok.Getter public class JsonCommand {
   ${ids} private Long creditBureauId, organisationCreditBureauId;
   public Long commandId(){return null;}
   public Long entityId(){return null;}
   public Long subentityId(){return null;}
   public String json(){return null;}
 }`);
core('data.CommandProcessingResult', `
 @lombok.Getter @lombok.Setter public class CommandProcessingResult {
   ${ids} private Long officeId, resourceId, subResourceId;
   private org.apache.fineract.infrastructure.core.domain.ExternalId resourceExternalId, subResourceExternalId;
   private Boolean rollbackTransaction;
   public boolean isRollbackTransaction(){return Boolean.TRUE.equals(rollbackTransaction);}
   public static CommandProcessingResult fromCommandProcessingResult(CommandProcessingResult r){throw new UnsupportedOperationException();}
 }`);
stub('commands.provider.CommandHandlerProvider', 'public interface CommandHandlerProvider {org.apache.fineract.commands.handler.NewCommandSourceHandler getHandler(String entity, String action);}');
stub('commands.service.RecoverableErrorClassifier', 'public interface RecoverableErrorClassifier { boolean isRecoverable(Throwable e); }');
stub('infrastructure.configuration.domain.ConfigurationDomainService', `
 public interface ConfigurationDomainService {
   boolean isMakerCheckerEnabledForTask(String task);
   default Long retrieveProcessedCommandsPurgeDaysCriteria(){return 30L;}
 }`);
stub('infrastructure.security.service.PlatformSecurityContext', `
 import org.apache.fineract.useradministration.domain.AppUser;
 public class PlatformSecurityContext {
   public AppUser authenticatedUser(org.apache.fineract.commands.domain.CommandWrapper wrapper){return new AppUser();}
   public AppUser authenticatedUser(){return new AppUser();}
 }`);
for (const name of ['commands.exception.RollbackTransactionNotApprovedException','commands.exception.UnsupportedCommandException',
  'commands.exception.CommandNotFoundException','batch.service.BatchExecutionException',
  ...['IdempotentCommandProcessFailedException','IdempotentCommandProcessSucceedException',
      'IdempotentCommandProcessUnderProcessingException','PlatformApiDataValidationException','GeneralPlatformDomainRuleException']
      .map(x=>'infrastructure.core.exception.'+x)]) {
  const type = name.split('.').at(-1);
  stub(name, `public class ${type} extends RuntimeException { public ${type}(Object... details){} }`);
}
stub('batch.exception.ErrorInfo', 'public record ErrorInfo(Integer getStatusCode, String getMessage, String getErrorCode) {}');
core('exception.ErrorHandler', `
 import org.apache.fineract.batch.exception.ErrorInfo;
 public class ErrorHandler {
   public static RuntimeException getMappable(Throwable e){return (RuntimeException)e;}
   public ErrorInfo handle(Throwable e){return new ErrorInfo(500,"error","error");}
 }`);
core('serialization.ToApiJsonSerializer', 'public interface ToApiJsonSerializer<T> { String serializeResult(T value); default String serialize(T value){throw new UnsupportedOperationException();} }');
core('serialization.FromJsonHelper', 'public interface FromJsonHelper {com.google.gson.JsonElement parse(String s);}');
core('serialization.GoogleGsonSerializerHelper', 'public class GoogleGsonSerializerHelper {public static com.google.gson.Gson createSimpleGson(){return new com.google.gson.Gson();}}');
core('service.DateUtils', `
 import java.time.OffsetDateTime;
 public class DateUtils {
   private static final OffsetDateTime START = OffsetDateTime.parse("2025-01-01T00:00Z");
   private static OffsetDateTime now = START;
   public static OffsetDateTime getAuditOffsetDateTime(){return now;}
   public static void reset(){now = START;}
   public static void advanceDays(long days){now = now.plusDays(days);}
 }`);
core('service.IpAddressUtils','public class IpAddressUtils {public static String getClientIp(){return null;}}');
core('service.ThreadLocalContextUtil','public class ThreadLocalContextUtil {public static Object getContext(){return null;}}');
core('service.TransactionBoundApplicationEventPublisher','public interface TransactionBoundApplicationEventPublisher {void publishEvent(Object e);}');
stub('infrastructure.hooks.event.HookEventSource','public record HookEventSource(String entity,String action){}');
stub('infrastructure.hooks.event.HookEvent','public record HookEvent(Object src,String result,Object user,Object context){}');

const source = 'fineract-core/src/main/java';
const inputs = readdirSync(source, {recursive:true}).filter(f=>f.endsWith('.java')).map(f=>join(source,f));
execFileSync('javac', ['-classpath', jars.join(delimiter), '-processorpath', jars.find(x=>x.includes('lombok')),
  '-d','classes', ...inputs, ...fixtures, folder+'/Attempt.java'], {stdio:'inherit'});
