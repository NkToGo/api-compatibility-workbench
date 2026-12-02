package io.github.nktogo.apicompatibility.github;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.time.Clock;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;

import static io.github.nktogo.apicompatibility.github.RepairPublicationApproval.checkDirectory;
import static io.github.nktogo.apicompatibility.github.RepairPublicationApproval.exists;

/** Read-only dependency observations from one installation's publication journals. */
public final class PublicationRetentionDependencies {
    private static final int ENTRY_LIMIT = 10_000;
    private static final int RECEIPT_LIMIT = 1_048_575;
    private static final List<String> PENDING_FILES = List.of("approval.json.pending", "publication-started.json.pending",
            "publication-response.json.pending", "publication-recovered.json.pending");

    enum Coverage { SCANNED, ABSENT, INVALID_STORE, PARTIAL }
    enum Resolution {
        REFERENCED, LEGACY_APPROVAL, APPROVAL_UNAVAILABLE, PENDING_JOURNAL, INCONSISTENT_JOURNAL,
        VERIFICATION_MISSING, VERIFICATION_RECEIPT_MISMATCH, VERIFICATION_UNREADABLE
    }

    record Dependency(String operationId, String verificationId, Resolution resolution) {}
    record Report(int formatVersion, Coverage coverage, int excludedEntries, List<Dependency> dependencies) {}

    private PublicationRetentionDependencies() {}

    public static boolean blocksPurge(Path installation, String verificationId) throws IOException {
        var report = scan(installation, Clock.systemUTC());
        return (report.coverage() != Coverage.SCANNED && report.coverage() != Coverage.ABSENT)
                || report.dependencies().stream().anyMatch(dependency -> dependency.resolution() != Resolution.REFERENCED
                || verificationId.equals(dependency.verificationId()));
    }

    static Report scan(Path installation, Clock clock) throws IOException {
        Path state = installation.toAbsolutePath().normalize();
        checkDirectory(state);
        Path store = state.resolve("repair-publications");
        if (!exists(store)) return new Report(1, Coverage.ABSENT, 0, List.of());
        try {
            checkDirectory(store);
        } catch (IOException unsafe) {
            return new Report(1, Coverage.INVALID_STORE, 0, List.of());
        }

        var approvals = new RepairPublicationApproval(state, clock, (proof, binding) -> {
            throw new IllegalStateException("Retention scans do not check remote branches");
        });
        var dependencies = new ArrayList<Dependency>();
        int excluded = 0;
        try (var entries = Files.newDirectoryStream(store)) {
            for (Path journal : entries) {
                if (dependencies.size() + excluded >= ENTRY_LIMIT) throw new IOException("Publication scan entry limit exceeded");
                String id = journal.getFileName().toString();
                if (isOperationId(id) && Files.isDirectory(journal, LinkOption.NOFOLLOW_LINKS)) {
                    dependencies.add(inspect(state, journal, id, approvals));
                } else {
                    excluded++;
                }
            }
        }
        dependencies.sort(Comparator.comparing(Dependency::operationId));
        return new Report(1, excluded == 0 ? Coverage.SCANNED : Coverage.PARTIAL, excluded, List.copyOf(dependencies));
    }

    private static boolean isOperationId(String id) {
        try {
            return id.length() == 36 && UUID.fromString(id).toString().equals(id);
        } catch (IllegalArgumentException invalid) {
            return false;
        }
    }

    private static Dependency inspect(Path state, Path journal, String id, RepairPublicationApproval approvals) {
        RepairPublicationApproval.VerificationReference reference = null;
        try {
            approvals.checkDirectories(journal);
            var approval = approvals.retainedApproval(id);
            if (approval != null) reference = approval.verification();
            for (String file : PENDING_FILES) {
                if (exists(journal.resolve(file))) return dependency(id, reference, Resolution.PENDING_JOURNAL);
            }
            if (approval == null) return dependency(id, null, Resolution.APPROVAL_UNAVAILABLE);
            if (!DraftRepairPublication.hasConsistentRetainedJournal(journal, approval))
                return dependency(id, reference, Resolution.INCONSISTENT_JOURNAL);
        } catch (IOException | RuntimeException invalidJournal) {
            return dependency(id, reference, Resolution.INCONSISTENT_JOURNAL);
        }
        if (reference == null) return dependency(id, null, Resolution.LEGACY_APPROVAL);
        return dependency(id, reference, verifyReceipt(state, reference));
    }

    private static Dependency dependency(String id, RepairPublicationApproval.VerificationReference reference, Resolution resolution) {
        return new Dependency(id, reference == null ? null : reference.verificationId(), resolution);
    }

    private static Resolution verifyReceipt(Path state, RepairPublicationApproval.VerificationReference reference) {
        try {
            Path store = state.resolve("verifications");
            if (!exists(store)) return Resolution.VERIFICATION_MISSING;
            checkDirectory(store);
            Path verification = store.resolve(reference.verificationId());
            if (!exists(verification)) return Resolution.VERIFICATION_MISSING;
            checkDirectory(verification);
            Path receipt = verification.resolve("result.json");
            if (!exists(receipt)) return Resolution.VERIFICATION_MISSING;
            if (!Files.isRegularFile(receipt, LinkOption.NOFOLLOW_LINKS)) return Resolution.VERIFICATION_UNREADABLE;
            byte[] bytes;
            try (var input = Files.newInputStream(receipt, LinkOption.NOFOLLOW_LINKS)) {
                bytes = input.readNBytes(RECEIPT_LIMIT + 1);
            }
            if (bytes.length > RECEIPT_LIMIT) return Resolution.VERIFICATION_UNREADABLE;
            if (!reference.receiptSha256().equals(GitSourceObjects.sha256(bytes)))
                return Resolution.VERIFICATION_RECEIPT_MISMATCH;
            var result = GitHubJson.parse(bytes, RECEIPT_LIMIT);
            return GitHubJson.number(result, "formatVersion") == 1
                    && reference.verificationId().equals(GitHubJson.text(result, "verificationId"))
                    ? Resolution.REFERENCED : Resolution.VERIFICATION_RECEIPT_MISMATCH;
        } catch (IOException | RuntimeException invalidReceipt) {
            return Resolution.VERIFICATION_UNREADABLE;
        }
    }

    public static void main(String[] args) {
        try {
            GitHubJson.require(args.length == 1);
            System.out.println(GitHubJson.JSON.toJson(scan(Path.of(args[0]), Clock.systemUTC())));
        } catch (IOException | RuntimeException failure) {
            System.err.println("Publication dependency scan did not complete.");
            System.exit(2);
        }
    }
}
