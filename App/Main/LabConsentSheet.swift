import CourseKit
import DesignSystem
import SwiftUI

/// Shown before a lab that adds Linux capabilities is created (docs/DESIGN.md §6.4).
struct LabConsentSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let lesson: Lesson

    static func explanation(_ capability: Capability) -> String {
        switch capability {
        case .netAdmin: "NET_ADMIN: change network and firewall settings inside that container only."
        case .sysAdmin: "SYS_ADMIN: create namespaces, mount filesystems and manage cgroups inside that container only."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Label("This lesson uses a lab environment", systemImage: "shield.lefthalf.filled")
                .font(.title2.bold())
            Text("“\(lesson.title)” runs in a separate container with extra permission:")
                .font(TypeScale.prose)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ForEach(lesson.manifest.environment.capabilities, id: \.self) { capability in
                    Label(Self.explanation(capability), systemImage: "checkmark.shield")
                }
            }
            .font(TypeScale.ui)
            Text("Your Mac and your other containers are not affected.")
                .font(TypeScale.meta)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Not Now") { model.pendingConsentLesson = nil; dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Allow for This Lesson") { model.grantConsent(for: lesson); dismiss() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Spacing.xl)
        .frame(width: Layout.sheetWidth)
    }
}
