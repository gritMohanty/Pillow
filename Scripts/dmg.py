# Finder layout for the read-only release disk image.
from pathlib import Path

stage = Path(defines["stage"])
files = [str(stage / name) for name in ("Pillow.app", "Pillow Dictation Lab.app")]
symlinks = {"Applications": "/Applications"}
window_rect = ((220, 180), (690, 390))
icon_locations = {
    "Pillow.app": (123, 192),
    "Pillow Dictation Lab.app": (306, 192),
    "Applications": (555, 192),
}
icon_size = 98
text_size = 13
icon = str(stage / "Pillow.app/Contents/Resources/Pillow.icns")
background = str(stage / "install.png")
format = "ULFO"
