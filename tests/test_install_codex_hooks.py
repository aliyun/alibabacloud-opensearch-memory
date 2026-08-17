from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parents[1]
INSTALLER = REPO_ROOT / "scripts" / "install_codex_hooks.py"


class InstallCodexHooksTest(unittest.TestCase):
    def run_installer(self, home: Path, *args: str) -> subprocess.CompletedProcess[str]:
        env = os.environ.copy()
        env["HOME"] = str(home)
        return subprocess.run(
            [sys.executable, str(INSTALLER), *args],
            env=env,
            check=True,
            capture_output=True,
            text=True,
        )

    def test_plain_clone_install_is_idempotent_and_uninstall_removes_owned_hooks(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            home = Path(temp_dir)
            codex_dir = home / ".codex"
            codex_dir.mkdir()
            hooks_file = codex_dir / "hooks.json"
            custom_entry = {
                "matcher": "custom",
                "hooks": [{"type": "command", "command": "/tmp/custom-session-start.sh"}],
            }
            legacy_entry = {
                "hooks": [
                    {
                        "type": "command",
                        "command": "/tmp/agentic-memory-plugin/scripts/on_stop_codex.sh",
                    }
                ]
            }
            hooks_file.write_text(
                json.dumps(
                    {
                        "hooks": {
                            "SessionStart": [custom_entry],
                            "Stop": [legacy_entry],
                        }
                    }
                )
            )

            self.run_installer(home)
            self.run_installer(home)

            installed = json.loads(hooks_file.read_text())
            self.assertEqual(len(installed["hooks"]["SessionStart"]), 2)
            self.assertEqual(len(installed["hooks"]["UserPromptSubmit"]), 1)
            self.assertEqual(len(installed["hooks"]["Stop"]), 1)
            self.assertEqual(installed["hooks"]["SessionStart"][0], custom_entry)

            self.run_installer(home, "--uninstall")

            uninstalled = json.loads(hooks_file.read_text())
            self.assertEqual(uninstalled, {"hooks": {"SessionStart": [custom_entry]}})


if __name__ == "__main__":
    unittest.main()
