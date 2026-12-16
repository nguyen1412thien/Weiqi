import SwiftUI

struct LearnWindowView: View {
    @Environment(\.openWindow) private var openWindow
    @State private var store = LearnSessionStore()
    @State private var expandedChapters: Set<String> = ["ch1", "ch2", "ch3", "ch4"]

    var body: some View {
        NavigationSplitView {
            sidebarView
                .navigationSplitViewColumnWidth(min: 240, ideal: 265, max: 310)
        } detail: {
            HStack(spacing: 0) {
                boardStageView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                Divider()

                inspectorView
                    .frame(width: 320)
            }
        }
        .navigationTitle("Learn Go")
        .toolbarBackground(.hidden, for: .windowToolbar)
        .onDisappear {
            openWindow(id: "new-match")
        }
    }

    private var sidebarView: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(LearnL10n.courseProgress(store.language))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(store.completedLessonCount)/\(store.totalLessonCount)")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                ProgressView(
                    value: Double(store.completedLessonCount),
                    total: Double(max(1, store.totalLessonCount))
                )
                .tint(.accentColor)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)

            List {
                ForEach(store.chapters) { chapter in
                    DisclosureGroup(
                        isExpanded: Binding(
                            get: { expandedChapters.contains(chapter.id) },
                            set: { isOpen in
                                if isOpen {
                                    expandedChapters.insert(chapter.id)
                                } else {
                                    expandedChapters.remove(chapter.id)
                                }
                            }
                        )
                    ) {
                        ForEach(chapter.lessons) { lesson in
                            Button {
                                store.selectLesson(lesson, inChapterID: chapter.id)
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: store.progress.isCompleted(lesson.id) ? "checkmark.circle.fill" : "circle")
                                        .font(.caption)
                                        .foregroundStyle(store.progress.isCompleted(lesson.id) ? .green : .secondary)

                                    Text("\(lesson.number) \(LearnL10n.lessonTitle(lesson, lang: store.language))")
                                        .font(.callout)
                                        .lineLimit(1)

                                    Spacer()
                                }
                                .padding(.vertical, 3)
                                .padding(.horizontal, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(store.selectedLesson.id == lesson.id ? Color.accentColor.opacity(0.16) : Color.clear)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(LearnL10n.chapterLabel(chapter.number, title: chapter.title, lang: store.language))
                                .font(.subheadline.weight(.semibold))
                            Text(LearnL10n.chapterSubtitle(chapter.number, fallback: chapter.subtitle, lang: store.language))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                if expandedChapters.contains(chapter.id) {
                                    expandedChapters.remove(chapter.id)
                                } else {
                                    expandedChapters.insert(chapter.id)
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.sidebar)
        }
    }

    private var boardStageView: some View {
        VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(LearnL10n.lessonHeader(store.selectedLesson, lang: store.language))
                        .font(.title3.weight(.semibold))
                    Text(LearnL10n.boardSubtitle(store.selectedLesson, lang: store.language))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if store.isCompleted {
                    Label(LearnL10n.completedBadge(store.language), systemImage: "checkmark.seal.fill")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.green.opacity(0.12), in: Capsule())
                }

                Picker("", selection: $store.language) {
                    ForEach(LearnLanguage.allCases) { lang in
                        Text(lang.rawValue).tag(lang)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 92)
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)

            LearnGobanView(store: store)
                .padding(.horizontal, 28)
                .padding(.bottom, 24)
        }
    }

    private var inspectorView: some View {
        VStack(alignment: .leading, spacing: 16) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(LearnL10n.lessonSection(store.language), systemImage: "book.closed.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        Text(LearnL10n.lessonIntro(store.selectedLesson, lang: store.language))
                            .font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 6) {
                        Label(LearnL10n.goalSection(store.language), systemImage: "target")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.accentColor)

                        Text(LearnL10n.lessonGoal(store.selectedLesson, lang: store.language))
                            .font(.callout.weight(.medium))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                    if let feedback = store.feedbackMessage {
                        let color: Color = switch store.feedbackIsPositive {
                        case true: .green
                        case false: .orange
                        case nil: .accentColor
                        }
                        let icon = switch store.feedbackIsPositive {
                        case true: "checkmark.circle.fill"
                        case false: "exclamationmark.triangle.fill"
                        case nil: "lightbulb.fill"
                        }

                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: icon)
                                .foregroundStyle(color)
                                .padding(.top, 2)
                            Text(feedback)
                                .font(.callout)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
                .padding(16)
            }

            Divider()

            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Button {
                        store.showHint()
                    } label: {
                        Label(LearnL10n.hintButton(store.language), systemImage: "lightbulb")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .disabled(store.isCompleted || store.isWaitingForReply)

                    Button {
                        store.resetLesson()
                    } label: {
                        Label(LearnL10n.resetButton(store.language), systemImage: "arrow.counterclockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    if store.selectedLesson.allowPass {
                        Button(LearnL10n.passButton(store.language)) {
                            store.playPass()
                        }
                        .buttonStyle(.bordered)
                        .disabled(!store.canLocalPlayerMove)
                    }
                }

                HStack(spacing: 8) {
                    Button {
                        store.goToPreviousLesson()
                    } label: {
                        Label(LearnL10n.previousButton(store.language), systemImage: "chevron.left")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .disabled(!store.canGoPrevious)

                    Button {
                        store.goToNextLesson()
                    } label: {
                        HStack {
                            Text(LearnL10n.nextButton(store.language))
                            Image(systemName: "chevron.right")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!store.canGoNext)
                }

                if store.isCompleted || store.completedLessonCount >= 7 {
                    Button {
                        let config = MatchConfiguration(
                            boardSize: .nine,
                            ruleset: .japanese,
                            komi: 6.5,
                            gameMode: .ai,
                            aiDifficulty: .beginner,
                            playerColor: .black
                        )
                        openWindow(id: "match", value: config)
                    } label: {
                        Label(LearnL10n.playBeginnerAI(store.language), systemImage: "cpu")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(16)
        }
    }
}
