# AGENTS.md — Remote Conductor Fork

## Fork Differences from Upstream (MeriaApp/conductor)

This is a fork that adds **remote SSH execution** — Claude CLI runs on a remote server instead of locally. The app is branded as **Remote Conductor** to coexist with the official install.

### Changed Files

| File | What Changed |
|---|---|
| `project.yml` | Bundle ID → `com.meria.conductor.remote`, product name → `Remote Conductor` |
| `Sources/Services/ClaudeProcess.swift` | Remote SSH mode: reads `~/.conductor-remote.json`, launches `claude` via `/usr/bin/ssh` instead of local process. Falls back to local mode if config file is absent |
| `Sources/Views/OnboardingView.swift` | Full rewrite: 6-step remote setup wizard (Welcome → Tailscale → SSH Connection → Remote CLI Check → Remote Auth → Done). All checks run over SSH to the remote server |

### Key Design Decisions

- **Single config file**: `~/.conductor-remote.json` with keys `host`, `user`, `remotePath` (optional, defaults to `~`). Presence of this file = remote mode. Absence = local mode (zero behavior change).
- **SSH command embedding**: All claude CLI flags (--resume, --append-system-prompt, etc.) are shell-escaped and embedded inside the SSH command string, not passed as separate Process arguments.
- **No other files touched**: Stdin/stdout pipes, JSON stream parsing, session tracking, cost tracking — all untouched. The only process-launch change is swapping the executable and arguments.
- **Tailscale assumed**: Onboarding checks for Tailscale as the networking layer to reach the remote server.

### Security — Public Repo

This repository is **public**. Be very cautious about what gets committed:
- **Never** commit secrets, API keys, tokens, passwords, or private hostnames/IPs
- **Never** commit `~/.conductor-remote.json` or any file containing SSH connection details
- Review diffs carefully before staging — watch for hardcoded user-specific paths, credentials in logs, or debug output that leaks private info
- The `.gitignore` should exclude sensitive files, but don't rely on it blindly
- A **gitleaks** pre-commit hook is installed — it scans all staged changes and blocks commits containing detected secrets. Do not bypass it (`SKIP_SECRET_SCAN=1`) unless you have manually verified the flagged content is a false positive

### Installation (First-Time Setup)

1. **Check if Xcode is installed:**
   ```bash
   xcode-select -p
   ```
   If it prints `/Applications/Xcode.app/Contents/Developer` — you're good, skip to step 4.

2. **If Xcode is missing** — install from the Mac App Store or via `xcodes`:
   ```bash
   brew install xcodes && xcodes install --latest
   ```

3. **After Xcode is installed**, point developer tools to it and accept the license:
   ```bash
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
   sudo xcodebuild -license accept
   xcodebuild -runFirstLaunch
   ```

4. **Install xcodegen** (project generator) and **gitleaks** (pre-commit secret scanner):
   ```bash
   brew install xcodegen gitleaks
   ```

5. **Install the pre-commit hook** (required — commits will be rejected without it):
   ```bash
   ln -sf ../../scripts/pre-commit-secrets.sh .git/hooks/pre-commit
   ```

6. **Build the app:**
   ```bash
   ./rebuild.sh
   ```

### Scripts

- **`rebuild.sh`** — Full rebuild: runs `xcodegen generate` + `xcodebuild`. Use after code changes or for first build.
- **`restart.sh`** — Kills the running Remote Conductor and relaunches from DerivedData. Does **not** rebuild — run `rebuild.sh` first if you changed code.
- **Launch manually**: `open ~/Library/Developer/Xcode/DerivedData/Conductor-*/Build/Products/Debug/Remote\ Conductor.app`
