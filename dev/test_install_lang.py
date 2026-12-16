"""E2E test: install.sh --lang writes options.lang into cli.json (TDD, run with unittest)."""
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
GIT_SPEC = "github:jorgeluisrezende/opencode-askchat#main"


class TestInstallLang(unittest.TestCase):
    def _install(self, cfg, *args):
        env = dict(os.environ, XDG_CONFIG_HOME=str(cfg))
        return subprocess.run(
            ["bash", str(REPO / "install.sh"), *args],
            env=env, capture_output=True, text=True, cwd=str(REPO),
        )

    def _plugin_entry(self, cfg):
        data = json.loads((cfg / "opencode" / "cli.json").read_text())
        entries = [
            p for p in data["plugins"]
            if isinstance(p, dict) and "opencode-askchat" in str(p.get("package", ""))
        ]
        self.assertEqual(len(entries), 1, f"expected one askchat entry, got {entries}")
        return entries[0]

    def test_entry_uses_git_spec_for_auto_update(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "config"
            result = self._install(cfg)
            self.assertEqual(result.returncode, 0, result.stderr)
            entry = self._plugin_entry(cfg)
            self.assertEqual(entry["package"], GIT_SPEC)

    def test_lang_flag_sets_option(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "config"
            result = self._install(cfg, "--lang", "pt-BR")
            self.assertEqual(result.returncode, 0, result.stderr)
            entry = self._plugin_entry(cfg)
            self.assertEqual(entry["options"].get("lang"), "pt-BR")

    def test_no_lang_flag_leaves_option_out(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "config"
            result = self._install(cfg)
            self.assertEqual(result.returncode, 0, result.stderr)
            entry = self._plugin_entry(cfg)
            self.assertNotIn("lang", entry["options"])

    def test_reinstall_replaces_lang(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "config"
            self.assertEqual(self._install(cfg, "--lang", "pt-BR").returncode, 0)
            self.assertEqual(self._install(cfg, "--lang", "en").returncode, 0)
            entry = self._plugin_entry(cfg)
            self.assertEqual(entry["options"].get("lang"), "en")


if __name__ == "__main__":
    unittest.main()
