package io.github.nktogo.apicompatibility.runner;

import com.google.gson.JsonObject;
import com.google.gson.JsonPrimitive;
import com.google.gson.Strictness;
import com.google.gson.stream.JsonReader;
import com.google.gson.stream.JsonToken;

import java.io.IOException;
import java.io.StringReader;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.function.Consumer;

/** Reads declared references from the local workflows that consume retained verifications. */
public final class VerificationWorkflowDependencies {
    private static final String UUID = "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}";
    private static final int STORE_LIMIT = 1_000;
    private static final int MAX_TRIALS = 5;

    private enum Scope {
        INVESTIGATIONS("subscription-investigations", "subscription-investigation-"),
        CANDIDATES("subscription-candidates", "candidate-"),
        CUSTOMER_EVALUATIONS("customer-repair-evaluations", "evaluation-"),
        SUBSCRIPTION_EVALUATIONS("repair-evaluations", "evaluation-"),
        INVESTIGATED_EVALUATIONS("subscription-investigation-repair-evaluations", "evaluation-"),
        MISSING_EVIDENCE("missing-evidence-evaluations", "evaluation-");

        private final String store;
        private final String prefix;

        Scope(String store, String prefix) {
            this.store = store;
            this.prefix = prefix;
        }
    }

    enum Coverage { SCANNED, ABSENT, INVALID_STORE, PARTIAL }
    record Reference(String store, String recordId, String recordFile) {}
    record Store(String store, Coverage coverage, int unresolvedEntries) {}
    record Report(int formatVersion, String verificationId, boolean complete, List<Store> stores, List<Reference> references) {}

    private VerificationWorkflowDependencies() {}

    static Report scan(Path installation, String verificationId) throws IOException {
        CaseInputs.require(verificationId != null && verificationId.matches("verification-" + UUID), "Invalid verification ID");
        Path state = installation.toAbsolutePath().normalize();
        ConsumerTasks.directory(state);
        var stores = new ArrayList<Store>();
        var references = new ArrayList<Reference>();
        for (Scope scope : Scope.values()) {
            stores.add(scanStore(state.resolve(scope.store), scope, verificationId, references));
        }
        boolean complete = stores.stream().allMatch(store -> store.coverage() == Coverage.SCANNED || store.coverage() == Coverage.ABSENT);
        var ordered = references.stream().distinct().sorted(Comparator.comparing(Reference::store)
                .thenComparing(Reference::recordId).thenComparing(Reference::recordFile)).toList();
        return new Report(1, verificationId, complete, List.copyOf(stores), ordered);
    }

    private static Store scanStore(Path root, Scope scope, String target, List<Reference> references) throws IOException {
        if (Files.notExists(root, LinkOption.NOFOLLOW_LINKS)) return new Store(scope.store, Coverage.ABSENT, 0);
        try {
            ConsumerTasks.directory(root);
        } catch (IllegalArgumentException unsafe) {
            return new Store(scope.store, Coverage.INVALID_STORE, 0);
        }
        int visited = 0, unresolved = 0;
        try (var entries = Files.newDirectoryStream(root)) {
            for (Path directory : entries) {
                if (++visited > STORE_LIMIT) throw new IOException("Workflow dependency scan entry limit exceeded");
                String id = directory.getFileName().toString();
                if (!id.matches(scope.prefix + UUID) || !inspectDirectory(scope, directory, id, target, references)) {
                    unresolved++;
                }
            }
        }
        return new Store(scope.store, unresolved == 0 ? Coverage.SCANNED : Coverage.PARTIAL, unresolved);
    }

    private static boolean inspectDirectory(Scope scope, Path directory, String id, String target, List<Reference> references) {
        try {
            ConsumerTasks.directory(directory);
        } catch (IllegalArgumentException unsafe) {
            return false;
        }
        if (scope == Scope.INVESTIGATIONS || scope == Scope.CANDIDATES) {
            return inspectFile(directory, "registration.json", true, record -> {
                String idField = scope == Scope.INVESTIGATIONS ? "contextId" : "candidateId";
                if (scope == Scope.INVESTIGATIONS) requireVersionOne(record);
                CaseInputs.require(id.equals(field(record, idField)), "Registration identity changed");
                reference(record, scope, id, "registration.json", target, references);
            });
        }

        boolean resolved = inspectFile(directory, "suite.json", true, suite -> {
            requireEvaluation(suite, id);
            var repetitions = suite.get("repetitions").getAsJsonPrimitive();
            CaseInputs.require(repetitions.isNumber(), "Invalid evaluation repetitions");
            int count = repetitions.getAsBigDecimal().intValueExact();
            CaseInputs.require(count >= 1 && count <= MAX_TRIALS, "Unsupported evaluation repetitions");
            if (scope == Scope.MISSING_EVIDENCE) {
                readMissingEvidenceSuite(suite, scope, id, target, references);
            } else if (scope != Scope.CUSTOMER_EVALUATIONS) {
                reference(suite, scope, id, "suite.json", target, references);
            }
        });
        if (scope == Scope.MISSING_EVIDENCE) return resolved;

        for (int trial = 1; trial <= MAX_TRIALS; trial++) {
            String name = "verification-" + trial + ".json";
            resolved &= inspectFile(directory, name, false, mapping -> reference(mapping, scope, id, name, target, references));
        }
        resolved &= inspectFile(directory, "result.json", false, result -> {
            requireEvaluation(result, id);
            CaseInputs.require("COMPLETED".equals(field(result, "status")), "Unsupported evaluation status");
            var trials = result.getAsJsonArray("trials");
            CaseInputs.require(!trials.isEmpty() && trials.size() <= MAX_TRIALS, "Unsupported evaluation trials");
            for (var item : trials) {
                var row = item.getAsJsonObject();
                if (row.has("verificationId")) reference(row, scope, id, "result.json", target, references);
            }
        });
        return resolved;
    }

    private static void readMissingEvidenceSuite(JsonObject suite, Scope scope, String id, String target, List<Reference> references) {
        var trials = suite.getAsJsonArray("trials");
        CaseInputs.require(!trials.isEmpty() && trials.size() <= 4 * MAX_TRIALS, "Unsupported missing-evidence trials");
        for (var item : trials) {
            var row = item.getAsJsonObject();
            switch (field(row, "caseKind")) {
                case "CUSTOMER_SOURCES" -> { /* No retained verification is used by this arm. */ }
                case "SUBSCRIPTION_PERIODS" -> reference(row.getAsJsonObject("description").getAsJsonObject("value"),
                        scope, id, "suite.json", target, references);
                default -> throw new IllegalArgumentException("Unsupported missing-evidence case");
            }
        }
    }

    private static boolean inspectFile(Path directory, String name, boolean required, Consumer<JsonObject> inspect) {
        try {
            var path = directory.resolve(name);
            boolean pending = !Files.notExists(directory.resolve(name + ".pending"), LinkOption.NOFOLLOW_LINKS);
            if (Files.notExists(path, LinkOption.NOFOLLOW_LINKS)) return !pending && !required;
            inspect.accept(readRecord(ConsumerTasks.bytes(directory, name)));
            return !pending;
        } catch (IOException | RuntimeException invalid) {
            return false;
        }
    }

    private static JsonObject readRecord(byte[] bytes) throws IOException {
        String text = StandardCharsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(bytes)).toString();
        try (var reader = new JsonReader(new StringReader(text))) {
            reader.setStrictness(Strictness.STRICT);
            checkFields(reader, 0);
            CaseInputs.require(reader.peek() == JsonToken.END_DOCUMENT, "Unexpected trailing record data");
        }
        return CaseInputs.object(bytes);
    }

    private static void checkFields(JsonReader reader, int depth) throws IOException {
        CaseInputs.require(depth <= 48, "Record nesting exceeded");
        switch (reader.peek()) {
            case BEGIN_OBJECT -> {
                var fields = new HashSet<String>();
                reader.beginObject();
                while (reader.hasNext()) {
                    CaseInputs.require(fields.add(reader.nextName()), "Duplicate record field");
                    checkFields(reader, depth + 1);
                }
                reader.endObject();
            }
            case BEGIN_ARRAY -> {
                reader.beginArray();
                while (reader.hasNext()) checkFields(reader, depth + 1);
                reader.endArray();
            }
            default -> reader.skipValue();
        }
    }

    private static void requireEvaluation(JsonObject record, String id) {
        requireVersionOne(record);
        CaseInputs.require(id.equals(field(record, "evaluationId")), "Evaluation identity changed");
    }

    private static void requireVersionOne(JsonObject record) {
        CaseInputs.require(new JsonPrimitive(1).equals(record.get("formatVersion")), "Unsupported record format");
    }

    private static void reference(JsonObject record, Scope scope, String id, String name, String target, List<Reference> references) {
        String verificationId = field(record, "verificationId");
        CaseInputs.require(verificationId.matches("verification-" + UUID), "Invalid verification reference");
        if (target.equals(verificationId)) references.add(new Reference(scope.store, id, name));
    }

    private static String field(JsonObject record, String key) {
        var value = record.get(key);
        CaseInputs.require(value != null && value.isJsonPrimitive() && value.getAsJsonPrimitive().isString(), "Invalid record identity");
        return value.getAsString();
    }

    public static void main(String[] args) {
        try {
            CaseInputs.require(args.length == 2, "Expected installation and verification ID");
            System.out.println(CaseInputs.JSON.toJson(scan(Path.of(args[0]), args[1])));
        } catch (IOException | RuntimeException failure) {
            System.err.println("Workflow dependency scan did not complete.");
            System.exit(2);
        }
    }
}
