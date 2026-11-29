#!/usr/bin/env python3
"""
Storage Layout Compatibility Verifier for Upgradeable Smart Contracts.
Extracts deterministic storage layouts using `forge inspect <contract> storageLayout --json`
and detects storage slot collisions, offset shifts, and type mutations across contract upgrades.
"""

import json
import os
import subprocess
import sys
from typing import Dict, List, Any, Tuple


def get_forge_storage_layout(contract_name: str, cwd: str = ".") -> Dict[str, Any]:
    """Execute forge inspect to extract the exact deterministic storage layout."""
    cmd = ["forge", "inspect", contract_name, "storageLayout", "--json"]
    env = os.environ.copy()
    home = os.path.expanduser("~")
    foundry_bin = os.path.join(home, ".foundry", "bin")
    local_bin = os.path.join(home, ".local", "bin")
    env["PATH"] = f"{foundry_bin}:{local_bin}:{env.get('PATH', '')}"

    result = subprocess.run(
        cmd,
        cwd=cwd,
        capture_output=True,
        text=True,
        env=env
    )
    if result.returncode != 0:
        raise RuntimeError(f"forge inspect failed for '{contract_name}': {result.stderr.strip()}")

    try:
        return json.loads(result.stdout)
    except json.JSONDecodeError as e:
        raise ValueError(f"Failed to parse storage layout JSON for '{contract_name}': {e}\nRaw output: {result.stdout}")


def compare_storage_layouts(
    v1_name: str,
    v2_name: str,
    v1_layout: Dict[str, Any],
    v2_layout: Dict[str, Any]
) -> Dict[str, Any]:
    """
    Compare two storage layouts and detect any collisions or breaking changes.
    Rules for compatibility:
    1. Every variable in V1 must exist in V2 at the exact same (slot, offset).
    2. The type of each V1 variable must match in V2.
    3. New variables in V2 must not overwrite or interleave into V1 slots.
    """
    v1_storage: List[Dict[str, Any]] = v1_layout.get("storage", [])
    v2_storage: List[Dict[str, Any]] = v2_layout.get("storage", [])
    v1_types: Dict[str, Any] = v1_layout.get("types", {})
    v2_types: Dict[str, Any] = v2_layout.get("types", {})

    v1_slot_map = {(int(item["slot"]), int(item["offset"])): item for item in v1_storage}
    v2_slot_map = {(int(item["slot"]), int(item["offset"])): item for item in v2_storage}

    incompatibilities = []
    matches = []
    additions = []

    # Check that all V1 variables exist unchanged in V2
    for (slot, offset), v1_var in v1_slot_map.items():
        if (slot, offset) not in v2_slot_map:
            incompatibilities.append({
                "severity": "CRITICAL",
                "category": "MISSING_OR_MOVED_VARIABLE",
                "slot": slot,
                "offset": offset,
                "v1_variable": v1_var["label"],
                "v1_type": v1_var["type"],
                "description": f"Variable '{v1_var['label']}' at slot {slot}, offset {offset} is missing or shifted in {v2_name}."
            })
            continue

        v2_var = v2_slot_map[(slot, offset)]

        # Check variable label
        label_match = (v1_var["label"] == v2_var["label"])
        # Check type string
        type_match = (v1_var["type"] == v2_var["type"])

        # Check type properties in types dictionary if available
        v1_type_info = v1_types.get(v1_var["type"], {})
        v2_type_info = v2_types.get(v2_var["type"], {})
        bytes_match = (v1_type_info.get("numberOfBytes") == v2_type_info.get("numberOfBytes"))

        if not type_match or not bytes_match:
            incompatibilities.append({
                "severity": "CRITICAL",
                "category": "TYPE_MUTATION_COLLISION",
                "slot": slot,
                "offset": offset,
                "v1_variable": v1_var["label"],
                "v1_type": v1_var["type"],
                "v2_variable": v2_var["label"],
                "v2_type": v2_var["type"],
                "description": f"Type mismatch at slot {slot}, offset {offset}: '{v1_var['label']}' ({v1_var['type']}) mutated to '{v2_var['label']}' ({v2_var['type']}) in {v2_name}."
            })
        elif not label_match:
            incompatibilities.append({
                "severity": "HIGH",
                "category": "VARIABLE_REORDER_OR_RENAME",
                "slot": slot,
                "offset": offset,
                "v1_variable": v1_var["label"],
                "v2_variable": v2_var["label"],
                "type": v1_var["type"],
                "description": f"Variable at slot {slot}, offset {offset} renamed from '{v1_var['label']}' to '{v2_var['label']}' in {v2_name}."
            })
        else:
            matches.append({
                "slot": slot,
                "offset": offset,
                "label": v1_var["label"],
                "type": v1_var["type"],
                "bytes": v1_type_info.get("numberOfBytes", "unknown")
            })

    # Find newly added variables in V2
    max_v1_slot = max([int(item["slot"]) for item in v1_storage], default=-1)
    for (slot, offset), v2_var in v2_slot_map.items():
        if (slot, offset) not in v1_slot_map:
            # Check if this new variable is safely appended after all V1 slots
            is_appended = slot > max_v1_slot
            v2_type_info = v2_types.get(v2_var["type"], {})
            entry = {
                "slot": slot,
                "offset": offset,
                "label": v2_var["label"],
                "type": v2_var["type"],
                "bytes": v2_type_info.get("numberOfBytes", "unknown"),
                "is_safely_appended": is_appended
            }
            additions.append(entry)
            if not is_appended:
                incompatibilities.append({
                    "severity": "CRITICAL",
                    "category": "UNSAFE_SLOT_INSERTION",
                    "slot": slot,
                    "offset": offset,
                    "v2_variable": v2_var["label"],
                    "v2_type": v2_var["type"],
                    "description": f"New variable '{v2_var['label']}' inserted into existing slot {slot} (below max V1 slot {max_v1_slot})."
                })

    is_compatible = len(incompatibilities) == 0
    status = "COMPATIBLE" if is_compatible else "INCOMPATIBLE"

    return {
        "v1_contract": v1_name,
        "v2_contract": v2_name,
        "status": status,
        "is_compatible": is_compatible,
        "total_v1_variables": len(v1_storage),
        "total_v2_variables": len(v2_storage),
        "preserved_variables": len(matches),
        "added_variables": len(additions),
        "incompatibilities_count": len(incompatibilities),
        "matches": matches,
        "additions": additions,
        "incompatibilities": incompatibilities
    }


def main():
    repo_root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    reports_dir = os.path.join(repo_root, "reports")
    os.makedirs(reports_dir, exist_ok=True)
    output_file = os.path.join(reports_dir, "storage-layout-result.json")

    print(f"[*] Extracting and verifying storage layouts in: {repo_root}")

    # Extract layouts
    v1_layout = get_forge_storage_layout("VaultV1", cwd=repo_root)
    v2_layout = get_forge_storage_layout("VaultV2", cwd=repo_root)
    v2_unsafe_layout = get_forge_storage_layout("VaultV2Unsafe", cwd=repo_root)

    # Comparison 1: Compatible V1 -> V2
    comp_v1_v2 = compare_storage_layouts("VaultV1", "VaultV2", v1_layout, v2_layout)
    print(f"[+] VaultV1 -> VaultV2: {comp_v1_v2['status']} ({comp_v1_v2['incompatibilities_count']} violations)")

    # Comparison 2: Incompatible V1 -> VaultV2Unsafe
    comp_v1_unsafe = compare_storage_layouts("VaultV1", "VaultV2Unsafe", v1_layout, v2_unsafe_layout)
    print(f"[!] VaultV1 -> VaultV2Unsafe: {comp_v1_unsafe['status']} ({comp_v1_unsafe['incompatibilities_count']} violations)")

    combined_report = {
        "title": "Deterministic Storage Layout Compatibility Verification",
        "methodology": "Foundry AST storageLayout extraction and slot-offset matrix diffing",
        "timestamp": os.environ.get("RUN_TIMESTAMP", ""),
        "benchmarks": {
            "compatible_upgrade": comp_v1_v2,
            "incompatible_upgrade": comp_v1_unsafe
        },
        "overall_status": "VERIFIED_DETERMINISTIC"
    }

    with open(output_file, "w", encoding="utf-8") as f:
        json.dump(combined_report, f, indent=2)

    print(f"[+] Storage layout verification results saved to: {output_file}")


if __name__ == "__main__":
    main()
