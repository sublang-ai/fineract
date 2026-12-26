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

import org.apache.fineract.portfolio.savings.SavingsAccountTransactionType;
import static org.apache.fineract.portfolio.savings.SavingsAccountTransactionType.*;
import static org.apache.fineract.portfolio.account.PortfolioAccountType.*;
import java.util.*;
class Trial {
 static Driver d;
 static void report(String label){
  var sums=new LinkedHashMap<String,Integer>();
  for(var e:d.saved){
   String name=e.getGlAccount().getName();
   sums.merge(e.getTransactionId()+" "+(e.isDebitEntry()?"DR ":"CR ")+name,Driver.whole(e.getAmount()),Integer::sum);
  }
  if(sums.isEmpty())throw new AssertionError();
  System.out.println(label+" "+sums);
 }
 static void scheduled(int offset){
  ScheduledChargeTest.offset=offset;
  try{ScheduledChargeTest.post(d,new ScheduledChargeTest.Charge(true,7,7,-7-offset*7));}catch(Exception e){throw new RuntimeException(e);}
 }
 static void charge(String name,int prior){
  if(prior>0){
   d.bridge(ACCRUAL,true,false,prior,-prior,7L); report("accrue");
   if(name.equals("reverse")){
    d.reverse=true; d.bridge(ACCRUAL,true,false,prior,-prior,7L); d.reverse=false;report("reverse");
   }
   if(name.equals("used")){scheduled(0);report("settle");}
  }
  var rec=d.productAccounts.get(2L).get(org.apache.fineract.accounting.common.AccountingConstants.AccrualAccountsForSavings.INTEREST_RECEIVABLE.getValue());
  System.out.println("outstanding="+d.ledger.stream().filter(e->e.getGlAccount()==rec).mapToInt(e->Driver.whole(e.getAmount())*(e.isDebitEntry()?1:-1)).sum());
  if(name.startsWith("d"))d.bridge(OVERDRAFT_INTEREST,true,false,7,7,7L);
  else scheduled(name.equals("used")?1:0);
  report("charge");
 }
 public static void main(String[] args)throws Exception{
  for(String n:args.length==0?new String[]{"d7","d3","s0","s3","reverse","used","toLoan","fromLoan","client","mixed"}:args){
   System.out.println("== "+n);
   d=new Driver();d.wire();
   Origins o=new Origins();
   switch(n){
    case "toLoan" -> o.transfer(SAVINGS,LOAN);
    case "fromLoan" -> o.transfer(LOAN,SAVINGS);
    case "client" -> o.client();
    case "mixed" -> {o.mixed=true;o.transfer(SAVINGS,SAVINGS);}
    default -> charge(n,switch(n){case "s0"->0;case "s3","d3"->3;default->7;});
   }
  }
 }
}
