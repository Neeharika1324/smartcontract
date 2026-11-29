#!/usr/bin/env bash
# ==============================================================================
# Mythril Symbolic Analysis Runner for EconomicVault.sol
# Executes bounded concolic execution using local Solc 0.8.24 in WSL Ubuntu.
# Saves actual output to reports/mythril-report.json.
# ==============================================================================

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
REPORTS_DIR="$REPO_ROOT/reports"
REPORT_FILE="$REPORTS_DIR/mythril-report.json"
TARGET_CONTRACT="$REPO_ROOT/contracts/reference/EconomicVault.sol"

mkdir -p "$REPORTS_DIR"

echo "=================================================="
echo " Stage: Mythril Concolic / Symbolic Execution"
echo " Target: $TARGET_CONTRACT"
echo " Report: $REPORT_FILE"
echo "=================================================="

# Check if Mythril virtualenv exists
if [ ! -d "$HOME/mythril-venv" ]; then
    echo "[!] Mythril virtualenv ($HOME/mythril-venv) not found. Skipping optional stage."
    cat <<EOF > "$REPORT_FILE"
{
  "error": "Mythril virtual environment not found at $HOME/mythril-venv",
  "issues": [],
  "success": false,
  "optional": true,
  "status": "SKIPPED"
}
EOF
    exit 0
fi

# Ensure local solcx has solc-v0.8.24 available without needing internet download
mkdir -p "$HOME/.solcx"
if [ ! -f "$HOME/.solcx/solc-v0.8.24" ]; then
    if [ -f "$HOME/.solc-select/artifacts/solc-0.8.24/solc-0.8.24" ]; then
        echo "[*] Linking local Solc 0.8.24 from solc-select to solcx..."
        cp "$HOME/.solc-select/artifacts/solc-0.8.24/solc-0.8.24" "$HOME/.solcx/solc-v0.8.24"
        chmod +x "$HOME/.solcx/solc-v0.8.24"
    fi
fi

# Set path to include local binaries and foundry
export PATH="$HOME/.foundry/bin:$HOME/.local/bin:$PATH"

# Activate Mythril virtual environment
# shellcheck disable=SC1091
source "$HOME/mythril-venv/bin/activate"

echo "[*] Invoking Mythril analyze with bounded depth and execution timeout..."
START_TIME=$(date +%s)

TEMP_RAW="$(mktemp)"

# Run myth analyze with bounded depth (6) and execution timeout (15s)
if myth analyze "$TARGET_CONTRACT" \
    --solv 0.8.24 \
    --execution-timeout 15 \
    --max-depth 6 \
    -o json > "$TEMP_RAW" 2>&1; then

    # Mythril may prefix stderr warnings (e.g. pkg_resources deprecation), extract JSON payload
    JSON_START=$(grep -n '^{' "$TEMP_RAW" | head -n 1 | cut -d: -f1)
    if [ -n "$JSON_START" ]; then
        tail -n +"$JSON_START" "$TEMP_RAW" > "$REPORT_FILE"
        echo "[+] Mythril analysis executed successfully."
    else
        cp "$TEMP_RAW" "$REPORT_FILE"
        echo "[!] Mythril finished but unexpected output format."
    fi
    EXIT_CODE=0
else
    EXIT_CODE=$?
    echo "[!] Mythril command exited with code $EXIT_CODE."
    # If JSON was emitted despite exit code, extract it
    JSON_START=$(grep -n '^{' "$TEMP_RAW" | head -n 1 | cut -d: -f1)
    if [ -n "$JSON_START" ]; then
        tail -n +"$JSON_START" "$TEMP_RAW" > "$REPORT_FILE"
    else
        cat <<EOF > "$REPORT_FILE"
{
  "error": "Mythril execution exited with code $EXIT_CODE",
  "raw_output": $(cat "$TEMP_RAW" | jq -R -s . 2>/dev/null || echo "\"$(head -n 5 "$TEMP_RAW")\""),
  "issues": [],
  "success": false,
  "optional": true
}
EOF
    fi
fi

rm -f "$TEMP_RAW"
END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))

echo "[+] Report saved to: $REPORT_FILE (duration: ${DURATION}s)"
exit "$EXIT_CODE"
