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

package org.apache.fineract.accounting.journalentry.domain;

import java.math.BigDecimal;
import java.time.LocalDate;
import org.apache.fineract.accounting.glaccount.domain.GLAccount;
import org.apache.fineract.organisation.office.domain.Office;
import org.apache.fineract.portfolio.paymentdetail.domain.PaymentDetail;

/**
 * Stand-in for the journal entry entity: the factory method with the real signature, keeping the GL account, currency, side and
 * the amount it is given, as the entity stores them.
 */
public final class JournalEntry {

    private final GLAccount glAccount;
    private final String currencyCode;
    private final Integer type;
    private final BigDecimal amount;
    private final String transactionId;
    private final Long savingsTransactionId;
    private final Long loanTransactionId;
    private final Integer entityType;
    private final Long entityId;

    private JournalEntry(final GLAccount glAccount, final String currencyCode, final Integer type, final BigDecimal amount,
            final String transactionId, final Long savingsTransactionId, final Long loanTransactionId, final Integer entityType,
            final Long entityId) {
        this.glAccount = glAccount;
        this.currencyCode = currencyCode;
        this.type = type;
        this.amount = amount;
        this.transactionId = transactionId;
        this.savingsTransactionId = savingsTransactionId;
        this.loanTransactionId = loanTransactionId;
        this.entityType = entityType;
        this.entityId = entityId;
    }

    public static JournalEntry createNew(final Office office, final PaymentDetail paymentDetail, final GLAccount glAccount,
            final String currencyCode, final String transactionId, final boolean manualEntry, final LocalDate transactionDate,
            final JournalEntryType journalEntryType, final BigDecimal amount, final String description, final Integer entityType,
            final Long entityId, final String referenceNumber, final Long loanTransaction, final Long savingsTransaction,
            final Long clientTransaction, final Long shareTransactionId) {
        return new JournalEntry(glAccount, currencyCode, journalEntryType.getValue(), amount, transactionId, savingsTransaction, loanTransaction, entityType,
                entityId);
    }

    public GLAccount getGlAccount() {
        return this.glAccount;
    }

    public String getCurrencyCode() {
        return this.currencyCode;
    }

    public BigDecimal getAmount() {
        return this.amount;
    }

    public String getTransactionId() {
        return this.transactionId;
    }

    public Long getSavingsTransactionId() {
        return this.savingsTransactionId;
    }

    public Long getLoanTransactionId() {
        return this.loanTransactionId;
    }

    /** As the persistent entity: one not yet saved, and createNew gives no id, is new. */
    public boolean isNew() {
        return true;
    }

    public Integer getEntityType() {
        return this.entityType;
    }

    public Long getEntityId() {
        return this.entityId;
    }

    public boolean isDebitEntry() {
        return JournalEntryType.DEBIT.getValue().equals(this.type);
    }

    public boolean isCreditEntry() {
        return JournalEntryType.CREDIT.getValue().equals(this.type);
    }
}
