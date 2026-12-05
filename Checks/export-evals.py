#!/usr/bin/env python3
"""Export the eval case folders in evals/ to evals/evals.json (skill-creator format).

Each case folder holds prompt.md (optional frontmatter + prompt), case.yaml (expected_outcome block),
optional files/ (inputs) and graders/*.md (one assertion each, after frontmatter). The export is:

  {"skill_name": "ios-quality",
   "evals": [{"id", "name", "prompt", "expected_output", "files", "assertions"}]}

ids are 1-based in case-folder name order; "name" is the case folder. File paths are relative to the
repository root. No YAML library is needed: case.yaml is read with a small block-scalar reader.

Usage:
  python3 -I Checks/export-evals.py           # write evals/evals.json
  python3 -I Checks/export-evals.py --check   # exit 1 if evals/evals.json is missing or stale
"""
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
EVALS = os.path.join(ROOT, "evals")
OUT = os.path.join(EVALS, "evals.json")


def strip_frontmatter(text):
    m = re.match(r"^---\n.*?\n---\n", text, re.S)
    return text[m.end():] if m else text


def block_scalar(yaml_text, key):
    lines = yaml_text.splitlines()
    for i, line in enumerate(lines):
        m = re.match(rf"^{re.escape(key)}:\s*(.*)$", line)
        if not m:
            continue
        head = m.group(1).strip()
        if head and head[0] not in "|>":
            return head.strip("\"'")
        body = []
        for nxt in lines[i + 1:]:
            if nxt.strip() == "":
                body.append("")
                continue
            if not nxt.startswith((" ", "\t")):
                break
            body.append(nxt.strip())
        joiner = " " if head.startswith(">") else "\n"
        return joiner.join(body).strip()
    return None


def build():
    cases = sorted(d for d in os.listdir(EVALS) if os.path.isdir(os.path.join(EVALS, d)) and not d.startswith("."))
    out = []
    for idx, case in enumerate(cases, start=1):
        cdir = os.path.join(EVALS, case)
        with open(os.path.join(cdir, "prompt.md"), encoding="utf-8") as f:
            prompt = strip_frontmatter(f.read()).strip()
        with open(os.path.join(cdir, "case.yaml"), encoding="utf-8") as f:
            case_yaml = f.read()
        expected = block_scalar(case_yaml, "expected_outcome")
        if not expected:
            sys.exit(f"{case}/case.yaml has no expected_outcome")
        expected = " ".join(expected.split())
        files = []
        fdir = os.path.join(cdir, "files")
        if os.path.isdir(fdir):
            for dirpath, _, names in os.walk(fdir):
                for n in names:
                    if n == ".DS_Store":
                        continue
                    files.append(os.path.relpath(os.path.join(dirpath, n), ROOT))
        files.sort()
        gdir = os.path.join(cdir, "graders")
        assertions = []
        for g in sorted(os.listdir(gdir)) if os.path.isdir(gdir) else []:
            if g.endswith(".md"):
                with open(os.path.join(gdir, g), encoding="utf-8") as f:
                    text = " ".join(strip_frontmatter(f.read()).split())
                if text:
                    assertions.append(text)
        if not assertions:
            sys.exit(f"{case} has no grader assertions")
        out.append({
            "id": idx,
            "name": case,
            "prompt": prompt,
            "expected_output": expected,
            "files": files,
            "assertions": assertions,
        })
    return json.dumps({"skill_name": "ios-quality", "evals": out}, indent=2, ensure_ascii=False) + "\n"


def main():
    content = build()
    current = open(OUT, encoding="utf-8").read() if os.path.exists(OUT) else None
    n = len(json.loads(content)["evals"])
    if "--check" in sys.argv[1:]:
        if current != content:
            sys.exit("evals/evals.json is missing or out of date. Run: python3 -I Checks/export-evals.py")
        print(f"evals/evals.json OK: {n} cases in sync")
        return
    if current != content:
        with open(OUT, "w", encoding="utf-8") as f:
            f.write(content)
    print(f"Wrote evals/evals.json ({n} cases)")


if __name__ == "__main__":
    main()
