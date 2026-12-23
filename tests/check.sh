#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash -n install.sh
bash -n bootstrap.sh
./install.sh --dry-run
python3 - <<'PY'
import json,os,subprocess,tempfile
from pathlib import Path
for f in Path('home/.local/bin').iterdir():
 if not f.is_file(): continue
 raw=f.read_bytes()
 first=raw.splitlines()[0]
 if b"python" in first: compile(raw, str(f), 'exec')
 if b"bash" in first: subprocess.run(['bash','-n',str(f)],check=True)
for f in Path('home/.config/rice').rglob('*.json'): json.loads(f.read_text())
with tempfile.TemporaryDirectory() as tmp:
 def run(*args):
  return subprocess.check_output(['home/.local/bin/desktop-set', *args],env=dict(os.environ,HOME=tmp))
 run('widget','visualizer','on')
 run('widget-sharing','off','eDP-1')
 run('widget-screen','HDMI-A-2','widget','weather','on')
 run('widget-screen','HDMI-A-2','geom','weather','120','80')
 run('widget-screen','eDP-1','wset','visualizer','bands','32')
 run('edit','on','HDMI-A-2')
 s=json.loads(run('state'))
 assert s['editOutput']=='HDMI-A-2'
 a,b=[s['widgetDisplays'][x]['widgets'] for x in ('eDP-1','HDMI-A-2')]
 assert a['visualizer']['bands']==32 and not a['weather']['enabled']
 assert not b['visualizer']['enabled'] and b['weather']['x']==120
 run('widget-sharing','on','eDP-1')
 run('widget-screen','HDMI-A-2','clock','enabled','on')
 run('widget-sharing','off','eDP-1')
 s=json.loads(run('state'))
 assert s['clock']['enabled'] and not s['widgetDisplays']['eDP-1']['clock']['enabled']
 assert s['widgetDisplays']['HDMI-A-2']['widgets']['weather']['x']==120
 run('dock','language','on')
 run('dock-screen','external','dock','language','off')
 run('dock-screen','external','mode','both')
 run('dock-screen','external','dock','position','right')
 s=json.loads(run('state'))
 assert s['dock']['language'] and not s['dockDisplays']['external']['language']
 assert s['dockDisplays']['external']['position']=='right'
 run('dock-screen','external','reset')
 assert json.loads(run('state'))['dockDisplays']=={}
PY
cargo test --locked --manifest-path home/.config/quickshell/rice-desktop/ported/backend/shadow-capture/Cargo.toml --release
cargo test --release --locked --manifest-path native/picker/Cargo.toml
python3 -B tests/app-alerts.py
python3 tests/dock-fit.py
python3 tests/launcher-viz.py
if command -v lua >/dev/null; then lua tests/workspaces.lua; fi
bash -n build-native.sh
python3 tests/updates.py
python3 tests/notification-frame.py
