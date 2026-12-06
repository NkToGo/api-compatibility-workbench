package io.github.nktogo.apicompatibility.github;

import io.github.nktogo.apicompatibility.github.PublicationJournals.Coverage;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.time.Clock;
import java.util.ArrayList;
import java.util.List;

import static io.github.nktogo.apicompatibility.github.RepairPublicationApproval.checkDirectory;
import static io.github.nktogo.apicompatibility.github.RepairPublicationApproval.exists;

/** Read-only dependency observations from one installation's publication journals. */
public final class PublicationRetentionDependencies {
    private static final int RECEIPT_LIMIT = 1_048_575;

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
        var inventory = PublicationJournals.inventory(state);
        var approvals = new RepairPublicationApproval(state, clock, (proof, binding) -> {
            throw new IllegalStateException("Retention scans do not check remote branches");
        });
        var dependencies = new ArrayList<Dependency>();
        for (var journal : inventory.journals()) {
            dependencies.add(inspect(state, journal.directory(), journal.operationId(), approvals));
        }
        return new Report(1, inventory.coverage(), inventory.excludedEntries(), List.copyOf(dependencies));
    }

    private static Dependency inspect(Path state, Path journal, String id, RepairPublicationApproval approvals) {
        RepairPublicationApproval.VerificationReference reference = null;
        try {
            approvals.checkDirectories(journal);
            var approval = approvals.retainedApproval(id);
            if (approval != null) reference = approval.verification();
            if (PublicationJournals.hasPendingWrite(journal)) return dependency(id, reference, Resolution.PENDING_JOURNAL);
            if (approval == null) return dependency(id, null, Resolution.APPROVAL_UNAVAILABLE);
            DraftRepairPublication.readRetainedJournal(journal, approval);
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
