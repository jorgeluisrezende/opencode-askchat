---
description: Dev tool — report OpenCode token usage from local snapshots (requires dev/usage-plugin)
agent: general
subagent: true
---

Run the usage report script and show its output verbatim, without modifying any
files:

    python3 "$HOME/projects/opencode-askchat/dev/usage_report.py" $ARGUMENTS

If it prints "no snapshots", say exactly that and stop. Otherwise present the
table unchanged.
