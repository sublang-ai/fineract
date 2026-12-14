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

import java.io.IOException;
import java.util.List;

class SavingsReplayTest {
    public static void main(String[] args) throws IOException {
        var zero = SavingsReplayProbe.correctedRows(false);
        var pivot = SavingsReplayProbe.correctedRows(true);
        if (!zero.equals(List.of(60, 105, 75, 65, 65, 65, 55))) throw new AssertionError("Full replay " + zero);
        if (!pivot.equals(List.of(70, 115, 85, 75, 75, 75, 65))) throw new AssertionError("Pivot replay " + pivot);
    }
}
