"""Tests for usage_report — run with: python3 -m unittest discover -s dev"""
import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))

import usage_report as ur  # noqa: E402

ROWS = [
    {
        "ts": "2026-12-06T10:00:00Z", "sessionID": "s1", "agent": "ask",
        "model": "opencode-go/hy4-flash", "tokens_in": 1000, "tokens_out": 100,
        "reasoning": 0, "cache_read": 500, "cache_write": 200, "cost": 0.001,
    },
    {
        "ts": "2026-12-06T11:00:00Z", "sessionID": "s1", "agent": "ask",
        "model": "opencode-go/hy4-flash", "tokens_in": 2000, "tokens_out": 50,
        "reasoning": 0, "cache_read": 0, "cache_write": 0, "cost": 0.002,
    },
    {
        "ts": "2026-12-06T12:00:00Z", "sessionID": "s2", "agent": "plan",
        "model": "opencode-go/glm-5.3", "tokens_in": 5000, "tokens_out": 900,
        "reasoning": 700, "cache_read": 0, "cache_write": 0, "cost": 0.01,
    },
    {
        "ts": "2026-12-01T09:00:00Z", "sessionID": "s3", "agent": "build",
        "model": "opencode-go/glm-5.3", "tokens_in": 111, "tokens_out": 11,
        "reasoning": 0, "cache_read": 0, "cache_write": 0, "cost": 0.0005,
    },
]


class TestAggregate(unittest.TestCase):
    def test_groups_by_day_agent_model(self):
        groups = ur.aggregate(ROWS)
        by = {(g["date"], g["agent"], g["model"]): g for g in groups}
        ask = by[("2026-12-06", "ask", "opencode-go/hy4-flash")]
        self.assertEqual(ask["tokens_in"], 3000)
        self.assertEqual(ask["tokens_out"], 150)
        self.assertEqual(ask["cache_read"], 500)
        self.assertEqual(ask["cache_write"], 200)
        self.assertEqual(ask["messages"], 2)
        self.assertAlmostEqual(ask["cost"], 0.003)

    def test_days_filter_excludes_old_rows(self):
        groups = ur.aggregate(ROWS, days=5, now="2026-12-07T00:00:00Z")
        dates = {g["date"] for g in groups}
        self.assertNotIn("2026-12-01", dates)
        self.assertIn("2026-12-06", dates)

    def test_non_dict_rows_are_skipped(self):
        groups = ur.aggregate(ROWS + ["junk", None])
        self.assertEqual(len(groups), 3)


class TestLoad(unittest.TestCase):
    def test_load_reads_jsonl_and_skips_malformed_lines(self):
        with tempfile.NamedTemporaryFile("w", suffix=".jsonl", delete=False) as fh:
            for row in ROWS:
                fh.write(json.dumps(row) + "\n")
            fh.write("this line is not json\n")
            path = fh.name
        try:
            rows = ur.load(path)
            self.assertEqual(len(rows), len(ROWS))
        finally:
            Path(path).unlink()

    def test_load_missing_file_returns_empty(self):
        self.assertEqual(ur.load("/nonexistent/usage.jsonl"), [])


class TestFormat(unittest.TestCase):
    def test_render_contains_groups_and_totals(self):
        groups = ur.aggregate(ROWS, now="2026-12-07T00:00:00Z")
        text = ur.render(groups)
        self.assertIn("2026-12-06", text)
        self.assertIn("ask", text)
        self.assertIn("TOTAL", text)


if __name__ == "__main__":
    unittest.main()
