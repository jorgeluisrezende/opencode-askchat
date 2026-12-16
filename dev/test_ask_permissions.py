"""Regressão: examples/agents/ask.md nunca pode dar ao ask poder de escrever.

Simula a semântica de permissões do OpenCode (regras ordenadas, a última que
casa vence; um padrão terminado em " *" também casa o comando sem argumentos).
Roda com: python3 -m unittest discover -s dev
"""
import fnmatch
import re
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
ASK_MD = REPO / "examples" / "agents" / "ask.md"

# Allowlist de shell esperada: só comandos auditados como leitura pura.
EXPECTED_SHELL_ALLOW = {
    "ls *", "pwd *", "echo *", "which *", "type *", "stat *", "file *",
    "wc *", "head *", "tail *", "cat *", "du *", "df *", "date *",
    "uname *", "whoami *", "grep *", "jq *",
    "opencode --version *", "node --version *", "python3 --version *",
    "bun --version *", "git --version *",
}

# (action, resource, efeito esperado)
CASES = [
    # Shell: nada de escrita, nada de prompt.
    ("shell", "rm -rf /tmp/x", "deny"),
    ("shell", "mv a b", "deny"),
    ("shell", "echo hi > /tmp/x", "deny"),
    ("shell", "cat a >> b", "deny"),
    ("shell", "cat a 2> b", "deny"),
    ("shell", "cat <(rm -rf /tmp/x)", "deny"),
    ("shell", "sudo ls", "deny"),
    ("shell", "git diff --output=/tmp/x", "deny"),
    ("shell", "rg --pre='touch /tmp/x' .", "deny"),
    ("shell", "find . -execdir touch /tmp/x ;", "deny"),
    ("shell", "ls -la", "allow"),
    ("shell", "ls", "allow"),
    ("shell", "cat /etc/hosts", "allow"),
    ("shell", "grep -n foo bar.txt", "allow"),
    # Nativas.
    ("edit", "qualquer.txt", "deny"),
    ("subagent", "general", "deny"),
    ("skill", "brainstorming", "deny"),
    ("webfetch", "https://example.com", "allow"),
    ("websearch", "consulta", "allow"),
    # ai-memory: liberada para leitura, nunca para escrita.
    ("ai-memory_memory_query", "*", "allow"),
    ("ai-memory_memory_read_page", "*", "allow"),
    ("ai-memory_memory_handoff_list", "*", "allow"),
    ("ai-memory_memory_message_list", "*", "allow"),
    ("ai-memory_memory_write_page", "*", "deny"),
    ("ai-memory_memory_write_pages_batch", "*", "deny"),
    ("ai-memory_memory_patch_page", "*", "deny"),
    ("ai-memory_memory_handoff_begin", "*", "deny"),
    ("ai-memory_memory_handoff_accept", "*", "deny"),
    ("ai-memory_memory_message_send", "*", "deny"),
    ("ai-memory_memory_message_pop", "*", "deny"),
    # karakeep: consulta pede aprovação, mutação nunca.
    ("karakeep_get_bookmark", "*", "ask"),
    ("karakeep_search_bookmarks", "*", "ask"),
    ("karakeep_create_bookmark", "*", "deny"),
    ("karakeep_update_bookmark", "*", "deny"),
    ("karakeep_delete_bookmark", "*", "deny"),
    ("karakeep_add_bookmark_to_list", "*", "deny"),
    # gmail: consulta pede aprovação, mutação nunca.
    ("gmail_get_thread", "*", "ask"),
    ("gmail_search_threads", "*", "ask"),
    ("gmail_label_message", "*", "deny"),
    ("gmail_trash_thread", "*", "deny"),
    # Servidores grandes: trava é o ask; heurística bloqueia mutações óbvias.
    ("cloudflare_workers_script_get", "*", "ask"),
    ("cloudflare_workers_script_upload", "*", "deny"),
    ("cloudflare_dns_record_create", "*", "deny"),
    # Ações nativas que contêm "_" não podem ser pegas pelo catch-all MCP.
    ("external_directory", "/tmp/x", "allow"),
    ("generate_image", "*", "ask"),
]


def unquote(value):
    value = value.strip()
    if len(value) >= 2 and value[0] == value[-1] and value[0] in "\"'":
        return value[1:-1]
    return value


def parse_permissions(text):
    frontmatter = text.split("---", 2)[1]
    rules, current = [], None
    for raw in frontmatter.splitlines():
        line = raw.strip()
        match = re.match(r"- action:\s*(.+)$", line)
        if match:
            if current:
                rules.append(current)
            current = {"action": unquote(match.group(1))}
            continue
        if current is None:
            continue
        match = re.match(r"(resource|effect):\s*(.+)$", line)
        if match:
            current[match.group(1)] = unquote(match.group(2))
    if current:
        rules.append(current)
    return rules


def matches(pattern, value):
    if fnmatch.fnmatchcase(value, pattern):
        return True
    # "git status *" também casa "git status" (sem argumentos).
    return pattern.endswith(" *") and value == pattern[:-2]


def decide(rules, action, resource="*"):
    result = None
    for rule in rules:
        if matches(rule["action"], action) and matches(rule["resource"], resource):
            result = rule["effect"]
    return result


class TestAskPermissions(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rules = parse_permissions(ASK_MD.read_text())

    def test_shell_never_asks(self):
        offenders = [r for r in self.rules if r["action"] == "shell" and r["effect"] == "ask"]
        self.assertEqual(offenders, [])

    def test_shell_base_is_deny(self):
        self.assertEqual(decide(self.rules, "shell", "comando desconhecido"), "deny")

    def test_shell_allowlist_is_exact(self):
        actual = {
            r["resource"] for r in self.rules
            if r["action"] == "shell" and r["effect"] == "allow"
        }
        self.assertEqual(
            actual, EXPECTED_SHELL_ALLOW,
            "faltando: %s; sobrando: %s"
            % (sorted(EXPECTED_SHELL_ALLOW - actual), sorted(actual - EXPECTED_SHELL_ALLOW)),
        )

    def test_decision_cases(self):
        for action, resource, expected in CASES:
            with self.subTest(action=action, resource=resource):
                self.assertEqual(decide(self.rules, action, resource), expected)


if __name__ == "__main__":
    unittest.main()
