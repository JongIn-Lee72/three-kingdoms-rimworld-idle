#!/usr/bin/env bash
# File: scripts/setup_linux_server.sh
# One-command idempotent setup for Linux x86_64 servers (Remote-SSH + Headless Godot 4.4.1 + Verification Harness)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

echo "============================================================"
echo "[1/5] Checking host environment ($(uname -s) $(uname -m))"
echo "============================================================"
if [[ "$(uname -s)" != "Linux" ]]; then
    echo "ERROR: This script is intended for Linux servers." >&2
    exit 1
fi
if [[ "$(uname -m)" != "x86_64" ]]; then
    echo "WARNING: scripts/setup_godot.sh downloads Linux x86_64 Godot binary. Detected: $(uname -m)" >&2
fi

echo ""
echo "[2/5] Installing base packages (git, curl, unzip, python3, sqlite3, tmux)"
if command -v apt-get >/dev/null 2>&1; then
    MISSING_PKGS=()
    for cmd_pkg in "git:git" "curl:curl" "unzip:unzip" "python3:python3" "sqlite3:sqlite3" "tmux:tmux"; do
        cmd="${cmd_pkg%%:*}"
        pkg="${cmd_pkg##*:}"
        if ! command -v "${cmd}" >/dev/null 2>&1; then
            MISSING_PKGS+=("${pkg}")
        fi
    done
    if [[ ${#MISSING_PKGS[@]} -gt 0 ]]; then
        echo "[setup] Installing missing apt packages: ${MISSING_PKGS[*]}"
        if [[ "$(id -u)" -eq 0 ]]; then
            apt-get update -qq && apt-get install -y -qq "${MISSING_PKGS[@]}"
        elif command -v sudo >/dev/null 2>&1; then
            sudo apt-get update -qq && sudo apt-get install -y -qq "${MISSING_PKGS[@]}"
        else
            echo "WARNING: Need root/sudo to install: ${MISSING_PKGS[*]}" >&2
        fi
    else
        echo "[setup] All base packages already installed."
    fi
else
    echo "[setup] Non-apt Linux detected; assuming git/curl/unzip/python3 are installed."
fi

echo ""
echo "[3/5] Installing Godot 4.4.1-stable into ~/.local/bin/godot"
bash "${REPO_ROOT}/scripts/setup_godot.sh"
export PATH="${HOME}/.local/bin:${PATH}"

for rc_file in "${HOME}/.bashrc" "${HOME}/.profile"; do
    if [[ -f "${rc_file}" ]] && ! grep -q 'HOME/.local/bin' "${rc_file}"; then
        printf '\n# Added by three-kingdoms-rimworld-idle setup\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "${rc_file}"
        echo "[setup] Added ~/.local/bin to ${rc_file}"
    fi
done

echo ""
echo "[4/5] Ensuring gdlint (gdtoolkit) is available (optional, best-effort)"
if ! command -v gdlint >/dev/null 2>&1; then
    if command -v pipx >/dev/null 2>&1; then
        pipx install gdtoolkit || true
    elif command -v python3 >/dev/null 2>&1 && python3 -m pip --version >/dev/null 2>&1; then
        python3 -m pip install --user gdtoolkit 2>/dev/null \
            || python3 -m pip install --user --break-system-packages gdtoolkit 2>/dev/null \
            || echo "[setup] Skipping gdtoolkit auto-install (install manually via pipx/venv if needed)."
    else
        echo "[setup] pip not found; skipping gdtoolkit (Godot headless checks will still run)."
    fi
else
    echo "[setup] gdlint already installed: $(command -v gdlint)"
fi

echo ""
echo "[5/5] Running verification harness (syntax, strict data, unit tests)"
bash "${REPO_ROOT}/scripts/harness/check_syntax.sh"
"${HOME}/.local/bin/godot" --headless --path "${REPO_ROOT}" -s res://tools/harness/validate_data.gd -- --strict --require-all
bash "${REPO_ROOT}/scripts/harness/run_tests.sh"

echo ""
echo "============================================================"
echo "READY! Linux server environment verified."
echo "Next: Open '${REPO_ROOT}' via Antigravity IDE Remote-SSH."
echo "Optional 24/7 server: see scripts/tk3k-server.service.example"
echo "============================================================"
