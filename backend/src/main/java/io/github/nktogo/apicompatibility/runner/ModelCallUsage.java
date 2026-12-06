package io.github.nktogo.apicompatibility.runner;

import com.google.gson.Strictness;
import com.google.gson.stream.JsonReader;
import com.google.gson.stream.JsonToken;

import java.io.IOException;
import java.io.StringReader;
import java.math.BigDecimal;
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
    private static final Set<String> REQUEST_FIELDS = Set.of("model", "input", "maxOutputTokens", "protocol");
    private static final Set<String> NUMERIC_FIELDS = Set.of("formatVersion", "inputTokens", "outputTokens", "maxOutputTokens");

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
                  BigInteger recordedOutputTokens, int unresolvedUsageJournals, Estimate costEstimate) {}

    record Estimate(String rateCardSha256, BigDecimal estimatedSubtotalUsd, int pricedJournals,
                    int completedWithoutBoundRequest, int completedWithoutRate, boolean hasCoverageGaps) {}

    record Rate(BigDecimal inputUsdPerMillion, BigDecimal outputUsdPerMillion) {
        BigDecimal estimate(long input, long output) {
            return inputUsdPerMillion.multiply(BigDecimal.valueOf(input))
                    .add(outputUsdPerMillion.multiply(BigDecimal.valueOf(output))).movePointLeft(6);
        }
    }

    record Rates(String sha256, Map<String, Rate> byModel) {
        static Rates read(Path file) throws IOException {
            CaseInputs.require(file.isAbsolute() && file.getParent() != null, "Select an absolute rate card file");
            physicalDirectory(file.getParent());
            byte[] bytes = readBytes(file, 16384);
            CaseInputs.require(bytes != null, "Rate card unavailable");
            var lines = decode(bytes).lines().toList();
            CaseInputs.require(lines.size() > 1 && lines.size() <= 101
                    && lines.getFirst().equals("model,inputUsdPerMillion,outputUsdPerMillion"), "Invalid rate card header or size");
            var rates = new HashMap<String, Rate>();
            for (String line : lines.subList(1, lines.size())) {
                var fields = line.split(",", -1);
                CaseInputs.require(fields.length == 3 && fields[0].matches("gpt-[a-zA-Z0-9.\\-]{1,80}")
                        && !rates.containsKey(fields[0]), "Invalid or duplicate rate card model");
                rates.put(fields[0], new Rate(price(fields[1]), price(fields[2])));
            }
            return new Rates(CaseInputs.hash(bytes), Map.copyOf(rates));
        }

        private static BigDecimal price(String value) {
            CaseInputs.require(value.matches("(0|[1-9][0-9]{0,5})(\\.[0-9]{1,6})?"), "Invalid USD rate");
            return new BigDecimal(value);
        }
    }

    private record Call(Status status, long inputTokens, long outputTokens, String requestSha256) {
        Call(Status status) { this(status, 0, 0, null); }
    }

    private ModelCallUsage() {}

    static Report scan(Path directory) throws IOException {
        return scan(directory, null);
    }

    static Report scan(Path directory, Rates rates) throws IOException {
        Path root = directory.normalize();
        CaseInputs.require(root.getParent() != null, "Select a broker directory below the filesystem root");
        physicalDirectory(root);
        var counts = new EnumMap<Status, Integer>(Status.class);
        BigInteger input = BigInteger.ZERO, output = BigInteger.ZERO;
        BigDecimal subtotal = BigDecimal.ZERO;
        int observed = 0, excluded = 0, unresolved = 0, priced = 0, unbound = 0, noRate = 0;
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
                if (call.status() != Status.COMPLETED) {
                    if (call.status().outcome != Outcome.NOT_DISPATCHED) unresolved++;
                    continue;
                }
                input = input.add(BigInteger.valueOf(call.inputTokens()));
                output = output.add(BigInteger.valueOf(call.outputTokens()));
                if (rates == null) continue;
                String model = boundRequestModel(entry, call.requestSha256());
                if (model == null) {
                    unbound++;
                    continue;
                }
                Rate rate = rates.byModel().get(model);
                if (rate == null) {
                    noRate++;
                    continue;
                }
                subtotal = subtotal.add(rate.estimate(call.inputTokens(), call.outputTokens()));
                priced++;
            }
        }
        Estimate estimate = rates == null ? null : new Estimate(rates.sha256(), priced == 0 ? null : subtotal,
                priced, unbound, noRate, unbound + noRate + excluded + unresolved > 0);
        return new Report(1, Instant.now().toString(), observed, excluded, counts, input, output, unresolved, estimate);
    }

    private static void physicalDirectory(Path root) {
        CaseInputs.require(root.isAbsolute(), "Select an absolute physical directory");
        for (Path ancestor = root; ancestor != null; ancestor = ancestor.getParent()) {
            ConsumerTasks.directory(ancestor);
        }
    }

    private static String boundRequestModel(Path directory, String requestSha256) {
        try {
            var metadata = read(directory.resolve("request.json"), REQUEST_FIELDS);
            if (metadata == null) return null;
            var request = new ModelCallBroker.Request(metadata.get("model"), metadata.get("input"),
                    Integer.parseInt(metadata.get("maxOutputTokens")), metadata.get("protocol"));
            return requestSha256.equals(CaseInputs.hash(request.body())) ? request.model() : null;
        } catch (IOException | RuntimeException unavailableRequest) {
            return null;
        }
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
            if (status == Status.COMPLETED) {
                return new Call(status, tokens(result.get("inputTokens")), tokens(result.get("outputTokens")), start.get("requestSha256"));
            }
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
        byte[] bytes = readBytes(file, RECORD_LIMIT);
        if (bytes == null) return null;
        var values = new HashMap<String, String>();
        var names = new HashSet<String>();
        try (var reader = new JsonReader(new StringReader(decode(bytes)))) {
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

    private static byte[] readBytes(Path file, int limit) throws IOException {
        BasicFileAttributes attributes;
        try {
            attributes = Files.readAttributes(file, BasicFileAttributes.class, LinkOption.NOFOLLOW_LINKS);
        } catch (NoSuchFileException absent) {
            return null;
        }
        CaseInputs.require(attributes.isRegularFile() && attributes.size() <= limit, "Unavailable usage input");
        try (var stream = Files.newInputStream(file, LinkOption.NOFOLLOW_LINKS)) {
            byte[] bytes = stream.readNBytes(limit + 1);
            CaseInputs.require(bytes.length <= limit, "Usage input exceeds limit");
            return bytes;
        }
    }

    private static String decode(byte[] bytes) throws IOException {
        return StandardCharsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(bytes)).toString();
    }

    public static void main(String[] args) {
        try {
            CaseInputs.require(args.length == 1 || args.length == 2, "Select one broker directory and an optional rate card");
            Rates rates = args.length == 2 ? Rates.read(Path.of(args[1])) : null;
            System.out.println(CaseInputs.JSON.toJson(scan(Path.of(args[0]), rates)));
        } catch (IOException | RuntimeException failure) {
            System.err.println("Model usage scan did not complete. Check the directory, scan limit and optional rate card.");
            System.exit(2);
        }
    }
}
