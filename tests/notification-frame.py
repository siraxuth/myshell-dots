"""Validate the geometry generator independently of the desktop session."""
import os
from pathlib import Path
import runpy
import tempfile
from unittest.mock import patch

with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, HOME=tmp, XDG_RUNTIME_DIR=tmp):
    notify = runpy.run_path("home/.local/bin/rice-notify")
    Path(notify["FRAME_COLOR"]).write_text("#345678cc")
    assert notify["frame_colour"]("", qml=True) == "#cc345678"
    for side in ("left", "center", "right"):
        for edge in ("top", "bottom"):
            options = dict(notify["DEFAULTS"], attachment="curve", flare=28, pos_x=side, pos_y=edge)
            css = notify["popup_geometry"](options, "#121318", "#ffffff")
            assert "rgba(52,86,120,0.8000)" in css
            assert f"transform-origin: {side} {edge}" in css
            assert "190ms cubic-bezier(0.18,0.8,0.25,1) 135ms" in css
            assert "scrolledwindow" in css and "radial-gradient" in css
            for mode in ("edge", "float"):
                other = notify["popup_geometry"](dict(options, attachment=mode), "#121318", "#ffffff")
                assert "vela-card" not in other and "scrolledwindow" not in other
    Path(notify["FRAMELESS"]).touch()
    notify["write_css"](options)
    assert "vela-card" not in Path(notify["SWCSS"]).read_text()
    Path(notify["FRAMELESS"]).unlink()
    notify["write_css"](options)
    assert "vela-card" in Path(notify["SWCSS"]).read_text()
print("Notification frame, colour, attachment and fullscreen fallback passed")
