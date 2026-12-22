"""Exercise application routing without sending messages or touching the user's profile."""
import json
from pathlib import Path
import sys
import tempfile
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "home/.local/bin"))
import vela_alerts as alerts

with tempfile.TemporaryDirectory() as tmp:
    alerts.HOME = Path(tmp)
    alerts.PREFS = Path(tmp) / ".config/rice/app-alerts.json"
    alerts.CACHE = Path(tmp) / "cache"
    path = Path(tmp) / ".config/swaync/config.json"
    path.parent.mkdir(parents=True)
    kept = {"category": "^rice.kept$", "state": "muted"}
    path.write_text(json.dumps({"notification-visibility": {"rice-kept": kept}, "scripts": {"other": {}}}))

    with patch.object(alerts.subprocess, "run"):
        alerts.update(["Liney", "mode", "center"])
        alerts.update(["Instagram", "mode", "off"])
        alerts.update(["Example (beta)", "add", ""])
        alerts.update(["Example (beta)", "sound", "off"])
        alerts.update(["Example (beta)", "mode", "off"])
        cfg = json.loads(path.read_text())
        rules = cfg["notification-visibility"]
        assert rules["rice-kept"] == kept and "other" in cfg["scripts"]
        # SwayNC skips missing optional properties. Never use a desktop-entry-only rule.
        assert all("app-name" in v for k, v in rules.items() if k.startswith("vela-app-"))
        assert not alerts.received({"SWAYNC_APP_NAME": "Example (beta)"})
        assert alerts.received({"SWAYNC_APP_NAME": "Example beta"})
        assert not alerts.received({"SWAYNC_APP_NAME": "Liney — LINE, made for Linux."})
        assert not alerts.received({"SWAYNC_APP_NAME": "Brave", "SWAYNC_BODY": "www.instagram.com\nLocal only"})
        assert alerts.received({"SWAYNC_APP_NAME": "Brave", "SWAYNC_BODY": "instagram.com.example.org"})
        assert alerts.received({"SWAYNC_APP_NAME": "Other", "SWAYNC_BODY": "www.instagram.com"})
        alerts.update(["Example (beta)", "remove", ""])
        alerts.update(["Liney", "mode", "popup"])
        alerts.update(["Instagram", "mode", "popup"])
        assert json.loads(path.read_text())["notification-visibility"] == {"rice-kept": kept}
        assert alerts.received({"SWAYNC_APP_NAME":"Liney","SWAYNC_CATEGORY":"vela.test"})
        assert alerts.last("Liney","test") > 0
        assert all(not f.read_bytes() for f in alerts.CACHE.iterdir())
        with patch.object(alerts.subprocess, "run") as sender:
            alerts.send("Instagram", True)
            sender.assert_not_called()
            alerts.update(["Instagram", "fallback", "off"])
            alerts.stamp("Instagram","native").unlink()
            sender.reset_mock()
            alerts.send("Instagram", True)
            sender.assert_not_called()
print("App notification routing passed")
