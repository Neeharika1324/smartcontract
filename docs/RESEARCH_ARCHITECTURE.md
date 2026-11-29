# Research Architecture: Smart Contract Security Testing Across the Deployment Lifecycle

**Academic Context:** Capstone Research Project, KL University (Department of Computer Science & Engineering)
**Project Guide:** Dr. Asesh Kumar Tripathy (Associate Professor, Dept of CSE-1)
**Repository Path:** `/home/aasri/smart-contract-sec-testing` (WSL2 Ubuntu)

---

## 1. Project Objective

Smart contracts deployed on immutable blockchains present a fundamental security challenge: once committed to bytecode, logic defects cannot be directly modified. Upgrades utilizing proxy delegation (`delegatecall`) address this operational constraint but introduce new security risks, including storage layout collisions, unauthorized implementation swapping, and uninitialized logic contracts. Furthermore, conventional pre-deployment audits focus primarily on isolated static checks, failing to evaluate post-deployment operational dynamics such as oracle price swings, liquidation cascades, and adversarial transaction reordering.

This research project develops a multi-stage, lifecycle-oriented security testing framework that systematically evaluates smart contracts across four defined lifecycle stages:
1. **Stage 1 (Pre-Deployment):** Unit testing, execution gas profiling, and static AST security analysis.
2. **Stage 2 (Upgrade & Layout):** Proxy upgrade delegation boundaries and deterministic storage-layout compatibility verification.
3. **Stage 3 (Post-Deployment Dynamics):** Stateful property-based economic invariant verification and adversarial transaction-order workload stress testing.
4. **Stage 4 (Audit Consolidation):** Unified synthesis of findings, gas consumption metrics, and machine-readable lifecycle audit reporting.

---

## 2. Research Architecture & Lifecycle Stages

```
+---------------------------------------------------------------------------------------------------+
|                     SMART CONTRACT DEPLOYMENT & UPGRADE SECURITY LIFECYCLE                         |
+---------------------------------------------------------------------------------------------------+
                                                  │
                 ┌────────────────────────────────┴───────────────────────────────┐
                 ▼                                                                ▼
+------------------------------------+                         +------------------------------------+
| STAGE 1: Pre-Deployment Baseline   |                         | STAGE 2: Upgrade Proxy & Storage   |
|------------------------------------|                         |------------------------------------|
| - Solc 0.8.24 Compilation          |                         | - MinimalEducationalProxy          |
| - EconomicTest.t.sol (Unit Tests)  |                         | - VaultV1 -> VaultV2 (Compatible)  |
| - Gas Profiling (--gas-report)     |                         | - VaultV1 -> VaultV2Unsafe (Diff)  |
| - Slither AST Static Scanning      |                         | - Storage Layout Matrix Comparison |
+------------------------------------+                         +------------------------------------+
                 │                                                                │
                 └────────────────────────────────┬───────────────────────────────┘
                                                  ▼
                 ┌────────────────────────────────┴───────────────────────────────┐
                 ▼                                                                ▼
+------------------------------------+                         +------------------------------------+
| STAGE 3: Invariants & Workloads    |                         | STAGE 4: Audit Synthesis           |
|------------------------------------|                         |------------------------------------|
| - Handler.t.sol (Stateful Actions) |                         | - Multi-Stage Result Ingestion     |
| - EconomicInvariant.t.sol (5 Invs) |                         | - Unified Findings Categorization  |
| - AdversarialWorkloadTest.t.sol    |                         | - Gas Table Aggregation            |
| - Mythril (Optional Bounded Run)   |                         | - reports/security-audit-summary   |
+------------------------------------+                         +------------------------------------+
```

---

## 3. Detailed Stage Breakdown

### Stage 1: Pre-Deployment Unit Testing and Static Analysis
* **Input:** `contracts/reference/EconomicVault.sol`, `test/unit/EconomicTest.t.sol`, Mock oracle feeds.
* **Processing:**
  1. Forge executes Solc compilation with storage layout metadata enabled (`extra_output = ["storageLayout"]`).
  2. Executes unit test cases verifying solvent debt minting (200% collateral ratio) and liquidation triggers upon price drops below the 150% threshold (`MIN_COLLATERAL_RATIO`).
  3. Profiles function-level execution gas consumption across deployment and operational calls.
  4. Slither analyzes the Solidity AST across 102 detector passes to identify structural anti-patterns.
* **Output:**
  - Test suite pass/fail results (2/2 tests pass).
  - Function gas usage metrics (`evidence/O2_baseline_gas.log`).
  - Raw static analysis findings in `reports/slither-report.json` identifying 3 real baseline detectors: `divide-before-multiply`, `reentrancy-events`, and `low-level-calls`.

### Stage 2: Upgrade/Proxy Security and Storage-Layout Compatibility
* **Input:** `contracts/proxies/Proxy.sol`, `VaultV1.sol`, `VaultV2.sol`, `VaultV2Unsafe.sol`.
* **Processing:**
  1. Integration test suite (`test/integration/ProxyUpgradeTest.t.sol`) verifies:
     - Proxy delegation via EVM `delegatecall`.
     - Non-admin upgrade attempts revert with `OnlyAdmin()`.
     - Admin upgrade correctly updates the EIP-1967 implementation slot (`0x3608...`).
     - State variables (`deposits`, `totalDeposits`, `oracle`) stored during V1 operation remain intact after upgrading to V2.
     - New V2 functionality (`setYieldBoost`, `depositWithBoost`) operates through the proxy.
     - Zero-address and empty-code target addresses revert with `InvalidImplementation()`.
     - Intentionally corrupted layout (`VaultV2Unsafe`) causes verified EVM storage collision (`0x9901` / `39169`).
  2. Deterministic layout extraction and diffing utility (`scripts/storage_layout_comparator.py`):
     - Invokes `forge inspect <Contract> storageLayout --json`.
     - Constructs slot-and-offset matrices for V1 and V2.
     - Verifies that all V1 variables retain identical slot indexes, byte offsets, and type encodings.
     - Evaluates whether new variables are safely appended beyond the maximum V1 slot.
* **Output:**
  - `test/integration/ProxyUpgradeTest.t.sol`: 8/8 tests pass.
  - `reports/storage-layout-result.json`: Benchmarks `VaultV1 -> VaultV2` as `COMPATIBLE` (0 violations) and `VaultV1 -> VaultV2Unsafe` as `INCOMPATIBLE` (6 critical slot/type mutations flagged).

### Stage 3: Economic Invariants and Adversarial Transaction-Order Workloads
* **Input:** `test/invariant/Handler.t.sol`, `test/invariant/EconomicInvariant.t.sol`, `test/integration/AdversarialWorkloadTest.t.sol`.
* **Processing:**
  1. Stateful invariant testing via Foundry handler:
     - Maintains 3 concurrent simulated actors (Alice, Bob, Charlie).
     - Randomly invokes bounded collateral deposits (`0.05 ether` - `5 ether`), borrow capacity queries, bounded price fluctuations (`$800` - `$4000`), and liquidations.
     - Tests 5 continuous invariants:
       - Invariant 1: Vault ETH balance strictly equals tracked total active collateral (`address(vault).balance == ghost_totalCollateral`).
       - Invariant 2: Individual actor collateral in contract matches ghost accounting.
       - Invariant 3: Individual actor debt matches ghost accounting.
       - Invariant 4: Liquidated positions with zero debt retain zero collateral.
       - Invariant 5: Vault ETH balance is always sufficient to cover any single user claim.
  2. Adversarial transaction-order workload testing:
     - Scenario 1: Oracle price crash immediately preceding liquidation in consecutive transactions.
     - Scenario 2: Transaction ordering race condition: evaluates borrower self-rescue deposit arriving before liquidator transaction (restoring ratio to 200% and causing liquidation to revert with `PositionIsSolvent()`).
     - Scenario 3: Multi-actor downturn workload: sudden 35% market crash where conservative positions (Charlie) remain safe while overleveraged positions (Alice, Bob) are liquidated.
     - Scenario 4: Clean state resets across 3 repeated borrow-liquidation cycles.
     - Scenario 5: Rejection of invalid oracle pricing (zero or negative prices revert with `"Invalid oracle price"`).
  3. Optional symbolic execution with Mythril (`scripts/run_mythril.py`):
     - Executes bounded concolic analysis (depth 6, timeout 15s) using local Solc 0.8.24.
* **Output:**
  - `test/invariant/EconomicInvariant.t.sol`: 5/5 invariants pass (128 runs, 4,096 calls per invariant).
  - `test/integration/AdversarialWorkloadTest.t.sol`: 5/5 scenarios pass.
  - `reports/mythril-report.json`: Real Mythril output report (`{"error": null, "issues": [], "success": true}`).

### Stage 4: Consolidated Findings & Multi-Stage Audit Reporting
* **Input:** Outputs from Stages 1 through 3.
* **Processing:** `scripts/run_security_pipeline.py` executes each stage sequentially, records execution return codes, timing, and parses stdout/JSON reports into a normalized schema.
* **Output:** `reports/security-audit-summary.json` containing stage statuses, detailed unit/proxy/invariant/adversarial metrics, function-level gas tables, and a unified list of 9 findings across static analysis and storage collision diffing.

---

## 4. Execution Commands

All commands are verified directly within the pinned WSL2 Ubuntu environment:

```bash
# Set environment PATH
export PATH="$HOME/.foundry/bin:$HOME/.local/bin:$PATH"
cd ~/smart-contract-sec-testing

# 1. Format Verification
forge fmt --check

# 2. Compilation
forge build

# 3. Baseline Unit Testing
forge test --match-path test/unit/EconomicTest.t.sol -vv

# 4. Gas Consumption Profiling
forge test --match-path test/unit/EconomicTest.t.sol --gas-report

# 5. Static Analysis (Slither)
source ~/sec-tools-venv/bin/activate
slither contracts/reference/ --json reports/slither-report.json

# 6. Proxy Upgrade Security Tests
forge test --match-path test/integration/ProxyUpgradeTest.t.sol -vv

# 7. Deterministic Storage Layout Compatibility Verification
python3 scripts/storage_layout_comparator.py

# 8. Stateful Invariant Testing
forge test --match-path test/invariant/EconomicInvariant.t.sol -vv

# 9. Adversarial Transaction-Order Workloads
forge test --match-path test/integration/AdversarialWorkloadTest.t.sol -vv

# 10. Optional Mythril Symbolic Analysis
./scripts/run_mythril.sh

# 11. Complete Master Security Pipeline
python3 scripts/run_security_pipeline.py
```

---

## 5. Evidence Repository

| Artifact | Location | Description |
| :--- | :--- | :--- |
| **Baseline Gas Log** | `evidence/O2_baseline_gas.log` | Baseline gas table for `EconomicVault` & `MockOracle` |
| **Baseline Slither JSON** | `evidence/O2_slither_baseline.json` | 1,157-line AST analysis capturing baseline findings |
| **OWASP Claim Map** | `evidence/source_claim_map.json` | Mapping to OWASP Smart Contract Testing classes |
| **Storage Layout Diff** | `reports/storage-layout-result.json` | Slot-offset matrix diffing (Compatible vs Incompatible) |
| **Active Slither Report** | `reports/slither-report.json` | Regenerated Slither output matching baseline |
| **Mythril Report** | `reports/mythril-report.json` | Bounded concolic execution JSON output |
| **Master Audit Summary** | `reports/security-audit-summary.json` | Consolidated multi-stage audit report |

---

## 6. Research Limitations & Clarifications

1. **Adversarial Transaction Testing vs. Real Mempools:**
   The adversarial tests (`AdversarialWorkloadTest.t.sol`) are accurately categorized as **adversarial transaction-order workload tests** using Foundry's `vm.prank` transaction sequencing. They evaluate how protocol solvency responds to different execution orderings (e.g. self-rescue front-running vs liquidation). They do **not** simulate an actual peer-to-peer p2p mempool, miner gas auction (MEV-Boost), or bundle submission engine.
2. **Mythril Dependency & Offline Operation:**
   Mythril relies on `solcx` which attempts to query remote binary indices by default. The test harness relies on a locally linked Solc 0.8.24 binary (`~/.solcx/solc-v0.8.24`). Mythril is categorized as an **optional analysis stage** and does not block the pipeline if unavailable.
3. **Educational Proxy Architecture:**
   `MinimalEducationalProxy.sol` is designed as a clean, transparent EIP-1967 educational prototype to demonstrate delegatecall security and storage collisions without external framework overhead (such as OpenZeppelin Contracts Upgradeable).
4. **Invariant Search Depth:**
   Invariant tests are bounded by configured parameters (`runs = 128`, `depth = 32`). While highly effective for state exploration, bounded property-based testing does not constitute formal mathematical proof across infinite state spaces.
5. **Static Analysis Interpretation:**
   Slither findings (`divide-before-multiply`, `reentrancy-events`, `low-level-calls`) are heuristic static detector flags that require contextual verification against the contract's business requirements.

---

## 7. Implementation Status Matrix

| Component | Status | Details |
| :--- | :--- | :--- |
| **Solidity Reference Contracts** | **IMPLEMENTED** | `EconomicVault.sol` (0.8.24) with collateral, borrow, and liquidation logic |
| **Unit Testing Suite** | **IMPLEMENTED** | `EconomicTest.t.sol` (2/2 passing tests) |
| **Gas Profiling** | **IMPLEMENTED** | Forge gas snapshotting and markdown/text table reporting |
| **Static Analysis (Slither)** | **IMPLEMENTED** | Integrated Slither 0.11.6 reporting 3 baseline findings |
| **Proxy Implementation** | **IMPLEMENTED** | `Proxy.sol`, `VaultV1.sol`, `VaultV2.sol`, `VaultV2Unsafe.sol` |
| **Proxy Security Tests** | **IMPLEMENTED** | `ProxyUpgradeTest.t.sol` (8/8 passing tests) |
| **Storage Layout Comparator** | **IMPLEMENTED** | `storage_layout_comparator.py` with matrix diffing and JSON reporting |
| **Stateful Invariant Testing** | **IMPLEMENTED** | `Handler.t.sol` & `EconomicInvariant.t.sol` (5/5 passing invariants) |
| **Adversarial Workload Testing** | **IMPLEMENTED** | `AdversarialWorkloadTest.t.sol` (5/5 passing scenarios) |
| **Symbolic Execution (Mythril)** | **IMPLEMENTED** | `run_mythril.sh` / `run_mythril.py` running bounded analysis as optional stage |
| **Master Security Pipeline** | **IMPLEMENTED** | `run_security_pipeline.py` consolidating all stages into unified JSON |
| **Research Documentation** | **IMPLEMENTED** | `docs/RESEARCH_ARCHITECTURE.md` |
| **Spring Boot 3 Backend** | **NOT IMPLEMENTED** | Application layer (deferred until research engine verification) |
| **React + Vite Frontend** | **NOT IMPLEMENTED** | Application layer (deferred until research engine verification) |
| **MySQL Persistence Layer** | **NOT IMPLEMENTED** | Application layer (deferred until research engine verification) |
