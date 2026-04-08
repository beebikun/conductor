import SwiftUI

/// Remote SSH setup wizard for Remote Conductor
/// 6-step flow: Welcome → Tailscale → SSH Connection → Remote CLI Check → Remote Auth → Shortcuts
struct OnboardingView: View {
    @EnvironmentObject private var theme: ThemeEngine
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var step = 0

    // Tailscale
    @State private var tailscaleInstalled = false
    @State private var tailscaleConnected = false
    @State private var tailscaleStatus: String?
    @State private var isCheckingTailscale = false

    // SSH config
    @State private var sshHost: String = ""
    @State private var sshUser: String = ""
    @State private var sshRemotePath: String = "~"

    // SSH test
    @State private var sshTestPassed = false
    @State private var isTesting = false
    @State private var sshTestOutput: String?

    // Remote CLI
    @State private var remoteCLIFound = false
    @State private var remoteCLIVersion: String?
    @State private var isCheckingCLI = false
    @State private var cliCheckOutput: String?

    // Remote auth
    @State private var remoteAuthOK = false
    @State private var isCheckingAuth = false
    @State private var authCheckOutput: String?

    private let totalSteps = 6

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 32) {
                switch step {
                case 0:
                    welcomeStep
                case 1:
                    tailscaleStep
                case 2:
                    sshConnectionStep
                case 3:
                    remoteCLIStep
                case 4:
                    remoteAuthStep
                default:
                    doneStep
                }

                // Navigation
                HStack(spacing: 16) {
                    if step > 0 {
                        Button("Back") { withAnimation { step -= 1 } }
                            .buttonStyle(.plain)
                            .foregroundColor(theme.muted)
                    }

                    Spacer()

                    HStack(spacing: 6) {
                        ForEach(0..<totalSteps, id: \.self) { i in
                            Circle()
                                .fill(i == step ? theme.sky : (i < step ? theme.sage : theme.muted.opacity(0.3)))
                                .frame(width: 6, height: 6)
                        }
                    }

                    Spacer()

                    if step < totalSteps - 1 {
                        let canAdvance = canProceedFromStep(step)
                        Button("Next") { withAnimation { step += 1 } }
                            .buttonStyle(.plain)
                            .foregroundColor(canAdvance ? theme.sky : theme.muted.opacity(0.4))
                            .font(Typography.bodyBold)
                            .disabled(!canAdvance)
                    } else {
                        Button("Get Started") {
                            hasCompletedOnboarding = true
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(theme.base)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(theme.sky)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }
            }
            .frame(maxWidth: 520)
            .padding(40)
            .background(theme.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(theme.separator.opacity(0.3), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.3), radius: 30, y: 10)

            Spacer()

            Button("Skip setup") {
                hasCompletedOnboarding = true
            }
            .buttonStyle(.plain)
            .font(Typography.caption)
            .foregroundColor(theme.muted)
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.base)
        .onAppear { loadExistingConfig() }
    }

    // MARK: - Navigation Logic

    private func canProceedFromStep(_ step: Int) -> Bool {
        switch step {
        case 0: return true
        case 1: return tailscaleConnected
        case 2: return sshTestPassed
        case 3: return remoteCLIFound
        case 4: return true // auth recommended but not blocking
        default: return true
        }
    }

    // MARK: - Step 0: Welcome

    private var welcomeStep: some View {
        VStack(spacing: 20) {
            Image(systemName: "network")
                .font(.system(size: 48))
                .foregroundColor(theme.sky)

            Text("Remote Conductor")
                .font(.system(size: 24, weight: .semibold))
                .foregroundColor(theme.bright)

            Text("Run Claude Code on a remote server via SSH.\nSame native macOS experience, but the CLI\nexecutes on your server instead of locally.")
                .font(Typography.body)
                .foregroundColor(theme.primary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)

            VStack(alignment: .leading, spacing: 8) {
                Text("This setup will:")
                    .font(Typography.caption)
                    .foregroundColor(theme.secondary)

                requirementRow("Tailscale", "VPN mesh network to reach your server", tailscaleConnected)
                requirementRow("SSH Connection", "Configure and test SSH to your server", sshTestPassed)
                requirementRow("Claude CLI", "Verify Claude CLI is installed on the server", remoteCLIFound)
                requirementRow("Authentication", "Verify Claude is authenticated on the server", remoteAuthOK)
            }
            .padding(16)
            .background(theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func requirementRow(_ name: String, _ desc: String, _ satisfied: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: satisfied ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 14))
                .foregroundColor(satisfied ? theme.sage : theme.secondary.opacity(0.5))

            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(Typography.bodyBold)
                    .foregroundColor(theme.primary)
                Text(desc)
                    .font(Typography.caption)
                    .foregroundColor(theme.secondary)
            }

            Spacer()
        }
    }

    // MARK: - Step 1: Tailscale

    private var tailscaleStep: some View {
        VStack(spacing: 16) {
            Image(systemName: tailscaleConnected ? "checkmark.circle.fill" : "network.badge.shield.half.filled")
                .font(.system(size: 40))
                .foregroundColor(tailscaleConnected ? theme.sage : theme.sky)

            Text("Tailscale")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(theme.bright)

            if tailscaleConnected {
                VStack(spacing: 8) {
                    Text("Connected")
                        .font(Typography.body)
                        .foregroundColor(theme.sage)

                    if let status = tailscaleStatus {
                        Text(status)
                            .font(Typography.codeBlock)
                            .foregroundColor(theme.sage)
                            .padding(8)
                            .background(theme.codeBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .lineLimit(3)
                    }
                }
            } else if isCheckingTailscale {
                HStack(spacing: 8) {
                    ProgressView()
                        .scaleEffect(0.7)
                    Text("Checking Tailscale...")
                        .font(Typography.body)
                        .foregroundColor(theme.primary)
                }
            } else if !tailscaleInstalled {
                VStack(spacing: 16) {
                    Text("Tailscale is required to connect\nto your remote server.")
                        .font(Typography.body)
                        .foregroundColor(theme.primary)
                        .multilineTextAlignment(.center)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Install Tailscale:")
                            .font(Typography.caption)
                            .foregroundColor(theme.secondary)

                        codeLabel("brew install --cask tailscale")

                        Text("Or download from the Mac App Store.")
                            .font(Typography.caption)
                            .foregroundColor(theme.secondary)
                    }
                    .padding(12)
                    .background(theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    Button {
                        checkTailscale()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.clockwise")
                            Text("Check Again")
                        }
                        .font(Typography.bodyBold)
                        .foregroundColor(theme.base)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(theme.sky)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                }
            } else {
                // Installed but not connected
                VStack(spacing: 16) {
                    Text("Tailscale is installed but not connected.\nOpen Tailscale and sign in.")
                        .font(Typography.body)
                        .foregroundColor(theme.primary)
                        .multilineTextAlignment(.center)

                    if let status = tailscaleStatus {
                        Text(status)
                            .font(Typography.codeBlock)
                            .foregroundColor(theme.rose)
                            .padding(8)
                            .background(theme.codeBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .lineLimit(3)
                            .textSelection(.enabled)
                    }

                    HStack(spacing: 12) {
                        Button {
                            NSWorkspace.shared.open(URL(string: "tailscale://")!)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.up.forward.app")
                                Text("Open Tailscale")
                            }
                            .font(Typography.bodyBold)
                            .foregroundColor(theme.base)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                            .background(theme.sky)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)

                        Button {
                            checkTailscale()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.clockwise")
                                Text("Re-check")
                            }
                            .font(Typography.bodyBold)
                            .foregroundColor(theme.sky)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .onAppear { checkTailscale() }
    }

    // MARK: - Step 2: SSH Connection

    private var sshConnectionStep: some View {
        VStack(spacing: 16) {
            Image(systemName: sshTestPassed ? "checkmark.circle.fill" : "link.circle")
                .font(.system(size: 40))
                .foregroundColor(sshTestPassed ? theme.sage : theme.sky)

            Text("SSH Connection")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(theme.bright)

            if sshTestPassed {
                VStack(spacing: 8) {
                    Text("Connected")
                        .font(Typography.body)
                        .foregroundColor(theme.sage)

                    codeLabel("\(sshUser)@\(sshHost)")

                    if sshRemotePath != "~" {
                        Text("Working directory: \(sshRemotePath)")
                            .font(Typography.caption)
                            .foregroundColor(theme.secondary)
                    }
                }
            } else {
                Text("Enter your remote server details.\nMake sure SSH key auth is set up (no password prompt).")
                    .font(Typography.body)
                    .foregroundColor(theme.primary)
                    .multilineTextAlignment(.center)

                VStack(alignment: .leading, spacing: 12) {
                    fieldRow(label: "Host", placeholder: "server.example.com", text: $sshHost)
                    fieldRow(label: "User", placeholder: "ubuntu", text: $sshUser)
                    fieldRow(label: "Path", placeholder: "~ (default)", text: $sshRemotePath)
                }
                .padding(16)
                .background(theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 8))

                if isTesting {
                    HStack(spacing: 8) {
                        ProgressView()
                            .scaleEffect(0.7)
                        Text("Testing SSH connection...")
                            .font(Typography.body)
                            .foregroundColor(theme.primary)
                    }
                } else {
                    Button {
                        testSSHConnection()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "bolt.fill")
                            Text("Test Connection")
                        }
                        .font(Typography.bodyBold)
                        .foregroundColor(theme.base)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(!sshHost.isEmpty && !sshUser.isEmpty ? theme.sky : theme.muted.opacity(0.3))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                    .disabled(sshHost.isEmpty || sshUser.isEmpty)
                }

                if let output = sshTestOutput {
                    Text(output)
                        .font(Typography.codeBlock)
                        .foregroundColor(output.contains("Error") || output.contains("error") || output.contains("timed out") ? theme.rose : theme.sage)
                        .padding(8)
                        .background(theme.codeBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .lineLimit(4)
                        .textSelection(.enabled)
                }
            }
        }
    }

    private func fieldRow(label: String, placeholder: String, text: Binding<String>) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .font(Typography.bodyBold)
                .foregroundColor(theme.primary)
                .frame(width: 40, alignment: .trailing)

            TextField(placeholder, text: text)
                .textFieldStyle(.plain)
                .font(Typography.codeBlock)
                .foregroundColor(theme.bright)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(theme.codeBackground)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        }
    }

    // MARK: - Step 2: Remote CLI Check

    private var remoteCLIStep: some View {
        VStack(spacing: 16) {
            Image(systemName: remoteCLIFound ? "checkmark.circle.fill" : "terminal")
                .font(.system(size: 40))
                .foregroundColor(remoteCLIFound ? theme.sage : theme.sky)

            Text("Remote Claude CLI")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(theme.bright)

            if remoteCLIFound {
                VStack(spacing: 8) {
                    Text("Found on server")
                        .font(Typography.body)
                        .foregroundColor(theme.sage)

                    if let version = remoteCLIVersion {
                        codeLabel(version)
                    }
                }
            } else if isCheckingCLI {
                HStack(spacing: 8) {
                    ProgressView()
                        .scaleEffect(0.7)
                    Text("Checking for Claude CLI on \(sshHost)...")
                        .font(Typography.body)
                        .foregroundColor(theme.primary)
                }
            } else {
                VStack(spacing: 16) {
                    Text("Claude CLI must be installed on the remote server.")
                        .font(Typography.body)
                        .foregroundColor(theme.primary)
                        .multilineTextAlignment(.center)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Install on the server:")
                            .font(Typography.caption)
                            .foregroundColor(theme.secondary)

                        codeLabel("ssh \(sshUser)@\(sshHost)")
                        codeLabel("npm install -g @anthropic-ai/claude-code")
                    }
                    .padding(12)
                    .background(theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    Button {
                        checkRemoteCLI()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.clockwise")
                            Text("Check Again")
                        }
                        .font(Typography.bodyBold)
                        .foregroundColor(theme.base)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(theme.sky)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)

                    if let output = cliCheckOutput {
                        Text(output)
                            .font(Typography.codeBlock)
                            .foregroundColor(theme.rose)
                            .padding(8)
                            .background(theme.codeBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .lineLimit(3)
                            .textSelection(.enabled)
                    }
                }
            }
        }
        .onAppear { if !remoteCLIFound { checkRemoteCLI() } }
    }

    // MARK: - Step 3: Remote Auth

    private var remoteAuthStep: some View {
        VStack(spacing: 16) {
            Image(systemName: remoteAuthOK ? "checkmark.circle.fill" : "person.circle")
                .font(.system(size: 40))
                .foregroundColor(remoteAuthOK ? theme.sage : theme.sky)

            Text("Remote Authentication")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(theme.bright)

            if remoteAuthOK {
                VStack(spacing: 8) {
                    Text("Authenticated")
                        .font(Typography.body)
                        .foregroundColor(theme.sage)

                    if let output = authCheckOutput {
                        Text(output)
                            .font(Typography.codeBlock)
                            .foregroundColor(theme.sage)
                            .padding(8)
                            .background(theme.codeBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .lineLimit(3)
                    }
                }
            } else if isCheckingAuth {
                HStack(spacing: 8) {
                    ProgressView()
                        .scaleEffect(0.7)
                    Text("Checking auth on \(sshHost)...")
                        .font(Typography.body)
                        .foregroundColor(theme.primary)
                }
            } else {
                VStack(spacing: 16) {
                    Text("Claude CLI needs to be authenticated\non the remote server.")
                        .font(Typography.body)
                        .foregroundColor(theme.primary)
                        .multilineTextAlignment(.center)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("SSH into your server and authenticate:")
                            .font(Typography.caption)
                            .foregroundColor(theme.secondary)

                        codeLabel("ssh \(sshUser)@\(sshHost)")
                        codeLabel("claude auth login")

                        Text("Or set the API key on the server:")
                            .font(Typography.caption)
                            .foregroundColor(theme.secondary)
                            .padding(.top, 4)

                        codeLabel("export ANTHROPIC_API_KEY=sk-ant-...")
                    }
                    .padding(12)
                    .background(theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    Button {
                        checkRemoteAuth()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.clockwise")
                            Text("Check Again")
                        }
                        .font(Typography.bodyBold)
                        .foregroundColor(theme.base)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(theme.sky)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)

                    if let output = authCheckOutput {
                        Text(output)
                            .font(Typography.codeBlock)
                            .foregroundColor(output.contains("Error") || output.contains("error") ? theme.rose : theme.secondary)
                            .padding(8)
                            .background(theme.codeBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .lineLimit(3)
                            .textSelection(.enabled)
                    }
                }
            }
        }
        .onAppear { if !remoteAuthOK { checkRemoteAuth() } }
    }

    // MARK: - Step 4: Done

    private var doneStep: some View {
        VStack(spacing: 16) {
            Image(systemName: "sparkles")
                .font(.system(size: 40))
                .foregroundColor(theme.sky)

            Text("You're all set")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(theme.bright)

            VStack(spacing: 8) {
                Text("Remote Conductor will SSH into")
                    .font(Typography.body)
                    .foregroundColor(theme.primary)
                codeLabel("\(sshUser)@\(sshHost)")
                Text("and run Claude there.")
                    .font(Typography.body)
                    .foregroundColor(theme.primary)
            }

            Text("Shortcuts you'll use most:")
                .font(Typography.body)
                .foregroundColor(theme.primary)
                .padding(.top, 8)

            VStack(alignment: .leading, spacing: 8) {
                shortcutRow("Cmd+K", "Command Palette")
                shortcutRow("Cmd+F", "Search conversation")
                shortcutRow("Cmd+S", "Browse sessions")
                shortcutRow("Tab", "Toggle sidebar")
                shortcutRow("?", "All shortcuts")
            }
        }
    }

    // MARK: - Reusable Components

    private func shortcutRow(_ key: String, _ desc: String) -> some View {
        HStack(spacing: 12) {
            Text(key)
                .font(Typography.codeBlock)
                .foregroundColor(theme.sky)
                .frame(width: 80, alignment: .leading)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 3))

            Text(desc)
                .font(Typography.body)
                .foregroundColor(theme.primary)
        }
    }

    private func codeLabel(_ text: String) -> some View {
        Text(text)
            .font(Typography.codeBlock)
            .foregroundColor(theme.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(theme.codeBackground)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .textSelection(.enabled)
    }

    // MARK: - Load Existing Config

    private func loadExistingConfig() {
        let configPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".conductor-remote.json").path
        guard FileManager.default.fileExists(atPath: configPath),
              let data = FileManager.default.contents(atPath: configPath),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let host = json["host"] as? String,
              let user = json["user"] as? String else { return }
        sshHost = host
        sshUser = user
        if let path = json["remotePath"] as? String { sshRemotePath = path }
    }

    // MARK: - Tailscale Check

    private func checkTailscale() {
        isCheckingTailscale = true
        tailscaleStatus = nil

        // Find tailscale CLI
        let candidates = [
            "/usr/local/bin/tailscale",
            "/opt/homebrew/bin/tailscale",
            "/Applications/Tailscale.app/Contents/MacOS/Tailscale"
        ]
        let tailscalePath = candidates.first { FileManager.default.fileExists(atPath: $0) }

        // Also check if the app bundle exists (even if CLI path differs)
        let appExists = FileManager.default.fileExists(atPath: "/Applications/Tailscale.app")

        if tailscalePath == nil && !appExists {
            isCheckingTailscale = false
            tailscaleInstalled = false
            tailscaleConnected = false
            tailscaleStatus = "Tailscale not found"
            return
        }

        tailscaleInstalled = true

        Task {
            // Try CLI status first
            if let path = tailscalePath {
                let result = await runLocalCommand(path, arguments: ["status", "--json"])
                await MainActor.run {
                    isCheckingTailscale = false
                    if result.exitCode == 0, let output = result.output, !output.isEmpty {
                        // Parse JSON to check BackendState
                        if let data = output.data(using: .utf8),
                           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                           let backendState = json["BackendState"] as? String {
                            if backendState == "Running" {
                                tailscaleConnected = true
                                tailscaleStatus = "Tailscale is running"
                                // Try to get the IP
                                if let selfNode = json["Self"] as? [String: Any],
                                   let addrs = selfNode["TailscaleIPs"] as? [String],
                                   let ip = addrs.first {
                                    tailscaleStatus = "Connected — \(ip)"
                                }
                            } else {
                                tailscaleConnected = false
                                tailscaleStatus = "State: \(backendState)"
                            }
                        } else {
                            // Non-JSON output, check for common patterns
                            tailscaleConnected = !output.contains("stopped") && !output.contains("not running")
                            tailscaleStatus = output.trimmingCharacters(in: .whitespacesAndNewlines)
                                .components(separatedBy: "\n").first
                        }
                    } else {
                        tailscaleConnected = false
                        tailscaleStatus = result.error?.trimmingCharacters(in: .whitespacesAndNewlines)
                            ?? "Could not get status"
                    }
                }
            } else {
                // No CLI but app exists — check if the app is running
                let result = await runLocalCommand("/usr/bin/pgrep", arguments: ["-x", "Tailscale"])
                await MainActor.run {
                    isCheckingTailscale = false
                    if result.exitCode == 0 {
                        tailscaleConnected = true
                        tailscaleStatus = "Tailscale app is running"
                    } else {
                        tailscaleConnected = false
                        tailscaleStatus = "Tailscale app is not running"
                    }
                }
            }
        }
    }

    private func runLocalCommand(_ path: String, arguments: [String]) async -> CommandResult {
        await withCheckedContinuation { continuation in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: path)
            proc.arguments = arguments

            let stdout = Pipe()
            let stderr = Pipe()
            proc.standardOutput = stdout
            proc.standardError = stderr

            proc.terminationHandler = { process in
                let outData = stdout.fileHandleForReading.readDataToEndOfFile()
                let errData = stderr.fileHandleForReading.readDataToEndOfFile()
                continuation.resume(returning: CommandResult(
                    exitCode: Int(process.terminationStatus),
                    output: String(data: outData, encoding: .utf8),
                    error: String(data: errData, encoding: .utf8)
                ))
            }

            do {
                try proc.run()
            } catch {
                continuation.resume(returning: CommandResult(
                    exitCode: -1,
                    output: nil,
                    error: error.localizedDescription
                ))
            }
        }
    }

    // MARK: - SSH Actions

    private func saveConfig() {
        let config: [String: Any] = [
            "host": sshHost,
            "user": sshUser,
            "remotePath": sshRemotePath.isEmpty ? "~" : sshRemotePath
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: config, options: .prettyPrinted) else { return }
        let configPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".conductor-remote.json").path
        FileManager.default.createFile(atPath: configPath, contents: data)
    }

    private func testSSHConnection() {
        guard !sshHost.isEmpty, !sshUser.isEmpty else { return }
        isTesting = true
        sshTestOutput = nil
        sshTestPassed = false

        Task {
            let result = await runSSH("echo 'SSH connection successful' && hostname")
            await MainActor.run {
                isTesting = false
                if result.exitCode == 0, let output = result.output, !output.isEmpty {
                    sshTestPassed = true
                    sshTestOutput = output.trimmingCharacters(in: .whitespacesAndNewlines)
                    saveConfig()
                } else {
                    sshTestPassed = false
                    sshTestOutput = "Error: \(result.error ?? result.output ?? "Could not connect")"
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }
    }

    private func checkRemoteCLI() {
        isCheckingCLI = true
        cliCheckOutput = nil
        remoteCLIFound = false

        Task {
            let result = await runSSH("which claude && claude --version")
            await MainActor.run {
                isCheckingCLI = false
                if result.exitCode == 0, let output = result.output, !output.isEmpty {
                    remoteCLIFound = true
                    remoteCLIVersion = output.trimmingCharacters(in: .whitespacesAndNewlines)
                } else {
                    remoteCLIFound = false
                    cliCheckOutput = result.error ?? result.output ?? "claude not found on server"
                }
            }
        }
    }

    private func checkRemoteAuth() {
        isCheckingAuth = true
        authCheckOutput = nil
        remoteAuthOK = false

        Task {
            let result = await runSSH("claude auth status 2>&1")
            await MainActor.run {
                isCheckingAuth = false
                let output = (result.output ?? "") + (result.error ?? "")
                let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
                if result.exitCode == 0,
                   trimmed.contains("authenticated") || trimmed.contains("Logged in") || trimmed.contains("API key") || trimmed.contains("Active") {
                    remoteAuthOK = true
                    authCheckOutput = trimmed
                } else {
                    remoteAuthOK = false
                    authCheckOutput = trimmed.isEmpty ? "Not authenticated" : trimmed
                }
            }
        }
    }

    // MARK: - SSH Command Runner

    private func runSSH(_ command: String) async -> CommandResult {
        await withCheckedContinuation { continuation in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
            proc.arguments = [
                "-o", "StrictHostKeyChecking=no",
                "-o", "ConnectTimeout=10",
                "\(sshUser)@\(sshHost)",
                command
            ]

            let stdout = Pipe()
            let stderr = Pipe()
            proc.standardOutput = stdout
            proc.standardError = stderr

            proc.terminationHandler = { process in
                let outData = stdout.fileHandleForReading.readDataToEndOfFile()
                let errData = stderr.fileHandleForReading.readDataToEndOfFile()
                continuation.resume(returning: CommandResult(
                    exitCode: Int(process.terminationStatus),
                    output: String(data: outData, encoding: .utf8),
                    error: String(data: errData, encoding: .utf8)
                ))
            }

            do {
                try proc.run()
            } catch {
                continuation.resume(returning: CommandResult(
                    exitCode: -1,
                    output: nil,
                    error: error.localizedDescription
                ))
            }
        }
    }
}

// MARK: - Command Result

private struct CommandResult {
    let exitCode: Int
    let output: String?
    let error: String?
}
