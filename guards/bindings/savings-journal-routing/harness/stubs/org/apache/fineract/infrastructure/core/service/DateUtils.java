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

package org.apache.fineract.infrastructure.core.service;

import java.time.LocalDate;
import java.time.OffsetDateTime;

/** Stand-in for the date comparison of the branch closure check; the guard's office has no closure. */
public final class DateUtils {

    private DateUtils() {}

    public static boolean isBefore(final LocalDate first, final LocalDate second) {
        return first.isBefore(second);
    }

    public static LocalDate getBusinessLocalDate() {
        return LocalDate.of(2026, 1, 15);
    }

    public static OffsetDateTime getAuditOffsetDateTime() {
        return OffsetDateTime.parse("2026-01-15T00:00:00Z");
    }
}
