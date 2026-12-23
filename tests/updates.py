"""Exercise the real updater against a private Git history and a disposable HOME."""
from pathlib import Path
import os
import runpy
import subprocess
import tempfile
from unittest.mock import patch

tool = Path("home/.local/bin/vela-update").resolve()
# deploy.py substitutes this placeholder in installed executables.
assert b"@VELA_HOME@" not in tool.read_bytes()
with tempfile.TemporaryDirectory() as tmp:
    home = Path(tmp)/"user"
    repo = Path(tmp)/"source"
    repo.mkdir()
    def git(*args):
        return subprocess.check_output(["git", "-c", "user.name=Test", "-c", "user.email=test@example.invalid", *args], cwd=repo).decode().strip()
    def put(path, data):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(data)
    def commit(title):
        git("add", ".")
        git("commit", "-qm", title)
        return git("rev-parse", "HEAD")
    git("init", "-q", "-b", "main")
    with patch.dict(os.environ, HOME=str(home)):
        u = runpy.run_path(str(tool))["check"].__globals__
    u["REMOTE"] = str(repo)
    prefix = ".config/quickshell/demo/"
    for name in ("a.qml", "local", "same", "deleted"):
        put(repo/"home"/prefix/name, "@VELA_HOME@" if name == "a.qml" else "old")
        put(home/prefix/name, str(home) if name == "a.qml" else "old")
    put(repo/"home/.config/rice/user.json", "{}")
    put(home/".config/rice/user.json", "{}")
    put(home/prefix/"local", "custom")
    old = commit("base")
    u["record"](old)
    same = (home/prefix/"same").stat()
    (repo/"home"/prefix/"deleted").unlink()
    for name in ("a.qml", "local", "new"):
        put(repo/"home"/prefix/name, "updated")
    put(repo/"home/.config/rice/user.json", '{"new":true}')
    put(repo/"docs/releases/test.json", '{"title":"Test","body":"Summary","image":"docs/test.png"}')
    (repo/"docs/test.png").write_bytes(Path("docs/updates.png").read_bytes())
    new = commit("a new release")
    plan = u["check"]()
    assert set(plan["files"]) == {prefix+n for n in ("a.qml", "deleted", "new")}
    assert set(plan["skipped"]) == {prefix+"local", ".config/rice/user.json"}
    assert plan["cards"][0]["image"].startswith("file:") and plan["notes"] == ["a new release"]
    def reject(target):
        try:
            u["apply"](target)
        except ValueError:
            return
        raise AssertionError("Unsafe apply")
    reject(old)
    put(home/prefix/"a.qml", "edited during review")
    reject(new)
    put(home/prefix/"a.qml", str(home))
    original = u["replace"]
    def fail(name, payload):
        if name.endswith("/new"):
            raise OSError("simulated disk error")
        original(name, payload)
    with patch.dict(u, replace=fail):
        try:
            u["apply"](new)
        except OSError:
            pass
        else:
            raise AssertionError("Expected disk error")
    assert (home/prefix/"a.qml").read_text() == str(home)
    assert (home/prefix/"deleted").exists()
    u["apply"](new)
    assert (home/prefix/"local").read_text() == "custom"
    assert (home/prefix/"same").stat().st_mtime_ns == same.st_mtime_ns
    assert not (home/prefix/"deleted").exists()
    assert (home/prefix/"new").read_text() == "updated"
    assert (home/".config/rice/user.json").read_text() == "{}"
    assert not u["check"]()["files"]
    put(repo/"native/visualizer.c", "test")
    put(repo/"build-native.sh", 'mkdir -p "$1/.local/bin"\nprintf rebuilt > "$1/.local/bin/vela-viz"\n')
    rev = commit("native only")
    assert u["check"]()["groups"] == ["viz"]
    u["apply"](rev)
    assert (home/".local/bin/vela-viz").read_text() == "rebuilt"
print("Incremental updates, preview, conflicts, rollback and native build passed")
