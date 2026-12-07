package io.github.nktogo.apicompatibility.runner;

import java.io.IOException;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.nio.file.attribute.BasicFileAttributes;
import java.nio.file.attribute.PosixFilePermissions;
import java.security.DigestInputStream;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Arrays;
import java.util.HexFormat;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.TreeMap;

/** Bounded backup, offline verification and isolated restoration of installation state. */
final class InstallationStateBackup {
    private static final int ENTRY_LIMIT = 100_000;
    private static final int DEPTH_LIMIT = 32;
    private static final long BYTE_LIMIT = 32L * 1024 * 1024 * 1024;
    private static final String MANIFEST = "manifest.json";
    private static final String STATE = "state";

    record Summary(int formatVersion, String status, String manifestSha256, int entryCount, long logicalBytes) {}
    private record Entry(String kind, long bytes, String lastWriteUtc, String sha256) {}
    private record Manifest(int formatVersion, Map<String, Entry> entries, long logicalBytes) {
        byte[] bytes() { return (CaseInputs.JSON.toJson(this) + "\n").getBytes(StandardCharsets.UTF_8); }
        Summary summary(String status, String digest) { return new Summary(formatVersion, status, digest, entries.size(), logicalBytes); }
    }

    private InstallationStateBackup() {}

    static Summary create(Path stateArgument, Path checkoutArgument, Path backupArgument, Path key) throws IOException {
        Path state = selectedPath(stateArgument), checkout = selectedPath(checkoutArgument), backup = selectedPath(backupArgument);
        physicalDirectory(state);
        physicalDirectory(checkout);
        physicalDirectory(backup.getParent());
        requireSeparate(state, checkout);
        requireSeparate(backup, checkout);
        requireSeparate(backup, state);
        if (key != null) {
            Path absoluteKey = key.toAbsolutePath().normalize();
            CaseInputs.require(!absoluteKey.startsWith(state) &&
                    (!Files.exists(absoluteKey) || !absoluteKey.toRealPath().startsWith(state)),
                    "Store credentials outside the installation state");
        }

        createPrivateDirectory(backup);
        Path copy = Files.createDirectory(backup.resolve(STATE));
        Manifest recorded = capture(state, copy);
        CaseInputs.require(recorded.equals(capture(copy, null)) && recorded.equals(capture(state, null)),
                "The installation changed or the copy could not preserve its records");
        byte[] manifest = recorded.bytes();
        DurableExecution.publishMetadata(backup.resolve(MANIFEST), manifest);
        return recorded.summary("CREATED", CaseInputs.hash(manifest));
    }

    static Summary verify(Path backupArgument, String expectedDigest) throws IOException {
        return verifiedManifest(selectedPath(backupArgument), expectedDigest).summary("VERIFIED", expectedDigest);
    }

    static Summary restore(Path backupArgument, Path checkoutArgument, Path restoreArgument, Path liveState,
                           String expectedDigest) throws IOException {
        Path backup = selectedPath(backupArgument);
        Path checkout = selectedPath(checkoutArgument), restore = selectedPath(restoreArgument);
        physicalDirectory(checkout);
        physicalDirectory(restore.getParent());
        requireSeparate(restore, checkout);
        requireSeparate(restore, backup);
        if (liveState != null) {
            Path live = selectedPath(liveState);
            requireSeparate(restore, live);
            if (Files.exists(live)) requireSeparate(restore, live.toRealPath());
        }

        Manifest recorded = verifiedManifest(backup, expectedDigest);
        createPrivateDirectory(restore);
        Path staging = createPrivateDirectory(restore.resolve("state.pending"));
        Manifest copied = capture(backup.resolve(STATE), staging);
        CaseInputs.require(recorded.equals(copied) && recorded.equals(capture(staging, null)),
                "The backup changed or its records could not be restored");
        DurableExecution.publishMetadata(restore.resolve(MANIFEST), recorded.bytes());
        Files.move(staging, restore.resolve(STATE), StandardCopyOption.ATOMIC_MOVE);
        return recorded.summary("RESTORED", expectedDigest);
    }

    private static Manifest verifiedManifest(Path backup, String expectedDigest) throws IOException {
        physicalDirectory(backup);
        CaseInputs.require(expectedDigest != null && expectedDigest.matches("[0-9a-f]{64}"), "Select the expected manifest SHA-256");
        try (var entries = Files.newDirectoryStream(backup)) {
            for (Path entry : entries)
                CaseInputs.require(Set.of(MANIFEST, STATE).contains(entry.getFileName().toString()), "Unexpected backup entry");
        }
        Path manifestFile = backup.resolve(MANIFEST);
        CaseInputs.require(Files.isRegularFile(manifestFile, LinkOption.NOFOLLOW_LINKS), "Backup manifest unavailable");
        Manifest observed = capture(backup.resolve(STATE), null);
        byte[] manifest = observed.bytes();
        CaseInputs.require(expectedDigest.equals(CaseInputs.hash(manifest)) && Files.size(manifestFile) == manifest.length,
                "The backup does not match the selected manifest");
        try (var input = Files.newInputStream(manifestFile, LinkOption.NOFOLLOW_LINKS)) {
            CaseInputs.require(Arrays.equals(manifest, input.readNBytes(manifest.length + 1)), "The retained manifest differs");
        }
        return observed;
    }

    private static Path selectedPath(Path path) {
        Path normalized = path.normalize();
        CaseInputs.require(normalized.isAbsolute() && normalized.getParent() != null, "Select an absolute path below the filesystem root");
        return normalized;
    }

    private static void physicalDirectory(Path path) {
        for (Path current = path; current != null; current = current.getParent()) ConsumerTasks.directory(current);
    }

    private static void requireSeparate(Path left, Path right) {
        CaseInputs.require(!left.startsWith(right) && !right.startsWith(left), "Backup, checkout and state must be separate");
    }

    private static Path createPrivateDirectory(Path path) throws IOException {
        if (Files.getFileStore(path.getParent()).supportsFileAttributeView("posix")) {
            return Files.createDirectory(path, PosixFilePermissions.asFileAttribute(PosixFilePermissions.fromString("rwx------")));
        }
        return Files.createDirectory(path);
    }

    private static Manifest capture(Path tree, Path destination) throws IOException {
        physicalDirectory(tree);
        var visitor = new Inventory(tree, destination);
        Files.walkFileTree(tree, visitor);
        return new Manifest(1, visitor.entries, visitor.logicalBytes);
    }

    private static final class Inventory extends SimpleFileVisitor<Path> {
        private final Path tree;
        private final Path destination;
        private final Map<String, Entry> entries = new TreeMap<>();
        private final byte[] buffer = new byte[65536];
        private long logicalBytes;

        private Inventory(Path tree, Path destination) {
            this.tree = tree;
            this.destination = destination;
        }

        @Override public FileVisitResult preVisitDirectory(Path directory, BasicFileAttributes attributes) throws IOException {
            ConsumerTasks.directory(directory);
            if (directory.equals(tree)) return FileVisitResult.CONTINUE;
            String name = relativeName(directory);
            if (destination != null) Files.createDirectory(destination.resolve(tree.relativize(directory)));
            entries.put(name, new Entry("directory", 0, null, null));
            return FileVisitResult.CONTINUE;
        }

        @Override public FileVisitResult visitFile(Path file, BasicFileAttributes before) throws IOException {
            String name = relativeName(file);
            CaseInputs.require(before.isRegularFile() && before.size() <= BYTE_LIMIT - logicalBytes, "Unsupported backup file or size limit exceeded");
            Path copy = destination == null ? null : destination.resolve(tree.relativize(file));
            MessageDigest digest = sha256();
            try (var input = new DigestInputStream(Files.newInputStream(file, LinkOption.NOFOLLOW_LINKS), digest);
                 var output = copy == null ? OutputStream.nullOutputStream() : Files.newOutputStream(copy, StandardOpenOption.CREATE_NEW)) {
                long remaining = before.size();
                while (remaining > 0) {
                    int count = input.read(buffer, 0, (int) Math.min(remaining, buffer.length));
                    if (count < 0) throw new IOException("Backup input became shorter");
                    output.write(buffer, 0, count);
                    remaining -= count;
                }
                CaseInputs.require(input.read() == -1, "Backup input grew during capture");
            }
            var after = Files.readAttributes(file, BasicFileAttributes.class, LinkOption.NOFOLLOW_LINKS);
            CaseInputs.require(after.isRegularFile() && before.size() == after.size()
                    && before.lastModifiedTime().equals(after.lastModifiedTime()) && Objects.equals(before.fileKey(), after.fileKey()),
                    "Backup input changed during capture");
            if (copy != null) Files.setLastModifiedTime(copy, before.lastModifiedTime());
            entries.put(name, new Entry("file", before.size(), before.lastModifiedTime().toString(), HexFormat.of().formatHex(digest.digest())));
            logicalBytes += before.size();
            return FileVisitResult.CONTINUE;
        }

        private String relativeName(Path path) {
            Path relative = tree.relativize(path);
            CaseInputs.require(entries.size() < ENTRY_LIMIT && relative.getNameCount() <= DEPTH_LIMIT, "Backup inventory limit exceeded");
            String name = path.getFileName().toString().toLowerCase(Locale.ROOT);
            CaseInputs.require(!name.equals(".env") && !name.startsWith(".env.")
                    && !name.matches(".*\\.(pem|key|p12|pfx|jks)"), "Credential-like entries must stay outside the backup");
            String normalized = relative.toString().replace(path.getFileSystem().getSeparator(), "/");
            CaseInputs.require(normalized.length() <= 1024 && normalized.indexOf('\\') < 0
                    && normalized.chars().noneMatch(Character::isISOControl), "Unsupported backup entry name");
            return normalized;
        }
    }

    private static MessageDigest sha256() {
        try { return MessageDigest.getInstance("SHA-256"); }
        catch (NoSuchAlgorithmException impossible) { throw new IllegalStateException(impossible); }
    }

    public static void main(String[] args) {
        try {
            CaseInputs.require(args.length > 0, "Select a backup action");
            Summary report = switch (args[0]) {
                case "create" -> {
                    CaseInputs.require(args.length == 4, "Expected state, checkout and backup paths");
                    String key = System.getenv("WORKBENCH_GITHUB_APP_PRIVATE_KEY_FILE");
                    yield create(Path.of(args[1]), Path.of(args[2]), Path.of(args[3]), key == null || key.isBlank() ? null : Path.of(key));
                }
                case "verify" -> {
                    CaseInputs.require(args.length == 3, "Expected backup path and manifest SHA-256");
                    yield verify(Path.of(args[1]), args[2]);
                }
                case "restore" -> {
                    CaseInputs.require(args.length == 5, "Expected backup, checkout, restore path and manifest SHA-256");
                    String live = System.getenv("WORKBENCH_INSTALLATION_STATE_DIRECTORY");
                    yield restore(Path.of(args[1]), Path.of(args[2]), Path.of(args[3]), live == null ? null : Path.of(live), args[4]);
                }
                default -> throw new IllegalArgumentException("Invalid backup action");
            };
            System.out.println(CaseInputs.JSON.toJson(report));
        } catch (IOException | RuntimeException failure) {
            System.err.println("Installation backup operation did not complete. Check the selected paths, backup limits and manifest identity.");
            System.exit(2);
        }
    }
}
