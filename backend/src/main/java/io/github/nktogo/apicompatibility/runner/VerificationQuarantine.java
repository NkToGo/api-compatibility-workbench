package io.github.nktogo.apicompatibility.runner;

import com.google.gson.Gson;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.FileAlreadyExistsException;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.Arrays;

/** Reversible, same-installation relocation of an explicitly reviewed workspace. */
public final class VerificationQuarantine {
    private static final Gson COMPACT_JSON = new Gson();
    private static final String WORKSPACE = "workspace";
    private static final String INTENT = "intent.json";

    enum Status { NOT_QUARANTINED, QUARANTINED, RESTORED, STALE_PREVIEW, CONFLICT, BUSY, UNCONFIRMED }
    record Binding(int formatVersion, String installationSha256, String verificationId, int reviewAfterDays,
                   String receiptSha256, String workspaceSha256) {}
    record Report(Status status, String verificationId, String previewSha256) {}

    private final Path state;
    private final Path source;
    private final Path store;
    private final Path history;
    private final Path operation;
    private final String id;
    private final String digest;

    VerificationQuarantine(Path installation, String id, String digest) {
        this.state = installation.toAbsolutePath().normalize();
        this.source = RepairVerification.verificationDirectory(state.resolve("verifications"), id);
        this.store = state.resolve("verification-quarantine");
        this.history = store.resolve(id);
        this.operation = history.resolve(requireDigest(digest));
        this.id = id;
        this.digest = digest;
    }

    Report status() {
        try {
            if (!operationExists()) return report(Status.NOT_QUARANTINED);
            Path parked = operation.resolve(WORKSPACE);
            if (absent(parked)) return report(Status.NOT_QUARANTINED);
            if (!absent(source)) return report(Status.CONFLICT);
            return report(matches(capture(parked), readBinding()) ? Status.QUARANTINED : Status.UNCONFIRMED);
        } catch (IOException | RuntimeException invalid) {
            return report(Status.UNCONFIRMED);
        }
    }

    Report quarantine(Binding binding) throws IOException {
        checkBinding(binding);
        Report previous = status();
        if (previous.status() != Status.NOT_QUARANTINED) return previous;
        if (!matches(VerificationWorkspaceSnapshot.capture(state, id), binding)) return report(Status.STALE_PREVIEW);

        ensureDirectory(store);
        ensureDirectory(history);
        try (var lease = LocalFileLease.tryAcquire(history.resolve("owner.lock"))) {
            if (lease == null) return report(Status.BUSY);
            previous = status();
            if (previous.status() != Status.NOT_QUARANTINED) return previous;
            if (parkedUnderAnotherPreview()) return report(Status.CONFLICT);
            ensureDirectory(operation);
            Path journal = operation.resolve(INTENT);
            if (absent(journal)) DurableExecution.publishMetadata(journal, encoded(binding));
            else if (!readBinding().equals(binding)) return report(Status.CONFLICT);

            if (!matches(VerificationWorkspaceSnapshot.capture(state, id), binding)) return report(Status.STALE_PREVIEW);
            Path target = operation.resolve(WORKSPACE);
            if (!absent(target)) return report(Status.CONFLICT);
            Files.move(source, target, StandardCopyOption.ATOMIC_MOVE);
            return status();
        }
    }

    Report restore() throws IOException {
        if (!operationExists()) return report(Status.NOT_QUARANTINED);
        try (var lease = LocalFileLease.tryAcquire(history.resolve("owner.lock"))) {
            if (lease == null) return report(Status.BUSY);
            Report previous = status();
            if (previous.status() != Status.QUARANTINED) return previous;
            ConsumerTasks.directory(source.getParent());
            if (!absent(source)) return report(Status.CONFLICT);
            Path parked = operation.resolve(WORKSPACE);
            Binding binding = readBinding();
            Files.move(parked, source, StandardCopyOption.ATOMIC_MOVE);
            return report(matches(VerificationWorkspaceSnapshot.capture(state, id), binding) ? Status.RESTORED : Status.UNCONFIRMED);
        }
    }

    private boolean operationExists() {
        ConsumerTasks.directory(state);
        for (Path directory : new Path[]{store, history, operation}) {
            if (absent(directory)) return false;
            ConsumerTasks.directory(directory);
        }
        return true;
    }

    private boolean parkedUnderAnotherPreview() throws IOException {
        try (var entries = Files.newDirectoryStream(history)) {
            for (Path entry : entries) {
                if (entry.equals(operation) || entry.getFileName().toString().equals("owner.lock")) continue;
                requireDigest(entry.getFileName().toString());
                ConsumerTasks.directory(entry);
                if (!absent(entry.resolve(WORKSPACE))) return true;
            }
        }
        return false;
    }

    private Binding readBinding() throws IOException {
        byte[] bytes = ConsumerTasks.bytes(operation, INTENT);
        Binding binding = CaseInputs.JSON.fromJson(CaseInputs.object(bytes), Binding.class);
        checkBinding(binding);
        CaseInputs.require(Arrays.equals(bytes, encoded(binding)), "Unexpected quarantine intent bytes");
        return binding;
    }

    private void checkBinding(Binding binding) {
        CaseInputs.require(binding != null && binding.formatVersion() == 1 && id.equals(binding.verificationId())
                && binding.reviewAfterDays() > 0, "Invalid workspace binding");
        requireDigest(binding.installationSha256());
        requireDigest(binding.workspaceSha256());
        requireDigest(binding.receiptSha256());
        CaseInputs.require(digest.equals(previewDigest(binding)), "Preview digest does not match the binding");
    }

    static String previewDigest(Binding binding) {
        return CaseInputs.hash(COMPACT_JSON.toJson(binding).getBytes(StandardCharsets.UTF_8));
    }

    private static byte[] encoded(Binding binding) {
        return (CaseInputs.JSON.toJson(binding) + "\n").getBytes(StandardCharsets.UTF_8);
    }

    private VerificationWorkspaceSnapshot.Snapshot capture(Path workspace) {
        return VerificationWorkspaceSnapshot.captureWorkspace(state, workspace, id);
    }

    private static boolean matches(VerificationWorkspaceSnapshot.Snapshot snapshot, Binding binding) {
        return snapshot.status() == VerificationWorkspaceSnapshot.Status.CAPTURED
                && binding.installationSha256().equals(snapshot.installationSha256())
                && binding.workspaceSha256().equals(snapshot.workspaceSha256())
                && binding.receiptSha256().equals(snapshot.receiptSha256());
    }

    private static boolean absent(Path path) {
        return Files.notExists(path, LinkOption.NOFOLLOW_LINKS);
    }

    private static void ensureDirectory(Path path) throws IOException {
        try { Files.createDirectory(path); }
        catch (FileAlreadyExistsException ignored) { /* Validate the existing directory. */ }
        ConsumerTasks.directory(path);
    }

    private static String requireDigest(String value) {
        CaseInputs.require(value != null && value.matches("[0-9a-f]{64}"), "Invalid quarantine digest");
        return value;
    }

    private Report report(Status status) {
        return new Report(status, id, digest);
    }

    public static void main(String[] args) {
        try {
            CaseInputs.require(args.length == 4 || args.length == 8, "Unexpected quarantine arguments");
            var quarantine = new VerificationQuarantine(Path.of(args[1]), args[2], args[3]);
            var report = switch (args[0]) {
                case "status" -> quarantine.status();
                case "restore" -> quarantine.restore();
                case "quarantine" -> {
                    CaseInputs.require(args.length == 8, "Expected workspace binding");
                    yield quarantine.quarantine(new Binding(1, args[4], args[2], Integer.parseInt(args[5]), args[6], args[7]));
                }
                default -> throw new IllegalArgumentException("Invalid quarantine mode");
            };
            System.out.println(CaseInputs.JSON.toJson(report));
        } catch (IOException | RuntimeException failure) {
            System.err.println("Verification quarantine command did not complete. Check the recorded status before retrying.");
            System.exit(2);
        }
    }
}
