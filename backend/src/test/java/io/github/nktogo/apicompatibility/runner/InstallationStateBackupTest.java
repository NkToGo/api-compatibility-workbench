package io.github.nktogo.apicompatibility.runner;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledOnOs;
import org.junit.jupiter.api.condition.OS;
import org.junit.jupiter.api.io.TempDir;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.attribute.FileTime;
import java.nio.file.attribute.PosixFilePermissions;
import java.time.Instant;

import static org.junit.jupiter.api.Assertions.*;

class InstallationStateBackupTest {
    @TempDir Path root;
    private Path state, checkout, backup;

    @BeforeEach void directories() throws IOException {
        state = Files.createDirectory(root.resolve("installation data"));
        checkout = Files.createDirectory(root.resolve("checkout"));
        backup = root.resolve("backup");
    }

    @Test void copiesBytesAndTimestampsAndVerifiesWithoutTheOriginalInstallation() throws Exception {
        Path publication = Files.createDirectories(state.resolve("repair-publications/operation"));
        Path receipt = Files.writeString(publication.resolve("publication-response.json"), "original uncertain result");
        Files.setLastModifiedTime(receipt, FileTime.from(Instant.parse("2026-03-15T10:20:30.123456Z")));
        FileTime recordedTime = Files.getLastModifiedTime(receipt);
        Files.writeString(publication.resolve("publication-recovered.json.pending"), "incomplete recovery");
        Files.createDirectory(state.resolve("empty"));

        var created = InstallationStateBackup.create(state, checkout, backup, null);
        assertEquals("CREATED", created.status());
        assertEquals(5, created.entryCount());
        assertEquals(-1L, Files.mismatch(receipt, backup.resolve("state/repair-publications/operation/publication-response.json")));
        assertEquals(recordedTime, Files.getLastModifiedTime(backup.resolve("state/repair-publications/operation/publication-response.json")));
        assertTrue(Files.isDirectory(backup.resolve("state/empty")));
        if (Files.getFileStore(root).supportsFileAttributeView("posix")) {
            assertEquals(PosixFilePermissions.fromString("rwx------"), Files.getPosixFilePermissions(backup));
        }

        Files.move(state, root.resolve("offline"));
        var verified = InstallationStateBackup.verify(backup, created.manifestSha256());
        assertEquals("VERIFIED", verified.status());
        assertEquals(created.logicalBytes(), verified.logicalBytes());
        assertEquals(created.manifestSha256(), verified.manifestSha256());
        assertFalse(CaseInputs.JSON.toJson(verified).contains("original uncertain result"));
    }

    @Test void detectsExtraAndTamperedFilesEvenWhenSizeAndTimestampAreUnchanged() throws Exception {
        Files.writeString(state.resolve("receipt.json"), "abc");
        var created = InstallationStateBackup.create(state, checkout, backup, null);
        assertThrows(IllegalArgumentException.class, () -> InstallationStateBackup.verify(backup, "0".repeat(64)));

        Path copy = backup.resolve("state/receipt.json");
        Path unexpected = Files.createDirectory(backup.resolve("state/extra"));
        assertThrows(IllegalArgumentException.class, () -> InstallationStateBackup.verify(backup, created.manifestSha256()));
        Files.delete(unexpected);
        FileTime original = Files.getLastModifiedTime(copy);
        Files.writeString(copy, "xyz");
        Files.setLastModifiedTime(copy, original);
        assertThrows(IllegalArgumentException.class, () -> InstallationStateBackup.verify(backup, created.manifestSha256()));
        assertEquals("abc", Files.readString(state.resolve("receipt.json")));
    }

    @Test void refusesOverlapExistingDestinationsAndCredentialFiles() throws Exception {
        assertThrows(IllegalArgumentException.class, () -> InstallationStateBackup.create(state, checkout, state.resolve("backup"), null));
        assertThrows(IllegalArgumentException.class, () -> InstallationStateBackup.create(state, checkout, checkout.resolve("backup"), null));
        Path existing = Files.createDirectory(root.resolve("existing"));
        Path sentinel = Files.writeString(existing.resolve("unchanged"), "existing data");
        assertThrows(IOException.class, () -> InstallationStateBackup.create(state, checkout, existing, null));
        assertEquals("existing data", Files.readString(sentinel));

        Path key = Files.writeString(state.resolve("credential.txt"), "synthetic");
        assertThrows(IllegalArgumentException.class, () -> InstallationStateBackup.create(state, checkout, backup, key));
        assertFalse(Files.exists(backup));
        Files.delete(key);
        Files.writeString(state.resolve("credential.pem"), "synthetic");
        assertThrows(IllegalArgumentException.class, () -> InstallationStateBackup.create(state, checkout, backup, null));
        assertFalse(Files.exists(backup.resolve("manifest.json")));
        assertFalse(Files.exists(backup.resolve("state/credential.pem")));
    }

    @Test void restoresVerifiedStateAndKeepsTheOriginalAndBackupIndependent() throws Exception {
        Path receipt = Files.writeString(state.resolve("result.json"), "recorded");
        Files.writeString(state.resolve("started.json.pending"), "unfinished record");
        var saved = InstallationStateBackup.create(state, checkout, backup, null);
        Path destination = root.resolve("new installation");

        var restored = InstallationStateBackup.restore(backup, checkout, destination, state, saved.manifestSha256());
        assertEquals("RESTORED", restored.status());
        assertEquals(saved.manifestSha256(), restored.manifestSha256());
        assertEquals(saved.logicalBytes(), restored.logicalBytes());
        Path restoredState = destination.resolve("state");
        assertFalse(Files.exists(destination.resolve("state.pending")));
        assertEquals("unfinished record", Files.readString(restoredState.resolve("started.json.pending")));
        assertEquals("VERIFIED", InstallationStateBackup.verify(destination, saved.manifestSha256()).status());
        if (Files.getFileStore(root).supportsFileAttributeView("posix")) {
            assertEquals(PosixFilePermissions.fromString("rwx------"), Files.getPosixFilePermissions(restoredState));
        }

        assertThrows(IOException.class, () -> InstallationStateBackup.restore(backup, checkout, destination, state, saved.manifestSha256()));
        Files.writeString(restoredState.resolve("result.json"), "changed");
        assertEquals("recorded", Files.readString(receipt));
        assertEquals("VERIFIED", InstallationStateBackup.verify(backup, saved.manifestSha256()).status());
    }

    @Test void invalidBackupsAndOverlappingPathsLeaveNoRestoredState() throws Exception {
        Files.writeString(state.resolve("result.json"), "abc");
        var saved = InstallationStateBackup.create(state, checkout, backup, null);
        Path destination = root.resolve("new installation");
        assertThrows(IllegalArgumentException.class, () -> InstallationStateBackup.restore(backup, checkout, destination, null, "0".repeat(64)));
        assertFalse(Files.exists(destination));
        for (Path overlapping : new Path[]{state.resolve("new"), backup.resolve("new"), checkout.resolve("new")}) {
            assertThrows(IllegalArgumentException.class, () -> InstallationStateBackup.restore(backup, checkout, overlapping, state, saved.manifestSha256()));
            assertFalse(Files.exists(overlapping));
        }
        Files.writeString(backup.resolve("state/result.json"), "changed backup");
        assertThrows(IllegalArgumentException.class, () -> InstallationStateBackup.restore(backup, checkout, destination, null, saved.manifestSha256()));
        assertFalse(Files.exists(destination));
    }

    @Test @EnabledOnOs(OS.LINUX) void refusesLinksToOtherInstallationData() throws Exception {
        Path outside = Files.writeString(root.resolve("outside"), "unrelated");
        Files.createSymbolicLink(state.resolve("receipt.json"), outside);
        assertThrows(IllegalArgumentException.class, () -> InstallationStateBackup.create(state, checkout, backup, null));
        assertFalse(Files.exists(backup.resolve("manifest.json")));
        assertFalse(Files.exists(backup.resolve("state/receipt.json")));
    }
}
