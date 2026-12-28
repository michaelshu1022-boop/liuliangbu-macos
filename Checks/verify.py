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
    # ── Milestone 2: per-app traffic and local history ──────────────────────
    "per-process counters (ProcessTrafficReader.swift)": APP / "Liuliangbu/Sources/Store/ProcessTrafficReader.swift",
    "per-app sampler (AppTrafficSampler.swift)": APP / "Liuliangbu/Sources/Store/AppTrafficSampler.swift",
    "history models (HistoryModels.swift)": APP / "Liuliangbu/Sources/Store/HistoryModels.swift",
    "history recorder (HistoryRecorder.swift)": APP / "Liuliangbu/Sources/Store/HistoryRecorder.swift",
    "history queries (HistoryQuery.swift)": APP / "Liuliangbu/Sources/Store/HistoryQuery.swift",
    "traffic monitor (TrafficMonitor.swift)": APP / "Liuliangbu/Sources/Store/TrafficMonitor.swift",
    # ── Milestone 3: domain view and proxy attribution ──────────────────────
    "per-domain counters (DomainTrafficReader.swift)": APP / "Liuliangbu/Sources/Store/DomainTrafficReader.swift",
    "proxy attribution reader (ProxyAttributionReader.swift)": APP / "Liuliangbu/Sources/Store/ProxyAttributionReader.swift",
    "domain sampler (DomainTrafficSampler.swift)": APP / "Liuliangbu/Sources/Store/DomainTrafficSampler.swift",
    "proxy attribution sampler (ProxyAttributionSampler.swift)": APP / "Liuliangbu/Sources/Store/ProxyAttributionSampler.swift",
    "domain history models (DomainHistoryModels.swift)": APP / "Liuliangbu/Sources/Store/DomainHistoryModels.swift",
    "domain screen (DomainView.swift)": APP / "Liuliangbu/Sources/Views/DomainView.swift",
    "window screens (MainContentView.swift)": APP / "Liuliangbu/Sources/Views/MainContentView.swift",
    "screen request (MainScreenRequest.swift)": APP / "Liuliangbu/Sources/Views/MainScreenRequest.swift",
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
    # ── Milestone 2: per-app traffic ────────────────────────────────────────
    "apps.live.title",
    "apps.live.starting",
    "apps.live.empty",
    "apps.live.unavailable",
    "apps.live.unavailable.detail",
    "apps.live.source.system",
    "menubar.topApp",
    # ── Milestone 2: local history ──────────────────────────────────────────
    "overview.history.empty",
    "history.hourly.title",
    "history.hourly.axis",
    "history.hourly.empty",
    "history.hourly.accessibility",
    # ── Milestone 3: domain view ────────────────────────────────────────────
    "screen.overview",
    "screen.domains",
    "domain.title",
    "domain.subtitle",
    "domain.live.title",
    "domain.live.starting",
    "domain.live.empty",
    "domain.live.unavailable",
    "domain.live.unavailable.detail",
    "domain.usage.title",
    "domain.usage.empty",
    # ── Milestone 3: app ↔ website mapping (explicitly unavailable) ─────────
    "domain.appWebsite.title",
    "domain.appWebsite.unavailable",
    # ── Milestone 3: proxy / VPN attribution ────────────────────────────────
    "domain.attribution.title",
    "domain.attribution.tunnel",
    "domain.attribution.tunnel.detail",
    "domain.attribution.proxy",
    "domain.attribution.proxy.detail",
    "domain.attribution.both",
    "domain.attribution.both.detail",
    "domain.attribution.direct",
    "domain.attribution.direct.detail",
    "domain.attribution.unavailable",
    "domain.attribution.unavailable.detail",
    "menubar.openDomains",
    "menubar.attribution.tunnel",
    "menubar.attribution.proxy",
    "menubar.attribution.both",
    "menubar.attribution.direct",
    "menubar.attribution.unavailable",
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
    print("流量簿 / Liuliangbu — offline self-check (Milestone 2)")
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

    # 6 ── Milestone 2: per-app traffic is really collected, or honestly marked
    print("\n[6] Per-app traffic (real collection path, honest fallback)")
    reader = APP / "Liuliangbu/Sources/Store/ProcessTrafficReader.swift"
    sampler = APP / "Liuliangbu/Sources/Store/AppTrafficSampler.swift"
    overview = APP / "Liuliangbu/Sources/Views/OverviewView.swift"
    if reader.is_file() and sampler.is_file() and overview.is_file():
        reader_text = reader.read_text(encoding="utf-8")
        sampler_text = sampler.read_text(encoding="utf-8")
        overview_text = overview.read_text(encoding="utf-8")

        # The real path drives the system per-process tool, not invented numbers.
        check("/usr/bin/nettop" in reader_text, "per-process reader uses the system nettop tool")
        check("bytes_in" in reader_text and "bytes_out" in reader_text,
              "per-process reader parses the real byte counters")
        check("ProcessTrafficError" in reader_text,
              "per-process reader reports failures as typed errors")

        # The sampler must distinguish measured from unavailable.
        check("case measuring" in sampler_text and "case unavailable" in sampler_text,
              "per-app sampler has explicit measuring / unavailable states")
        check("apps.live.unavailable" in overview_text,
              "overview shows an explicit unavailable notice")

        # No invented per-app numbers.
        for invented in ("Safari", "Messages", "PlaceholderData"):
            check(invented not in sampler_text and invented not in overview_text,
                  f"per-app view does not hard-code placeholder app '{invented}'")

    # 7 ── Milestone 2: history is persisted locally and period-driven
    print("\n[7] Local history (today / week / month + hourly distribution)")
    history_models = APP / "Liuliangbu/Sources/Store/HistoryModels.swift"
    history_recorder = APP / "Liuliangbu/Sources/Store/HistoryRecorder.swift"
    history_query = APP / "Liuliangbu/Sources/Store/HistoryQuery.swift"
    local_store = APP / "Liuliangbu/Sources/Store/LocalStore.swift"
    if history_models.is_file() and history_recorder.is_file() \
            and history_query.is_file() and local_store.is_file():
        models_text = history_models.read_text(encoding="utf-8")
        recorder_text = history_recorder.read_text(encoding="utf-8")
        query_text = history_query.read_text(encoding="utf-8")
        store_text = local_store.read_text(encoding="utf-8")

        check("@Model" in models_text and "class HourlyUsage" in models_text,
              "machine-wide hourly history model exists")
        check("class AppHourlyUsage" in models_text,
              "per-app hourly history model exists")
        check("context.insert" in recorder_text and "context.save" in recorder_text,
              "history recorder writes into the local SwiftData context")
        check("HourlyUsage.self" in store_text and "AppHourlyUsage.self" in store_text,
              "local store's schema includes the history models")
        check("case .today" in recorder_text and "case .week" in recorder_text
              and "case .month" in recorder_text,
              "history period boundaries cover today / week / month")
        check("HourlyBucket" in query_text, "history query builds an hourly distribution")

    # 8 ── Localization keys used in Swift actually exist
    print("\n[8] Every L.t(\"key\") used in Swift exists in all three languages")
    en_table = tables.get("English", {})
    used_keys: set[str] = set()
    for swift in swift_files:
        for match in re.finditer(r'L\.t\("([A-Za-z0-9._]+)"\)',
                                 swift.read_text(encoding="utf-8")):
            used_keys.add(match.group(1))
    check(len(used_keys) > 0, "found L.t(...) keys in the Swift sources")
    if en_table:
        unknown = sorted(used_keys - set(en_table))
        check(not unknown,
              "no L.t(...) key is missing from the English table"
              + (f" (unknown: {', '.join(unknown)})" if unknown else ""))
        for label, table in tables.items():
            if label == "English":
                continue
            missing_used = sorted(used_keys - set(table))
            check(not missing_used,
                  f"{label}: no L.t(...) key is missing from the table"
                  + (f" (missing: {', '.join(missing_used)})" if missing_used else ""))

    # 9 ── Still local-only: no networking code, no upload of traffic data
    print("\n[9] Local-only (no networking / no upload)")
    network_markers = ("URLSession", "NWConnection", "CFStreamCreate", "URLRequest")
    network_hits: list[str] = []
    for swift in swift_files:
        text = swift.read_text(encoding="utf-8")
        if any(marker in text for marker in network_markers):
            network_hits.append(str(swift.relative_to(APP)))
    check(not network_hits,
          "no networking calls in the Swift sources"
          + (f" (found in: {', '.join(network_hits)})" if network_hits else ""))
    reader_text = reader.read_text(encoding="utf-8") if reader.is_file() else ""
    check("Process()" in reader_text,
          "the system per-process tool is launched locally with Process()")

    # ── 10 ── Milestone 3: domain view (real path, honest unavailable state)
    print("\n[10] Domain view (real collection path, honest fallback)")
    domain_reader_path = APP / "Liuliangbu/Sources/Store/DomainTrafficReader.swift"
    domain_reader = domain_reader_path.read_text(encoding="utf-8") if domain_reader_path.is_file() else ""
    check("/usr/bin/nettop" in domain_reader,
          "domain counters come from the system nettop tool")
    check("Process()" in domain_reader,
          "the domain reader launches nettop locally with Process()")
    check("-m" in domain_reader and "tcp,udp" in domain_reader,
          "nettop is asked for per-connection rows (tcp,udp)")
    check("DomainTrafficError" in domain_reader,
          "domain reader reports typed failures instead of inventing numbers")
    check("getnameinfo" in domain_reader,
          "remote addresses are resolved with the local resolver (getnameinfo)")

    domain_sampler_path = APP / "Liuliangbu/Sources/Store/DomainTrafficSampler.swift"
    domain_sampler = domain_sampler_path.read_text(encoding="utf-8") if domain_sampler_path.is_file() else ""
    check("case unavailable" in domain_sampler,
          "domain sampler has an explicit unavailable state")
    check("case measuring" in domain_sampler,
          "domain sampler has a measuring state")
    check("AppWebsiteMappingState" in domain_sampler,
          "app-to-website mapping is modelled as a state, not asserted")

    domain_view_path = APP / "Liuliangbu/Sources/Views/DomainView.swift"
    domain_view = domain_view_path.read_text(encoding="utf-8") if domain_view_path.is_file() else ""
    check("domain.live.unavailable" in domain_view,
          "domain screen shows the unavailable message instead of numbers")
    check("domain.appWebsite.unavailable" in domain_view,
          "domain screen marks the app-to-website mapping unavailable")
    check("monitor.domainSampler" in domain_view,
          "domain screen reads the live domain sampler")
    check("domainRollups" in domain_view,
          "domain screen reads local domain history")

    # ── 11 ── Milestone 3: proxy / VPN attribution
    print("\n[11] Proxy / VPN attribution (real path, honest unavailable state)")
    proxy_reader_path = APP / "Liuliangbu/Sources/Store/ProxyAttributionReader.swift"
    proxy_reader = proxy_reader_path.read_text(encoding="utf-8") if proxy_reader_path.is_file() else ""
    check("case unavailable" in proxy_reader,
          "attribution has an explicit unavailable case")
    check('"/sbin/route"' in proxy_reader,
          "attribution reads the system default route with route(8)")
    check("CFNetworkCopySystemProxySettings" in proxy_reader,
          "attribution reads the system proxy settings locally")
    check("utun" in proxy_reader,
          "attribution recognises tunnel interfaces (utun, ppp, …)")
    check("unavailable(reason:" in proxy_reader,
          "attribution carries the reason it could not be read")

    proxy_sampler_path = APP / "Liuliangbu/Sources/Store/ProxyAttributionSampler.swift"
    proxy_sampler = proxy_sampler_path.read_text(encoding="utf-8") if proxy_sampler_path.is_file() else ""
    check("ProxyAttributionReader.read()" in proxy_sampler,
          "the proxy sampler calls the real attribution reader")
    check("unavailable(reason:" in proxy_sampler,
          "the proxy sampler starts in the unavailable state")

    monitor_path = APP / "Liuliangbu/Sources/Store/TrafficMonitor.swift"
    monitor_text = monitor_path.read_text(encoding="utf-8") if monitor_path.is_file() else ""
    check("domainSampler" in monitor_text and "proxySampler" in monitor_text,
          "the traffic monitor owns the domain and proxy samplers")
    check("recordDomainSample" in monitor_text and "recordAttribution" in monitor_text,
          "the monitor records domain and attribution history")
    check("menuBarLabel" in (APP / "Liuliangbu/Sources/LiuliangbuApp.swift").read_text(encoding="utf-8"),
          "the menu bar still shows the whole-Mac live rate")

    # ── 12 ── Milestone 3: domain history & window wiring
    print("\n[12] Domain history and window wiring")
    check("DomainHourlyUsage" in (APP / "Liuliangbu/Sources/Store/DomainHistoryModels.swift").read_text(encoding="utf-8"),
          "per-domain hourly history model exists")
    check("AttributionHourlyUsage" in (APP / "Liuliangbu/Sources/Store/DomainHistoryModels.swift").read_text(encoding="utf-8"),
          "hourly attribution model exists")
    store_path = APP / "Liuliangbu/Sources/Store/LocalStore.swift"
    store_text = store_path.read_text(encoding="utf-8") if store_path.is_file() else ""
    check("DomainHourlyUsage.self" in store_text and "AttributionHourlyUsage.self" in store_text,
          "the local store's schema includes the domain history models")
    recorder_path = APP / "Liuliangbu/Sources/Store/HistoryRecorder.swift"
    recorder_text = recorder_path.read_text(encoding="utf-8") if recorder_path.is_file() else ""
    check("recordDomainSample" in recorder_text and "recordAttribution" in recorder_text,
          "the history recorder writes domain and attribution rows")
    main_view_path = APP / "Liuliangbu/Sources/Views/MainContentView.swift"
    main_view = main_view_path.read_text(encoding="utf-8") if main_view_path.is_file() else ""
    check("DomainView(monitor:" in main_view and "OverviewView(monitor:" in main_view,
          "the main window shows both the Overview and the Domains screen")
    app_text = (APP / "Liuliangbu/Sources/LiuliangbuApp.swift").read_text(encoding="utf-8")
    check("MainContentView(monitor:" in app_text,
          "the main window hosts the screen switcher")
    menu_text = (APP / "Liuliangbu/Sources/MenuBar/MenuBarContentView.swift").read_text(encoding="utf-8")
    check("menubar.openDomains" in menu_text,
          "the menu bar menu has an entry that opens the domain view")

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
