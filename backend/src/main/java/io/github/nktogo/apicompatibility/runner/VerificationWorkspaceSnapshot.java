package io.github.nktogo.apicompatibility.runner;

import java.io.IOException;
import java.nio.file.FileVisitResult;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.nio.file.SimpleFileVisitor;
import java.nio.file.attribute.BasicFileAttributes;
import java.util.ArrayList;
import java.util.Locale;
import java.util.Objects;
import java.util.TreeMap;

/** Bounded, read-only identity for one verification workspace. */
public final class VerificationWorkspaceSnapshot {
    private static final int ENTRY_LIMIT = 2_048;
    private static final int DEPTH_LIMIT = 16;
    private static final int FILE_LIMIT = 16 * 1024 * 1024;
    private static final long TOTAL_LIMIT = 128L * 1024 * 1024;

    enum Status { CAPTURED, MISSING, INCOMPLETE, UNCONFIRMED }
    record Snapshot(int formatVersion, String verificationId, Status status, String installationSha256,
                    String workspaceSha256, String receiptSha256, int fileCount, long logicalBytes) {}
    record Entry(String kind, long byteCount, String lastWriteUtc, String sha256) {}

    private VerificationWorkspaceSnapshot() {}

    static Snapshot capture(Path installation, String verificationId) {
        Path state = installation.toAbsolutePath().normalize();
        Path store = state.resolve("verifications");
        Path workspace = RepairVerification.verificationDirectory(store, verificationId);
        try {
            ConsumerTasks.directory(state);
            if (Files.notExists(store, LinkOption.NOFOLLOW_LINKS)) return unavailable(verificationId, Status.MISSING);
            ConsumerTasks.directory(store);
            return captureWorkspace(state, workspace, verificationId);
        } catch (RuntimeException invalid) {
            return unavailable(verificationId, Status.UNCONFIRMED);
        }
    }

    static Snapshot captureWorkspace(Path state, Path workspace, String verificationId) {
        try {
            if (Files.notExists(workspace, LinkOption.NOFOLLOW_LINKS)) return unavailable(verificationId, Status.MISSING);
            ConsumerTasks.directory(workspace);
            if (Files.notExists(workspace.resolve("result.json"), LinkOption.NOFOLLOW_LINKS))
                return unavailable(verificationId, Status.INCOMPLETE);

            var manifest = manifest(workspace);
            var receipt = manifest.entries.get("result.json");
            CaseInputs.require(receipt != null && receipt.sha256() != null, "Missing verification receipt");
            return new Snapshot(1, verificationId, Status.CAPTURED, CaseInputs.identity(state.toRealPath().toString()),
                    CaseInputs.identity(manifest.entries), receipt.sha256(), manifest.fileCount, manifest.logicalBytes);
        } catch (IOException | RuntimeException invalid) {
            return unavailable(verificationId, Status.UNCONFIRMED);
        }
    }

    static TreeMap<String, Entry> entries(Path workspace) throws IOException {
        return manifest(workspace).entries;
    }

    private static Manifest manifest(Path workspace) throws IOException {
        ConsumerTasks.directory(workspace);
        var manifest = new Manifest(workspace);
        Files.walkFileTree(workspace, manifest);
        return manifest;
    }

    static void deleteEntry(Path workspace, String name, Entry expected) throws IOException {
        Path target = workspace.resolve(name).normalize();
        CaseInputs.require(target.startsWith(workspace) && !target.equals(workspace), "Unexpected workspace entry path");
        ConsumerTasks.directory(target.getParent());
        if ("directory".equals(expected.kind())) {
            ConsumerTasks.directory(target);
        } else {
            var before = Files.readAttributes(target, BasicFileAttributes.class, LinkOption.NOFOLLOW_LINKS);
            CaseInputs.require(expected.equals(readFile(target, before, expected.byteCount())), "Workspace entry changed before removal");
        }
        Files.delete(target);
    }

    private static Entry readFile(Path file, BasicFileAttributes before, long availableBytes) throws IOException {
        CaseInputs.require(before.isRegularFile() && before.size() <= FILE_LIMIT && before.size() <= availableBytes,
                "Unsupported verification workspace file");
        byte[] data;
        try (var stream = Files.newInputStream(file, LinkOption.NOFOLLOW_LINKS)) {
            data = stream.readNBytes((int) before.size() + 1);
        }
        var after = Files.readAttributes(file, BasicFileAttributes.class, LinkOption.NOFOLLOW_LINKS);
        CaseInputs.require(data.length == before.size() && after.isRegularFile() && after.size() == before.size()
                && after.lastModifiedTime().equals(before.lastModifiedTime()) && Objects.equals(after.fileKey(), before.fileKey()),
                "Verification workspace changed during capture");
        return new Entry("file", data.length, before.lastModifiedTime().toString(), CaseInputs.hash(data));
    }

    private static final class Manifest extends SimpleFileVisitor<Path> {
        private final Path workspace;
        private final TreeMap<String, Entry> entries = new TreeMap<>();
        private int fileCount;
        private long logicalBytes;

        private Manifest(Path workspace) {
            this.workspace = workspace;
        }

        @Override public FileVisitResult preVisitDirectory(Path directory, BasicFileAttributes attributes) {
            ConsumerTasks.directory(directory);
            if (!workspace.equals(directory)) entries.put(path(directory), new Entry("directory", 0, null, null));
            return FileVisitResult.CONTINUE;
        }

        @Override public FileVisitResult visitFile(Path file, BasicFileAttributes before) throws IOException {
            String name = path(file);
            var entry = readFile(file, before, TOTAL_LIMIT - logicalBytes);
            entries.put(name, entry);
            fileCount++;
            logicalBytes += entry.byteCount();
            return FileVisitResult.CONTINUE;
        }

        private String path(Path entry) {
            Path relative = workspace.relativize(entry);
            CaseInputs.require(entries.size() < ENTRY_LIMIT && relative.getNameCount() <= DEPTH_LIMIT
                    && !entry.getFileName().toString().toLowerCase(Locale.ROOT).endsWith(".pending"),
                    "Unsupported or pending verification workspace entry");
            var parts = new ArrayList<String>();
            for (Path part : relative) {
                String name = part.toString();
                CaseInputs.require(part.equals(part.getFileSystem().getPath(name)), "Unrepresentable verification workspace entry");
                parts.add(name);
            }
            return String.join("/", parts);
        }
    }

    private static Snapshot unavailable(String id, Status status) {
        return new Snapshot(1, id, status, null, null, null, 0, 0);
    }

    public static void main(String[] args) {
        try {
            CaseInputs.require(args.length == 2, "Expected installation and verification ID");
            System.out.println(CaseInputs.JSON.toJson(capture(Path.of(args[0]), args[1])));
        } catch (RuntimeException failure) {
            System.err.println("Verification workspace capture could not start.");
            System.exit(2);
        }
    }
}
