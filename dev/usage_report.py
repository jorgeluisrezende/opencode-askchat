#!/usr/bin/env python3
"""Aggregate OpenCode usage snapshots (JSONL) by day/agent/model.

Snapshots are written by the dev usage plugin (dev/usage-plugin), one JSON
object per assistant message:
  {ts, messageID, sessionID, agent, model, tokens_in, tokens_out,
   reasoning, cache_read, cache_write, cost}

Usage:
  python3 usage_report.py [--file PATH] [--days N]
"""
import argparse
import json
import os
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

NUM_FIELDS = ("tokens_in", "tokens_out", "reasoning", "cache_read", "cache_write", "cost")


def default_file():
    xdg = os.environ.get("XDG_DATA_HOME") or str(Path.home() / ".local/share")
    return str(Path(xdg) / "opencode" / "usage" / "snapshots.jsonl")


def load(path):
    """Read a JSONL file; skip blank or malformed lines. Missing file -> []."""
    file = Path(path).expanduser()
    if not file.exists():
        return []
    rows = []
    for line in file.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line:
            continue
        try:
            rows.append(json.loads(line))
        except ValueError:
            continue
    return rows


def _parse_ts(value):
    if not isinstance(value, str) or not value.strip():
        return None
    text = value.strip().replace("Z", "+00:00")
    try:
        parsed = datetime.fromisoformat(text)
    except ValueError:
        return None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=timezone.utc)
    return parsed


def aggregate(rows, days=None, now=None):
    """Group rows by (date, agent, model), summing numeric fields.

    `days` keeps only rows within that many days of `now` (default: now).
    Non-dict rows and rows without a parseable `ts` are skipped.
    """
    now_dt = _parse_ts(now) if now else datetime.now(timezone.utc)
    cutoff = (now_dt - timedelta(days=days)) if days else None
    groups = {}
    for row in rows:
        if not isinstance(row, dict):
            continue
        ts = _parse_ts(row.get("ts"))
        if ts is None:
            continue
        if cutoff is not None and ts < cutoff:
            continue
        date = ts.date().isoformat()
        key = (date, str(row.get("agent", "?")), str(row.get("model", "?")))
        group = groups.setdefault(
            key,
            {
                "date": date,
                "agent": key[1],
                "model": key[2],
                "messages": 0,
                **{field: 0 for field in NUM_FIELDS},
            },
        )
        group["messages"] += 1
        for field in NUM_FIELDS:
            value = row.get(field)
            if isinstance(value, (int, float)):
                group[field] += value
    return sorted(
        groups.values(),
        key=lambda g: (g["date"], -(g["tokens_in"] + g["tokens_out"] + g["reasoning"])),
    )


def _fmt(value):
    return f"{value:,.0f}"


def render(groups):
    """Render groups (and a TOTAL row) as a fixed-width text table."""
    header = (
        f"{'date':<11} {'agent':<10} {'model':<26} "
        f"{'in':>10} {'out':>9} {'reason':>9} {'cache_r':>11} {'cache_w':>11} {'cost':>9} {'msgs':>5}"
    )
    lines = [header, "-" * len(header)]
    totals = {"messages": 0, **{field: 0 for field in NUM_FIELDS}}
    for group in groups:
        lines.append(
            f"{group['date']:<11} {group['agent']:<10.10} {group['model']:<26.26} "
            f"{_fmt(group['tokens_in']):>10} {_fmt(group['tokens_out']):>9} "
            f"{_fmt(group['reasoning']):>9} {_fmt(group['cache_read']):>11} "
            f"{_fmt(group['cache_write']):>11} {group['cost']:>9.4f} {group['messages']:>5}"
        )
        totals["messages"] += group["messages"]
        for field in NUM_FIELDS:
            totals[field] += group[field]
    lines.append("-" * len(header))
    lines.append(
        f"{'TOTAL':<48} {_fmt(totals['tokens_in']):>10} {_fmt(totals['tokens_out']):>9} "
        f"{_fmt(totals['reasoning']):>9} {_fmt(totals['cache_read']):>11} "
        f"{_fmt(totals['cache_write']):>11} {totals['cost']:>9.4f} {totals['messages']:>5}"
    )
    return "\n".join(lines)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--file", default=default_file(), help="snapshots JSONL path")
    parser.add_argument("--days", type=int, default=None, help="only the last N days")
    args = parser.parse_args(argv)
    rows = load(args.file)
    groups = aggregate(rows, days=args.days)
    if not groups:
        print(f"no snapshots in {args.file} (run OpenCode with the dev usage plugin enabled)")
        return 0
    print(render(groups))
    return 0


if __name__ == "__main__":
    sys.exit(main())
