import AppKit
import SwiftUI

/// Inline permission list for the Permissions tab. Statuses are read when the
/// window opens and again when the app becomes active; the consent prompt
/// still needs the user to press Ask for Access.
struct PermissionsView: View {
    @ObservedObject var model: PermissionsModel

    private var appURL: URL { Bundle.main.bundleURL }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if PermissionsModel.needsMoveToApplications() {
                    moveWarning
                }

                VStack(spacing: 0) {
                    ForEach(model.permissions) { permission in
                        row(for: permission)

                        if permission != model.permissions.last {
                            Divider().padding(.leading, 14)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color(nsColor: .separatorColor))
                )
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func row(for permission: Permission) -> some View {
        let status = model.status(for: permission)
        let isRequesting = model.pending == permission

        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: permission.symbol)
                .font(.system(size: 20))
                .foregroundStyle(.tint)
                .frame(width: 24, alignment: .leading)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(permission.title)
                        .font(.system(size: 14, weight: .semibold))

                    if permission.isRequired {
                        Text("Required")
                            .font(.system(size: 9, weight: .semibold))
                            .textCase(.uppercase)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                Color(nsColor: .quaternaryLabelColor).opacity(0.25),
                                in: Capsule()
                            )
                    }
                }

                Text(permission.summary)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            VStack(alignment: .trailing, spacing: 8) {
                PermissionStatusBadge(status: status)
                action(for: permission, status: status, isRequesting: isRequesting)
            }
        }
        .padding(14)
    }

    @ViewBuilder
    private func action(
        for permission: Permission,
        status: PermissionStatus,
        isRequesting: Bool
    ) -> some View {
        if status.isGranted {
            Label("Access granted", systemImage: "checkmark.circle.fill")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.green)
        } else {
            Button {
                model.grant(permission)
            } label: {
                if isRequesting {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.small)
                        Text("Waiting for macOS…")
                    }
                } else {
                    Text(permission.actionLabel(for: status))
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .disabled(isRequesting)
        }
    }

    /// Grants follow the bundle path, so a copy outside `/Applications` would
    /// lose Accessibility and Login Items the moment the user moves it.
    private var moveWarning: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Move Heycast to Applications", systemImage: "folder.badge.gearshape")
                .font(.system(size: 13, weight: .semibold))

            Text("Heycast is running from \(appURL.deletingLastPathComponent().path). macOS ties Accessibility and Login Items to the app's location, so move it to /Applications before granting anything.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                Button("Show Heycast in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([appURL])
                }
                .controlSize(.small)
                Button("Open Applications") {
                    NSWorkspace.shared.open(
                        URL(fileURLWithPath: "/Applications", isDirectory: true)
                    )
                }
                .controlSize(.small)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.orange.opacity(0.12),
            in: RoundedRectangle(cornerRadius: 8)
        )
    }
}

// MARK: - Status presentation

private struct PermissionStatusBadge: View {
    let status: PermissionStatus

    var body: some View {
        Label(status.label, systemImage: status.symbol)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(status.tint)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(status.tint.opacity(0.12), in: Capsule())
    }
}

private extension PermissionStatus {
    var label: String {
        switch self {
        case .granted: "Granted"
        case .denied: "Denied"
        case .notDetermined: "Not granted"
        case .restricted: "Restricted"
        }
    }

    var symbol: String {
        switch self {
        case .granted: "checkmark.circle.fill"
        case .denied: "xmark.circle.fill"
        case .notDetermined: "circle.dashed"
        case .restricted: "lock.fill"
        }
    }

    var tint: Color {
        switch self {
        case .granted: .green
        case .denied: .red
        case .notDetermined: .secondary
        case .restricted: .orange
        }
    }
}
