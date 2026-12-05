#!/usr/bin/env python3
"""Deterministic routing check for the skill and its commands (no network, no model).

Builds a TF-IDF index over the descriptions of our entry points (skills/ios-quality/SKILL.md and
.claude/commands/*.md) plus the paraphrased neighbor descriptions in evals/triggers.json, then checks:

  1. Routing: for every prompt in evals/triggers.json, the expected entry point ranks first.
     - A prompt expecting the skill competes against the skill and all neighbors.
     - A prompt expecting a command competes against all commands and all neighbors
       (the skill is the umbrella every command invokes, so it is not a competitor there).
     - A prompt expecting a neighbor competes against everything; ours must not outrank it.
  2. Collisions: no two of our commands have description similarity above collision_threshold.

This is a cheap lint for description wording, not a model of how any agent actually routes.

Usage: python3 -I Checks/trigger-check.py [--verbose]
"""
import json
import math
import os
import re
import sys
from collections import Counter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
STOP = set("""
a an and are as at be but by can do does for from give how i if in into is it its just me my not of on or our
so than that the their them then this to up us we what when where which who why will with without you your
it's don't what's we're each every any all also use using via only other one same some such these those
""".split())


def stem(w):
    for suf in ("ings", "ing", "ies", "ed", "es", "s"):
        if len(w) > len(suf) + 3 and w.endswith(suf):
            return w[: -len(suf)] + ("y" if suf == "ies" else "")
    return w


def tokens(text):
    words = re.findall(r"[a-z0-9]+", text.lower().replace("'", ""))
    return [stem(w) for w in words if w not in STOP and len(w) > 1]


def frontmatter_description(path):
    with open(path, encoding="utf-8") as f:
        text = f.read()
    m = re.match(r"^---\n(.*?)\n---\n", text, re.S)
    if not m:
        sys.exit(f"{path}: missing frontmatter")
    d = re.search(r"^description:\s*(.+)$", m.group(1), re.M)
    if not d:
        sys.exit(f"{path}: missing description")
    return d.group(1).strip()


def main():
    verbose = "--verbose" in sys.argv[1:]
    with open(os.path.join(ROOT, "evals", "triggers.json"), encoding="utf-8") as f:
        cfg = json.load(f)

    ours = {"ios-quality": frontmatter_description(os.path.join(ROOT, "skills", "ios-quality", "SKILL.md"))}
    cmd_dir = os.path.join(ROOT, ".claude", "commands")
    commands = sorted(fn[:-3] for fn in os.listdir(cmd_dir) if fn.endswith(".md"))
    for name in commands:
        ours[name] = frontmatter_description(os.path.join(cmd_dir, name + ".md"))
    neighbors = dict(cfg["distractors"])
    docs = {**ours, **neighbors}

    toks = {k: tokens(v) for k, v in docs.items()}
    n = len(docs)
    df = Counter(t for ts in toks.values() for t in set(ts))
    idf = {t: math.log((n + 1) / (c + 1)) + 1 for t, c in df.items()}

    def vec(ts):
        tf = Counter(t for t in ts if t in idf)
        v = {t: (1 + math.log(c)) * idf[t] for t, c in tf.items()}
        norm = math.sqrt(sum(x * x for x in v.values())) or 1.0
        return {t: x / norm for t, x in v.items()}

    def cos(a, b):
        return sum(x * b.get(t, 0.0) for t, x in a.items())

    dvec = {k: vec(ts) for k, ts in toks.items()}
    failures = []

    # 1. Routing
    per_entry = Counter()
    passed = Counter()
    for item in cfg["prompts"]:
        expect, prompt = item["expect"], item["prompt"]
        if expect not in docs:
            failures.append(f"unknown expected entry '{expect}' for prompt: {prompt}")
            continue
        if expect == "ios-quality":
            pool = ["ios-quality", *neighbors]
        elif expect in commands:
            pool = [*commands, *neighbors]
        else:
            pool = list(docs)
        pv = vec(tokens(prompt))
        ranked = sorted(pool, key=lambda k: (-cos(pv, dvec[k]), k))
        scores = {k: cos(pv, dvec[k]) for k in pool}
        top, runner = ranked[0], ranked[1]
        per_entry[expect] += 1
        ok = top == expect and scores[top] > 0
        if ok:
            passed[expect] += 1
        else:
            failures.append(
                f"routing: expected {expect} ({scores[expect]:.3f}) but {top} ({scores[top]:.3f}) ranked first: {prompt}"
            )
        if verbose or not ok:
            print(f"  {'ok  ' if ok else 'FAIL'} {expect:<24} top={top:<24} margin={scores[top] - scores[runner if top == expect else expect]:+.3f}  {prompt}")

    # 2. Collisions between our commands (and report the nearest neighbor of each entry point)
    threshold = float(cfg.get("collision_threshold", 0.35))
    worst = []
    for i, a in enumerate(commands):
        for b in commands[i + 1:]:
            s = cos(dvec[a], dvec[b])
            worst.append((s, a, b))
            if s > threshold:
                failures.append(f"collision: {a} and {b} descriptions are {s:.3f} similar (> {threshold})")
    worst.sort(reverse=True)

    print("Routing by entry point:")
    for k in [*ours, *neighbors]:
        if per_entry[k]:
            print(f"  {k:<24} {passed[k]}/{per_entry[k]}")
    if worst:
        s, a, b = worst[0]
        print(f"Closest pair of commands: {a} / {b} = {s:.3f} (threshold {threshold})")
    for k in ours:
        near = max(neighbors, key=lambda nb: cos(dvec[k], dvec[nb]))
        print(f"  nearest neighbor of {k:<22} {near} ({cos(dvec[k], dvec[near]):.3f})")

    total = sum(per_entry.values())
    ok_total = sum(passed.values())
    if failures:
        print("\n".join(failures), file=sys.stderr)
        sys.exit(f"Trigger check FAILED: {ok_total}/{total} prompts routed, {len(failures)} problem(s)")
    print(f"Trigger check OK: {ok_total}/{total} prompts routed, no command collisions")


if __name__ == "__main__":
    main()
