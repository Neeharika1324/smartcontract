<<<<<<< HEAD
# Smart Contract Security Testing Across the Deployment Lifecycle

A multi-stage, lifecycle-oriented smart contract security verification framework covering pre-deployment unit testing, static AST analysis, upgradeable proxy delegation, deterministic storage-layout compatibility verification, stateful economic invariants, and adversarial transaction-order workloads.

## Research Architecture & Detailed Documentation

Comprehensive documentation of the theoretical framework, research methodology, inputs, processing steps, outputs, and limitations is maintained in:
- **[`docs/RESEARCH_ARCHITECTURE.md`](docs/RESEARCH_ARCHITECTURE.md)**

## Lifecycle Stages Overview

1. **Stage 1: Pre-Deployment Baseline**
   - Unit testing: `contracts/reference/EconomicVault.sol` & `test/unit/EconomicTest.t.sol`
   - Gas profiling: `forge test --gas-report`
   - Static analysis: Slither AST analysis (`reports/slither-report.json`)
2. **Stage 2: Upgrade Proxy & Storage Layout Compatibility**
   - Proxy implementation & delegation: `contracts/proxies/` (`Proxy.sol`, `VaultV1.sol`, `VaultV2.sol`, `VaultV2Unsafe.sol`)
   - Upgrade integration suite: `test/integration/ProxyUpgradeTest.t.sol`
   - Deterministic storage layout diffing: `scripts/storage_layout_comparator.py` (`reports/storage-layout-result.json`)
3. **Stage 3: Stateful Invariants & Adversarial Workloads**
   - Continuous economic invariants: `test/invariant/` (`Handler.t.sol`, `EconomicInvariant.t.sol`)
   - Adversarial transaction-order workloads: `test/integration/AdversarialWorkloadTest.t.sol`
   - Optional bounded symbolic execution: `scripts/run_mythril.sh` (`reports/mythril-report.json`)
4. **Stage 4: Consolidated Findings & Multi-Stage Reporting**
   - Master pipeline orchestrator: `scripts/run_security_pipeline.py`
   - Machine-readable audit report: `reports/security-audit-summary.json`

## Quickstart & Reproducibility Commands

Run all tests and verification stages in the WSL2 Ubuntu environment:

```bash
# Set path
export PATH="$HOME/.foundry/bin:$HOME/.local/bin:$PATH"

# 1. Run all Foundry test suites
forge test -vv

# 2. Run deterministic storage layout comparison
python3 scripts/storage_layout_comparator.py

# 3. Run optional Mythril analysis
./scripts/run_mythril.sh

# 4. Run full consolidated security pipeline
python3 scripts/run_security_pipeline.py
```
=======
# Smart Contract Security Testing 
>>>>>>> 3b37b01e1b0c60ad776a51f72bbdf08868345f37
