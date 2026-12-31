"""Fail packaging if either Apple bundle drifts from the client manifest."""
from pathlib import Path
import plistlib
import re
import sys


def check(app, pubspec):
    match = re.search(r"^version:[ \t]*(\d+\.\d+\.\d+)\+(\d+)[ \t]*$",
                      pubspec.read_text(encoding="utf-8"), re.MULTILINE)
    if not match:
        raise ValueError("Missing version in pubspec.yaml")
    folder = Path("Contents") if (app / "Contents").is_dir() else Path(".")
    for root in [app / folder, app / folder / "PlugIns/PVOpenVPN.appex" / folder]:
        info = plistlib.loads((root / "Info.plist").read_bytes())
        version = (info["CFBundleShortVersionString"], info["CFBundleVersion"])
        if version != match.groups():
            raise ValueError(f"{root} version {version} differs from {match.groups()}")
        print(root, "matches", "+".join(version))


if __name__ == "__main__":
    check(Path(sys.argv[1]), Path(__file__).resolve().parents[1] / "universal/pubspec.yaml")
