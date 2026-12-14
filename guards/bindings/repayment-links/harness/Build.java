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

/*
 * Builds the guard's harness from the copy's own sources: extracts the planned members of the project's
 * Java files (Extract.java), then compiles them with the stubs and Harness.java, running Lombok as the
 * project's build does. Lombok is the version pinned in buildSrc. Its contents are checked against
 * SHA-256 whether they come from the local Maven repository, the guard cache or Maven Central.
 *
 * Usage: java Build.java <project root> <out folder>
 */

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.time.Duration;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.stream.Stream;
import javax.tools.ToolProvider;

public class Build {

    static final String LOMBOK = "org/projectlombok/lombok/1.18.46/lombok-1.18.46.jar";
    static final String LOMBOK_SHA256 = "01f7b1a015e33e2b62d5f5f37053306357ab1415fd181fcba7794f5d198c1126";

    public static void main(String[] args) throws Exception {
        Path root = Path.of(args[0]).toAbsolutePath();
        Path out = root.resolve(args[1]);
        Path harness = root.resolve("guards/bindings/repayment-links/harness");
        Path src = out.resolve("src");
        Path classes = out.resolve("classes");
        deleteTree(out);
        Files.createDirectories(classes);

        Path lombok = installLombok(out);

        Extract.main(new String[] { root.toString(), harness.resolve("plan.txt").toString(), harness.resolve("stubs").toString(),
                src.toString() });

        List<String> sources = new ArrayList<>();
        for (Path dir : List.of(src, harness.resolve("stubs"))) {
            try (Stream<Path> s = Files.walk(dir)) {
                s.filter(p -> p.toString().endsWith(".java")).map(Path::toString).sorted().forEach(sources::add);
            }
        }
        sources.add(harness.resolve("Harness.java").toString());
        List<String> javac = new ArrayList<>(List.of("-d", classes.toString(), "-cp", lombok.toString(), "-processorpath",
                lombok.toString(), "-encoding", "UTF-8", "-nowarn", "-Xlint:none", "-Xmaxerrs", "400", "-implicit:none"));
        javac.addAll(sources);
        int status = ToolProvider.getSystemJavaCompiler().run(null, null, null, javac.toArray(String[]::new));
        if (status != 0) {
            System.exit(status);
        }
    }

    // An explicit Maven repository is offline-only. Compile against a private copy of exactly the bytes we checked.
    static Path installLombok(Path out) throws Exception {
        String home = System.getProperty("user.home");
        Path jar = Path.of(System.getenv().getOrDefault("MAVEN_REPO", Path.of(home, ".m2", "repository").toString()), LOMBOK);
        Path cache = Path.of(System.getenv().getOrDefault("XDG_CACHE_HOME", Path.of(home, ".cache").toString()), "fineract-guards",
                "maven");
        Path cached = cache.resolve(LOMBOK_SHA256 + "-" + jar.getFileName());
        boolean local = System.getenv("MAVEN_REPO") != null || Files.isRegularFile(jar);
        boolean download = !local && !Files.isRegularFile(cached);
        byte[] bytes;
        if (download) {
            URI uri = URI.create("https://repo.maven.apache.org/maven2/" + LOMBOK);
            var request = HttpRequest.newBuilder(uri).timeout(Duration.ofSeconds(60)).build();
            var response = HttpClient.newHttpClient().send(request, HttpResponse.BodyHandlers.ofByteArray());
            if (response.statusCode() != 200) {
                throw new IOException("HTTP " + response.statusCode() + " fetching " + uri);
            }
            bytes = response.body();
        } else {
            bytes = Files.readAllBytes(local ? jar : cached);
        }
        String digest = HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes));
        if (!digest.equals(LOMBOK_SHA256)) {
            throw new IllegalStateException(LOMBOK + ": SHA-256 " + digest + ", expected " + LOMBOK_SHA256);
        }
        if (download) {
            Files.createDirectories(cache);
            Path pending = Files.createTempFile(cache, "repayment-", ".tmp");
            try {
                Files.write(pending, bytes);
                Files.move(pending, cached, StandardCopyOption.ATOMIC_MOVE);
            } finally {
                Files.deleteIfExists(pending);
            }
        }
        return Files.write(out.resolve(jar.getFileName()), bytes);
    }

    static void deleteTree(Path p) throws IOException {
        if (!Files.exists(p)) {
            return;
        }
        try (Stream<Path> s = Files.walk(p)) {
            for (Path q : s.sorted((a, b) -> b.getNameCount() - a.getNameCount()).toList()) {
                Files.delete(q);
            }
        }
    }
}
