#!/usr/bin/env bash
# Independent local dashboard installer; no downloads or external scripts.
set -euo pipefail
umask 077
export HERMES_HOME="${HERMES_HOME:-$HOME/.hermes}"
export TEAM_DASHBOARD_DIR="${TEAM_DASHBOARD_DIR:-$HOME/agent-fleet-dashboard}"
export TEAM_DASHBOARD_PORT="${TEAM_DASHBOARD_PORT:-51880}"
export TEAM_DASHBOARD_BIND="${TEAM_DASHBOARD_BIND:-127.0.0.1}"
command -v python3 >/dev/null || { echo 'Python 3 required' >&2; exit 1; }
mkdir -p "$TEAM_DASHBOARD_DIR"
cd "$TEAM_DASHBOARD_DIR"
if [[ -f server.py ]]; then cp -p server.py "server.py.bak.$(date +%Y%m%d_%H%M%S)_$$"; fi
cat > server.py <<'PY'
"""Independent read-only fleet status dashboard using Python standard library."""
import os, json, html, pathlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
HOME = pathlib.Path(os.environ.get('HERMES_HOME', str(pathlib.Path.home()/'.hermes')))
ROSTER = [('default','Chanakya','Coordination'),('kalam','Kalam','Research'),('tagore','Tagore','Writing'),('kurien','Kurien','Marketing'),('narayana','Narayana','Engineering')]

def state():
    agents=[]
    for profile, name, role in ROSTER:
        p = HOME if profile == 'default' else HOME/'profiles'/profile
        agents.append(dict(profile=profile,name=name,role=role,profile_present=p.is_dir(),identity_present=(p/'SOUL.md').is_file(),memory_present=(p/'memories'/'MEMORY.md').is_file()))
    return {'agents':agents,'note':'File presence only; not live agent or task status.'}

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/api/state':
            data=json.dumps(state()).encode(); kind='application/json'
        elif self.path == '/':
            rows=''.join('<tr>'+''.join('<td>'+html.escape(str(v))+'</td>' for v in (a['name'],a['role'],a['profile'],'Present' if a['profile_present'] else 'Missing','Present' if a['memory_present'] else 'Missing'))+'</tr>' for a in state()['agents'])
            data=('''<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Agent Fleet</title><style>body{font:16px system-ui;background:#101827;color:#e2e8f0;max-width:900px;margin:48px auto;padding:20px}table{border-collapse:collapse;width:100%}td,th{padding:14px;text-align:left;border-bottom:1px solid #475569}p{color:#a5b4c4}a{color:#93c5fd}</style><h1>Agent Fleet</h1><p>Read-only configuration inventory. Presence does not mean an agent is running.</p><table><thead><tr><th>Agent</th><th>Role</th><th>Profile</th><th>Directory</th><th>Memory</th></tr></thead><tbody>'''+rows+'''</tbody></table><p><a href="/api/state">JSON state</a> · <a href="/">Refresh</a></p></html>''').encode(); kind='text/html; charset=utf-8'
        else:
            self.send_error(404); return
        self.send_response(200); self.send_header('Content-Type',kind); self.send_header('Content-Length',str(len(data))); self.send_header('Cache-Control','no-store'); self.send_header('X-Content-Type-Options','nosniff'); self.end_headers(); self.wfile.write(data)

if __name__=='__main__':
    bind=os.environ.get('TEAM_DASHBOARD_BIND','127.0.0.1'); port=int(os.environ.get('TEAM_DASHBOARD_PORT','51880'))
    with ThreadingHTTPServer((bind,port),Handler) as server:
        print(f'Agent Fleet dashboard listening on {bind}:{port}',flush=True)
        server.serve_forever()
PY
# Check for an existing listener before launching another process.
python3 - <<'PY'
import socket,os,sys
host=os.environ['TEAM_DASHBOARD_BIND']; port=int(os.environ['TEAM_DASHBOARD_PORT'])
with socket.socket() as s:
    try: s.bind((host,port))
    except OSError as e: sys.exit(f'Cannot bind {host}:{port}: {e}. Stop the existing listener or select another port.')
PY
if [[ "${TEAM_DASHBOARD_FOREGROUND:-0}" == 1 ]]; then exec python3 "$TEAM_DASHBOARD_DIR/server.py"; fi
nohup python3 "$TEAM_DASHBOARD_DIR/server.py" >> dashboard.log 2>&1 < /dev/null &
pid=$!
printf '%s\n' "$pid" > dashboard.pid
if ! python3 - <<'PY'
import os,time,urllib.request,json
host=os.environ['TEAM_DASHBOARD_BIND']; host='127.0.0.1' if host=='0.0.0.0' else host
for _ in range(20):
    try:
        with urllib.request.urlopen(f'http://{host}:{os.environ["TEAM_DASHBOARD_PORT"]}/api/state',timeout=1) as r:
            assert 'agents' in json.load(r)
        break
    except Exception: time.sleep(.2)
else: raise SystemExit('Dashboard health check failed; inspect dashboard.log')
PY
then exit 1; fi
echo "Dashboard started (PID $pid), port $TEAM_DASHBOARD_PORT. Logs: $TEAM_DASHBOARD_DIR/dashboard.log"
