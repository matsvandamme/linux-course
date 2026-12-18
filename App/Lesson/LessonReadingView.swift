import CourseKit
import DesignSystem
import SwiftUI

/// The lesson text: a solid reading surface, at most 720 pt wide (docs/DESIGN.md §2.8).
struct LessonReadingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let lesson: Lesson

    var body: some View {
        let blocks = MarkdownBlockParser().parse(lesson.markdown).blocks
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.m) {
                LessonHeader(lesson: lesson)
                ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                    if case .heading(1, _) = block {
                        EmptyView()  // The header already shows the title.
                    } else {
                        BlockView(block: block, lesson: lesson)
                    }
                }
                NextLessonFooter(lesson: lesson)
            }
            .frame(maxWidth: Layout.readingMaxWidth, alignment: .leading)
            .padding(.horizontal, Spacing.xxl)
            .padding(.top, Spacing.xl)
            .padding(.bottom, Spacing.xxxl)
            .frame(maxWidth: .infinity)
        }
        .background(Surface.reading)
        .onChange(of: model.scrollTargetExerciseID) { _, target in
            guard let target else { return }
            withMotion(.standard, reduceMotion: reduceMotion) { proxy.scrollTo(target, anchor: .center) }
            model.scrollTargetExerciseID = nil
        }
        }
        .environment(\.openURL, OpenURLAction { url in
            if url.scheme == "lesson" {
                model.open(lessonID: url.host() ?? url.absoluteString.replacingOccurrences(of: "lesson:", with: ""))
                return .handled
            }
            return .systemAction
        })
        .id(lesson.id)
    }
}

private struct LessonHeader: View {
    let lesson: Lesson
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Label {
                Text((model.course?.module(id: lesson.moduleID)?.title ?? "").uppercased())
            } icon: {
                Image(systemName: model.course?.module(id: lesson.moduleID)?.symbol ?? "book")
                    .foregroundStyle(lesson.level.tone.accent)
            }
            .font(TypeScale.meta.bold())
            .foregroundStyle(.secondary)

            Text(lesson.title)
                .font(TypeScale.lessonTitle)
                .accessibilityAddTraits(.isHeader)
                .accessibilityHeading(.h1)

            HStack(spacing: Spacing.m) {
                Label("\(lesson.manifest.estimatedMinutes) min", systemImage: "clock")
                Label("\(lesson.exercises.count) exercise\(lesson.exercises.count == 1 ? "" : "s")", systemImage: "checklist")
            }
            .font(TypeScale.meta)
            .foregroundStyle(.secondary)
        }
        .padding(.bottom, Spacing.s)
    }
}

private struct NextLessonFooter: View {
    @Environment(AppModel.self) private var model
    let lesson: Lesson

    var body: some View {
        if let next = model.course?.lesson(after: lesson.id) {
            Divider().padding(.vertical, Spacing.m)
            HStack {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text("Up next").font(TypeScale.meta).foregroundStyle(.secondary)
                    Text(next.title).font(TypeScale.h4)
                }
                Spacer()
                Button("Next Lesson") { model.open(lessonID: next.id) }
            }
        }
    }
}
