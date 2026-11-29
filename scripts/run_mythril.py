#!/usr/bin/env python3
"""
Mythril Symbolic Execution Runner for EconomicVault.sol.
Executes bounded symbolic analysis and saves structured results to reports/mythril-report.json.
"""

import json
import os
import shutil
import subprocess
import sys
import time
from typing import Dict, Any


def ensure_solc_binary() -> None:
    home = os.path.expanduser("~")
    solcx_dir = os.path.join(home, ".solcx")
    target_solc = os.path.join(solcx_dir, "solc-v0.8.24")

    if not os.path.isfile(target_solc):
        source_solc = os.path.join(home, ".solc-select", "artifacts", "solc-0.8.24", "solc-0.8.24")
        if os.path.isfile(source_solc):
            os.makedirs(solcx_dir, exist_ok=True)
            shutil.copy2(source_solc, target_solc)
            os.chmod(target_solc, 0o755)


def run_mythril_analysis() -> Dict[str, Any]:
    home = os.path.expanduser("~")
    repo_root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    reports_dir = os.path.join(repo_root, "reports")
    os.makedirs(reports_dir, exist_ok=True)
    report_file = os.path.join(reports_dir, "mythril-report.json")
    target_contract = os.path.join(repo_root, "contracts", "reference", "EconomicVault.sol")

    myth_bin = os.path.join(home, "mythril-venv", "bin", "myth")
    if not os.path.isfile(myth_bin):
        data = {
            "status": "SKIPPED",
            "optional": True,
            "error": f"Mythril binary not found at {myth_bin}",
            "issues": [],
            "success": False
        }
        with open(report_file, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=2)
        return data

    ensure_solc_binary()

    cmd = [
        myth_bin,
        "analyze",
        target_contract,
        "--solv", "0.8.24",
        "--execution-timeout", "15",
        "--max-depth", "6",
        "-o", "json"
    ]

    env = os.environ.copy()
    env["PATH"] = f"{os.path.join(home, '.foundry', 'bin')}:{os.path.join(home, '.local', 'bin')}:{env.get('PATH', '')}"

    start_time = time.time()
    try:
        proc = subprocess.run(
            cmd,
            cwd=repo_root,
            capture_output=True,
            text=True,
            timeout=35,
            env=env
        )
        duration = round(time.time() - start_time, 2)
        combined_output = proc.stdout + "\n" + proc.stderr

        # Find JSON substring in output
        json_start = combined_output.find("{")
        json_data = None
        if json_start != -1:
            try:
                json_data = json.loads(combined_output[json_start:])
            except json.JSONDecodeError:
                pass

        if json_data is not None:
            data = {
                "status": "PASS" if json_data.get("success", True) else "WARNING",
                "optional": True,
                "duration_seconds": duration,
                "issues": json_data.get("issues", []),
                "error": json_data.get("error"),
                "success": json_data.get("success", True)
            }
        else:
            data = {
                "status": "WARNING",
                "optional": True,
                "duration_seconds": duration,
                "error": f"Exit code {proc.returncode}. Output: {proc.stderr[:300]}",
                "issues": [],
                "success": False
            }

    except subprocess.TimeoutExpired:
        duration = round(time.time() - start_time, 2)
        data = {
            "status": "WARNING",
            "optional": True,
            "duration_seconds": duration,
            "error": "Mythril execution timed out after 35 seconds",
            "issues": [],
            "success": False
        }
    except Exception as e:
        duration = round(time.time() - start_time, 2)
        data = {
            "status": "WARNING",
            "optional": True,
            "duration_seconds": duration,
            "error": str(e),
            "issues": [],
            "success": False
        }

    with open(report_file, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)

    return data


if __name__ == "__main__":
    result = run_mythril_analysis()
    print(json.dumps(result, indent=2))
    sys.exit(0 if result.get("success", False) else 1)
