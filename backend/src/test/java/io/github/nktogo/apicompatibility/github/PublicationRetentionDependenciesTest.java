package io.github.nktogo.apicompatibility.github;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;

import static io.github.nktogo.apicompatibility.github.PublicationJournals.Coverage.*;
import static io.github.nktogo.apicompatibility.github.PublicationRetentionDependencies.Resolution.*;
import static org.junit.jupiter.api.Assertions.*;

class PublicationRetentionDependenciesTest {
    private static final String OPERATION = "b876052c-4c83-4d18-80a1-f9e2a35bcfa3";
    private static final String OTHER_OPERATION = "fbde052c-4c83-4d18-80a1-f9e2a35bcfa3";
    private static final String ID = "verification-11111111-1111-1111-1111-111111111111";
    private static final String BINDING = "a".repeat(64), HEAD_SHA = "c".repeat(40);
    private static final Instant ISSUED = Instant.parse("2026-04-03T08:00:00Z");
    private static final Clock CLOCK = Clock.fixed(ISSUED.plusSeconds(7200), ZoneOffset.UTC);

    @TempDir Path state;

    @Test void matchesExactReceiptForExpiredAndRevokedApprovalsWithoutWriting() throws Exception {
        byte[] receipt = receipt(ID);
        writeApproval(OPERATION, 2, receipt);
        writeApproval(OTHER_OPERATION, 2, receipt);
        Files.createFile(journal(OPERATION).resolve("approval.revoked"));
        writeAttempt(BINDING);
        writeReceipt(receipt);

        var report = PublicationRetentionDependencies.scan(state, CLOCK);
        assertEquals(SCANNED, report.coverage());
        assertEquals(List.of(
                new PublicationRetentionDependencies.Dependency(OPERATION, ID, REFERENCED),
                new PublicationRetentionDependencies.Dependency(OTHER_OPERATION, ID, REFERENCED)), report.dependencies());
        assertArrayEquals(receipt, Files.readAllBytes(state.resolve("verifications").resolve(ID).resolve("result.json")));
        assertFalse(Files.exists(journal(OPERATION).resolve("publication.lock")));
        assertFalse(Files.exists(journal(OTHER_OPERATION).resolve("approval.lock")));
    }

    @Test void exposesLegacyApprovalsAndMissingApprovalsWithoutGuessing() throws Exception {
        writeApproval(OPERATION, 1, null);
        Files.createDirectories(journal(OTHER_OPERATION));
        writeReceipt(receipt(ID));
        assertEquals(List.of(
                new PublicationRetentionDependencies.Dependency(OPERATION, null, LEGACY_APPROVAL),
                new PublicationRetentionDependencies.Dependency(OTHER_OPERATION, null, APPROVAL_UNAVAILABLE)),
                PublicationRetentionDependencies.scan(state, CLOCK).dependencies());
    }

    @Test void publicationActionReportKeepsPendingAndInvalidOperationsVisible() throws Exception {
        writeApproval(OPERATION, 2, receipt(ID));
        writeApproval(OTHER_OPERATION, 1, null);
        Path pending = Files.createFile(journal(OPERATION).resolve("publication-started.json.pending"));
        Files.createDirectory(state.resolve("repair-publications/PRIVATE_STORE_ENTRY"));
        var report = PublicationActionReport.scan(state, CLOCK);
        assertEquals(PARTIAL, report.coverage());
        assertEquals(1, report.excludedEntries());
        var first = report.operations().getFirst();
        assertEquals(OPERATION, first.operationId());
        assertEquals(PublicationActionReport.JournalStatus.PENDING_WRITE, first.journalStatus());
        assertEquals(ISSUED.toString(), first.approval().recordedAt());
        assertNull(first.recordedOutcome());
        assertEquals(DraftRepairPublication.State.NOT_STARTED, report.operations().getLast().recordedOutcome());
        assertFalse(GitHubJson.JSON.toJson(report).contains("PRIVATE_STORE_ENTRY"));

        Files.delete(pending);
        writeAttempt("d".repeat(64));
        var invalid = PublicationActionReport.scan(state, CLOCK).operations().getFirst();
        assertEquals(PublicationActionReport.JournalStatus.INVALID_JOURNAL, invalid.journalStatus());
        assertEquals(first.approval(), invalid.approval());
        assertNull(invalid.recordedOutcome());
        assertFalse(Files.exists(journal(OPERATION).resolve("publication.lock")));
        assertFalse(Files.exists(journal(OPERATION).resolve("approval.lock")));
    }

    @Test void distinguishesMissingAndChangedReceipt() throws Exception {
        byte[] receipt = receipt(ID);
        writeApproval(OPERATION, 2, receipt);
        assertEquals(VERIFICATION_MISSING, onlyDependency().resolution());
        writeReceipt(receipt(ID.replace('1', '2')));
        assertEquals(VERIFICATION_RECEIPT_MISMATCH, onlyDependency().resolution());
        assertEquals(ID, onlyDependency().verificationId());
    }

    @Test void rejectsWrongIdentityEvenWithMatchingBytes() throws Exception {
        byte[] wrong = receipt(ID.replace('1', '2'));
        writeApproval(OPERATION, 2, wrong);
        writeReceipt(wrong);
        assertEquals(VERIFICATION_RECEIPT_MISMATCH, onlyDependency().resolution());
    }

    @Test void retainsTheKnownIdForIncompleteOrInconsistentJournals() throws Exception {
        byte[] receipt = receipt(ID);
        writeApproval(OPERATION, 2, receipt);
        writeReceipt(receipt);
        Path pending = Files.createFile(journal(OPERATION).resolve("publication-response.json.pending"));
        assertEquals(PENDING_JOURNAL, onlyDependency().resolution());
        assertEquals(ID, onlyDependency().verificationId());
        Files.delete(pending);
        Path orphan = Files.createFile(journal(OPERATION).resolve("publication-response.json"));
        assertEquals(INCONSISTENT_JOURNAL, onlyDependency().resolution());
        Files.delete(orphan);
        writeAttempt("d".repeat(64));
        assertEquals(INCONSISTENT_JOURNAL, onlyDependency().resolution());
        assertEquals(ID, onlyDependency().verificationId());
    }

    @Test void distinguishesAbsentInvalidAndPartialStores() throws Exception {
        assertEquals(ABSENT, PublicationRetentionDependencies.scan(state, CLOCK).coverage());
        Path store = Files.createFile(state.resolve("repair-publications"));
        assertEquals(INVALID_STORE, PublicationRetentionDependencies.scan(state, CLOCK).coverage());
        Files.delete(store);
        Files.createDirectories(journal(OPERATION));
        Files.createFile(store.resolve("unrecognized"));
        var report = PublicationRetentionDependencies.scan(state, CLOCK);
        assertEquals(PARTIAL, report.coverage());
        assertEquals(1, report.excludedEntries());
        assertEquals(1, report.dependencies().size());
        assertFalse(GitHubJson.JSON.toJson(report).contains("unrecognized"));
    }

    @Test void unreadableReceiptDoesNotExposeRawContent() throws Exception {
        byte[] malformed = "malformed local receipt".getBytes(StandardCharsets.UTF_8);
        writeApproval(OPERATION, 2, malformed);
        writeReceipt(malformed);
        var report = PublicationRetentionDependencies.scan(state, CLOCK);
        assertEquals(VERIFICATION_UNREADABLE, report.dependencies().getFirst().resolution());
        assertFalse(GitHubJson.JSON.toJson(report).contains("malformed local receipt"));
    }

    private PublicationRetentionDependencies.Dependency onlyDependency() throws Exception {
        return PublicationRetentionDependencies.scan(state, CLOCK).dependencies().getFirst();
    }

    private Path journal(String operation) {
        return state.resolve("repair-publications").resolve(operation);
    }

    private void writeApproval(String operation, int version, byte[] receipt) throws Exception {
        var base = new RepairPublicationApproval.Tip("refs/heads/main", GitHubRepositoryConnectionTest.SHA, ISSUED.toString());
        var head = new RepairPublicationApproval.Tip("refs/heads/workbench/repair-" + operation, HEAD_SHA, ISSUED.toString());
        var reference = receipt == null ? null : new RepairPublicationApproval.VerificationReference(ID, GitSourceObjects.sha256(receipt));
        var approval = new RepairPublicationApproval.Approval(version, "create-draft-repair-pull-request", operation, BINDING,
                new RepairPublicationApproval.ReviewedBranches(base, head, base), ISSUED.toString(),
                ISSUED.plusSeconds(1800).toString(), reference);
        var json = GitHubJson.JSON.toJsonTree(approval).getAsJsonObject();
        if (version == 1) json.remove("verification");
        Files.writeString(Files.createDirectories(journal(operation)).resolve("approval.json"), GitHubJson.JSON.toJson(json));
    }

    private void writeAttempt(String binding) throws Exception {
        var intent = new GitHubPullRequestLookup.Intent(1, 10, GitHubRepositoryConnectionTest.SELECTION, OPERATION, "main", HEAD_SHA);
        var attempt = new DraftRepairPublication.Attempt(1, intent, binding,
                GitSourceObjects.sha256(DraftRepairPublication.request(intent)), ISSUED.plusSeconds(1).toString());
        Files.writeString(journal(OPERATION).resolve("publication-started.json"), GitHubJson.JSON.toJson(attempt));
    }

    private static byte[] receipt(String id) {
        return ("{\"formatVersion\":1,\"verificationId\":\"" + id + "\"}").getBytes(StandardCharsets.UTF_8);
    }

    private void writeReceipt(byte[] receipt) throws Exception {
        Files.write(Files.createDirectories(state.resolve("verifications").resolve(ID)).resolve("result.json"), receipt);
    }
}
