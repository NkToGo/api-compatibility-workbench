package io.github.nktogo.apicompatibility.runner;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.Map;

import static io.github.nktogo.apicompatibility.runner.VerificationQuarantine.Status.*;
import static org.junit.jupiter.api.Assertions.*;

class VerificationQuarantineTest {
    private static final String ID = "verification-11111111-1111-1111-1111-111111111111";

    @TempDir Path state;

    @Test void movesAndRestoresExactBytesWithAnImmutableIntent() throws Exception {
        fixture();
        var binding = binding(30);
        var quarantine = quarantine(binding);
        assertEquals(NOT_QUARANTINED, quarantine.status().status());
        assertFalse(Files.exists(state.resolve("verification-quarantine")));
        assertEquals(QUARANTINED, quarantine.quarantine(binding).status());
        assertFalse(Files.exists(active()));
        assertEquals("synthetic receipt", Files.readString(parked(binding).resolve("result.json")));
        Path intent = parked(binding).resolveSibling("intent.json");
        byte[] journal = Files.readAllBytes(intent);
        assertEquals(QUARANTINED, quarantine(binding).quarantine(binding).status());

        assertEquals(RESTORED, quarantine(binding).restore().status());
        assertEquals("synthetic note", Files.readString(active().resolve("note.txt")));
        assertFalse(Files.exists(parked(binding)));
        assertArrayEquals(journal, Files.readAllBytes(intent));
        assertEquals(NOT_QUARANTINED, quarantine(binding).restore().status());
    }

    @Test void rejectsStaleOrForeignBindingsBeforeCreatingQuarantineState() throws Exception {
        fixture();
        var binding = binding(30);
        Files.writeString(active().resolve("note.txt"), "changed");
        assertEquals(STALE_PREVIEW, quarantine(binding).quarantine(binding).status());
        assertFalse(Files.exists(state.resolve("verification-quarantine")));
        assertThrows(IllegalArgumentException.class, () -> quarantine(binding).quarantine(binding(30)));
        assertTrue(Files.isRegularFile(active().resolve("result.json")));
    }

    @Test void restorePreservesBothWorkspacesOnCollision() throws Exception {
        fixture();
        var binding = binding(30);
        var quarantine = quarantine(binding);
        assertEquals(QUARANTINED, quarantine.quarantine(binding).status());
        Files.createDirectory(active());
        Files.writeString(active().resolve("result.json"), "new active receipt");
        assertEquals(CONFLICT, quarantine.restore().status());
        assertEquals("new active receipt", Files.readString(active().resolve("result.json")));
        assertEquals("synthetic receipt", Files.readString(parked(binding).resolve("result.json")));
    }

    @Test void restoreHoldsAlteredQuarantinedEvidence() throws Exception {
        fixture();
        var binding = binding(30);
        var quarantine = quarantine(binding);
        assertEquals(QUARANTINED, quarantine.quarantine(binding).status());
        Files.writeString(parked(binding).resolve("note.txt"), "changed");
        assertEquals(UNCONFIRMED, quarantine.status().status());
        assertEquals(UNCONFIRMED, quarantine.restore().status());
        assertFalse(Files.exists(active()));
    }

    @Test void laterPreviewCanBeUsedAfterRestoringWithoutReplacingHistory() throws Exception {
        fixture();
        var first = binding(30);
        assertEquals(QUARANTINED, quarantine(first).quarantine(first).status());
        assertEquals(RESTORED, quarantine(first).restore().status());
        var second = binding(31);
        assertEquals(QUARANTINED, quarantine(second).quarantine(second).status());
        assertTrue(Files.isRegularFile(parked(first).resolveSibling("intent.json")));
        assertTrue(Files.isRegularFile(parked(second).resolveSibling("intent.json")));
        assertEquals(NOT_QUARANTINED, quarantine(first).status().status());
        assertEquals(RESTORED, quarantine(second).restore().status());
    }

    @Test void canResumeAfterIntentPublicationAndRespectsTheOperationLock() throws Exception {
        fixture();
        var binding = binding(30);
        Path operation = Files.createDirectories(parked(binding).getParent());
        Path intent = operation.resolve("intent.json");
        CaseInputs.write(intent, binding);
        byte[] journal = Files.readAllBytes(intent);
        var quarantine = quarantine(binding);
        assertEquals(NOT_QUARANTINED, quarantine.status().status());
        try (var lease = LocalFileLease.tryAcquire(operation.getParent().resolve("owner.lock"))) {
            assertNotNull(lease);
            assertEquals(BUSY, quarantine.quarantine(binding).status());
            assertTrue(Files.isDirectory(active()));
        }
        assertEquals(QUARANTINED, quarantine.quarantine(binding).status());
        assertArrayEquals(journal, Files.readAllBytes(intent));
    }

    @Test void purgesOneQuarantinedWorkspaceAndRetainsItsAuditRecords() throws Exception {
        fixture();
        Path nested = Files.createDirectories(active().resolve("nested").resolve("empty"));
        Files.writeString(nested.resolve("note.txt"), "reviewed nested note");
        Path unrelated = Files.writeString(state.resolve("outside.txt"), "outside the workspace");
        var binding = binding(30);
        var quarantine = quarantine(binding);
        assertEquals(NOT_QUARANTINED, quarantine.purge().status());
        assertEquals(QUARANTINED, quarantine.quarantine(binding).status());
        assertEquals(PURGED, quarantine.purge().status());
        assertEquals(PURGED, quarantine(binding).purge().status());
        assertEquals(PURGED, quarantine(binding).restore().status());
        assertFalse(Files.exists(parked(binding)));
        assertEquals("outside the workspace", Files.readString(unrelated));
        Path operation = parked(binding).getParent();
        assertTrue(Files.isRegularFile(operation.resolve("intent.json")));
        assertTrue(Files.isRegularFile(operation.resolve("purge-started.json")));
        assertTrue(Files.isRegularFile(operation.resolve("purge-completed.json")));
    }

    @Test void holdsNewReferencesAndIncompleteScansBeforeDeletion() throws Exception {
        fixture();
        var binding = binding(30);
        var quarantine = quarantine(binding);
        assertEquals(QUARANTINED, quarantine.quarantine(binding).status());
        String candidate = "candidate-22222222-2222-2222-2222-222222222222";
        Path record = Files.createDirectories(state.resolve("subscription-candidates").resolve(candidate)).resolve("registration.json");
        CaseInputs.write(record, Map.of("candidateId", candidate, "verificationId", ID));
        assertEquals(HOLD_WORKFLOW_DEPENDENCIES, quarantine.purge().status());
        Files.delete(record);
        assertEquals(HOLD_WORKFLOW_DEPENDENCIES, quarantine.purge().status());
        Files.createDirectories(state.resolve("repair-publications").resolve("11111111-1111-1111-1111-111111111111"));
        assertEquals(HOLD_PUBLICATION_DEPENDENCIES, quarantine.purge().status());
        assertFalse(Files.exists(parked(binding).resolveSibling("purge-started.json")));
        assertTrue(Files.isRegularFile(parked(binding).resolve("result.json")));
    }

    @Test void resumesOnlyWhenRemainingEntriesMatchTheRecordedInventory() throws Exception {
        fixture();
        var binding = binding(30);
        var quarantine = quarantine(binding);
        assertEquals(QUARANTINED, quarantine.quarantine(binding).status());
        Path parked = recordPurgeStarted(binding);
        Files.delete(parked.resolve("result.json"));
        assertEquals(PURGE_INCOMPLETE, quarantine.status().status());
        assertEquals(PURGE_INCOMPLETE, quarantine.restore().status());
        Path unexpected = Files.writeString(parked.resolve("unexpected.txt"), "added after intent");
        assertEquals(UNCONFIRMED, quarantine.purge().status());
        assertTrue(Files.exists(parked.resolve("note.txt")));
        assertEquals("added after intent", Files.readString(unexpected));
        Files.delete(unexpected);
        assertEquals(PURGED, quarantine.purge().status());
        assertFalse(Files.exists(parked));
    }

    @Test void keepsAbsenceWithoutACompletionReceiptUnconfirmed() throws Exception {
        fixture();
        var binding = binding(30);
        var quarantine = quarantine(binding);
        assertEquals(QUARANTINED, quarantine.quarantine(binding).status());
        Path parked = recordPurgeStarted(binding);
        Files.delete(parked.resolve("result.json"));
        Files.delete(parked.resolve("note.txt"));
        Files.delete(parked);
        assertEquals(PURGE_OUTCOME_UNCONFIRMED, quarantine.purge().status());
        assertFalse(Files.exists(parked.resolveSibling("purge-completed.json")));
    }

    private Path recordPurgeStarted(VerificationQuarantine.Binding binding) throws Exception {
        Path workspace = parked(binding);
        var intent = new VerificationQuarantine.PurgeIntent(1, VerificationQuarantine.previewDigest(binding),
                Instant.now().toString(), VerificationWorkspaceSnapshot.entries(workspace));
        CaseInputs.write(workspace.resolveSibling("purge-started.json"), intent);
        return workspace;
    }

    private void fixture() throws Exception {
        Files.createDirectories(active());
        Files.writeString(active().resolve("result.json"), "synthetic receipt");
        Files.writeString(active().resolve("note.txt"), "synthetic note");
    }

    private VerificationQuarantine.Binding binding(int cutoff) {
        var snapshot = VerificationWorkspaceSnapshot.capture(state, ID);
        assertEquals(VerificationWorkspaceSnapshot.Status.CAPTURED, snapshot.status());
        return new VerificationQuarantine.Binding(1, snapshot.installationSha256(), ID, cutoff,
                snapshot.receiptSha256(), snapshot.workspaceSha256());
    }

    private VerificationQuarantine quarantine(VerificationQuarantine.Binding binding) {
        return new VerificationQuarantine(state, ID, VerificationQuarantine.previewDigest(binding));
    }

    private Path active() {
        return state.resolve("verifications").resolve(ID);
    }

    private Path parked(VerificationQuarantine.Binding binding) {
        return state.resolve("verification-quarantine").resolve(ID).resolve(VerificationQuarantine.previewDigest(binding)).resolve("workspace");
    }
}
