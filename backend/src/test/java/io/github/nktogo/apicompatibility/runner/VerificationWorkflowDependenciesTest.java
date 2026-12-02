package io.github.nktogo.apicompatibility.runner;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledOnOs;
import org.junit.jupiter.api.condition.OS;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;

import static io.github.nktogo.apicompatibility.runner.VerificationWorkflowDependencies.Coverage.*;
import static org.junit.jupiter.api.Assertions.*;

class VerificationWorkflowDependenciesTest {
    private static final String UUID = "11111111-1111-1111-1111-111111111111";
    private static final String TARGET = "verification-" + UUID;
    private static final String OTHER = "verification-22222222-2222-2222-2222-222222222222";
    private static final String EVALUATION = "evaluation-" + UUID;
    private static final String INVESTIGATION = "subscription-investigation-" + UUID;
    private static final String CANDIDATE = "candidate-" + UUID;

    @TempDir Path state;

    @Test void scansAbsentStoresWithoutCreatingDirectories() throws Exception {
        var report = scan(TARGET);
        assertTrue(report.complete());
        assertEquals(6, report.stores().size());
        assertTrue(report.stores().stream().allMatch(store -> store.coverage() == ABSENT));
        assertTrue(report.references().isEmpty());
        try (var files = Files.list(state)) { assertEquals(0, files.count()); }
    }

    @Test void findsInputTrialAndMissingEvidenceReferences() throws Exception {
        write("subscription-investigations", INVESTIGATION, "registration.json",
                Map.of("formatVersion", 1, "contextId", INVESTIGATION, "verificationId", TARGET));
        write("subscription-candidates", CANDIDATE, "registration.json",
                Map.of("candidateId", CANDIDATE, "verificationId", TARGET, "metadata", "private synthetic value"));
        write("repair-evaluations", EVALUATION, "suite.json", subscriptionSuite(TARGET));
        write("subscription-investigation-repair-evaluations", EVALUATION, "suite.json", subscriptionSuite(OTHER));
        write("subscription-investigation-repair-evaluations", EVALUATION, "result.json",
                Map.of("formatVersion", 1, "evaluationId", EVALUATION, "status", "COMPLETED",
                        "trials", List.of(Map.of("trial", 1, "verificationId", TARGET))));
        write("customer-repair-evaluations", EVALUATION, "suite.json",
                Map.of("formatVersion", 1, "evaluationId", EVALUATION, "repetitions", 1));
        write("customer-repair-evaluations", EVALUATION, "verification-1.json", Map.of("verificationId", TARGET));
        write("missing-evidence-evaluations", EVALUATION, "suite.json",
                Map.of("formatVersion", 1, "evaluationId", EVALUATION, "repetitions", 1,
                        "trials", List.of(
                                Map.of("caseKind", "CUSTOMER_SOURCES"),
                                Map.of("caseKind", "SUBSCRIPTION_PERIODS", "description", Map.of("value", Map.of("verificationId", TARGET))))));

        var report = scan(TARGET);
        assertTrue(report.complete());
        assertEquals(List.of(
                new VerificationWorkflowDependencies.Reference("customer-repair-evaluations", EVALUATION, "verification-1.json"),
                new VerificationWorkflowDependencies.Reference("missing-evidence-evaluations", EVALUATION, "suite.json"),
                new VerificationWorkflowDependencies.Reference("repair-evaluations", EVALUATION, "suite.json"),
                new VerificationWorkflowDependencies.Reference("subscription-candidates", CANDIDATE, "registration.json"),
                new VerificationWorkflowDependencies.Reference("subscription-investigation-repair-evaluations", EVALUATION, "result.json"),
                new VerificationWorkflowDependencies.Reference("subscription-investigations", INVESTIGATION, "registration.json")
        ), report.references());
        assertEquals(1, scan(OTHER).references().size());
        assertFalse(CaseInputs.JSON.toJson(report).contains("private synthetic value"));
        assertFalse(CaseInputs.JSON.toJson(report).contains(OTHER));
    }

    @Test void keepsKnownReferencesWhenWritesArePendingOrMetadataIsIncomplete() throws Exception {
        write("repair-evaluations", EVALUATION, "suite.json", subscriptionSuite(TARGET));
        write("repair-evaluations", EVALUATION, "verification-1.json.pending", Map.of("verificationId", OTHER));
        write("subscription-candidates", CANDIDATE, "registration.json", Map.of("candidateId", CANDIDATE));
        Files.createDirectory(state.resolve("subscription-candidates").resolve("unrecognized"));

        var report = scan(TARGET);
        assertFalse(report.complete());
        assertEquals(1, report.references().size());
        assertEquals(1, store(report, "repair-evaluations").unresolvedEntries());
        assertEquals(2, store(report, "subscription-candidates").unresolvedEntries());
    }

    @Test void treatsDuplicateFieldsForeignIdsAndNonDirectoryStoresAsGaps() throws Exception {
        Path mapping = write("repair-evaluations", EVALUATION, "verification-1.json", Map.of());
        Files.writeString(mapping, "{\"verificationId\":\"" + TARGET + "\",\"verificationId\":\"" + OTHER + "\"}");
        write("repair-evaluations", EVALUATION, "suite.json",
                Map.of("formatVersion", 1, "evaluationId", "foreign", "verificationId", TARGET, "repetitions", 1));
        Files.createFile(state.resolve("subscription-investigations"));
        var report = scan(TARGET);
        assertFalse(report.complete());
        assertTrue(report.references().isEmpty());
        assertEquals(PARTIAL, store(report, "repair-evaluations").coverage());
        assertEquals(INVALID_STORE, store(report, "subscription-investigations").coverage());
    }

    @Test
    @EnabledOnOs(OS.LINUX)
    void doesNotReadLinkedRegistration() throws Exception {
        Path registration = write("subscription-candidates", CANDIDATE, "registration.json",
                Map.of("candidateId", CANDIDATE, "verificationId", TARGET));
        Path outside = Files.move(registration, state.resolve("outside-registration"));
        Files.createSymbolicLink(registration, outside);
        var report = scan(TARGET);
        assertFalse(report.complete());
        assertTrue(report.references().isEmpty());
        assertEquals(PARTIAL, store(report, "subscription-candidates").coverage());
    }

    private static Map<String, Object> subscriptionSuite(String id) {
        return Map.of("formatVersion", 1, "evaluationId", EVALUATION, "verificationId", id, "repetitions", 1);
    }

    private VerificationWorkflowDependencies.Report scan(String id) throws Exception {
        return VerificationWorkflowDependencies.scan(state, id);
    }

    private static VerificationWorkflowDependencies.Store store(VerificationWorkflowDependencies.Report report, String name) {
        return report.stores().stream().filter(store -> store.store().equals(name)).findFirst().orElseThrow();
    }

    private Path write(String store, String id, String file, Object value) throws Exception {
        Path path = Files.createDirectories(state.resolve(store).resolve(id)).resolve(file);
        CaseInputs.write(path, value);
        return path;
    }
}
