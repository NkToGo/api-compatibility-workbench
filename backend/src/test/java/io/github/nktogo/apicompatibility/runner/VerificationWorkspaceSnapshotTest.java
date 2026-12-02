package io.github.nktogo.apicompatibility.runner;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledOnOs;
import org.junit.jupiter.api.condition.OS;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.attribute.FileTime;
import java.time.Instant;

import static io.github.nktogo.apicompatibility.runner.VerificationWorkspaceSnapshot.Status.*;
import static org.junit.jupiter.api.Assertions.*;

class VerificationWorkspaceSnapshotTest {
    private static final String ID = "verification-11111111-1111-1111-1111-111111111111";
    private static final FileTime OLD = FileTime.from(Instant.parse("2025-03-04T00:00:00Z"));

    @TempDir Path state;

    @Test void capturesTheWholeWorkspaceWithoutExposingPathsOrContents() throws Exception {
        Path receipt = fixture();
        Path auxiliary = Files.writeString(workspace().resolve("private-auxiliary.txt"), "synthetic content");
        Files.setLastModifiedTime(auxiliary, OLD);
        var first = capture();
        assertEquals(CAPTURED, first.status());
        assertEquals(first, capture());
        assertEquals(2, first.fileCount());
        assertEquals(Files.size(receipt) + Files.size(auxiliary), first.logicalBytes());
        assertEquals(CaseInputs.hash(Files.readAllBytes(receipt)), first.receiptSha256());
        String report = CaseInputs.JSON.toJson(first);
        assertFalse(report.contains("private-auxiliary"));
        assertFalse(report.contains("synthetic content"));
        assertFalse(report.contains(state.getFileName().toString()));

        Files.writeString(auxiliary, "different content");
        Files.setLastModifiedTime(auxiliary, OLD);
        var changed = capture();
        assertEquals(first.logicalBytes(), changed.logicalBytes());
        assertEquals(first.receiptSha256(), changed.receiptSha256());
        assertNotEquals(first.workspaceSha256(), changed.workspaceSha256());
        Files.setLastModifiedTime(auxiliary, FileTime.from(Instant.parse("2025-03-05T00:00:00Z")));
        assertNotEquals(changed.workspaceSha256(), capture().workspaceSha256());
    }

    @Test void bindsEmptyDirectoriesAndTheInstallationPath() throws Exception {
        fixture();
        var baseline = capture();
        Files.createDirectory(workspace().resolve("empty"));
        var withDirectory = capture();
        assertNotEquals(baseline.workspaceSha256(), withDirectory.workspaceSha256());
        assertEquals(baseline.fileCount(), withDirectory.fileCount());

        Path other = Files.createDirectory(state.resolve("separate-installation"));
        Path otherWorkspace = Files.createDirectories(other.resolve("verifications").resolve(ID));
        Path receipt = Files.copy(workspace().resolve("result.json"), otherWorkspace.resolve("result.json"));
        Files.setLastModifiedTime(receipt, OLD);
        var otherSnapshot = VerificationWorkspaceSnapshot.capture(other, ID);
        assertEquals(baseline.workspaceSha256(), otherSnapshot.workspaceSha256());
        assertNotEquals(baseline.installationSha256(), otherSnapshot.installationSha256());
    }

    @Test void doesNotCreateDirectoriesForMissingOrIncompleteWorkspaces() throws Exception {
        assertEquals(MISSING, capture().status());
        assertFalse(Files.exists(state.resolve("verifications")));
        Files.createDirectories(workspace());
        assertEquals(INCOMPLETE, capture().status());
        assertFalse(Files.exists(workspace().resolve("result.json")));
        assertThrows(IllegalArgumentException.class, () -> VerificationWorkspaceSnapshot.capture(state, "../other"));
    }

    @Test void holdsPendingFilesAndOutOfBoundsWorkspaces() throws Exception {
        fixture();
        Path pending = Files.createFile(workspace().resolve("receipt.JSON.Pending"));
        assertEquals(UNCONFIRMED, capture().status());
        Files.delete(pending);
        Path deep = workspace();
        for (int i = 0; i < 17; i++) deep = Files.createDirectory(deep.resolve("d"));
        assertEquals(UNCONFIRMED, capture().status());
        assertNull(capture().workspaceSha256());
    }

    @Test
    @EnabledOnOs(OS.LINUX)
    void holdsLinkedFiles() throws Exception {
        fixture();
        Path outside = Files.writeString(state.resolve("outside"), "synthetic content");
        Files.createSymbolicLink(workspace().resolve("linked"), outside);
        assertEquals(UNCONFIRMED, capture().status());
    }

    private Path fixture() throws Exception {
        Path receipt = Files.writeString(Files.createDirectories(workspace()).resolve("result.json"), "{}");
        Files.setLastModifiedTime(receipt, OLD);
        return receipt;
    }

    private Path workspace() {
        return state.resolve("verifications").resolve(ID);
    }

    private VerificationWorkspaceSnapshot.Snapshot capture() {
        return VerificationWorkspaceSnapshot.capture(state, ID);
    }
}
