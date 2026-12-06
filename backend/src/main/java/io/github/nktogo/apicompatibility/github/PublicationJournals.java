package io.github.nktogo.apicompatibility.github;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;

import static io.github.nktogo.apicompatibility.github.RepairPublicationApproval.checkDirectory;
import static io.github.nktogo.apicompatibility.github.RepairPublicationApproval.exists;

/** Bounded discovery of local repair publication journals. */
final class PublicationJournals {
    private static final int ENTRY_LIMIT = 10_000;
    private static final List<String> PENDING_FILES = List.of("approval.json.pending", "publication-started.json.pending",
            "publication-response.json.pending", "publication-recovered.json.pending");

    enum Coverage { SCANNED, ABSENT, INVALID_STORE, PARTIAL }

    record Journal(String operationId, Path directory) {}
    record Inventory(Coverage coverage, int excludedEntries, List<Journal> journals) {}

    private PublicationJournals() {}

    static Inventory inventory(Path installation) throws IOException {
        Path state = installation.toAbsolutePath().normalize();
        checkDirectory(state);
        Path store = state.resolve("repair-publications");
        if (!exists(store)) return new Inventory(Coverage.ABSENT, 0, List.of());
        try {
            checkDirectory(store);
        } catch (IOException unsafe) {
            return new Inventory(Coverage.INVALID_STORE, 0, List.of());
        }

        var journals = new ArrayList<Journal>();
        int excluded = 0;
        try (var entries = Files.newDirectoryStream(store)) {
            for (Path journal : entries) {
                if (journals.size() + excluded >= ENTRY_LIMIT) throw new IOException("Publication scan entry limit exceeded");
                String id = journal.getFileName().toString();
                if (isOperationId(id) && Files.isDirectory(journal, LinkOption.NOFOLLOW_LINKS)) {
                    journals.add(new Journal(id, journal));
                } else {
                    excluded++;
                }
            }
        }
        journals.sort(Comparator.comparing(Journal::operationId));
        return new Inventory(excluded == 0 ? Coverage.SCANNED : Coverage.PARTIAL, excluded, List.copyOf(journals));
    }

    static boolean hasPendingWrite(Path journal) throws IOException {
        for (String file : PENDING_FILES) {
            if (exists(journal.resolve(file))) return true;
        }
        return false;
    }

    private static boolean isOperationId(String id) {
        try {
            return id.length() == 36 && UUID.fromString(id).toString().equals(id);
        } catch (IllegalArgumentException invalid) {
            return false;
        }
    }
}
