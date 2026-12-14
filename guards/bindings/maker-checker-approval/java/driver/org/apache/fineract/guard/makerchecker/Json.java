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

import java.util.LinkedHashMap;
import java.util.Map;

/** The driver's line protocol: one flat JSON object of strings, booleans and nulls a line. */
final class Json {

    private Json() {}

    static Map<String, Object> parse(String text) {
        Map<String, Object> out = new LinkedHashMap<>();
        int[] i = { skip(text, 0) };
        expect(text, i, '{');
        if (peek(text, i) == '}') {
            i[0]++;
            return out;
        }
        while (true) {
            String key = string(text, i);
            expect(text, i, ':');
            char c = peek(text, i);
            Object value;
            if (c == '"') {
                value = string(text, i);
            } else if (text.startsWith("true", i[0])) {
                value = Boolean.TRUE;
                i[0] += 4;
            } else if (text.startsWith("false", i[0])) {
                value = Boolean.FALSE;
                i[0] += 5;
            } else if (text.startsWith("null", i[0])) {
                value = null;
                i[0] += 4;
            } else {
                throw new IllegalArgumentException("unexpected value at " + i[0] + ": " + text);
            }
            out.put(key, value);
            char n = peek(text, i);
            i[0]++;
            if (n == '}') {
                return out;
            }
            if (n != ',') {
                throw new IllegalArgumentException("expected , or } at " + (i[0] - 1) + ": " + text);
            }
        }
    }

    static String write(Map<String, Object> map) {
        StringBuilder b = new StringBuilder("{");
        for (Map.Entry<String, Object> e : map.entrySet()) {
            if (b.length() > 1) {
                b.append(',');
            }
            b.append(quote(e.getKey())).append(':');
            Object v = e.getValue();
            b.append(v == null ? "null" : v instanceof Boolean ? v.toString() : quote(v.toString()));
        }
        return b.append('}').toString();
    }

    private static String quote(String s) {
        StringBuilder b = new StringBuilder("\"");
        for (char c : s.toCharArray()) {
            if (c == '"' || c == '\\') {
                b.append('\\').append(c);
            } else if (c < 0x20) {
                b.append(String.format("\\u%04x", (int) c));
            } else {
                b.append(c);
            }
        }
        return b.append('"').toString();
    }

    private static int skip(String t, int i) {
        while (i < t.length() && Character.isWhitespace(t.charAt(i))) {
            i++;
        }
        return i;
    }

    private static char peek(String t, int[] i) {
        i[0] = skip(t, i[0]);
        if (i[0] >= t.length()) {
            throw new IllegalArgumentException("unexpected end: " + t);
        }
        return t.charAt(i[0]);
    }

    private static void expect(String t, int[] i, char c) {
        if (peek(t, i) != c) {
            throw new IllegalArgumentException("expected " + c + " at " + i[0] + ": " + t);
        }
        i[0]++;
    }

    private static String string(String t, int[] i) {
        expect(t, i, '"');
        StringBuilder b = new StringBuilder();
        while (true) {
            char c = t.charAt(i[0]++);
            if (c == '"') {
                return b.toString();
            }
            if (c == '\\') {
                char n = t.charAt(i[0]++);
                if (n == 'u') {
                    b.append((char) Integer.parseInt(t.substring(i[0], i[0] + 4), 16));
                    i[0] += 4;
                } else {
                    b.append(n == 'n' ? '\n' : n == 't' ? '\t' : n);
                }
            } else {
                b.append(c);
            }
        }
    }
}
