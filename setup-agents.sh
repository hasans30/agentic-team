#!/usr/bin/env bash
# Standalone team setup, with original embedded role instructions.
# Requires existing Hermes CLI and Python 3 with PyYAML. Run as Hermes user.
set -euo pipefail
umask 077
HERMES_HOME="${HERMES_HOME:-$HOME/.hermes}"
export HERMES_HOME
OWNER="${TEAM_OWNER:-the owner}"
HERMES="$(command -v hermes || true)"
[[ -n "$HERMES" ]] || { echo 'Hermes CLI not found' >&2; exit 1; }
[[ -d "$HERMES_HOME" ]] || { echo 'Hermes home missing' >&2; exit 1; }
PY=''
for p in python3 /opt/hermes/.venv/bin/python "$HERMES_HOME/hermes-agent/venv/bin/python"; do
  if "$p" -c 'import yaml' 2>/dev/null; then PY="$p"; break; fi
done
[[ -n "$PY" ]] || { echo 'Python with PyYAML required; no changes made' >&2; exit 1; }
if [[ "${TEAM_AUTO_CONFIRM:-0}" != 1 ]]; then
  echo "Will configure default (Chanakya) + kalam, tagore, kurien, narayana in $HERMES_HOME."
  read -r -p 'Continue? [y/N] ' answer
  [[ "$answer" == [yY] ]] || exit 0
fi
roles=(kalam tagore kurien narayana)
STAMP="$(date +%Y%m%d_%H%M%S)_$$"
for role in "${roles[@]}"; do
  case "$role" in
    kalam) desc='Research specialist: trends, sources, competitors and market intelligence; cite evidence.' ;;
    tagore) desc='Content writer: blogs, SEO, newsletters and social copy; clear and authentic.' ;;
    kurien) desc='Marketing strategist: growth, campaigns, monetization and social calendars.' ;;
    narayana) desc='Software engineer: code, APIs, debugging and automation; validate changes.' ;;
  esac
  dir="$HERMES_HOME/profiles/$role"
  if [[ ! -d "$dir" ]]; then
    "$HERMES" profile create "$role" --clone --description "$desc"
  else
    echo "Reusing $role; existing files preserved with managed instructions added if missing."
  fi
  [[ -d "$dir" ]] || { echo "Missing profile directory: $dir" >&2; exit 1; }
  "$PY" - "$dir" "$role" "$desc" "$OWNER" "$STAMP" <<'PY'
import sys, pathlib, shutil, yaml, re
p=pathlib.Path(sys.argv[1]); role,desc,owner,stamp=sys.argv[2:]
def backup(f): shutil.copy2(f, f.with_name(f.name+'.bak.'+stamp))
def seed(f,s):
    if not f.exists() or not f.read_text().strip(): f.write_text(s)
def append(f,tag,s):
    old=f.read_text() if f.exists() else ''
    if tag not in old:
        if f.exists(): backup(f)
        f.write_text(old+'\n\n<!-- '+tag+' -->\n'+s+'\n')
# Clones may inherit the main identity. Preserve it but add a clear role override.
append(p/'SOUL.md','standalone-team-role',f'# {role.title()}\nYour team alias is {role.title()}. You are an AI agent, not the real person who inspired your name. {desc}\nThis role takes precedence over inherited generic persona instructions.')
m=p/'memories'; m.mkdir(exist_ok=True)
append(m/'MEMORY.md','standalone-team-memory',f'''Team: default (Chanakya), kalam (research), tagore (writing), kurien (marketing), narayana (engineering).
You are {role}. Work within your specialty. Ask Chanakya for missing requirements.
For each assignment return task ID, status, findings or deliverables, evidence, and blockers.
Never claim success without verification. Do not make external changes or publish without approval.
''')
seed(m/'USER.md',f'# Owner\nWork for {owner}. Ask for preferences rather than inventing them.\n')
# Prevent cloned specialists from using the main Telegram bot.
f=p/'.env'
if f.exists():
    old=f.read_text(); new=re.sub(r'(?m)^\s*(?:export\s+)?TELEGRAM_BOT_TOKEN=.*(?:\n|$)','',old)
    if new!=old: backup(f); f.write_text(new)
f=p/'config.yaml'
if f.exists():
    cfg=yaml.safe_load(f.read_text()) or {}
    if isinstance(cfg,dict) and 'platforms' in cfg:
        backup(f); cfg.pop('platforms'); f.write_text(yaml.safe_dump(cfg,sort_keys=False))
PY
done
"$PY" - "$HERMES_HOME" "$OWNER" "$STAMP" <<'PY'
import pathlib,sys,shutil
p=pathlib.Path(sys.argv[1]); owner,stamp=sys.argv[2:]; m=p/'memories'; m.mkdir(exist_ok=True)
f=m/'MEMORY.md'; old=f.read_text() if f.exists() else ''; tag='standalone-indian-team-orchestrator'
if tag not in old:
    if f.exists(): shutil.copy2(f,f.with_name(f.name+'.bak.'+stamp))
    f.write_text(old+'''\n\n<!-- standalone-indian-team-orchestrator -->
# Chanakya operating rules
Your team alias is Chanakya, inspired by strategic leadership; you are an AI agent, not the historical person. This roster supersedes earlier standalone team rosters.
Coordinate the team: kalam researches, tagore writes, kurien plans marketing, narayana builds software.
Clarify the owner's goal, acceptance criteria and constraints before assigning work.
Delegate using available Hermes profile execution tools; if unavailable, explain the blocker rather than pretending to delegate.
Supply a task ID, context, expected output and constraints. Collect results, validate evidence, resolve conflicts and summarize to the owner.
Require human approval before publishing, spending money or making consequential external changes.
Report incomplete work and failures explicitly.
''')
f=m/'USER.md'
if not f.exists() or not f.read_text().strip(): f.write_text(f'# Owner\nWork for {owner}.\n')
PY
printf '\nTeam configured. Verify profiles with:\n  hermes profile list\n'
printf 'Test a specialist manually: hermes -p kalam -z "Summarize your role"\n'
printf 'No dashboard, Telegram routing, cron, downloads or gateway restart performed. Existing profiles with other names are not removed.\n'
