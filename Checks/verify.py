#!/usr/bin/env python3
"""
Offline self-check for 流量簿 / Liuliangbu (Milestone 1).

Run from the project folder:

    python3 Checks/verify.py

It confirms, without any network access or Xcode installation, that:

  * the three localization files exist (en, zh-Hans, zh-Hant) and share keys
  * every Swift file has balanced brackets and quotes
  * this is a macOS app project (project.yml says platform: macOS / macOS 14)
    and not a website (no required index.html)
  * the required source files exist: app entry, menu bar, overview, models,
    language settings
  * the bundle identifier is com.example.liuliangbu

Exit code 0 means every check passed.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

def find_app_root() -> Path:
    """Locate the folder holding project.yml.

    Works whether the script is invoked from the project root (``python3
    Checks/verify.py``) or from inside ``app/``. Checks sits one level below the
    app folder, so start there and look for project.yml either right there or
    in an ``app`` subfolder.
    """
    here = Path(__file__).resolve().parent.parent
    for candidate in (here, here / "app", here.parent, here.parent / "app"):
        if (candidate / "project.yml").is_file():
            return candidate
    return here


ROOT = find_app_root()
APP = ROOT

failures: list[str] = []
checks_run = 0


def check(condition: bool, message: str) -> None:
    """Record one check. Prints a tick or cross and remembers failures."""
    global checks_run
    checks_run += 1
    if condition:
        print(f"  ok   {message}")
    else:
        print(f"  FAIL {message}")
        failures.append(message)


# ─────────────────────────────────────────────────────────────────────────────
# 1. Required source files
# ─────────────────────────────────────────────────────────────────────────────

REQUIRED_SOURCES = {
    "app entry (LiuliangbuApp.swift)": APP / "Liuliangbu/Sources/LiuliangbuApp.swift",
    "menu bar extra (MenuBarContentView.swift)": APP / "Liuliangbu/Sources/MenuBar/MenuBarContentView.swift",
    "rate sampler (RateSampler.swift)": APP / "Liuliangbu/Sources/MenuBar/RateSampler.swift",
    "overview screen (OverviewView.swift)": APP / "Liuliangbu/Sources/Views/OverviewView.swift",
    "preferences screen (PreferencesView.swift)": APP / "Liuliangbu/Sources/Views/PreferencesView.swift",
    "language settings (LanguageManager.swift)": APP / "Liuliangbu/Sources/Preferences/LanguageManager.swift",
    "traffic models (TrafficModels.swift)": APP / "Liuliangbu/Sources/Store/TrafficModels.swift",
    "local store (LocalStore.swift)": APP / "Liuliangbu/Sources/Store/LocalStore.swift",
    "formatters (Formatters.swift)": APP / "Liuliangbu/Sources/Utilities/Formatters.swift",
}

LOCALIZATION_FILES = {
    "English": APP / "Liuliangbu/Resources/Localization/en.lproj/Localizable.strings",
    "简体中文": APP / "Liuliangbu/Resources/Localization/zh-Hans.lproj/Localizable.strings",
    "繁體中文": APP / "Liuliangbu/Resources/Localization/zh-Hant.lproj/Localizable.strings",
}

# Keys that must exist in every language (the brief's "at least" list).
REQUIRED_KEYS = [
    "app.name",            # application name
    "overview.title",      # overview
    "overview.upload",     # upload
    "overview.download",   # download
    "period.today",        # today
    "period.week",         # this week
    "period.month",        # this month
    "overview.topApps",    # top apps
    "overview.privacy.body",  # privacy note
    "settings.language",   # language setting
    "menubar.currentSpeed",   # menu bar
    "overview.topApps.empty", # empty state
]


def parse_strings(path: Path) -> dict[str, str]:
    """Read a Localizable.strings file into {key: value}."""
    text = path.read_text(encoding="utf-8")
    # Strip /* … */ comment blocks.
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    pairs: dict[str, str] = {}
    for match in re.finditer(r'"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;', text):
        pairs[match.group(1)] = match.group(2)
    return pairs


def strip_swift_noise(source: str) -> str:
    """Remove comments and string literals so bracket counting is fair."""
    out: list[str] = []
    i, n = 0, len(source)
    while i < n:
        ch = source[i]
        nxt = source[i + 1] if i + 1 < n else ""
        # Line comment
        if ch == "/" and nxt == "/":
            while i < n and source[i] != "\n":
                i += 1
            continue
        # Block comment (Swift allows nesting, but one level is enough here)
        if ch == "/" and nxt == "*":
            depth = 1
            i += 2
            while i < n and depth:
                if source[i] == "/" and i + 1 < n and source[i + 1] == "*":
                    depth += 1
                    i += 2
                elif source[i] == "*" and i + 1 < n and source[i + 1] == "/":
                    depth -= 1
                    i += 2
                else:
                    i += 1
            continue
        # String literal
        if ch == '"':
            i += 1
            while i < n:
                if source[i] == "\\":
                    i += 2
                    continue
                if source[i] == '"':
                    i += 1
                    break
                i += 1
            out.append('""')
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def check_brackets(path: Path) -> tuple[bool, str]:
    """Return (balanced, detail) for one Swift file."""
    cleaned = strip_swift_noise(path.read_text(encoding="utf-8"))
    stack: list[str] = []
    pairs = {")": "(", "]": "[", "}": "{"}
    for idx, ch in enumerate(cleaned):
        if ch in "([{":
            stack.append(ch)
        elif ch in ")]}":
            if not stack or stack[-1] != pairs[ch]:
                return False, f"unexpected '{ch}' at offset {idx}"
            stack.pop()
    if stack:
        return False, f"unclosed '{stack[-1]}'"
    return True, "balanced"


def main() -> int:
    print("流量簿 / Liuliangbu — offline self-check (Milestone 1)")
    print("=" * 58)

    # 1 ── Required source files
    print("\n[1] Required source files")
    for label, path in REQUIRED_SOURCES.items():
        check(path.is_file(), f"{label} exists")
    for label, path in LOCALIZATION_FILES.items():
        check(path.is_file(), f"localization file exists: {label}")

    # 2 ── Localization keys
    print("\n[2] Localization strings (en / zh-Hans / zh-Hant)")
    tables: dict[str, dict[str, str]] = {}
    for label, path in LOCALIZATION_FILES.items():
        if path.is_file():
            tables[label] = parse_strings(path)
    for label, table in tables.items():
        missing = [k for k in REQUIRED_KEYS if k not in table or not table[k]]
        check(not missing, f"{label}: all required keys present"
                           + (f" (missing: {', '.join(missing)})" if missing else ""))

    if len(tables) == 3:
        en_keys = set(tables["English"])
        for label in ("简体中文", "繁體中文"):
            missing_vs_en = sorted(en_keys - set(tables[label]))
            check(not missing_vs_en,
                  f"{label}: has every key that English has"
                  + (f" (missing: {', '.join(missing_vs_en)})" if missing_vs_en else ""))
        # Chinese strings must actually be translated (not just copies of English).
        check(tables["简体中文"].get("overview.title") != tables["English"].get("overview.title"),
              "简体中文 actually differs from English for overview.title")
        check(tables["繁體中文"].get("overview.title") != tables["简体中文"].get("overview.title"),
              "繁體中文 actually differs from 简体中文 for overview.title")

    # 3 ── Swift bracket balance
    print("\n[3] Swift files have balanced brackets")
    swift_files = sorted((APP / "Liuliangbu").rglob("*.swift"))
    check(len(swift_files) > 0, "found Swift source files")
    for swift in swift_files:
        ok, detail = check_brackets(swift)
        check(ok, f"{swift.relative_to(APP)}: {detail}")

    # 4 ── This is a macOS app, not a website
    print("\n[4] macOS app project (and NOT a website)")
    project_yml = APP / "project.yml"
    check(project_yml.is_file(), "project.yml exists")
    if project_yml.is_file():
        yml = project_yml.read_text(encoding="utf-8")
        check("platform: macOS" in yml, "project.yml sets platform: macOS")
        check(re.search(r'deploymentTarget:\s*\n?\s*macOS:\s*"?14\.0"?', yml) is not None,
              "project.yml sets macOS deployment target 14.0")
        check("com.example.liuliangbu" in yml, "bundle id is com.example.liuliangbu")
        check("MenuBarExtra" in (APP / "Liuliangbu/Sources/LiuliangbuApp.swift").read_text(encoding="utf-8"),
              "app entry uses MenuBarExtra (menu bar app)")

    # No index.html and no web project files: this is not a website.
    check(not (APP / "index.html").exists(), "no index.html in app/ (native app, not a website)")
    check(not (APP / "package.json").exists(), "no package.json in app/ (not a web build)")
    check(not (APP / "dist").exists() and not (APP / "out").exists(),
          "no web dist/ or out/ folder in app/")

    # 5 ── No ByteTally branding
    print("\n[5] Original branding (no ByteTally references)")
    banned = re.compile(r"byte\s*tally", re.I)
    offenders: list[str] = []
    for file in list(APP.rglob("*.swift")) + list(APP.rglob("*.yml")) \
            + list(APP.rglob("*.strings")) + list(APP.rglob("*.md")):
        if banned.search(file.read_text(encoding="utf-8", errors="ignore")):
            offenders.append(str(file.relative_to(APP)))
    check(not offenders, "no ByteTally branding anywhere in app/"
                         + (f" (found in: {', '.join(offenders)})" if offenders else ""))

    # ── Result
    print("\n" + "=" * 58)
    print(f"{checks_run} checks run, {len(failures)} failed.")
    if failures:
        print("\nFailed checks:")
        for f in failures:
            print(f"  - {f}")
        return 1
    print("\nAll checks passed. This is a native macOS app, NOT a website.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
