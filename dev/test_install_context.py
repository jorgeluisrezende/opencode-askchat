"""E2E tests: install.sh merges the context (server) plugin into opencode.jsonc.

The context plugin is a SERVER plugin, so it goes in the `plugins` array of
opencode.json(c) - not cli.json. These tests run the real installer against a
temporary XDG_CONFIG_HOME (unittest, same style as test_install_lang.py).
"""
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
GIT_SPEC = "github:jorgeluisrezende/opencode-askchat#main"
CONTEXT_SPEC = GIT_SPEC + "::path:context-plugin"


class TestInstallContext(unittest.TestCase):
    def _install(self, cfg, *args):
        env = dict(os.environ, XDG_CONFIG_HOME=str(cfg))
        return subprocess.run(
            ["bash", str(REPO / "install.sh"), *args],
            env=env, capture_output=True, text=True, cwd=str(REPO),
        )

    def _config(self, cfg):
        return cfg / "opencode" / "opencode.jsonc"

    def _plugins(self, cfg):
        data = json.loads(self._config(cfg).read_text())
        return data

    def _askchat_entries(self, cfg):
        data = self._plugins(cfg)
        return [
            p for p in data.get("plugins", [])
            if isinstance(p, dict) and str(p.get("package", "")).endswith("context-plugin")
        ]

    def test_install_adds_server_entry(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "config"
            result = self._install(cfg)
            self.assertEqual(result.returncode, 0, result.stderr)
            entries = self._askchat_entries(cfg)
            self.assertEqual(len(entries), 1, f"expected one context entry, got {entries}")
            self.assertEqual(entries[0]["package"], CONTEXT_SPEC)
            self.assertEqual(entries[0]["options"].get("agent"), "ask")

    def test_migrates_local_path_entry_and_old_clone(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "config"
            config = self._config(cfg)
            config.parent.mkdir(parents=True)
            old_clone = cfg / "opencode" / "plugins" / "opencode-askchat"
            (old_clone / "src").mkdir(parents=True)
            (old_clone / "src" / "tui.ts").write_text("// old checkout")
            config.write_text(json.dumps({
                "plugins": [{"package": str(old_clone / "context-plugin")}],
            }, indent=2))
            cli = cfg / "opencode" / "cli.json"
            cli.write_text(json.dumps({
                "plugins": [{"package": str(old_clone), "options": {"mode": "clean"}}],
            }, indent=2))

            result = self._install(cfg)
            self.assertEqual(result.returncode, 0, result.stderr)

            self.assertFalse(old_clone.exists(), "clone antigo deveria ser removido")
            entries = self._askchat_entries(cfg)
            self.assertEqual([e["package"] for e in entries], [CONTEXT_SPEC])
            cli_entries = json.loads(cli.read_text())["plugins"]
            self.assertEqual([e["package"] for e in cli_entries], [GIT_SPEC])

    def test_no_context_flag_skips(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "config"
            result = self._install(cfg, "--no-context")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertFalse(self._config(cfg).exists())

    def test_existing_settings_preserved(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "config"
            config = self._config(cfg)
            config.parent.mkdir(parents=True)
            config.write_text(json.dumps({
                "model": "opencode-go/hy4-flash",
                "plugins": [{"package": "/some/other-plugin"}],
            }, indent=2))
            result = self._install(cfg)
            self.assertEqual(result.returncode, 0, result.stderr)
            data = self._plugins(cfg)
            self.assertEqual(data["model"], "opencode-go/hy4-flash")
            packages = [p.get("package") if isinstance(p, dict) else p for p in data["plugins"]]
            self.assertIn("/some/other-plugin", packages)
            self.assertEqual(len(self._askchat_entries(cfg)), 1)

    def test_reinstall_does_not_duplicate(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "config"
            self.assertEqual(self._install(cfg).returncode, 0)
            self.assertEqual(self._install(cfg, "--agent", "ask").returncode, 0)
            self.assertEqual(len(self._askchat_entries(cfg)), 1)

    def test_jsonc_comments_survive_via_backup(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "config"
            config = self._config(cfg)
            config.parent.mkdir(parents=True)
            config.write_text("""{
  // keep the model setting
  "model": "opencode-go/hy4-flash",
  "plugins": [
    { "package": "/some/other-plugin" }, // trailing comma next
  ],
}
""")
            result = self._install(cfg)
            self.assertEqual(result.returncode, 0, result.stderr)
            data = self._plugins(cfg)
            self.assertEqual(data["model"], "opencode-go/hy4-flash")
            self.assertEqual(len(self._askchat_entries(cfg)), 1)
            self.assertTrue(Path(str(config) + ".bak").exists())

    def test_uninstall_removes_only_our_entry(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "config"
            config = self._config(cfg)
            config.parent.mkdir(parents=True)
            config.write_text(json.dumps({
                "plugins": [{"package": "/some/other-plugin"}],
            }, indent=2))
            self.assertEqual(self._install(cfg).returncode, 0)
            result = self._install(cfg, "--uninstall", "--dir", str(REPO))
            self.assertEqual(result.returncode, 0, result.stderr)
            data = self._plugins(cfg)
            self.assertEqual(data["plugins"], [{"package": "/some/other-plugin"}])


if __name__ == "__main__":
    unittest.main()
