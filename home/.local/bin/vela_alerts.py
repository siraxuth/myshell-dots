"""Per-application SwayNC delivery. Never persist notification titles or bodies."""
import json
import hashlib
import shlex
from pathlib import Path
import re
import subprocess
import time

HOME = Path.home()
PREFS = HOME / ".config/rice/app-alerts.json"
CACHE = HOME / ".cache/rice/app-alerts"
BUILTINS = ("Instagram", "Liney")
MODES = {"popup": "enabled", "center": "muted", "off": "ignored"}
BROWSER = r"(?i)^(?:brave(?: browser|-browser)?|chromium|google chrome|chrome)$"
ORIGIN = r"(?i)^(?:(?:<[^>]+>|https?://|from |via )*)(?:www\.)?instagram\.com(?:[/:\s<]|$)"
LINEY = r"(?i)^(?:dev\.cytechteam\.liney|liney(?:\s*[—-]\s*LINE, made for Linux\.?)?)$"


def prefs():
    result = {name: {"mode": "popup", "sound": True} for name in BUILTINS}
    result["Instagram"]["fallback"] = True
    if PREFS.exists():
        for name, opts in json.loads(PREFS.read_text()).items():
            result.setdefault(name, {"mode": "popup", "sound": True}).update(opts)
    return result


def matches(name):
    if name == "Instagram":
        yield {"app-name": r"(?i)^(?:instagram|(?:www\.)?instagram\.com)$"}
        for key in ("body", "summary"):
            yield {"app-name": BROWSER, key: ORIGIN}
    elif name == "Liney":
        yield {"app-name": LINEY}
    else:
        yield {"app-name": "(?i)^" + re.escape(name) + "$"}


def configure(config, apps):
    existing = {k: v for k, v in config.get("notification-visibility", {}).items()
                if not k.startswith("vela-app-")}
    rules = {}
    for name, opts in apps.items():
        if opts["mode"] == "popup":
            continue
        for pattern in matches(name):
            rules["vela-app-" + str(len(rules))] = dict(pattern, state=MODES[opts["mode"]])
    config["notification-visibility"] = {**rules, **existing}
    config.setdefault("scripts", {})["rice-sound"] = {
        "exec": "exec /bin/sh " + shlex.quote(str(HOME / ".local/bin/rice-run")) + " rice-sound notify",
        "app-name": ".*", "run-on": "receive"}


def stamp(name, kind):
    return CACHE / (hashlib.sha256(name.encode()).hexdigest() + "." + kind)


def received(env):
    if env.get("SWAYNC_CATEGORY") == "rice.kept":
        return False
    for name, opts in prefs().items():
        for pattern in matches(name):
            if all(re.search(regex, env.get("SWAYNC_" + key.upper().replace("-", "_"), ""))
                   for key, regex in pattern.items()):
                category = env.get("SWAYNC_CATEGORY", "")
                kind = {"vela.test": "test", "vela.badge": "badge"}.get(category, "native")
                CACHE.mkdir(parents=True, exist_ok=True)
                stamp(name, kind).touch()
                return opts["sound"] and opts["mode"] == "popup"
    return True


def last(name, kind):
    try:
        return stamp(name, kind).stat().st_mtime
    except FileNotFoundError:
        return 0


def send(name, badge=False):
    if badge:
        opts = prefs()["Instagram"]
        if not opts["fallback"] or opts["mode"] == "off" or time.time() - max(last(name,"native"),last(name,"badge")) < 8:
            return
    result = subprocess.run(["notify-send", "-p", "-a", name, "-c", "vela.badge" if badge else "vela.test",
                             "-i", "liney" if name == "Liney" else "mail-unread",
                             "--", name if badge else name + " · Vela test",
                             "New unread activity" if badge else "Local notification test from Settings"],
                            capture_output=True, text=True, check=True, timeout=5)
    return result.stdout.strip()


def instagram_permission():
    path = HOME / ".config/BraveSoftware/Brave-Browser/Default/Preferences"
    try:
        profile = json.loads(path.read_text())["profile"]
        rules = profile["content_settings"]["exceptions"]["notifications"]
        site = rules.get("https://www.instagram.com:443,*", {})
        setting = site.get("setting", profile.get("default_content_setting_values", {}).get("notifications"))
        return {1: "Allowed", 2: "Blocked"}.get(setting, "Ask")
    except (OSError, ValueError, KeyError, TypeError):
        return "Unknown"


def status(apps):
    def flag(option):
        try:
            p = subprocess.run(["swaync-client", option], timeout=2, capture_output=True, text=True, check=True)
            return p.stdout.strip() == "true"
        except (OSError, subprocess.SubprocessError):
            return None
    rows = []
    for name, opts in apps.items():
        events = {kind: last(name, kind) for kind in ("native", "badge", "test")}
        rows.append(dict(opts, name=name, builtin=name in BUILTINS, events=events))
    return {"apps": rows, "dnd": flag("-D"), "inhibited": flag("-I"), "instagramPermission": instagram_permission()}


def update(args):
    import fcntl
    PREFS.parent.mkdir(parents=True, exist_ok=True)
    with (PREFS.parent / ".notify.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        apps = prefs()
        name, key, value = args
        name = name.strip()
        if not name or len(name) > 80 or not name.isprintable():
            raise ValueError("Enter the app name shown in the notification")
        if key == "add":
            if name.casefold() in {n.casefold() for n in apps}:
                raise ValueError("App already listed")
            apps[name] = {"mode":"popup", "sound":True}
        elif name not in apps:
            raise ValueError("Unknown app")
        elif key == "remove" and name not in BUILTINS:
            del apps[name]
        elif key == "mode" and value in MODES:
            apps[name]["mode"] = value
        elif (key == "sound" or (key == "fallback" and name == "Instagram")) and value in ("on","off"):
            apps[name][key] = value == "on"
        else:
            raise ValueError("Invalid preference")
        path = HOME / ".config/swaync/config.json"
        path.parent.mkdir(parents=True, exist_ok=True)
        defaults = Path("/etc/xdg/swaync/config.json")
        config = json.loads((path if path.exists() else defaults).read_text())
        configure(config, apps)
        for dest, data in ((path, config), (PREFS, apps)):
            tmp = dest.with_suffix(".vela-tmp")
            tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
            tmp.replace(dest)
        subprocess.run(["swaync-client","-R"], capture_output=True, timeout=4, check=True)


def main(args):
    cmd, *rest = args
    apps = prefs()
    if cmd == "badge":
        send("Instagram", True)
        return
    receipt = None
    if cmd == "dnd" and rest in (["on"], ["off"]):
        subprocess.run(["swaync-client", "--dnd-" + rest[0]], timeout=4, check=True, capture_output=True)
    elif cmd == "set":
        update(rest)
    elif cmd == "test" and rest and rest[0] in apps:
        before = last(rest[0], "test")
        send(rest[0])
        for _ in range(12):
            time.sleep(0.075)
            receipt = last(rest[0], "test") > before
            if receipt or apps[rest[0]]["mode"] == "off":
                break
    elif cmd != "status":
        raise ValueError("Invalid request")
    print(json.dumps(dict(status(prefs()), receipt=receipt)))


if __name__ == "__main__":
    import sys
    try:
        main(sys.argv[1:])
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print(json.dumps({"error": str(error)}))
        sys.exit(1)
