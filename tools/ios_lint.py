#!/usr/bin/env python3
# =============================================================================
# ARMOR-IOS-CONTROL - tools/ios_lint.py
# Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
# GPL-3.0-or-later - see LICENSE
# =============================================================================
"""Checks of the iPhone app that need no Mac: the structure of the project, the eight language
tables against the phrases the Swift sources use, the HTTP paths against the contract of the
server (the Android client's list of paths, when the repository sits next to it), the permissions
and the secrets that must never be in the sources. The Swift tests of ArmorCore run with
`swift test` where a Swift toolchain exists (Linux or macOS)."""
from __future__ import annotations

import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LANGS = ("en", "de", "fr", "it", "ja", "zh", "pt")
TABLES = ROOT / "Sources" / "ArmorCore" / "Resources" / "i18n"
SWIFT_DIRS = (ROOT / "Sources", ROOT / "App", ROOT / "NoticeService")
PHRASE = re.compile(r'\btrf?\(\s*"((?:[^"\\]|\\.)*)"')
LITERAL = re.compile(r'"((?:[^"\\]|\\.)*)"')

REQUIRED = (
    "Package.swift", "project.yml", "armor.project.json", "CHANGELOG.md", "LICENSE", ".gitignore",
    "Sources/ArmorCore/ArmorApi.swift", "Sources/ArmorCore/ArmorApiClient.swift", "Sources/ArmorCore/ArmorController.swift",
    "Sources/ArmorCore/AlarmCodes.swift", "Sources/ArmorCore/Resources/alarm_codes.json", "Sources/ArmorCore/AlarmFacts.swift", "Sources/ArmorCore/Resources/alarm_facts.json", "Sources/ArmorCore/DeviceLock.swift", "Sources/ArmorCore/Tr.swift", "Sources/ArmorCore/Trust.swift", "Sources/ArmorCore/Reach.swift",
    "App/ArmorApp.swift", "App/AppModel.swift", "App/RootView.swift", "App/LoginView.swift", "App/HomeView.swift", "App/AlarmsView.swift", "App/AlarmDetailView.swift",
    "App/CamerasView.swift", "App/AssistantView.swift", "App/MoreView.swift", "App/LockedView.swift", "App/HelpView.swift",
    "App/Platform/BiometricAuth.swift", "App/Platform/KeychainSecrets.swift", "App/Platform/TrustDelegate.swift", "App/Platform/Push.swift",
    "App/Resources/Assets.xcassets/Contents.json",
)
INFO_LANGS = ("en", "es", "de", "fr", "it", "ja", "zh-Hans", "pt-PT")
REQUIRED_PLIST_KEYS = ("NSFaceIDUsageDescription", "NSLocalNetworkUsageDescription", "NSBluetoothAlwaysUsageDescription", "NSCameraUsageDescription", "NSMicrophoneUsageDescription", "NSAllowsLocalNetworking", "CFBundleLocalizations")
FORBIDDEN = (
    (re.compile(r"NSAllowsArbitraryLoads"), "App Transport Security is opened wide"),
    (re.compile(r'(?i)password\s*[:=]\s*"[^"$\\]{3,}"'), "a literal password"),
    (re.compile(r"(?i)rtsp://"), "an RTSP address: the app never knows the camera"),
    (re.compile(r"(?i)print\(.*(password|pin|cookie|token)"), "a log line that may print a secret"),
)


def swift_files() -> list[Path]:
    return [p for base in SWIFT_DIRS for p in sorted(base.rglob("*.swift"))]


def unescape(text: str) -> str:
    return text.replace('\\"', '"').replace("\\\\", "\\").replace("\\n", "\n")


def phrases() -> dict[str, list[str]]:
    """Every Spanish phrase the sources send through tr/trf, and where."""
    found: dict[str, list[str]] = {}

    def add(text: str, where: str) -> None:
        found.setdefault(unescape(text), []).append(where)

    for path in swift_files():
        rel = str(path.relative_to(ROOT)).replace("\\", "/")
        source = path.read_text(encoding="utf-8")
        for match in PHRASE.finditer(source):
            add(match.group(1), rel)
        if rel.endswith("AlarmText.swift"):
            for match in re.finditer(r'^\s+"[a-z_0-9]+":\s*"((?:[^"\\]|\\.)*)",\s*$', source, re.M):
                add(match.group(1), rel)
        if rel.endswith("Reports.swift"):
            # the refusals of a report are the keys of the table: the screen turns them into the language of the person
            for match in re.finditer(r'return "((?:[^"\\]|\\.)*)"', source):
                add(match.group(1), rel)
        if rel.endswith("HelpView.swift"):
            block = source.split("static let topics", 1)[1].split("\n    ]", 1)[0]
            for line in block.splitlines():
                literals = LITERAL.findall(line)
                if len(literals) == 2:
                    for literal in literals:
                        add(literal, rel)
    return found


def check_structure(problems: list[str]) -> None:
    for name in REQUIRED:
        if not (ROOT / name).is_file():
            problems.append(f"missing file: {name}")
    for code in INFO_LANGS:
        strings = ROOT / "App" / "Resources" / f"{code}.lproj" / "InfoPlist.strings"
        if not strings.is_file():
            problems.append(f"missing InfoPlist.strings for {code}")
        else:
            text = strings.read_text(encoding="utf-8")
            if any(key not in text for key in ("NSFaceIDUsageDescription", "NSLocalNetworkUsageDescription", "NSBluetoothAlwaysUsageDescription", "NSCameraUsageDescription", "NSMicrophoneUsageDescription")):
                problems.append(f"{code}: InfoPlist.strings without the Face ID, local network, Bluetooth, camera or microphone text")
    project = (ROOT / "project.yml").read_text(encoding="utf-8") if (ROOT / "project.yml").is_file() else ""
    for key in REQUIRED_PLIST_KEYS:
        if key not in project:
            problems.append(f"project.yml lacks {key}")
    if "NSAllowsArbitraryLoads" in project:
        problems.append("project.yml opens App Transport Security wide")
    package = (ROOT / "Package.swift").read_text(encoding="utf-8") if (ROOT / "Package.swift").is_file() else ""
    for needle in ("ArmorCore", "ArmorCoreTests", "swift-tools-version"):
        if needle not in package:
            problems.append(f"Package.swift lacks {needle}")
    # the package must stay free of UI frameworks so that it builds and is tested on Linux
    for path in sorted((ROOT / "Sources").rglob("*.swift")):
        text = path.read_text(encoding="utf-8")
        if re.search(r"^import (SwiftUI|UIKit|LocalAuthentication|Security|CryptoKit|Combine)\b", text, re.M):
            problems.append(f"{path.relative_to(ROOT)}: ArmorCore must not import a platform framework")
    tests = list((ROOT / "Tests" / "ArmorCoreTests").glob("*Tests.swift"))
    if len(tests) < 8:
        problems.append("fewer than eight test files in Tests/ArmorCoreTests")


# the workflows clone the watch from the server and the owner they run on, next to this folder
WATCH_CLONE = re.compile(r'git clone [^\n]*/ARMOR-WATCH\.git"? \.\./ARMOR-WATCH(?![\w-])')


def check_watch(problems: list[str]) -> None:
    """The Apple Watch app (the sources live in ARMOR-WATCH) travels inside the app of the phone: the project describes it, embeds it and gives it the same identity and build number and the version of ARMOR-WATCH."""
    project = (ROOT / "project.yml").read_text(encoding="utf-8") if (ROOT / "project.yml").is_file() else ""
    phone, _, watch = project.partition("\n  ArmorWatch:\n")
    if not watch:
        problems.append("project.yml has no ArmorWatch target (the Apple Watch app inside the app of the phone)")
        return
    if "target: ArmorWatch" not in phone or "embed: true" not in phone:
        problems.append("the ARMOR target does not embed the ArmorWatch target")
    if "platform: watchOS" not in watch or "WKApplication: true" not in watch:
        problems.append("the ArmorWatch target is not a watchOS application")
    if "WKCompanionAppBundleIdentifier: es.electrohobby3d.armor.ios\n" not in watch or "PRODUCT_BUNDLE_IDENTIFIER: es.electrohobby3d.armor.ios.watchkitapp" not in watch:
        problems.append("the bundle identifiers of the watch app are not those of a companion of es.electrohobby3d.armor.ios")
    if "WKRunsIndependentlyOfCompanionApp" in watch or "NSAppTransportSecurity" in watch:
        problems.append("the watch app must not run on its own nor open the network: the phone is the only side that talks to the server")
    if "../ARMOR-WATCH/watchos" not in project:
        problems.append("project.yml does not point to the sources of ARMOR-WATCH")
    for code in INFO_LANGS:
        if code not in re.search(r"CFBundleLocalizations: \[([^\]]*)\]", watch).group(1):  # type: ignore[union-attr]
            problems.append(f"the watch app lacks the language {code}")
    # the build number is the one of the phone; the marketing version is the one of ARMOR-WATCH (its manifest), and the two keys of the watch agree with each other
    for key in ("CURRENT_PROJECT_VERSION", "CFBundleVersion"):
        phone_value = re.search(rf'{key}: "([^"]+)"', phone)
        watch_value = re.search(rf'{key}: "([^"]+)"', watch)
        if not phone_value or not watch_value or phone_value.group(1) != watch_value.group(1):
            problems.append(f"{key} of the watch app is not the one of the app of the phone")
    # one build number, written once: the bundle takes the one of the settings
    if set(re.findall(r'CFBundleVersion: "([^"]+)"', project)) != {"$(CURRENT_PROJECT_VERSION)"}:
        problems.append("CFBundleVersion must be $(CURRENT_PROJECT_VERSION) in every target")
    marketing = {key: (re.search(rf'{key}: "([^"]+)"', watch) or [None, None])[1] for key in ("CFBundleShortVersionString", "MARKETING_VERSION")}
    if marketing["CFBundleShortVersionString"] is None or marketing["CFBundleShortVersionString"] != marketing["MARKETING_VERSION"]:
        problems.append("CFBundleShortVersionString and MARKETING_VERSION of the watch app differ")
    sibling = ROOT.parent / "ARMOR-WATCH" / "armor.project.json"
    if sibling.is_file() and marketing["MARKETING_VERSION"]:
        wanted = json.loads(sibling.read_text(encoding="utf-8")).get("version")
        if wanted != marketing["MARKETING_VERSION"]:
            problems.append(f"the version of the watch app ({marketing['MARKETING_VERSION']}) is not the one of ARMOR-WATCH ({wanted})")
    # every job that makes the Xcode project needs the sources of the watch next to this folder
    for flow in sorted((ROOT / ".github" / "workflows").glob("*.yml")):
        text = flow.read_text(encoding="utf-8")
        if "xcodegen generate" in text and not WATCH_CLONE.search(text):
            problems.append(f"{flow.name} makes the Xcode project without fetching ARMOR-WATCH")


def check_no_critical_alerts(problems: list[str]) -> None:
    """The app never asks Apple for critical alerts: no entitlement for them, no critical sound, and a critical notice is time-sensitive."""
    project = (ROOT / "project.yml").read_text(encoding="utf-8") if (ROOT / "project.yml").is_file() else ""
    if "usernotifications.critical-alerts" in project:
        problems.append("project.yml declares the critical alerts entitlement, which is not asked for")
    for path in sorted((ROOT / "App").glob("*.swift")) + sorted((ROOT / "NoticeService").glob("*.swift")):
        if re.search(r"criticalSoundNamed|defaultCritical|criticalSound\(", path.read_text(encoding="utf-8")):
            problems.append(f"{path.name} plays a critical-alert sound")
    if "interruptionLevel = critical ? .timeSensitive : .active" not in (ROOT / "App" / "AppModel.swift").read_text(encoding="utf-8"):
        problems.append("a critical notice is not delivered as time-sensitive in AppModel.swift")


def check_notice_service(problems: list[str]) -> None:
    """The notification service extension travels inside the app, with its version and build number, and shares one app group with it."""
    project = (ROOT / "project.yml").read_text(encoding="utf-8") if (ROOT / "project.yml").is_file() else ""
    phone, _, rest = project.partition("\n  ArmorNoticeService:\n")
    service = rest.partition("\n  ARMORTests:\n")[0]
    if not service or "target: ArmorNoticeService" not in phone:
        problems.append("project.yml has no ArmorNoticeService target embedded in the ARMOR target")
        return
    if "type: app-extension" not in service or "com.apple.usernotifications.service" not in service:
        problems.append("ArmorNoticeService is not a notification service extension")
    if "PRODUCT_BUNDLE_IDENTIFIER: es.electrohobby3d.armor.ios.notices" not in service:
        problems.append("the bundle identifier of the notice service is not inside the one of the app")
    for key in ("CFBundleShortVersionString", "MARKETING_VERSION", "CURRENT_PROJECT_VERSION", "CFBundleVersion"):
        own = re.search(rf'{key}: "([^"]+)"', service)
        app = re.search(rf'{key}: "([^"]+)"', phone)
        if not own or not app or own.group(1) != app.group(1):
            problems.append(f"{key} of the notice service is not the one of the app")
    group = re.search(r'appGroup = "([^"]+)"', (ROOT / "Sources" / "ArmorCore" / "NoticeActions.swift").read_text(encoding="utf-8"))
    if not group or phone.count(f"[{group.group(1)}]") != 1 or service.count(f"[{group.group(1)}]") != 1:
        problems.append("the app group of the code is not in the entitlements of the app and of the notice service")
    # what the extension shows is decided in ArmorCore, where the tests are; the extension only applies it
    code = (ROOT / "NoticeService" / "NotificationService.swift").read_text(encoding="utf-8")
    if "NoticePrivacy.pushFace(" not in code:
        problems.append("the notice service does not take the words of a hidden push from NoticePrivacy.pushFace")
    if "UNNotificationServiceExtension" not in code or "contentHandler(" not in code:
        problems.append("the notice service is not a notification service extension that hands the notice back")
    if re.search(r"URLSession|URLRequest|NWConnection", code):
        problems.append("the notice service must open no network connection")


# a Swift interpolation, with one level of parentheses inside: \(name) or \(Self.part(id))
INTERPOLATION = re.compile(r"\\\((?:[^()]|\([^()]*\))*\)")
HOLE = re.compile(r"%(?:\d+\$)?[sd]")


def holes(text: str) -> int:
    return len(HOLE.findall(text))


def check_languages(problems: list[str]) -> None:
    tables: dict[str, dict[str, str]] = {}
    for code in LANGS:
        path = TABLES / f"{code}.json"
        if not path.is_file():
            problems.append(f"missing language table {code}.json")
            continue
        tables[code] = json.loads(path.read_text(encoding="utf-8"))
    used = phrases()
    if not used:
        problems.append("no phrases found in the sources")
    for code, table in tables.items():
        for phrase in used:
            if phrase not in table:
                problems.append(f"{code}: no translation for {phrase[:70]!r} ({used[phrase][0]})")
            elif not table[phrase].strip():
                problems.append(f"{code}: empty translation for {phrase[:70]!r}")
            elif holes(phrase) != holes(table[phrase]):
                problems.append(f"{code}: the holes of {phrase[:70]!r} changed in translation")
        for phrase in table:
            if phrase not in used:
                problems.append(f"{code}: phrase no longer used: {phrase[:70]!r}")
    # the portuguese of the tables is the one of Portugal: a few words that only Brazil uses
    brazilian = re.compile(r"\b(você|vocês|celular|tela|arquivo|usuário|senha)\b", re.I)
    for text in tables.get("pt", {}).values():
        if brazilian.search(text):
            problems.append(f"pt: Brazilian wording in {text[:60]!r}")
    # no hard-coded user-facing text in the screens outside tr()
    allowed = {"A.R.M.O.R.", "armor-pin:…", "bypass", "192.168.0.180", "https://casa.duckdns.org"}
    for path in sorted((ROOT / "App").glob("*.swift")):
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            for pattern in (r'\bText\(\s*"', r'\bButton\(\s*"', r'\bToggle\(\s*"', r'\bLabel\(\s*"', r'navigationTitle\(\s*"'):
                match = re.search(pattern + r'([^"]*)"', line)
                shown = INTERPOLATION.sub("", match.group(1)) if match else ""
                if match and re.search(r"[A-Za-zÁ-ú]{3,}", shown) and match.group(1) not in allowed:
                    problems.append(f"{path.name}:{number}: text outside tr(): {match.group(1)[:40]!r}")


def check_alarm_codes(problems: list[str]) -> None:
    """The table of alarm codes is the one of ARMOR-COMMON, with every code in the eight languages."""
    path = ROOT / "Sources" / "ArmorCore" / "Resources" / "alarm_codes.json"
    if not path.is_file():
        return
    table = json.loads(path.read_text(encoding="utf-8")).get("codes", {})
    if len(table) < 58:
        problems.append(f"the table of alarm codes has {len(table)} codes (58 or more expected)")
    for code, texts in table.items():
        for language in ("en", "es", "de", "fr", "it", "ja", "zh", "pt"):
            if not str(texts.get(language, "")).strip():
                problems.append(f"alarm code {code} has no text in {language}")
    shared = ROOT.parent / "ARMOR-COMMON" / "src" / "armor_common" / "alarm_codes.json"
    if shared.is_file() and normalised(shared) != normalised(path):
        problems.append("the table of alarm codes differs from the one in ARMOR-COMMON")


def check_alarm_facts(problems: list[str]) -> None:
    """The labels of the facts of an alarm are the table of ARMOR-COMMON, with every fact in the eight languages."""
    path = ROOT / "Sources" / "ArmorCore" / "Resources" / "alarm_facts.json"
    if not path.is_file():
        return
    table = json.loads(path.read_text(encoding="utf-8")).get("facts", {})
    if len(table) < 50:
        problems.append(f"the table of alarm facts has {len(table)} facts (50 or more expected)")
    for key, texts in table.items():
        for language in ("en", "es", "de", "fr", "it", "ja", "zh", "pt"):
            if not str(texts.get(language, "")).strip():
                problems.append(f"alarm fact {key} has no label in {language}")
    helps = json.loads(path.read_text(encoding="utf-8")).get("help", {})
    if len(helps) < 11:
        problems.append(f"the table of alarm facts has {len(helps)} help texts (11 or more expected)")
    for code, texts in helps.items():
        for language in ("en", "es", "de", "fr", "it", "ja", "zh", "pt"):
            if not str(texts.get(language, "")).strip():
                problems.append(f"alarm help {code} has no text in {language}")
    shared = ROOT.parent / "ARMOR-COMMON" / "src" / "armor_common" / "alarm_facts.json"
    if shared.is_file() and normalised(shared) != normalised(path):
        problems.append("the table of alarm facts differs from the one in ARMOR-COMMON")


def normalised(path: Path) -> str:
    return path.read_text(encoding="utf-8").replace(chr(13) + chr(10), chr(10))


def server_paths_of_swift() -> set[str]:
    paths: set[str] = set()
    source = (ROOT / "Sources/ArmorCore/ArmorApiClient.swift").read_text(encoding="utf-8")
    for match in re.finditer(r'"(/api/v1/[^"?]*)', source):
        paths.add(INTERPOLATION.sub("{}", match.group(1)))
    return paths


def check_contract(problems: list[str]) -> None:
    """Every path the app calls is a path the Android client calls too (the two clients speak the same contract), and the contract of COMMON knows it when the sibling is there."""
    android = ROOT.parent / "ARMOR-ANDROID-CONTROL" / "app/src/main/java/es/electrohobby3d/armor/network/ArmorApiClient.kt"
    watch = ROOT.parent / "ARMOR-WATCH" / "armor.project.json"
    # a run that says it compares against the other clients fails when one of them is not there, instead of passing having compared nothing
    if os.environ.get("ARMOR_REQUIRE_CLIENTS") == "1":
        problems.extend(f"{sibling.relative_to(ROOT.parent).parts[0]} is not next to this repository" for sibling in (android, watch) if not sibling.is_file())
    swift = server_paths_of_swift()
    if not swift:
        problems.append("no API paths found in ArmorApiClient.swift")
        return
    if android.is_file():
        known = set()
        # the placeholders go first: one may hold quotes of its own, such as ${if (start) "start" else "stop"}
        for match in re.finditer(r'"(/api/v1/[^"?]*)', re.sub(r"\$\{[^{}\n]*\}", "{}", android.read_text(encoding="utf-8"))):
            known.add(match.group(1).rstrip("/"))
        for path in sorted(swift):
            if path.rstrip("/") not in known:
                problems.append(f"the app calls {path}, which the Android client does not")
    openapi = ROOT.parent / "ARMOR-COMMON" / "openapi" / "armor-server.yaml"
    if openapi.is_file():
        text = openapi.read_text(encoding="utf-8")
        for path in sorted(swift):
            head = path.split("{", 1)[0].rstrip("/")
            if head not in text:
                problems.append(f"{path} is not in the OpenAPI of ARMOR-COMMON")


def check_secrets(problems: list[str]) -> None:
    for path in swift_files():
        text = path.read_text(encoding="utf-8")
        for pattern, why in FORBIDDEN:
            if pattern.search(text):
                problems.append(f"{path.relative_to(ROOT)}: {why}")
    if list(ROOT.rglob("GoogleService-Info.plist")):
        problems.append("GoogleService-Info.plist must not be in the repository")


def check_public_text(problems: list[str]) -> None:
    banned = re.compile(r"(?i)\b(claude|anthropic|auditor[ií]a|SONNET)\b")
    for path in sorted(ROOT.rglob("*")):
        if not path.is_file() or any(part in {".git", ".build", ".swiftpm", "__pycache__"} for part in path.parts):
            continue
        if path.suffix in {".swift", ".md", ".yml", ".yaml", ".json", ".py", ".strings", ".txt", ".svg"} and path.name != "ios_lint.py":
            if banned.search(path.read_text(encoding="utf-8", errors="ignore")):
                problems.append(f"{path.relative_to(ROOT)}: wording that does not belong in a public repository")


def main() -> int:
    problems: list[str] = []
    check_structure(problems)
    check_watch(problems)
    check_notice_service(problems)
    check_no_critical_alerts(problems)
    check_languages(problems)
    check_contract(problems)
    check_alarm_codes(problems)
    check_alarm_facts(problems)
    check_secrets(problems)
    check_public_text(problems)
    if problems:
        for problem in problems:
            print(f"IOS_LINT=FAIL {problem}", file=sys.stderr)
        print(f"IOS_LINT=FAIL {len(problems)} problems", file=sys.stderr)
        return 1
    used = phrases()
    print(f"IOS_LINT=PASS {len(swift_files())} Swift files, {len(used)} phrases in {len(LANGS) + 1} languages, {len(server_paths_of_swift())} server paths")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
