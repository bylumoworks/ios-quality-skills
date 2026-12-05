#!/bin/sh
# Validates, installs, or packages the standalone Agent Skill bundle (skills/ios-quality),
# and validates the repository's commands, subagent and plugin/marketplace manifests.
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
skill_name="ios-quality"
skill_src="$root/skills/$skill_name"

usage() {
    cat <<'EOF'
Usage:
  ./Checks/install-skill.sh --check-only
  ./Checks/install-skill.sh --target claude [--project <repo-path>] [--with-commands]
  ./Checks/install-skill.sh --target agents [--project <repo-path>]
  ./Checks/install-skill.sh --target dir <destination-parent-dir>
  ./Checks/install-skill.sh --zip <output-zip-path>

Targets:
  claude  Installs into ~/.claude/skills/ios-quality (or <repo>/.claude/skills/ios-quality)
  agents  Installs into ~/.agents/skills/ios-quality (or <repo>/.agents/skills/ios-quality)
          Used by Codex, Gemini CLI (Agent Skills), and GitHub Copilot CLI.
  dir     Installs into <destination-parent-dir>/ios-quality

Options:
  --with-commands  (claude target only) also copies the /ios-* commands into
                   ~/.claude/commands (or <repo>/.claude/commands) and the ios-reviewer
                   subagent into ~/.claude/agents (or <repo>/.claude/agents).
                   Not needed when installing as a Claude Code plugin.
EOF
}

validate_bundle() {
    bundle="$1"
    [ -f "$bundle/SKILL.md" ] || { echo "Missing $bundle/SKILL.md" >&2; exit 1; }
    [ -f "$bundle/agents/openai.yaml" ] || { echo "Missing $bundle/agents/openai.yaml" >&2; exit 1; }
    python3 -I - "$bundle" <<'PY'
import os, re, sys

bundle = os.path.abspath(sys.argv[1])
skill_md = os.path.join(bundle, "SKILL.md")
with open(skill_md, encoding="utf-8") as f:
    text = f.read()

fm = re.match(r"^---\n(.*?)\n---\n", text, re.S)
if not fm:
    sys.exit("SKILL.md is missing YAML frontmatter")
frontmatter = fm.group(1)
if not re.search(r"^name:\s*ios-quality\s*$", frontmatter, re.M):
    sys.exit("SKILL.md frontmatter must declare 'name: ios-quality'")
desc = re.search(r"^description:\s*(.+)$", frontmatter, re.M)
if desc and len(desc.group(1).strip()) > 1024:
    sys.exit("SKILL.md description exceeds 1024 characters")
for ref in re.findall(r"`(references/[A-Za-z0-9_./<>-]+\.md)`", text):
    if "<" in ref:
        continue
    if not os.path.exists(os.path.join(bundle, ref)):
        sys.exit(f"SKILL.md names a missing reference: {ref}")
if not re.search(r"^description:\s*\S+", frontmatter, re.M):
    sys.exit("SKILL.md frontmatter must declare a non-empty 'description'")

# Verify every relative markdown link inside the bundle resolves within the bundle itself.
checked = 0
for dirpath, _, filenames in os.walk(bundle):
    for fn in sorted(filenames):
        if not fn.endswith(".md"):
            continue
        full = os.path.join(dirpath, fn)
        with open(full, encoding="utf-8") as f:
            content = f.read()
        prose = re.sub(r"```.*?```", "", content, flags=re.S)
        prose = re.sub(r"`[^`\n]*`", "", prose)
        for target in re.findall(r"\[[^\]]+\]\(([^)]+)\)", prose):
            if target.startswith(("http://", "https://", "mailto:", "#")):
                continue
            rel = target.split("#", 1)[0]
            if not rel:
                continue
            resolved = os.path.abspath(os.path.join(dirpath, rel))
            if not (resolved == bundle or resolved.startswith(bundle + os.sep)):
                sys.exit(f"Link escapes standalone skill bundle in {full}: {target}")
            if not os.path.exists(resolved):
                sys.exit(f"Broken relative link in {full}: {target}")
            checked += 1

with open(os.path.join(bundle, "agents", "openai.yaml"), encoding="utf-8") as f:
    yaml_text = f.read()
for required in ("display_name:", "short_description:", "default_prompt:"):
    if required not in yaml_text:
        sys.exit(f"agents/openai.yaml missing {required}")

print(f"Skill bundle OK: {bundle} ({checked} internal links verified)")
PY
}

validate_repo() {
    python3 -I "$root/Checks/sync-commands.py" --check
    python3 -I - "$root" <<'PY'
import json, os, re, sys

root = sys.argv[1]
problems = []

def fail(msg):
    problems.append(msg)

def frontmatter(path):
    with open(path, encoding="utf-8") as f:
        text = f.read()
    m = re.match(r"^---\n(.*?)\n---\n", text, re.S)
    return (m.group(1) if m else None), text

# Skill metadata (nested under metadata:, YAML-free read)
fm, _ = frontmatter(os.path.join(root, "skills", "ios-quality", "SKILL.md"))
meta = {}
in_meta = False
for line in (fm or "").splitlines():
    if re.match(r"^metadata:\s*$", line):
        in_meta = True
        continue
    if in_meta:
        m = re.match(r"^\s+([A-Za-z_]+):\s*(.*)$", line)
        if not m:
            break
        meta[m.group(1)] = m.group(2).strip().strip("\"'")
for key in ("version", "last_verified", "os_version", "toolchain"):
    if not meta.get(key):
        fail(f"SKILL.md metadata is missing '{key}'")
version = meta.get("version")
if meta.get("last_verified") and not re.match(r"^\d{4}-\d{2}-\d{2}$", meta["last_verified"]):
    fail("SKILL.md metadata.last_verified must be YYYY-MM-DD")

# Manifests parse, agree on name/version, and point at real paths
manifests = {
    ".claude-plugin/plugin.json": "plugin",
    ".claude-plugin/marketplace.json": "marketplace",
    ".codex-plugin/plugin.json": "plugin",
    ".cursor-plugin/plugin.json": "plugin",
    ".agents/plugins/marketplace.json": "marketplace",
    "skills.sh.json": "paths",
}
def check_path(rel, where):
    if not os.path.exists(os.path.join(root, rel)):
        fail(f"{where} points at a missing path: {rel}")
for rel, kind in manifests.items():
    path = os.path.join(root, rel)
    try:
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
    except FileNotFoundError:
        fail(f"missing manifest {rel}")
        continue
    except json.JSONDecodeError as e:
        fail(f"{rel} is not valid JSON: {e}")
        continue
    if kind == "plugin":
        if data.get("name") != "ios-quality":
            fail(f"{rel}: name must be ios-quality")
        if data.get("version") != version:
            fail(f"{rel}: version {data.get('version')} != SKILL.md metadata version {version}")
        if data.get("license") != "MIT":
            fail(f"{rel}: license must be MIT")
        skills = data.get("skills")
        for s in ([skills] if isinstance(skills, str) else skills or []):
            check_path(s, rel)
        cmds = data.get("commands")
        for c in ([cmds] if isinstance(cmds, str) else cmds or []):
            check_path(c, rel)
    elif kind == "marketplace":
        if data.get("name") != "ios-quality-skills":
            fail(f"{rel}: marketplace name must be ios-quality-skills")
        plugins = data.get("plugins") or []
        if [p.get("name") for p in plugins] != ["ios-quality"]:
            fail(f"{rel}: must list exactly the ios-quality plugin")
        for p in plugins:
            if p.get("version") != version:
                fail(f"{rel}: plugin version {p.get('version')} != {version}")
            src = p.get("source")
            src_path = src if isinstance(src, str) else (src or {}).get("path")
            if src_path:
                check_path(src_path, rel)
    else:
        for s in data.get("paths") or []:
            check_path(s, rel)
        if not data.get("paths"):
            fail(f"{rel}: paths must not be empty")

# Commands: every command must be referenced by name in README and llms.txt
cmd_dir = os.path.join(root, ".claude", "commands")
commands = sorted(f[:-3] for f in os.listdir(cmd_dir) if f.endswith(".md"))
for doc in ("README.md", "llms.txt"):
    try:
        with open(os.path.join(root, doc), encoding="utf-8") as f:
            text = f.read()
    except FileNotFoundError:
        fail(f"missing {doc}")
        continue
    for c in commands:
        if f"/{c}" not in text:
            fail(f"{doc} does not mention the /{c} command")
for c in commands:
    _, body = frontmatter(os.path.join(cmd_dir, c + ".md"))
    for ref in re.findall(r"`((?:references|scripts)/[A-Za-z0-9_./-]+)`", body):
        check_path(os.path.join("skills", "ios-quality", ref), f".claude/commands/{c}.md")

# Subagents: frontmatter with name/description; read-only tool list
agents_dir = os.path.join(root, "agents")
for fn in sorted(os.listdir(agents_dir)) if os.path.isdir(agents_dir) else []:
    if not fn.endswith(".md"):
        continue
    afm, _ = frontmatter(os.path.join(agents_dir, fn))
    if afm is None:
        fail(f"agents/{fn}: missing frontmatter")
        continue
    if not re.search(rf"^name:\s*{re.escape(fn[:-3])}\s*$", afm, re.M):
        fail(f"agents/{fn}: name must match the file name")
    if not re.search(r"^description:\s*\S", afm, re.M):
        fail(f"agents/{fn}: missing description")
    tools = re.search(r"^tools:\s*(.+)$", afm, re.M)
    if not tools:
        fail(f"agents/{fn}: declare a tools list (read-only reviewers must not inherit write tools)")
    elif re.search(r"\b(Write|Edit|MultiEdit|NotebookEdit|Bash)\b", tools.group(1)):
        fail(f"agents/{fn}: read-only subagent must not list write-capable tools")

if problems:
    sys.exit("\n".join(problems))
print(f"Repository OK: {len(manifests)} manifests at version {version}, {len(commands)} commands, subagents read-only")
PY
}

if [ "$#" -lt 1 ]; then
    usage >&2
    exit 2
fi

mode=""
target=""
project=""
custom_dir=""
zip_out=""
with_commands=0

while [ "$#" -gt 0 ]; do
    case "$1" in
        --check-only)
            mode="check"
            shift
            ;;
        --target)
            mode="install"
            [ "$#" -ge 2 ] || { usage >&2; exit 2; }
            target="$2"
            shift 2
            if [ "$target" = "dir" ]; then
                [ "$#" -ge 1 ] || { usage >&2; exit 2; }
                custom_dir="$1"
                shift
            fi
            ;;
        --project)
            [ "$#" -ge 2 ] || { usage >&2; exit 2; }
            project="$2"
            shift 2
            ;;
        --with-commands)
            with_commands=1
            shift
            ;;
        --zip)
            mode="zip"
            [ "$#" -ge 2 ] || { usage >&2; exit 2; }
            zip_out="$2"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown argument: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

validate_bundle "$skill_src"
if [ -d "$root/.claude/commands" ]; then
    validate_repo
fi

if [ "$with_commands" -eq 1 ] && { [ "$mode" != "install" ] || [ "$target" != "claude" ]; }; then
    echo "--with-commands is only supported with --target claude" >&2
    exit 2
fi

case "$mode" in
    check)
        exit 0
        ;;
    install)
        case "$target" in
            claude)
                if [ -n "$project" ]; then
                    dest_parent="$project/.claude/skills"
                else
                    dest_parent="$HOME/.claude/skills"
                fi
                ;;
            agents)
                if [ -n "$project" ]; then
                    dest_parent="$project/.agents/skills"
                else
                    dest_parent="$HOME/.agents/skills"
                fi
                ;;
            dir)
                dest_parent="$custom_dir"
                ;;
            *)
                echo "Unsupported target: $target" >&2
                usage >&2
                exit 2
                ;;
        esac
        mkdir -p "$dest_parent"
        dest="$dest_parent/$skill_name"
        rm -rf "$dest"
        cp -R "$skill_src" "$dest"
        validate_bundle "$dest"
        echo "Installed $skill_name to $dest"
        if [ "$with_commands" -eq 1 ]; then
            claude_root=$(dirname -- "$dest_parent")
            mkdir -p "$claude_root/commands" "$claude_root/agents"
            for cmd in "$root"/.claude/commands/*.md; do
                cp "$cmd" "$claude_root/commands/"
            done
            cp "$root"/agents/*.md "$claude_root/agents/"
            echo "Installed commands to $claude_root/commands and subagent to $claude_root/agents"
        fi
        ;;
    zip)
        out_dir=$(dirname -- "$zip_out")
        mkdir -p "$out_dir"
        abs_out=$(CDPATH= cd -- "$out_dir" && pwd)/$(basename -- "$zip_out")
        rm -f "$abs_out"
        (cd "$root/skills" && zip -qr "$abs_out" "$skill_name")
        echo "Packaged $abs_out"
        ;;
    *)
        usage >&2
        exit 2
        ;;
esac
