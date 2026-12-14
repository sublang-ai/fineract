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

import java.io.IOException;
import java.util.Map;
import java.util.Objects;
import org.apache.fineract.useradministration.domain.AppUser;
import spex.ProbeRecords;

/** Reauthenticate for each attempt so the command row and current user do not share a principal. */
public final class DetachedApprovalTest {
    private enum Route { INBOX, RESEND }
    private enum Outcome { HELD, REFUSED, RELEASED }

    private final Driver driver = new Driver();
    private final AppUser maker = driver.signIn("ana", 1001L);
    private final ProbeRecords trace;

    private DetachedApprovalTest(ProbeRecords trace) {
        this.trace = trace;
    }

    private void observe(String event, Map<String, Object> params, Map<String, Object> effect, Outcome expected, String checker)
            throws IOException {
        effect.remove("outcome"); // Protocol diagnostic only.
        trace.record(event, Json.write(params), Json.write(effect));
        boolean refused = expected == Outcome.REFUSED;
        boolean released = checker != null;
        if (!Objects.equals(effect.get("refused"), refused) || !Objects.equals(effect.get("dispatched"), !refused)
                || !Objects.equals(effect.get("applied"), released) || !Objects.equals(effect.get("checker"), checker)
                || !Objects.equals(effect.get("state"), released ? "processed" : "awaiting")) {
            throw new AssertionError(params + " gave " + effect);
        }
    }

    private void approve(String actor, Route route, boolean taskChecker, boolean sameMaker, Outcome expected, String checker)
            throws IOException {
        boolean resend = route == Route.RESEND;
        var approver = driver.signIn(actor, actor.equals("ana") ? 1001L : 1002L);
        if (actor.equals("ana") && (!maker.getId().equals(approver.getId()) || maker.getId() == approver.getId())) {
            throw new AssertionError("The two sessions must use distinct Long objects for the same maker ID");
        }
        var effect = driver.approve(actor, resend, taskChecker, false, sameMaker);
        observe("approve", Map.of("approver", actor, "resend", resend, "taskChecker", taskChecker, "superUser", false,
                "sameMaker", sameMaker), effect, expected, checker);
    }

    private void reauthenticateAcrossRefusals() throws IOException {
        String actor = maker.getUsername();
        observe("submit", Map.of("maker", actor, "superUser", false), driver.submit(actor, false), Outcome.HELD, null);
        // The same maker returns via both paths, then loses checker permission as the exception is enabled.
        approve("ana", Route.RESEND, true, false, Outcome.REFUSED, null);
        approve("ana", Route.INBOX, true, false, Outcome.REFUSED, null);
        approve("ana", Route.INBOX, false, true, Outcome.REFUSED, null);
        // The colleague is also refused until granted permission; sending the change again approves nothing at this
        // revision, so the colleague releases it from the inbox.
        approve("ben", Route.INBOX, false, false, Outcome.REFUSED, null);
        approve("ben", Route.RESEND, true, false, Outcome.REFUSED, null);
        approve("ben", Route.INBOX, true, false, Outcome.RELEASED, "ben");
        approve("ana", Route.INBOX, true, true, Outcome.REFUSED, "ben");
    }

    public static void main(String[] args) throws IOException {
        try (var trace = new ProbeRecords("DetachedApprovalTest.reauthenticateAcrossRefusals")) {
            new DetachedApprovalTest(trace).reauthenticateAcrossRefusals();
        }
    }
}
