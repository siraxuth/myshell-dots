"""Deploy only Vela-owned paths. Preserve settings and record each replacement."""
from pathlib import Path
from datetime import datetime
import json, shutil, sys
stage = Path(sys.argv[1])
home = Path.home()
if any(c in str(home) for c in "'\"\n\\$\x60 "):
    raise SystemExit("Vela requires a home path without spaces or shell quoting characters")
backup = home / ".local/state/vela/backups" / datetime.now().strftime("%Y%m%d-%H%M%S-%f")
backup.mkdir(parents=True)
for path in stage.rglob("*"):
    if path.is_file() and (path.suffix == ".qml" or path.parent.name == "bin"):
        raw = path.read_bytes()
        if b"@VELA_HOME@" in raw:
            path.write_bytes(raw.replace(b"@VELA_HOME@", str(home).encode()))
targets = list((stage / ".config/quickshell").iterdir())
targets += [stage / ".local/share/shadow-shell/native", stage / ".local/share/rice/sounds"]
targets += [p for p in stage.rglob("*") if p.is_file() and not any(t in p.parents for t in targets)]
def preserve(path):
    saved = backup / path.relative_to(home)
    saved.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(path, saved, follow_symlinks=False)
for source in targets:
    rel = source.relative_to(stage)
    dest = home / rel
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() or dest.is_symlink():
        if rel.parts[:2] == (".config","rice"):
            continue
        if rel.name == "rice-desktop.service" and "SHADOW_BOOT_LOCK=1" in dest.read_text():
            continue
        saved = backup / rel
        saved.parent.mkdir(parents=True, exist_ok=True)
        shutil.move(str(dest), str(saved))
    shutil.move(str(source), str(dest))
if sys.argv[2] == "true":
    conf = home / ".config/hypr/hyprland.lua"
    if not conf.exists():
        raise SystemExit("Vela installed. Add the Lua include after configuring Hyprland.")
    line = 'require("vela")'
    if line not in conf.read_text().splitlines():
        preserve(conf)
        with conf.open("a") as f:
            f.write("\n" + line + "\n")
print("Backup:", backup)
