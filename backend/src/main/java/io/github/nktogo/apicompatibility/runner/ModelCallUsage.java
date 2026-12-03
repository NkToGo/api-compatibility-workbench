package io.github.nktogo.apicompatibility.runner;

import com.google.gson.Strictness;
import com.google.gson.stream.JsonReader;
import com.google.gson.stream.JsonToken;

import java.io.IOException;
import java.io.StringReader;
import java.math.BigInteger;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.nio.file.attribute.BasicFileAttributes;
import java.time.Instant;
import java.util.EnumMap;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Map;
import java.util.Set;

/** Offline usage snapshot of one broker directory. */
final class ModelCallUsage {
    private static final String CALL_ID = "model-[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}";
    private static final int ENTRY_LIMIT = 10000;
    private static final int RECORD_LIMIT = 262144;
    private static final Set<String> START_FIELDS = Set.of("callId", "requestSha256", "startedAt");
    private static final Set<String> RESULT_FIELDS = Set.of("formatVersion", "callId", "authority",
            "status", "remoteOutcome", "finishedAt", "inputTokens", "outputTokens");
    private static final Set<String> NUMERIC_FIELDS = Set.of("formatVersion", "inputTokens", "outputTokens");

    private enum Outcome { NOT_DISPATCHED, RESPONSE_RECEIVED, UNKNOWN }

    enum Status {
        NO_START_OR_RESULT(Outcome.NOT_DISPATCHED),
        STARTED_WITHOUT_RESULT(Outcome.UNKNOWN),
        INVALID_JOURNAL(Outcome.UNKNOWN),
        COMPLETED(Outcome.RESPONSE_RECEIVED),
        AUTHORIZATION_DENIED(Outcome.NOT_DISPATCHED),
        CREDENTIAL_UNAVAILABLE(Outcome.NOT_DISPATCHED),
        CLOSED_WITHOUT_DISPATCH(Outcome.NOT_DISPATCHED),
        CREDENTIAL_REJECTED(Outcome.RESPONSE_RECEIVED),
        RATE_LIMITED(Outcome.RESPONSE_RECEIVED),
        REDIRECT_REJECTED(Outcome.RESPONSE_RECEIVED),
        PROVIDER_ERROR(Outcome.RESPONSE_RECEIVED),
        UNSAFE_RESPONSE(Outcome.RESPONSE_RECEIVED),
        INCOMPLETE(Outcome.RESPONSE_RECEIVED),
        INVALID_RESPONSE(Outcome.RESPONSE_RECEIVED),
        REFUSED(Outcome.RESPONSE_RECEIVED),
        UNKNOWN_REMOTE_OUTCOME(Outcome.UNKNOWN),
        ACCESS_ENDED(Outcome.UNKNOWN),
        INTERRUPTED(Outcome.UNKNOWN);

        private final Outcome outcome;
        Status(Outcome outcome) { this.outcome = outcome; }
    }

    record Report(int formatVersion, String scannedAtUtc, int observedJournals, int excludedEntries,
                  Map<Status, Integer> statusCounts, BigInteger recordedInputTokens,
                  BigInteger recordedOutputTokens, int unresolvedUsageJournals) {}

    private record Call(Status status, long inputTokens, long outputTokens) {
        Call(Status status) { this(status, 0, 0); }
    }

    private ModelCallUsage() {}

    static Report scan(Path directory) throws IOException {
        Path root = directory.normalize();
        CaseInputs.require(root.isAbsolute() && root.getParent() != null, "Select an absolute broker directory");
        for (Path ancestor = root; ancestor != null; ancestor = ancestor.getParent()) {
            ConsumerTasks.directory(ancestor);
        }
        var counts = new EnumMap<Status, Integer>(Status.class);
        BigInteger input = BigInteger.ZERO, output = BigInteger.ZERO;
        int observed = 0, excluded = 0, unresolved = 0;
        try (var entries = Files.newDirectoryStream(root)) {
            for (Path entry : entries) {
                if (observed + excluded >= ENTRY_LIMIT) throw new IOException("Broker inventory entry limit exceeded");
                if (!entry.getFileName().toString().matches(CALL_ID) || !Files.isDirectory(entry, LinkOption.NOFOLLOW_LINKS)) {
                    excluded++;
                    continue;
                }
                Call call = inspect(entry);
                counts.merge(call.status(), 1, Integer::sum);
                observed++;
                if (call.status() == Status.COMPLETED) {
                    input = input.add(BigInteger.valueOf(call.inputTokens()));
                    output = output.add(BigInteger.valueOf(call.outputTokens()));
                } else if (call.status().outcome != Outcome.NOT_DISPATCHED) {
                    unresolved++;
                }
            }
        }
        return new Report(1, Instant.now().toString(), observed, excluded, counts, input, output, unresolved);
    }

    private static Call inspect(Path directory) {
        try {
            ConsumerTasks.directory(directory);
            String id = directory.getFileName().toString();
            var start = read(directory.resolve("started.json"), START_FIELDS);
            if (start != null) {
                CaseInputs.require(id.equals(start.get("callId")) && start.get("requestSha256").matches("[0-9a-f]{64}"),
                        "Invalid start identity");
                Instant.parse(start.get("startedAt"));
            }
            var result = read(directory.resolve("result.json"), RESULT_FIELDS);
            if (result == null) return new Call(start == null ? Status.NO_START_OR_RESULT : Status.STARTED_WITHOUT_RESULT);

            var status = Status.valueOf(result.get("status"));
            CaseInputs.require("1".equals(result.get("formatVersion")) && id.equals(result.get("callId"))
                    && "model-output-not-execution-evidence".equals(result.get("authority"))
                    && status.outcome.name().equals(result.get("remoteOutcome"))
                    && (start == null) == (status.outcome == Outcome.NOT_DISPATCHED)
                    && status != Status.NO_START_OR_RESULT && status != Status.STARTED_WITHOUT_RESULT && status != Status.INVALID_JOURNAL,
                    "Inconsistent broker result");
            Instant.parse(result.get("finishedAt"));
            if (status == Status.COMPLETED) return new Call(status, tokens(result.get("inputTokens")), tokens(result.get("outputTokens")));
            CaseInputs.require(!result.containsKey("inputTokens") && !result.containsKey("outputTokens"), "Unexpected usage fields");
            return new Call(status);
        } catch (IOException | RuntimeException invalidJournal) {
            return new Call(Status.INVALID_JOURNAL);
        }
    }

    private static long tokens(String value) {
        CaseInputs.require(value != null && value.matches("0|[1-9][0-9]{0,18}"), "Invalid recorded token count");
        return Long.parseLong(value);
    }

    private static Map<String, String> read(Path file, Set<String> fields) throws IOException {
        BasicFileAttributes attributes;
        try {
            attributes = Files.readAttributes(file, BasicFileAttributes.class, LinkOption.NOFOLLOW_LINKS);
        } catch (NoSuchFileException absent) {
            return null;
        }
        CaseInputs.require(attributes.isRegularFile() && attributes.size() <= RECORD_LIMIT, "Unavailable broker record");
        byte[] bytes;
        try (var stream = Files.newInputStream(file, LinkOption.NOFOLLOW_LINKS)) {
            bytes = stream.readNBytes(RECORD_LIMIT + 1);
        }
        CaseInputs.require(bytes.length <= RECORD_LIMIT, "Broker record exceeds limit");
        String text = StandardCharsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(bytes)).toString();
        var values = new HashMap<String, String>();
        var names = new HashSet<String>();
        try (var reader = new JsonReader(new StringReader(text))) {
            reader.setStrictness(Strictness.STRICT);
            reader.beginObject();
            while (reader.hasNext()) {
                String name = reader.nextName();
                CaseInputs.require(names.add(name), "Duplicate broker field");
                if (fields.contains(name)) {
                    JsonToken expected = NUMERIC_FIELDS.contains(name) ? JsonToken.NUMBER : JsonToken.STRING;
                    CaseInputs.require(reader.peek() == expected, "Invalid broker field type");
                    values.put(name, reader.nextString());
                } else {
                    reader.skipValue();
                }
            }
            reader.endObject();
            CaseInputs.require(reader.peek() == JsonToken.END_DOCUMENT, "Trailing broker data");
        }
        return values;
    }

    public static void main(String[] args) {
        try {
            CaseInputs.require(args.length == 1, "Select one broker directory");
            System.out.println(CaseInputs.JSON.toJson(scan(Path.of(args[0]))));
        } catch (IOException | RuntimeException failure) {
            System.err.println("Model usage scan did not complete. Check the directory and scan limit.");
            System.exit(2);
        }
    }
}
