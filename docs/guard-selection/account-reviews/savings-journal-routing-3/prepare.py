# Licensed to the Apache Software Foundation (ASF) under one
# or more contributor license agreements. See the NOTICE file
# distributed with this work for additional information
# regarding copyright ownership. The ASF licenses this file
# to you under the Apache License, Version 2.0 (the
# "License"); you may not use this file except in compliance
# with the License. You may obtain a copy of the License at
#
# http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing,
# software distributed under the License is distributed on an
# "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
# KIND, either express or implied. See the License for the
# specific language governing permissions and limitations
# under the License.

from pathlib import Path as P
import os,shutil
H=P(os.environ['H'])
R=P(os.environ['R'])
h=P('fixture')
shutil.copytree(H,h,dirs_exist_ok=True)
def patch(p,*pairs):
 s=p.read_text()
 for a,b in pairs:
  assert a in s,a
  s=s.replace(a,b)
 p.write_text(s)
shutil.copy(H/'Build.java','Build.java')
patch(P('Build.java'),('Path.of("").toAbsolutePath()', 'Path.of(System.getenv("R"))'),('ROOT.resolve("guards/bindings/savings-journal-routing/harness")','Path.of("fixture").toAbsolutePath()'),('ROOT.resolve("build/spex-guard-savings-journal-routing")','Path.of("build").toAbsolutePath()'),('Set.of("populateSavingsDtoFromMap"', 'Set.of("createJournalEntriesForReversedSavingsTransaction","populateSavingsDtoFromMap"'),('sources.add(HARNESS.resolve("Driver.java"));','sources.add(HARNESS.resolve("Driver.java")); sources.add(Path.of("Trial.java")); sources.add(Path.of("Origins.java")); sources.add(ROOT.resolve(SAVINGS+"../SavingsTransactionBooleanValues.java"));'))
patch(next(h.rglob('JournalEntryRepository.java')),('void flush();','void flush(); java.util.List<JournalEntry> findUnReversedSystemJournalEntriesByTransactionId(String id);'))
patch(next(h.rglob('JournalEntry.java')),('private final GLAccount', '''public Office getOffice(){return new Office(1L);}
 public PaymentDetail getPaymentDetail(){return null;}
 public String getDescription(){return null;}
 public String getReferenceNumber(){return null;}
 public Long getLoanTransactionId(){return null;}
 public Long getClientTransactionId(){return null;}
 public Long getShareTransactionId(){return null;}
 private final GLAccount'''))
patch(h/'Driver.java',('void wire()', 'boolean reverse; List<JournalEntry> ledger=new ArrayList<>(); void wire()'),('saved.add(entry);','ledger.add(entry); saved.add(entry);'),('public void flush() {}','public void flush() {} public List<JournalEntry> findUnReversedSystemJournalEntriesByTransactionId(String id){return ledger.stream().filter(e->id.equals(e.getTransactionId())).toList();}'),('put("reversed", false)','put("reversed", reverse)'))
patch(h/'ScheduledChargeTest.java',('final class ScheduledChargeTest {','final class ScheduledChargeTest { static int offset;'),('if (charge.settlement()) {','if (false) {'),('Driver.TRANSACTION + i','Driver.TRANSACTION + offset + i'),('id - Driver.TRANSACTION','id - offset - Driver.TRANSACTION'),('effects.add(driver.effect','driver.saved.clear(); driver.saved.addAll(entries.get(Driver.TRANSACTION + offset + i)); driver.ledger.addAll(driver.saved); effects.add(driver.effect'))
def lines(n,a,b):
 p=R/P(P('paths').read_text().splitlines()[n-1])
 return '\n'.join(p.read_text().splitlines()[a-1:b])+'\n'
s=P('Origins.template').read_text()
import re
P('Origins.java').write_text(re.sub(r'@(\d+),(\d+),(\d+)',lambda m:lines(*map(int,m.groups())),s))
patch(next(h.rglob('JournalEntryRepository.java')),('void flush();','void flush(); default JournalEntry saveAndFlush(JournalEntry e){return save(e);}'))
patch(next(h.rglob('JournalEntry.java')),('public Office getOffice','public boolean isNew(){return true;} public Office getOffice'))
for package,name in [('domain.journalentry','LoanJournalEntryCreatedBusinessEvent'),('domain.workingcapitalloan.journalentry','WorkingCapitalLoanJournalEntryCreatedBusinessEvent'),('service','BusinessEventNotifierService')]:
 pkg='org.apache.fineract.infrastructure.event.business.'+package
 code='class '+name+(' { public void notifyPostBusinessEvent(Object e){throw new AssertionError();} }' if package=='service' else ' { public '+name+'(Object e){} }')
 (h/'stubs'/(name+'.java')).write_text('package '+pkg+'; public '+code)
patch(h/'Driver.java',('beans.put(JournalEntryRepository.class', '''var notifier=new org.apache.fineract.infrastructure.event.business.service.BusinessEventNotifierService();
 beans.put(notifier.getClass(),notifier); beans.put(JournalEntryRepository.class'''))
patch(h/'Driver.java',('ledger.add(entry);','System.out.println(entry.getTransactionId()+" "+(entry.isDebitEntry()?"DR ":"CR ")+entry.getGlAccount().getName()+"="+whole(entry.getAmount())); ledger.add(entry);'))
patch(h/'ScheduledChargeTest.java',('OVERDRAFT_INTEREST), Driver.DATE,','OVERDRAFT_INTEREST), Driver.DATE.plusDays(offset),'),('false, Driver.DATE, side','false, Driver.DATE.plusDays(offset), side'))
