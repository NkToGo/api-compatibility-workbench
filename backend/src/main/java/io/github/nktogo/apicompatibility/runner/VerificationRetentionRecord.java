package io.github.nktogo.apicompatibility.runner;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.util.Map;
import java.util.TreeMap;

/** Read-only check of the evidence named by one stored verification receipt. */
public final class VerificationRetentionRecord {
    private static final int ARTIFACT_LIMIT = 512;

    enum Integrity { MATCHED, MISSING, INCOMPLETE, UNCONFIRMED }

    record RecordedOutcome(RepairVerification.VerificationStatus status, String authorizationDecision, String finishedAtUtc) {}
    record Report(int formatVersion, String verificationId, Integrity integrity, String receiptSha256, RecordedOutcome outcome) {}

    private VerificationRetentionRecord() {}

    static Report inspect(Path installation, String id) {
        Path state = installation.toAbsolutePath().normalize();
        Path root = state.resolve("verifications");
        Path directory = RepairVerification.verificationDirectory(root, id);
        try {
            ConsumerTasks.directory(state);
            if (Files.notExists(root, LinkOption.NOFOLLOW_LINKS)) return unavailable(id, Integrity.MISSING);
            ConsumerTasks.directory(root);
            if (Files.notExists(directory, LinkOption.NOFOLLOW_LINKS)) return unavailable(id, Integrity.MISSING);
            ConsumerTasks.directory(directory);
            if (Files.notExists(directory.resolve("spec.json"), LinkOption.NOFOLLOW_LINKS)
                    || Files.notExists(directory.resolve("result.json"), LinkOption.NOFOLLOW_LINKS)) {
                return unavailable(id, Integrity.INCOMPLETE);
            }
            var retained = RepairVerification.retainedOutcome(directory, id, VerificationRetentionRecord::artifactInventory);
            var outcome = retained.outcome();
            return new Report(1, id, Integrity.MATCHED, retained.receiptSha256(),
                    new RecordedOutcome(outcome.status(), outcome.authorizationDecision(), outcome.finishedAt().toString()));
        } catch (IOException | RuntimeException invalid) {
            return unavailable(id, Integrity.UNCONFIRMED);
        }
    }

    private static Map<String, String> artifactInventory(Path directory) throws IOException {
        ConsumerTasks.directory(directory);
        Map<String, String> digests = new TreeMap<>();
        try (var entries = Files.newDirectoryStream(directory)) {
            for (Path entry : entries) {
                CaseInputs.require(digests.size() < ARTIFACT_LIMIT, "Verification artifact count exceeded");
                String name = entry.getFileName().toString();
                digests.put(name, CaseInputs.hash(ConsumerTasks.bytes(directory, name)));
            }
        }
        return digests;
    }

    private static Report unavailable(String id, Integrity integrity) {
        return new Report(1, id, integrity, null, null);
    }

    public static void main(String[] args) {
        try {
            CaseInputs.require(args.length == 2, "Expected installation and verification ID");
            System.out.println(CaseInputs.JSON.toJson(inspect(Path.of(args[0]), args[1])));
        } catch (RuntimeException failure) {
            System.err.println("Verification retention check could not start.");
            System.exit(2);
        }
    }
}
