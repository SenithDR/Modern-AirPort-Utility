import SwiftUI
import AirPortCore

public struct AirPlaySettingsView: View {
    public let currentConfig: AirPlayConfiguration
    public let isAuthenticated: Bool
    public let onReviewChanges: (AirPlayConfiguration) -> Void
    public let onAuthenticateTapped: () -> Void

    @State private var isEnabled: Bool
    @State private var speakerName: String
    @State private var newPassword: String = ""
    @State private var verifyPassword: String = ""
    @State private var clearExistingPassword: Bool = false
    @State private var allowOverWAN: Bool
    @State private var localValidationError: String?

    public init(
        currentConfig: AirPlayConfiguration,
        isAuthenticated: Bool,
        onReviewChanges: @escaping (AirPlayConfiguration) -> Void,
        onAuthenticateTapped: @escaping () -> Void
    ) {
        self.currentConfig = currentConfig
        self.isAuthenticated = isAuthenticated
        self.onReviewChanges = onReviewChanges
        self.onAuthenticateTapped = onAuthenticateTapped
        self._isEnabled = State(initialValue: currentConfig.isEnabled)
        self._speakerName = State(initialValue: currentConfig.speakerName)
        self._allowOverWAN = State(initialValue: currentConfig.allowOverWAN)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("AirPlay and AirPlay 2")
                            .font(.title2.weight(.semibold))
                        Text("Manage how this AirPort Express appears as an audio speaker on your network.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                if currentConfig.isHomeKitManaged {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "house")
                            .foregroundStyle(.blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Managed by Apple Home")
                                .font(.subheadline.weight(.semibold))
                            Text("This AirPort Express is configured as a HomeKit accessory. Use the Apple Home app on iPhone, iPad, or Mac to change AirPlay access restrictions safely.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                if !isAuthenticated {
                    HStack {
                        Text("Authenticate with this base station to edit AirPlay settings.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Authenticate", action: onAuthenticateTapped)
                            .buttonStyle(.borderedProminent)
                    }
                    .padding(12)
                    .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                GroupBox("Speaker Configuration") {
                    VStack(alignment: .leading, spacing: 14) {
                        Toggle("Enable AirPlay", isOn: $isEnabled)
                        TextField("AirPlay Speaker Name", text: $speakerName)
                            .textFieldStyle(.roundedBorder)
                            .disabled(!isEnabled)
                        Text("This name appears in the AirPlay output menu on Macs, iPhones, and iPads.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Toggle("Enable AirPlay over WAN", isOn: $allowOverWAN)
                            .disabled(!isEnabled)
                    }
                    .padding(8)
                }
                .disabled(!isAuthenticated)

                GroupBox("Speaker Password") {
                    VStack(alignment: .leading, spacing: 10) {
                        if currentConfig.hasPassword {
                            Text("A speaker password is currently set.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Toggle("Remove existing speaker password", isOn: $clearExistingPassword)
                        } else {
                            Text("No speaker password is set. Anyone on this network can stream audio to this device.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        if !clearExistingPassword {
                            SecureField("New Speaker Password (optional)", text: $newPassword)
                                .textFieldStyle(.roundedBorder)
                            SecureField("Verify New Password", text: $verifyPassword)
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                    .padding(8)
                }
                .disabled(!isAuthenticated || !isEnabled)

                if let localValidationError {
                    Text(localValidationError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                GlassEffectContainer(spacing: 12) {
                    HStack {
                        Spacer()
                        Button("Review Changes") {
                            submitDraft()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!isAuthenticated)
                        .glassEffect(.regular.interactive(), in: .capsule)
                    }
                }
            }
            .padding(24)
        }
        .onChange(of: currentConfig) { _, updated in
            isEnabled = updated.isEnabled
            speakerName = updated.speakerName
            allowOverWAN = updated.allowOverWAN
            newPassword = ""
            verifyPassword = ""
            clearExistingPassword = false
        }
    }

    private func submitDraft() {
        localValidationError = nil
        if !clearExistingPassword && !newPassword.isEmpty && newPassword != verifyPassword {
            localValidationError = "The speaker passwords do not match. Re-enter both fields."
            return
        }
        let draft = AirPlayConfiguration(
            isEnabled: isEnabled,
            speakerName: speakerName,
            hasPassword: currentConfig.hasPassword,
            newPassword: (!clearExistingPassword && !newPassword.isEmpty) ? SecretValue(newPassword) : nil,
            clearPassword: clearExistingPassword,
            allowOverWAN: allowOverWAN,
            isHomeKitManaged: currentConfig.isHomeKitManaged
        )
        do {
            try draft.validate()
            onReviewChanges(draft)
        } catch let err as UserFacingError {
            localValidationError = err.userMessage
        } catch {
            localValidationError = "Check your AirPlay settings and try again."
        }
    }
}
