package com.capstone.securitydashboard.service;

import org.springframework.stereotype.Service;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.concurrent.TimeUnit;

@Service
public class ScanService {

    private final Path repoRoot =
            Path.of("..").toAbsolutePath().normalize();

    public Map<String, Object> runScan() throws IOException, InterruptedException {

        Path script = repoRoot.resolve("scripts/run_security_pipeline.py");

        ProcessBuilder processBuilder = new ProcessBuilder(
                "python3",
                script.toString()
        );

        processBuilder.directory(repoRoot.toFile());
        processBuilder.redirectErrorStream(true);

        Process process = processBuilder.start();

        byte[] outputBytes = process.getInputStream().readAllBytes();

        boolean finished = process.waitFor(180, TimeUnit.SECONDS);

        Map<String, Object> result = new LinkedHashMap<>();

        if (!finished) {
            process.destroyForcibly();

            result.put("status", "TIMEOUT");
            result.put("exitCode", -1);
            result.put("message", "Security pipeline timed out after 180 seconds.");
            result.put("output",
                    new String(outputBytes, StandardCharsets.UTF_8));

            return result;
        }

        int exitCode = process.exitValue();

        result.put(
                "status",
                exitCode == 0 ? "COMPLETED" : "COMPLETED_WITH_ERRORS"
        );

        result.put("exitCode", exitCode);

        result.put(
                "message",
                exitCode == 0
                        ? "Security pipeline completed successfully."
                        : "Security pipeline finished with a non-zero exit code. Review the output."
        );

        result.put(
                "output",
                new String(outputBytes, StandardCharsets.UTF_8)
        );

        return result;
    }
}
