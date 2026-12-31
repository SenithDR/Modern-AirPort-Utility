import SwiftUI

public struct ConfigureOtherSheet: View {
    @State private var host: String
    @State private var password: String
    @State private var rememberInKeychain: Bool

    public let isLoading: Bool
    public let onConnect: (String, String, Bool) -> Void
    public let onCancel: () -> Void

    public init(
        initialHost: String = "",
        initialPassword: String = "",
        initialRememberInKeychain: Bool = true,
        isLoading: Bool = false,
        onConnect: @escaping (String, String, Bool) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self._host = State(initialValue: initialHost)
        self._password = State(initialValue: initialPassword)
        self._rememberInKeychain = State(initialValue: initialRememberInKeychain)
        self.isLoading = isLoading
        self.onConnect = onConnect
        self.onCancel = onCancel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Connect to Base Station")
                .font(.title3.weight(.semibold))
            Text("Enter the IP address or hostname of an AirPort Express on your network and its base station password.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Form {
                TextField("IP Address or Hostname", text: $host)
                    .textFieldStyle(.roundedBorder)
                SecureField("Base Station Password", text: $password)
                    .textFieldStyle(.roundedBorder)
                Toggle("Remember this password in Keychain", isOn: $rememberInKeychain)
                    .font(.caption)
            }
            .formStyle(.grouped)

            GlassEffectContainer(spacing: 10) {
                HStack {
                    Spacer()
                    Button("Cancel", action: onCancel)
                        .keyboardShortcut(.cancelAction)
                    Button {
                        onConnect(host, password, rememberInKeychain)
                    } label: {
                        if isLoading {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Text("Connect")
                        }
                    }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .disabled(host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isLoading)
                    .glassEffect(.regular.interactive(), in: .capsule)
                }
            }
        }
        .padding(20)
        .frame(width: 440)
    }
}
