package com.capstone.securitydashboard.service;

import org.springframework.stereotype.Service;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

@Service
public class AuditService {

    private final Path reportPath = Path.of(
            "..",
            "reports",
            "security-audit-summary.json"
    );

    public String getAuditReport() throws IOException {
        return Files.readString(reportPath);
    }
}
