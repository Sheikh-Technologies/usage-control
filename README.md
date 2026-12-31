<p align="center">
  <img src="./assets/app-icon.svg" alt="Sheikh Technologies — Usage-control" width="96" height="96" />
</p>

<h1 align="center">Usage-control</h1>

<p align="center">
  <strong>by Sheikh Technologies</strong><br />
  100% local, open-source AI quota &amp; token-saving cockpit for <strong>macOS</strong> (native SwiftUI Liquid Glass) and <strong>Windows 10/11</strong> — zero telemetry, zero API keys required.
</p>

<p align="center">
  <a href="./LICENSE"><img src="https://img.shields.io/badge/License-Apache_2.0-blue.svg" alt="License: Apache 2.0" /></a>
  <img src="https://img.shields.io/badge/Platform-macOS_14%2B_%7C_Windows_10%2F11-black.svg" alt="Platform: macOS 14+ | Windows 10/11" />
  <img src="https://img.shields.io/badge/Privacy-100%25_Local_%C2%B7_0_Telemetry-2ea44f.svg" alt="100% Local" />
</p>

---

## Download (v5.0.0 — macOS &amp; Windows)

| Platform | Package | Checksum |
| :--- | :--- | :--- |
| **macOS 14+** (Apple Silicon &amp; Intel) | [`UsageControl-v5.0.0-macos.dmg`](https://github.com/Sheikh-Technologies/usage-control/releases/download/v5.0.0/UsageControl-v5.0.0-macos.dmg) | [`UsageControl-v5.0.0-macos.dmg.sha256`](https://github.com/Sheikh-Technologies/usage-control/releases/download/v5.0.0/UsageControl-v5.0.0-macos.dmg.sha256) |
| **Windows 10 / 11** (Python 3) | [`UsageControl-v5.0.0-windows.zip`](https://github.com/Sheikh-Technologies/usage-control/releases/download/v5.0.0/UsageControl-v5.0.0-windows.zip) | [`UsageControl-v5.0.0-windows.zip.sha256`](https://github.com/Sheikh-Technologies/usage-control/releases/download/v5.0.0/UsageControl-v5.0.0-windows.zip.sha256) |

Browse all releases: [GitHub Releases](https://github.com/Sheikh-Technologies/usage-control/releases/latest).

### Quick Install — macOS (14+)
1. Download [`UsageControl-v5.0.0-macos.dmg`](https://github.com/Sheikh-Technologies/usage-control/releases/download/v5.0.0/UsageControl-v5.0.0-macos.dmg) (verify with `shasum -a 256 -c UsageControl-v5.0.0-macos.dmg.sha256`).
2. Open the `.dmg` and drag **`Usage-control.app`** into **Applications**.
3. Launch **Usage-control** *(on first unsigned launch: right-click → **Open** once)*.
4. Your local AI tools are auto-detected (OpenAI Codex, Claude Code, Google Gemini / Antigravity, OpenCode, Cursor, OpenBot, GitHub Copilot, Windsurf) — zero API keys or passwords required.
5. From the menu bar icon, enable **Launch at Login** and grant **Accessibility** permission to dock the bar above your chat input.

### Quick Install — Windows 10 / 11
Prerequisite: **Python 3** ([python.org](https://www.python.org/downloads/)).
1. Download and extract [`UsageControl-v5.0.0-windows.zip`](https://github.com/Sheikh-Technologies/usage-control/releases/download/v5.0.0/UsageControl-v5.0.0-windows.zip) (verify with `Get-FileHash UsageControl-v5.0.0-windows.zip -Algorithm SHA256`).
2. Double-click **`Usage-control.cmd`** to launch the cockpit in a dedicated Edge/Chrome app window, **or** run:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\install-windows.ps1 -Autostart
   ```
   to install locally with Desktop and optional Startup shortcuts.
3. Local tool metadata (`%USERPROFILE%\.codex`, `.claude`, `.gemini`, `%APPDATA%\Cursor`, etc.) is detected automatically.

---

## What's New in v5.0.0

- **English by default + language switcher** (`English | Français`) inside **Settings** (`config.language = "en"`).
- **Auto-resetting OpenAI quotas**: sorted by real event timestamps across the 15 most recent sessions, with automatic reset of expired windows (`resets_at <= now` → `100%` remaining, alert cleared).
- **Clear Savings tab**: daily net savings (`-X tok (-Y% saved)` without vs. with RTK), clear split between **Measured (RTK)** and **Estimated (`~`)**, 7-day `%` chart, and weekly provider quota reminder.
- **Modernized Skills tab + secure Local &amp; Git import**: search, filters (`All / Active / Built-in / Custom / Local`), native file/folder picker (`.md` or `SKILL.md`), and restricted HTTPS Git import (`github.com` / `gitlab.com` / `raw.githubusercontent.com`, `core.hooksPath=/dev/null`, `protocol.file.allow=never`, secret guard, `0600` permissions).
- **Offline Context Compiler** (12 intents, secret-safe local Git metadata), **Settings panel** (thresholds, custom skills, declarative custom providers without shell execution or API keys), **refined monochrome UI**, fixed Gemini counting (ignores SQLite sidecars), and **multi-display / Spaces docking** on macOS.

---

## Why Usage-control?

When working daily with AI coding assistants (OpenAI Codex, Claude Code, Google Gemini, OpenCode, Cursor, OpenBot, Terminal…), three problems keep recurring:

1. **Opaque quotas &amp; abrupt cutoffs**: your `5h` or `7d` window runs out mid-task without warning or a clean handoff prompt.
2. **Token waste &amp; context rot**: verbose prompts full of filler and legacy habits burn tokens and degrade reasoning quality.
3. **Fragmented visibility**: real savings from local CLI optimizers (RTK, Master Prompt) stay hidden while you write.

**Usage-control solves all three** in a lightweight local cockpit (adaptive Liquid Glass bar on macOS, dedicated web app window on Windows) with **zero background network calls** and **zero telemetry**.

---

## What Works Out of the Box (Zero Setup)

| Module | Behavior on First Launch |
| :--- | :--- |
| **Adaptive Liquid Glass UI** | Follows system Light/Dark mode (`Auto / Light / Dark` manual switch). |
| **Active Provider &amp; Quotas** | Auto-detects the active provider (Codex, Claude, Gemini, OpenCode) or lets you switch manually. Shows a red `Handoff` alert **only** when the active provider drops below `10%`, and `Compact` above `75%` context usage. |
| **Master Prompt (Live % Savings)** | Cleans and structures raw prompts locally using modern context-engineering rules, displaying real token deltas (`Raw X tok → Optimized Y tok (-Z% saved)`). |
| **Secure Local Persistence** | Stores preferences and aggregate counters in `~/Library/Application Support/UsageControl/` (`config.json` + `metrics.sqlite`, `0700`/`0600`). **No prompt text, responses, or secrets are ever written to disk.** |
| **Optional Accelerators** | Auto-detects **RTK**, **Code Mode**, **Repomix**, and **Graphify** when installed and includes **measured** savings without nagging when absent. |

---

## Build from Source

### macOS (macOS 14+, Xcode Command Line Tools, Python 3)

```bash
git clone https://github.com/Sheikh-Technologies/usage-control.git
cd usage-control
./install.sh --autostart
```

To install in `/Applications`:

```bash
cp -R bubble/UsageControlBubble.app /Applications/Usage-control.app
open /Applications/Usage-control.app
```

To build a release `.dmg` + `.sha256`:

```bash
./scripts/package-release.sh 5.0.0
```

Homebrew Cask recipe: [`Casks/usage-control.rb`](./Casks/usage-control.rb).

---

## Benchmarks &amp; Testing

Offline reproducible benchmark on 30 realistic prompts (`python3 bench/run_bench.py`, zero network, zero cost — full report in [`bench/RESULTS.md`](./bench/RESULTS.md)):
- **-63.2% pure noise** (*-46.9% net*) on noisy / legacy-pattern prompts.
- **-35.6% overall noise** (*-10.1% net* after structuring &amp; verification criteria).
- **6/6 zero bloat** on already-clean prompts.
- **Local latency:** P50 **`0.13 ms`** · P95 **`0.24 ms`**.

Run offline unit tests:

```bash
python3 -B -m unittest -v test_usage.py
```

Inspect engine JSON output:

```bash
python3 usage_control.py --json
```

---

## Privacy &amp; Security

- **100% local by default**: zero background network calls, zero account required, zero telemetry (Git HTTPS skill import only runs when explicitly triggered by the user).
- **Metadata only**: reads/stores model names, token counters, quota windows, and anonymous aggregate metrics.
- **Zero prompt storage**: prompt text is never written to `metrics.sqlite` or `config.json`.
- See [`SECURITY.md`](./SECURITY.md) for the full security and privacy policy.

---

## License

Distributed under the **Apache License 2.0** — Copyright © 2026 **Sheikh Technologies**.
See [`LICENSE`](./LICENSE) for full terms.
