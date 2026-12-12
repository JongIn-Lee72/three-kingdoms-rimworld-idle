#!/usr/bin/env python3
"""Antigravity PostToolUse hook: runs gdlint + Godot --check-only on edited .gd files."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path


def emit(payload: dict) -> None:
    sys.stdout.write(json.dumps(payload, ensure_ascii=False))
    sys.stdout.flush()


def find_project_root(file_path: Path) -> Path | None:
    for parent in [file_path.parent, *file_path.parents]:
        if (parent / "project.godot").is_file():
            return parent
    return None


def main() -> None:
    try:
        raw = sys.stdin.read()
        event = json.loads(raw) if raw.strip() else {}
    except Exception:
        emit({})
        return

    tool_call = event.get("toolCall") or {}
    args = tool_call.get("args") or {}
    target = args.get("TargetFile") or args.get("targetFile") or ""
    if not target or not target.endswith(".gd"):
        emit({})
        return

    file_path = Path(target)
    if not file_path.is_file():
        emit({})
        return

    project_root = find_project_root(file_path)
    if project_root is None:
        emit({})
        return

    issues: list[str] = []

    # 1. Fast standalone gdlint check
    gdlint_bin = shutil.which("gdlint")
    if gdlint_bin:
        try:
            res = subprocess.run(
                [gdlint_bin, str(file_path)],
                cwd=str(project_root),
                capture_output=True,
                text=True,
                timeout=8,
            )
            if res.returncode != 0:
                msg = (res.stdout + "\n" + res.stderr).strip()
                if msg:
                    issues.append(f"[gdlint]\n{msg[:1200]}")
        except Exception:
            pass

    # 2. Godot strict static parse/type check
    env = os.environ.copy()
    local_bin = str(Path.home() / ".local" / "bin")
    env["PATH"] = f"{local_bin}:{env.get('PATH', '')}"
    godot_bin = shutil.which("godot", path=env["PATH"])
    if godot_bin:
        try:
            rel = file_path.resolve().relative_to(project_root.resolve()).as_posix()
            res = subprocess.run(
                [
                    godot_bin,
                    "--headless",
                    "--path",
                    str(project_root),
                    "--check-only",
                    "-s",
                    f"res://{rel}",
                ],
                cwd=str(project_root),
                env=env,
                capture_output=True,
                text=True,
                timeout=12,
            )
            combined = (res.stdout + "\n" + res.stderr).strip()
            has_err = res.returncode != 0 or any(
                tok in combined
                for tok in ("SCRIPT ERROR:", "Parse Error:", "USER ERROR:")
            )
            if has_err and combined:
                issues.append(f"[godot --check-only]\n{combined[:1200]}")
        except Exception:
            pass

    if issues:
        emit(
            {
                "overwriteResult": (
                    f"Saved {file_path.name}, but automated Godot/gdlint checks found issues:\n\n"
                    + "\n\n".join(issues)
                )
            }
        )
    else:
        emit({})


if __name__ == "__main__":
    main()
