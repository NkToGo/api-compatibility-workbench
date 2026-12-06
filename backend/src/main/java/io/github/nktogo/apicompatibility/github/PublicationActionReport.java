package io.github.nktogo.apicompatibility.github;

import java.io.IOException;
import java.nio.file.Path;
import java.time.Clock;
import java.util.ArrayList;
import java.util.List;

import static io.github.nktogo.apicompatibility.github.RepairPublicationApproval.exists;

/** Read-only projection of recorded draft publication actions. */
final class PublicationActionReport {
    enum JournalStatus { READABLE, PENDING_WRITE, APPROVAL_UNAVAILABLE, INVALID_JOURNAL }

    record ApprovalAction(String recordedAt, String expiresAt, boolean revocationMarkerObserved) {}
    record ReceiptAction(DraftRepairPublication.State outcome, String recordedAt, int httpStatus,
                         GitHubRepositoryConnection.Code failureCode, String retryNotBefore,
                         RepairPublicationApproval.State dispatchBlocker) {}
    record Operation(String operationId, JournalStatus journalStatus, ApprovalAction approval,
                     DraftRepairPublication.State recordedOutcome, String attemptRecordedAt,
                     ReceiptAction createResponse, ReceiptAction reconciliation) {}
    record Report(int formatVersion, String scannedAtUtc, PublicationJournals.Coverage coverage, int excludedEntries,
                  List<Operation> operations) {}

    private PublicationActionReport() {}

    static Report scan(Path installation, Clock clock) throws IOException {
        var inventory = PublicationJournals.inventory(installation);
        var approvals = new RepairPublicationApproval(installation, clock, (proof, binding) -> {
            throw new IllegalStateException("Publication action reports do not check remote branches");
        });
        var operations = new ArrayList<Operation>();
        for (var journal : inventory.journals()) {
            operations.add(inspect(journal, approvals));
        }
        return new Report(1, clock.instant().toString(), inventory.coverage(), inventory.excludedEntries(), List.copyOf(operations));
    }

    private static Operation inspect(PublicationJournals.Journal journal, RepairPublicationApproval approvals) {
        String id = journal.operationId();
        Path directory = journal.directory();
        ApprovalAction approvalAction = null;
        try {
            approvals.checkDirectories(directory);
            var approval = approvals.retainedApproval(id);
            if (approval != null) {
                approvalAction = new ApprovalAction(approval.issuedAt(), approval.expiresAt(),
                        exists(directory.resolve("approval.revoked")));
            }
            if (PublicationJournals.hasPendingWrite(directory)) {
                return unavailable(id, JournalStatus.PENDING_WRITE, approvalAction);
            }
            if (approval == null) return unavailable(id, JournalStatus.APPROVAL_UNAVAILABLE, null);

            var retained = DraftRepairPublication.readRetainedJournal(directory, approval);
            String startedAt = retained.attempt() == null ? null : retained.attempt().startedAt();
            return new Operation(id, JournalStatus.READABLE, approvalAction, retained.state(), startedAt,
                    summarize(retained.response()), summarize(retained.recovered()));
        } catch (IOException | RuntimeException invalid) {
            return unavailable(id, JournalStatus.INVALID_JOURNAL, approvalAction);
        }
    }

    private static Operation unavailable(String id, JournalStatus status, ApprovalAction approval) {
        return new Operation(id, status, approval, null, null, null, null);
    }

    private static ReceiptAction summarize(DraftRepairPublication.Receipt receipt) {
        if (receipt == null) return null;
        return new ReceiptAction(receipt.state(), receipt.recordedAt(), receipt.httpStatus(), receipt.failureCode(),
                receipt.retryNotBefore(), receipt.dispatchBlocker());
    }

    public static void main(String[] args) {
        try {
            GitHubJson.require(args.length == 1);
            System.out.println(GitHubJson.JSON.toJson(scan(Path.of(args[0]), Clock.systemUTC())));
        } catch (IOException | RuntimeException failure) {
            System.err.println("Publication action report did not complete.");
            System.exit(2);
        }
    }
}
