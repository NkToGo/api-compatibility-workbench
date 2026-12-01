package io.github.nktogo.apicompatibility.runner;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledOnOs;
import org.junit.jupiter.api.condition.OS;
import org.junit.jupiter.api.io.TempDir;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

import static io.github.nktogo.apicompatibility.runner.VerificationRetentionRecord.Integrity.*;
import static org.junit.jupiter.api.Assertions.*;

class VerificationRetentionRecordTest {
    @TempDir Path state;
    private final RepairVerificationTest.FakeSandbox sandbox = new RepairVerificationTest.FakeSandbox();

    @Test void distinguishesMissingAndIncompleteRecordsWithoutCreatingState() throws Exception {
        String missing = "verification-11111111-1111-1111-1111-111111111111";
        assertEquals(MISSING, inspect(missing).integrity());
        assertFalse(Files.exists(state.resolve("verifications")));
        String id = register(new RepairVerification(state, sandbox));
        assertEquals(INCOMPLETE, inspect(id).integrity());
        assertEquals(0, sandbox.calls);
        assertFalse(Files.exists(directory(id).resolve("result.json")));
        assertThrows(IllegalArgumentException.class, () -> inspect("../outside"));
    }

    @Test void matchesACompletedReceiptWithoutEmittingItsAssessment() throws Exception {
        String id = completed();
        Path receipt = directory(id).resolve("result.json");
        byte[] before = Files.readAllBytes(receipt);

        var report = inspect(id);
        assertEquals(MATCHED, report.integrity());
        assertEquals(id, report.verificationId());
        assertEquals(CaseInputs.hash(before), report.receiptSha256());
        assertEquals(RepairVerification.VerificationStatus.COMPLETED, report.outcome().status());
        assertEquals("ALLOWED", report.outcome().authorizationDecision());
        assertNotNull(report.outcome().finishedAtUtc());
        assertFalse(CaseInputs.JSON.toJson(report).contains("evaluation"));
        assertFalse(CaseInputs.JSON.toJson(report).contains("test-candidate"));
        assertArrayEquals(before, Files.readAllBytes(receipt));
        assertEquals(15, sandbox.calls);
    }

    @Test void keepsTheRecordedCancellationSeparateFromIntegrity() throws Exception {
        var verifier = new RepairVerification(state, sandbox);
        String id = register(verifier);
        verifier.cancel(id);

        var report = inspect(id);
        assertEquals(MATCHED, report.integrity());
        assertEquals(RepairVerification.VerificationStatus.CANCELLED, report.outcome().status());
        assertEquals(0, sandbox.calls);
    }

    @ParameterizedTest
    @ValueSource(strings = {"spec.json", "inputs/candidate.txt", "jobs/baseline-legacy-method-not-lost.json", "observations.json"})
    void holdsInconsistentReceiptsWithoutOutputtingTheirContent(String changed) throws Exception {
        String id = completed();
        Path artifact = directory(id).resolve(changed);
        assertTrue(Files.isRegularFile(artifact));
        Files.writeString(artifact, "changed artifact");

        var report = inspect(id);
        assertEquals(UNCONFIRMED, report.integrity());
        assertNull(report.receiptSha256());
        assertNull(report.outcome());
        assertFalse(CaseInputs.JSON.toJson(report).contains("changed artifact"));
    }

    @Test void rejectsAReceiptForAnotherVerification() throws Exception {
        String id = completed();
        Path receipt = directory(id).resolve("result.json");
        var result = CaseInputs.object(Files.readAllBytes(receipt));
        result.addProperty("verificationId", "verification-11111111-1111-1111-1111-111111111111");
        CaseInputs.write(receipt, result);
        assertEquals(UNCONFIRMED, inspect(id).integrity());
    }

    @Test void holdsVerificationArtifactsBeyondTheReadLimit() throws Exception {
        String id = completed();
        Files.write(directory(id).resolve("inputs/candidate.txt"), new byte[1_048_577]);
        assertEquals(UNCONFIRMED, inspect(id).integrity());
    }

    @Test
    @EnabledOnOs(OS.LINUX)
    void holdsLinkedInputsEvenWhenTheirBytesMatch() throws Exception {
        String id = completed();
        Path input = directory(id).resolve("inputs/candidate.txt");
        Path copy = Files.move(input, state.resolve("copied-input"));
        Files.createSymbolicLink(input, copy);
        assertEquals(UNCONFIRMED, inspect(id).integrity());
    }

    private VerificationRetentionRecord.Report inspect(String id) {
        return VerificationRetentionRecord.inspect(state, id);
    }

    private Path directory(String id) {
        return state.resolve("verifications").resolve(id);
    }

    private String completed() throws Exception {
        var verifier = new RepairVerification(state, sandbox);
        String id = register(verifier);
        verifier.execute(id);
        return id;
    }

    private static String register(RepairVerification verifier) throws Exception {
        return verifier.register(RepairVerificationTest.inputs(), "candidate", "test-candidate", "b".repeat(64), RepairVerificationTest.IMAGE);
    }
}
