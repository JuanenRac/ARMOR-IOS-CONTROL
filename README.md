<!-- =============================================================================
ARMOR-IOS-CONTROL
Copyright (C) JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
GPL-3.0-or-later - see LICENSE
============================================================================= -->

<p align="center">
  <img src="images/ARMOR_BANNER.svg" alt="ARMOR-IOS-CONTROL banner" width="100%">
</p>

# 📱 ARMOR-IOS-CONTROL

<p align="center">
  🇺🇸 <b>English</b> |
  <a href="README_spa.md">🇪🇸 Español</a> |
  <a href="README_fra.md">🇫🇷 Français</a> |
  <a href="README_ita.md">🇮🇹 Italiano</a> |
  <a href="README_deu.md">🇩🇪 Deutsch</a> |
  <a href="README_zho.md">🇨🇳 简体中文</a> |
  <a href="README_jpn.md">🇯🇵 日本語</a> |
  <a href="README_por.md">🇵🇹 Português</a>
</p>

### iPhone operator client for ARMOR-SERVER: status, arming, alarms, alarm panels, cameras and the assistant, in eight languages

<p align="center">
  <img src="https://img.shields.io/badge/License-GPL%203.0--or--later-blue.svg" alt="GPL 3.0 or later">
  <img src="https://img.shields.io/badge/Language-Swift-f05138.svg" alt="Language">
  <img src="https://img.shields.io/badge/UI-SwiftUI-0a84ff.svg" alt="UI">
  <img src="https://img.shields.io/badge/Languages-8-00E5FF.svg" alt="Languages">
  <img src="https://img.shields.io/badge/Tests-731%20passing-2ea44f.svg" alt="Tests">
  <img src="https://img.shields.io/badge/Version-0.1.9-0f6cbd.svg" alt="Version">
  <img src="https://img.shields.io/badge/Maturity-scaffolding-FFB020.svg" alt="Maturity">
</p>

---

**Honesty check - what runs today:** the rules of the app (server link, parsing, choice of address, lock of the phone, vault of the session, trust in the certificate, alarm policy, use cases, MJPEG cutting) are the Swift package `ArmorCore`, covered by 731 unit tests that run with `swift test` on macOS or Linux, and `tools/ios_lint.py` checks the structure, the eight language tables and the contract without a Mac. What is **not** proven yet: the SwiftUI screens and the parts that need an iPhone (Face ID, Keychain, certificate rules, live camera, push through Firebase) have not been built in Xcode or run on a device. The app also runs from end to end against a simulated server and a simulated watch, cuts and failures included (evidence: simulator).

---

## 📋 At a glance

| | |
|---|---|
| Version | `0.1.9` |
| Maturity | Scaffolding |
| Role | iPhone operator client for ARMOR-SERVER (family: Clients, parent: ARMOR-SERVER) |
| Stack | Swift 5.9+ / SwiftUI, iOS 16+ |
| Tests | 731 (`swift test`) |
| Languages | 8 (1793 phrases per language, checked by `ios_lint.py`) |
| Runs on | An iPhone with iOS 16+; the tests run on macOS or Linux |
| On real hardware | Not run on an iPhone or an Apple Watch yet; the rules are tested on Linux and the app runs against a simulated server and watch |
| Simulation | A simulated server (`SimulatedServer`) and a simulated watch (`SimulatedWatch`) let the app run end to end without hardware; scenario tests drive the real controller through them |
| License | GPL-3.0-or-later |

**Jump to:** [Overview](#-overview) · [Architecture](#-architecture) · [Security](#-security--safety) · [Interfaces](#-interfaces) · [Configuration](#-configuration) · [Quick start](#-quick-start) · [Testing](#-testing) · [Troubleshooting](#-troubleshooting) · [Structure](#-repository-structure) · [Related](#-related-projects)

## 🚦 Project status

Each line is one part of this repository and the light says how far it is today. It is written from what the repository can show (tests, builds, runs), not from what is planned.

🟢 Done and verified · 🟡 Works, with known limits · 🟠 Partly done or not verified yet · 🔴 Not done or not working

| Area | State | What it means here |
|---|---|---|
| Software | 🟡 | The rules of the app are a Swift package (`ArmorCore`) and the SwiftUI app is built for the simulator by the CI on macOS; it has not run on an iPhone. |
| Tests | 🟡 | 731 unit tests pass with `swift test` on macOS or Linux, and `tools/ios_lint.py` checks the structure, the eight language tables and the contract without a Mac; no test runs on a device. |
| Interface | 🟠 | The SwiftUI screens are built for the simulator by the CI on macOS but have not been run on an iPhone. |
| Hardware | 🟠 | It has not run on an iPhone or an Apple Watch; the app runs end to end against a simulated server and a simulated watch, cuts and failures included (evidence: simulator), and the test on a real iPhone and watch is still pending. |
| Security | 🟠 | The lock of the phone, the session vault and the trust in the certificate are rules tested on Linux; Face ID, the Keychain and the certificate rules have not run on a device. |
| Integration | 🟠 | Live camera and push through Firebase have not been tried; the server link and the parsing are tested against the shared contract. |
| Documentation | 🟡 | Eight languages and the changelog are up to date. |

## 🎯 Overview

* **Sign in with the server's own login:** the addresses of the house (at home and away), user and password; the password creates an HttpOnly session and is never kept on the phone; with **Remember me** the user name alone is kept (in the Keychain of this phone, never backed up). A **viewer** role only looks: every button that changes something is off.
* **Two addresses:** the private one on the home Wi-Fi, the one for away (a dynamic DNS name or the VPN) on mobile data; if one does not answer the other is tried, and the message says what failed.
* **Lock with the phone:** Face ID, Touch ID or the passcode before arming, disarming, silencing a siren, unlocking and the other critical orders (on by default only with Face ID or Touch ID), and, if you turn it on, to open the app. Your administrator can require it, never lower what you chose; a phone with no passcode is never shut out and the locked screen always offers signing in with the password. Optionally (off by default, with a warning) the saved session is readable only while the phone is unlocked.
* **Arm and disarm** after a check of what would be left blind or noisy, with the PIN to disarm; **alarms** to confirm, with a badge; the **alarm panels** (arm away or at home, disarm, silence the siren) and the **history**; **devices** with On / Off and a confirmation for circuits and critical ones.
* **The detail of an alarm:** the same as the Android app: the button Details of an alarm opens a sheet with its severity, source, time and state and every fact it carries with its label in the language of the app (the table is the one of the contract, read in the core library); a fact the table does not know is shown as it comes.
* **Cameras** through the server (the app never has a camera password): a grid where only the pictures on screen run, a full view with a pad to move the camera and a snapshot, and a stream asked for again with growing waits when it drops.
* **Notices you choose:** silence everything or show it without sound; switch severities and kinds off (a critical alarm is never hidden, except by the switch that silences all); a sound file of your own for each severity and each kind, with a play button; and the voice that says the alarms (woman, man, age, style, speed, low-severity notices), with a test button. A camera with two lenses in one picture is shown as two windows. The notices show while the app is open too (a banner and the sound of the notice); what you chose about hiding or silencing a notice still comes first.
* **The assistant:** written commands (the keyboard's microphone dictates) and, only if you switch it on in the settings (off by default), a spoken order with its own button, with a confirmation bound to you for arming and disarming, behind the lock.
* **Trust in the certificate:** the key of the installation's certificate is remembered the first time or paired with the QR of Studio; if it changes the connection is refused and you are told.
* **Eight languages** (English, Spanish, German, French, Italian, Japanese, Chinese and Portuguese of Portugal), chosen in *More > Language* or following the phone, with a help for every screen.
* **Set up a field node over Bluetooth, and its pairing code:** More > Set up a node finds the nodes that advertise, signs in with a user of the node or creates its administrator with the set-up code, and sets its name, Wi-Fi, address, broker and Bluetooth mode; afterwards it looks for the node again and says whether it joined the network or why it did not. It shows the QR code of a node (its name and the address of the server, no secret) and scans one with the camera. It follows the Android app; the rules are tested, the radio and the camera were not tried on an iPhone.
* **The health of the nodes:** More > Node health (operators and administrators) shows what every node reports (uptime, why it restarted, memory, link, last error) and the warnings the server raised, the nodes that need a look first.
* **Control of the nodes (administrators):** More > Node control restarts, pauses, resumes, puts on standby, identifies, asks a diagnostic from or switches maintenance on and off for one node or for all of them; the risky ones ask for the name of the node typed again, and each node's line shows how far it went. Nothing erases settings or credentials or turns a node off.
* **The configurator of a node, inside the app:** More > Set up nodes opens the node's own web page (by its address on the home network, or through the server from anywhere), restricted to that node. Saving a file from the page (the export of the settings) is not ported yet. When the server serves node panels from an origin of their own, the app asks it for a one-use ticket and opens the panel there, confirming your identity if the server asks for it.
* **The devices that connect, and the radar plan:** *Alarms > Connections* lists the devices and apps the server has seen; *More > Radar* draws the site as Studio designed it, in 2D, with the people the radars follow (the 3D view of the Android app is not ported yet).
* **Presence and a picture in the notice (both off until you choose):** a switch lets the phone tell the server only the word *home* or *away* when it crosses the circle of the reminder on leaving (the place never leaves the phone; the server needs its option "Presence by person" on); another adds the still picture of a camera that stopped answering to its notice, asked of your own server and never through a push service.
* **Hiding the text of the notices (off until you choose):** a notice then only says there is a new one, also with the phone unlocked; the text and the picture are seen on opening the app. The voice of the alarms then says only that there is a new notice. For the pushes that arrive with the app closed a notification service extension does it, and it needs a signature with the app group. Not tried on an iPhone.
* **Update the machine from the phone (administrators):** More > Update the machine shows whether the server and the helper allow it (off by default: nothing is offered while the switch is off), lists the programs that can be updated, previews the installed and the published versions with a single-use plan and a countdown, and applies it after you type the project name, with your proof of identity and the administrator's one-time code; the steps and the log of the job are followed live and every refusal of the server is said in plain words.
* **Arming modes of the server (Away, Home, Night):** while the server has the arming modes on (Studio, Configuration > Security), the arm button of the status screen opens a picker to arm in a mode, switch between them or disarm; a mode with nothing assigned asks to be confirmed, a change to a mode that defends less asks for the PIN like a disarm, and the status shows the mode in force. Arming from disarmed first runs the check before arming, as a plain arm does. With the modes off the app arms and disarms as before. It follows the Android app; the code and its tests are written and were not compiled or tried on an iPhone.
* **Solar, batteries and the electrical network, for administrators and operators:** More > Solar shows the sums (sun, consumption, state of charge, grid) and every inverter and battery with its numbers, cells, counters and event log; More > Electrical shows the grid input, the circuits and the DC buses with the transfer switches; More > Battery maintenance (administrators only) offers the simple operations on a Pylontech battery in two steps (the node checks, the screen shows exactly what will be done, and it is written only after the serial number is typed again). Screens ask again every few seconds, at a pace kept in a configuration file. It follows the Android app; the code and its tests are written and were not compiled or tried on an iPhone. Each battery module shows its state in icon, word and colour and every one of its cells (voltage and bar), with a soft pulse on a fault that stays still with Reduce Motion.
* **Weather, network, node finder, services and security:** More > Weather shows the weather of a place you choose (now, the rain of the next hour, 48 hours, ten days, air, pollen, sun and moon) with a live rain and cloud radar; only the coordinates of the place leave the phone, and the server is not involved. More > Network shows the internet, the devices, the outages and what changed; the Solar and Electrical screens carry a panel that finds nodes on the network. More > Services lists the programs and field nodes, running or not. More > Security manages the second factor of the account, the open sessions and how the server sees the phone (for administrators also the VPN into the house and the dynamic address; the private key of a device is shown once, never stored, and copying it is off unless the settings allow it). A solar, battery or electrical alarm opens its own screen from its detail. It follows the Android app; the code and its tests are written and were not compiled or tried on an iPhone.
* **The whole system on the status screen, and a window for alarms:** the status screen counts the nodes of every kind (radar, solar, electrical, alarm panel, wall panel), not only the radar nodes of the live stream, and a tap opens their health; while an alarm waits for a person a banner pulses over every screen but the alarms (red and fast for a critical one, amber for the rest, still when the phone is set for less motion), says which alarm is the worst and how many wait, and lets you open the alarms, confirm from the banner or close it until another alarm arrives. The phone also tells the server the language of the app when it registers for push, so the notice is written in it. It follows the Android app; the code and its tests are written and were not tried on an iPhone.
* **Open the camera from a notice, and a widget on its way:** a notice about a camera (one that stopped answering, or an alarm a camera raised) carries the action "Open camera"; touching it brings the app to the Cameras place with that camera in full screen. What a home-screen widget says (armed, disarmed or no data) is ready in the core in the eight languages, and its source waits in `docs/widget` until a Mac builds it as a target; like the tile of the Android app it only shows and opens the app, it never arms or disarms. It follows the Android app; the code and its tests are written and were not tried on an iPhone.
* **A trusted phone, off until you turn it on:** when the administrator allows it in Studio, a switch in More > Lock with the phone makes the phone create a key pair inside the Secure Enclave (it cannot be exported and works only while the phone is unlocked), register the public half with the server and renew the session by signing a one-time challenge instead of asking for the password and the code again. A phone the server no longer knows forgets its id, a locked phone tries again later, and turning the switch off or signing out makes the server forget the phone. It follows the Android app; the rules are tested with a fake server and a fake key, and the Secure Enclave itself was not tried on an iPhone.
* **The alarms on an Apple Watch, off by default:** a switch in the settings of the voice of the alarms sends the notices you would see (only the title and the text, never one you chose to hide) to a paired watch that runs the Apple Watch app of ARMOR-WATCH, which can confirm an alarm with one tap; the phone acts on that confirmation only for an alert it sent a moment ago, once, with its own session. The messages are the ones of the contract of ARMOR-WATCH, the same the Android app sends to a Wear OS watch, and are tested on a Mac in CI; the Apple Watch app travels inside this app (the Xcode project embeds it and CI builds both for the simulator), and none of it has run with a real watch.
* **Solar charts that fold away:** the Solar screen draws the history ARMOR-SERVER keeps of the whole bank, each pack, each battery and its cells, and each inverter, from 1 hour to 30 days, in sections the phone remembers. Built and tested by the CI only; not run on an iPhone.
* **Battery service mode (administrators and operators; not built yet: waiting for a Mac):** More > Battery service mode puts a group in service while a module is taken away for a while, for good, replaced, added or moved to another group or node, so that a group that stops reporting is not taken for broken. You open a session (the module from the list or by its sticker, read with the camera), follow the phases, read the warnings before the first step, answer the questions of the node and register a new battery only by reading its sticker (never typed, and never twice: a serial that is somewhere else is refused). A battery that moves is two linked sessions, and one left on the way is listed and warned of at the top. A battery with no readable serial gets a key you make up, starting with `SYN-`. The Apple Watch is told of every event, and the screen reminds you every hour when the time is over (never an alarm). Nothing is ever sent to a battery.

## 🧩 Role in A.R.M.O.R.

ARMOR-IOS-CONTROL is the iPhone's window on the same [ARMOR-SERVER](https://github.com/JuanenRac/ARMOR-SERVER) that [ARMOR-STUDIO](https://github.com/JuanenRac/ARMOR-STUDIO) and [ARMOR-ANDROID-CONTROL](https://github.com/JuanenRac/ARMOR-ANDROID-CONTROL) use: it reads and orders through it and nothing else, and it speaks the same contract as the Android app.

| Name | How | What for |
|---|---|---|
| ARMOR-SERVER | HTTP `/api/v1`, MJPEG | Everything the app reads and orders; the app talks to nothing else |
| ARMOR-ANDROID-CONTROL | same contract | `ios_lint.py` checks that the app calls only paths the Android client calls |
| ARMOR-STUDIO | QR | Pairs the key of the certificate of the installation |

## 🏛️ Architecture

<p align="center">
  <img src="images/architecture.svg" alt="ARMOR-IOS-CONTROL architecture: who calls it, what it holds and what it depends on" width="100%">
</p>

## 🔒 Security & Safety

| Threat | Defence |
|---|---|
| The password on the phone | Never kept: *Remember me* keeps the user name only, in the Keychain of this phone, never backed up; the session is an HttpOnly cookie of the server |
| A critical order with the phone in other hands | Face ID, Touch ID or the passcode before arming, disarming, silencing a siren, unlocking and the other critical orders; the administrator can require it, never lower what you chose; a phone with no passcode is never shut out |
| A changed or forged certificate | The key of the installation's certificate is remembered the first time or paired with the QR of Studio; if it changes the connection is refused and you are told |
| The password sent in clear | Plain HTTP only for a private-network or loopback address (`NSAllowsLocalNetworking`); anything else needs https and the app refuses to send the password otherwise |
| A camera password on the phone | The cameras pass through the server: the app has no camera password and no RTSP address |
| A viewer changes something | The *viewer* role only looks: every button that changes something is off; the server checks it again |
| The assistant arms or disarms by mistake | Written commands (the keyboard's microphone dictates), or a spoken order only if you switch it on (off by default); arming and disarming need a confirmation bound to you, behind the lock of the phone |

Permission texts (Face ID, local network, Bluetooth, camera, microphone and location, "always" included) exist in all eight languages. Location is asked only for the reminder on leaving home; it does not leave the phone, except the word home or away when you turn on sharing your presence. Nothing here has run on an iPhone: Face ID, the Keychain and the certificate rules are untested on a device. Read [docs/CLIENT_BOUNDARY.md](docs/CLIENT_BOUNDARY.md) and [SECURITY.md](SECURITY.md).

## 🔌 Interfaces

It is a client: it calls 86 paths of ARMOR-SERVER (`tools/ios_lint.py` counts them and checks that the Android client calls them too), and cuts the MJPEG stream of the cameras with its own parser (`MjpegParser.swift`).

| Part | What it sets |
|---|---|
| Two addresses | The private one on the home Wi-Fi and the one for away (a dynamic DNS name or the VPN) on mobile data; if one does not answer the other is tried, and the message says what failed (`Reach.swift`, `Connector.swift`) |
| Cameras | A grid where only the pictures on screen run, a full view with a pad to move the camera and a snapshot, and a stream asked for again with growing waits when it drops |
| Push | Alarms reach a closed app only through push (`Push.swift`, Firebase), and only when the server has push on and the installation brings its own `GoogleService-Info.plist`; not tried |

## ⚙️ Configuration

| Name | Value | What it sets |
|---|---|---|
| iOS | 16.0+ | Minimum version, set in `project.yml` |
| Xcode / Swift | 15+ / 5.9+ | To build the app / to run the tests |
| `MARKETING_VERSION`, `CURRENT_PROJECT_VERSION` | 0.1.9, 13 | The version of the app, from `project.yml` |
| `GoogleService-Info.plist` | for push | The installation's own file, never kept in the repository |
| `pins_strict_chain` | on | Also require that the chain of the server leads to the very certificate kept when it was paired (signed link by link); a pairing made before it was kept still works, with a notice. A switch in the certificate pairing panel turns it off |
| `scheme_memory` | on | Nothing is sent over plain http to a host that has answered over https; forgotten when the address is changed in the settings or the kept certificates are forgotten |

In the app: the two addresses, *Remember me*, the lock of the phone and the language (the eight languages or following the phone) in *More > Language*.

## 🚀 Quick start

**Requirements:** a Mac with Xcode 15+ and iOS 16+ to build the app; Swift 5.9+ (macOS or Linux) for the tests; Python 3.11 for the checks.

```sh
swift test                  # 731 tests of ArmorCore (macOS or Linux)
python tools/ios_lint.py    # structure, eight languages, contract (any system)
xcodegen generate           # then open ARMOR-IOS-CONTROL.xcodeproj in Xcode (on a Mac)
```

The Xcode project is made from `project.yml` with XcodeGen. Choose a signing team, add the app icon and, for push, the installation's `GoogleService-Info.plist` (never kept in the repository). See the [client boundary](docs/CLIENT_BOUNDARY.md).

**An iPhone without an Apple Developer account:** the manual workflow *iOS unsigned build* (Actions > Run workflow) builds the app for the simulator and packs an IPA with no signature; both are kept as artifacts, with their SHA-256 in the summary of the run. Download the IPA, check its checksum and sign it yourself with your Apple ID in AltStore or Sideloadly (My Apps > + > the IPA): the signature lasts 7 days and is renewed from the same tool, and push notifications do not work in a build signed that way. None of this has run on a real iPhone.

## 🧪 Testing

```sh
swift test                  # macOS or Linux
python tools/ios_lint.py    # any system, no Mac needed
python -I tools/armor_ci_validate.py
```

| Test file | Tests | What it covers |
|---|---|---|
| `ControllerTests.swift` | 15 | The use cases of the controller |
| `ClientTests.swift` | 15 | The link to the server and its parsing |
| `LockTests.swift` | 12 | The lock of the phone |
| `ModelsTests.swift` | 12 | The models read from the server |
| `ReachTests.swift` | 11 | The choice between the two addresses |
| `SecurityTests.swift` | 8 | The session vault and the trust in the certificate |
| `EndpointTests.swift`, `MjpegTests.swift`, `TranslatorTests.swift` | 7 + 10 + 7 | The address parsing, the MJPEG cutting and the translator |
| `ResponseLimitTests.swift` | 2 | The longest answer the app takes from a server |
| `SimulationScenarioTests.swift` | 18 | The app run end to end against a simulated server and a simulated watch: sign-in, arming, alarms, an alarm confirmed on the watch, cuts and refusals |
| `OpenCameraTests.swift`, `TrustedPhoneTests.swift`, `AlarmBannerTests.swift` | 8 + 18 + 10 | The camera action of a notice, the trusted phone (its rules, with a fake server and a fake key) and the alarm window |
| `ElevationFormTests.swift`, `QrImageTests.swift` | 3 + 5 | The sheet of the new proof of identity and the pairing QR code drawn and read back as a picture (the 5 of the QR need a Mac) |
| `NodeBleTests.swift`, `NodeHealthTests.swift` | 17 + 5 | The Bluetooth channel of a node (framing, requests, set-up code, settings, SHA-256) and the health of the nodes |
| `SessionAndScreensTests.swift` | 14 | The screens claim nothing unread: status and permissions read one by one, late alarms still going on, move between the two addresses, watch queue, push buttons |
| `NodeControlTests.swift`, `ConnectionsTests.swift`, `NodePanelTests.swift`, `SiteDesignTests.swift` | 8 + 2 + 6 + 11 | The control of the nodes, the connections, the address of a node's panel and the radar plan |
| `PolicyTests.swift`, `AlarmCodesTests.swift`, `AlarmFactsTests.swift` | 6 + 4 + 7 | The alarm policy and the alarm codes |
| `SolarTests.swift`, `BatteryTests.swift`, `ElectricalTests.swift`, `ScreenPollingTests.swift`, `EquipmentClientTests.swift`, `AlarmRouteTests.swift`, `NetworkTests.swift`, `WeatherTests.swift`, `ServicesSecurityTests.swift` | 14 + 10 + 5 + 3 + 10 + 2 + 9 + 11 + 8 | Solar, batteries, electrical network and the client calls |

The 731 tests run with fixtures of a real server. `tools/ios_lint.py` passes without a Mac: 133 Swift files, 1793 phrases in 8 languages, 86 server paths. No test runs on a device.

## 🏗️ Build & Release

The Xcode project is generated from `project.yml` with XcodeGen: choose a signing team, add the app icon to `App/Resources/Assets.xcassets/AppIcon.appiconset` and, for push, the installation's `GoogleService-Info.plist`. It has never been built in Xcode.

## 🩺 Troubleshooting

| You see | Because | Do |
|---|---|---|
| The connection is refused and you are told | The key of the installation's certificate changed | Pair again with the QR of Studio if you changed it on purpose |
| Neither address answers | Wrong address, no network, or http to a place outside the home (refused: the password is not sent in clear) | Check both addresses; use https away from home |
| `wrong_pin`, `pin_locked`, `pin_not_set` | The server refuses the disarm PIN; the app shows the code in your language | Type the PIN again or wait for the lock to end; set it in Studio |

## 📂 Repository Structure

<p align="center">
  <img src="images/repository-structure.svg" alt="Repository structure of ARMOR-IOS-CONTROL" width="100%">
</p>

<details>
<summary>Text version of the tree</summary>

```text
ARMOR-IOS-CONTROL/
├── Sources/ArmorCore/                   the rules of the app: a Swift package
├── App/                                 the SwiftUI screens and the parts that need an iPhone
├── Tests/                               731 tests and fixtures of a real server
├── docs/                                the guides of this repository
├── tools/                               the shared CI checks and project tooling
├── .github/                             CI workflow, issue and pull-request templates
├── images/                              banner, icon and the two pictures of this README
├── NoticeService/                       the service that hides the text of a push when asked
├── Radar/                               the radar page of the weather screen
├── armor.project.json                   manifest: version, role, maturity, build command
├── CHANGELOG.md                         what changed in each version
├── SECURITY.md SUPPORT.md LICENSE       security policy, support and license
├── CONTRIBUTING.md CODE_OF_CONDUCT.md   how to contribute and the code of conduct
├── Package.swift                        the Swift package: ArmorCore and its tests
├── project.yml                          XcodeGen: the Xcode project is generated from it
└── .gitattributes .gitignore            Git settings
```

</details>

## 🗺️ Roadmap & Known limits

**Known limits today**

* Nothing has run on an iPhone: the SwiftUI screens have not been built in Xcode; Face ID, the Keychain, the certificate rules, the live camera, the sounds of the notices, the voice and push through Firebase are untested.
* Only the rules (`ArmorCore`) are tested, and only on Linux.
* The app does not watch in the background: iOS does not let a closed app query the server.

**Next**

* Build the screens in Xcode and run the app on an iPhone against the CM5 test bench.
* Try Face ID, the Keychain, the certificate rules, the live camera and push.

## 🌍 Languages

README and texts exist in English, Spanish, French, Italian, German, Chinese, Japanese and European Portuguese.

## 🔗 Related Projects

**A.R.M.O.R.** (Autonomous Radar & Multimodal Observation Range) is a perimeter-security system made of independent repositories. Each one has its own version, its own tests and its own README; this is the family:

* **[ARMOR-COMMON](https://github.com/JuanenRac/ARMOR-COMMON)** - Message contracts, validators, conformance vectors and generated types
* **[ARMOR-NODE-RADAR](https://github.com/JuanenRac/ARMOR-NODE-RADAR)** - Field-node firmware for ESP32-S3 with three radars and its own web panel
* **[ARMOR-NODE-SOLAR](https://github.com/JuanenRac/ARMOR-NODE-SOLAR)** - Solar inverter and battery protocols and the messages of a gateway node
* **[ARMOR-NODE-ELECTRICAL](https://github.com/JuanenRac/ARMOR-NODE-ELECTRICAL)** - Electrical node: meters, the message of the network's readings and the rules for switching
* **[ARMOR-NODE-ALARM](https://github.com/JuanenRac/ARMOR-NODE-ALARM)** - Alarm node and panel: zones, arming, delays, siren and PIN, with the server or without it
* **[ARMOR-NODE-HMI](https://github.com/JuanenRac/ARMOR-NODE-HMI)** - Touch panel: the state of the system on a wall screen, arming and acknowledging, and the home of the voice assistant
* **[ARMOR-NODE-SOLAR-HMI](https://github.com/JuanenRac/ARMOR-NODE-SOLAR-HMI)** - Solar touch screen: the batteries and the inverters as ARMOR-SERVER knows them (runs on its real board)
* **[ARMOR-NETWORK](https://github.com/JuanenRac/ARMOR-NETWORK)** - The local network: its devices, the internet and what changes
* **[ARMOR-SERVER](https://github.com/JuanenRac/ARMOR-SERVER)** - Central coordinator: telemetry, alarms, devices, solar readings and cameras
* **[ARMOR-STUDIO](https://github.com/JuanenRac/ARMOR-STUDIO)** - Web console: cameras, radar, alarms, solar energy and the 2D/3D site designer
* **[ARMOR-ANDROID-CONTROL](https://github.com/JuanenRac/ARMOR-ANDROID-CONTROL)** - Android operator client with a live 2D/3D radar
* **ARMOR-IOS-CONTROL** (this repository) - iPhone operator client
* **[ARMOR-WATCH](https://github.com/JuanenRac/ARMOR-WATCH)** - Minimal watch client: alarm notices and alarm confirmation
* **[ARMOR-SERVER-AI](https://github.com/JuanenRac/ARMOR-SERVER-AI)** - Visual inference policy that explains its decisions and never actuates
* **[ARMOR-VISION](https://github.com/JuanenRac/ARMOR-VISION)** - Camera zones, masks and detection rules for the Jetson Orin NX
* **[ARMOR-VOICE-AI](https://github.com/JuanenRac/ARMOR-VOICE-AI)** - Offline voice intents with a confirmation that cannot be forged
* **[ARMOR-HARDWARE](https://github.com/JuanenRac/ARMOR-HARDWARE)** - Enclosures, electronics and the bench acceptance matrix
* **[ARMOR-DEVOPS](https://github.com/JuanenRac/ARMOR-DEVOPS)** - Deployment, the CM5 test bench, backup and TLS
* **[ARMOR-SIMULATOR](https://github.com/JuanenRac/ARMOR-SIMULATOR)** - Offline telemetry simulator with repeatable faults
* **[ARMOR-UPDATER](https://github.com/JuanenRac/ARMOR-UPDATER)** - Detects, installs and updates the ecosystem's own repositories
* **[ARMOR-DOCS](https://github.com/JuanenRac/ARMOR-DOCS)** - Architecture, security baseline and the capability matrix

## 📚 Documentation

* [Client boundary](docs/CLIENT_BOUNDARY.md): what the client does and never does, and how to build it
* [Capability matrix: what is proven and what is not](https://github.com/JuanenRac/ARMOR-DOCS/blob/main/docs/CAPABILITY_MATRIX.md)
* [Project catalogue: versions and how the repositories depend on each other](https://github.com/JuanenRac/ARMOR-DOCS/blob/main/docs/PROJECT_CATALOG.md)
* [Changelog of this repository](CHANGELOG.md)

## 🤝 Contributing & Community

* Before a pull request run `swift test` and `python tools/ios_lint.py` and `python -I tools/armor_ci_validate.py`: it must pass. See [CONTRIBUTING.md](CONTRIBUTING.md) and the [code of conduct](CODE_OF_CONDUCT.md).
* The README exists in eight languages and is generated from the sources in ARMOR-DOCS: a change to the text is made there.
* A change to a message between components starts in ARMOR-COMMON.
* Do not describe as working on a board what has only been built.
* Report a vulnerability privately: [SECURITY.md](SECURITY.md). Questions, ideas and reports: electrohobby3d@gmail.com ([SUPPORT.md](SUPPORT.md)).

## 👤 AUTHOR

**JuanenRac (Electro Hobby 3D)** · electrohobby3d@gmail.com

## 📜 LICENSE

GPL-3.0-or-later - see [LICENSE](LICENSE).
