#!/usr/bin/env python3
"""Generate commands/*.toml (Gemini CLI and other TOML-command clients) from .claude/commands/*.md.

The Markdown files are the source of truth. Each TOML twin carries the same description and the same
prompt body, with Claude Code's $ARGUMENTS placeholder rewritten to {{args}}.

Usage:
  python3 -I Checks/sync-commands.py           # rewrite commands/*.toml
  python3 -I Checks/sync-commands.py --check   # exit 1 if any twin is missing, stale or orphaned
"""
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
MD_DIR = os.path.join(ROOT, ".claude", "commands")
TOML_DIR = os.path.join(ROOT, "commands")


def parse_command(path):
    with open(path, encoding="utf-8") as f:
        text = f.read()
    m = re.match(r"^---\n(.*?)\n---\n(.*)$", text, re.S)
    if not m:
        sys.exit(f"{path}: missing frontmatter")
    fm, body = m.group(1), m.group(2)
    fields = {}
    for line in fm.splitlines():
        km = re.match(r"^([A-Za-z0-9_-]+):\s*(.*)$", line)
        if km:
            fields[km.group(1)] = km.group(2).strip()
    desc = fields.get("description", "")
    if not desc:
        sys.exit(f"{path}: frontmatter needs a non-empty description")
    if re.search(r":\s", desc) or desc.startswith(("'", '"', "[", "{", "&", "*", "!", "|", ">", "%", "@", "`")):
        sys.exit(f"{path}: keep description a plain YAML scalar (no ': ' and no leading indicator character)")
    if fields.get("disable-model-invocation") != "true":
        sys.exit(f"{path}: commands must set 'disable-model-invocation: true'")
    if "ios-quality skill" not in body:
        sys.exit(f"{path}: command body must invoke the ios-quality skill")
    if "$ARGUMENTS" not in body:
        sys.exit(f"{path}: command body must pass $ARGUMENTS through")
    return desc, body.strip("\n")


def toml_basic(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def render(desc, body):
    prompt = body.replace("$ARGUMENTS", "{{args}}")
    if "\\" in prompt or '"""' in prompt:
        if "'''" in prompt:
            sys.exit("prompt contains both backslashes and ''' — cannot render as TOML literal")
        block = "'''\n" + prompt + "\n'''"
    else:
        block = '"""\n' + prompt + '\n"""'
    return f"description = {toml_basic(desc)}\n\nprompt = {block}\n"


def main():
    check = "--check" in sys.argv[1:]
    md_files = sorted(f for f in os.listdir(MD_DIR) if f.endswith(".md"))
    if not md_files:
        sys.exit(f"No commands in {MD_DIR}")
    expected = {}
    for fn in md_files:
        desc, body = parse_command(os.path.join(MD_DIR, fn))
        expected[fn[:-3] + ".toml"] = render(desc, body)
    os.makedirs(TOML_DIR, exist_ok=True)
    existing = sorted(f for f in os.listdir(TOML_DIR) if f.endswith(".toml"))
    problems = []
    for fn in existing:
        if fn not in expected:
            problems.append(f"orphaned TOML command without a Markdown twin: commands/{fn}")
    for fn, content in expected.items():
        path = os.path.join(TOML_DIR, fn)
        current = open(path, encoding="utf-8").read() if os.path.exists(path) else None
        if current == content:
            continue
        if check:
            problems.append(f"commands/{fn} is {'missing' if current is None else 'out of date'}")
        else:
            with open(path, "w", encoding="utf-8") as f:
                f.write(content)
            print(f"wrote commands/{fn}")
    if problems:
        for p in problems:
            print(p, file=sys.stderr)
        if check:
            print("Run: python3 -I Checks/sync-commands.py", file=sys.stderr)
        sys.exit(1)
    print(f"Commands OK: {len(expected)} Markdown/TOML twins in sync")


if __name__ == "__main__":
    main()
