package com.capstone.securitydashboard.controller;

import com.capstone.securitydashboard.service.ScanService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.io.IOException;
import java.util.Map;

@RestController
@RequestMapping("/api/scan")
public class ScanController {

    private final ScanService scanService;

    public ScanController(ScanService scanService) {
        this.scanService = scanService;
    }

    @PostMapping
    public ResponseEntity<Map<String, Object>> runScan()
            throws IOException, InterruptedException {

        return ResponseEntity.ok(scanService.runScan());
    }
}
