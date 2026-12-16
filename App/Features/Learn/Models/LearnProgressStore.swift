import Foundation
import Observation

@Observable
@MainActor
final class LearnProgressStore {
    static let shared = LearnProgressStore()

    private let storageKey = "weiqi.learn.completedLessonIds"
    private(set) var completedLessonIDs: Set<String>

    private init() {
        let saved = UserDefaults.standard.stringArray(forKey: storageKey) ?? []
        self.completedLessonIDs = Set(saved)
    }

    func isCompleted(_ lessonID: String) -> Bool {
        completedLessonIDs.contains(lessonID)
    }

    func markCompleted(_ lessonID: String) {
        guard !completedLessonIDs.contains(lessonID) else { return }
        completedLessonIDs.insert(lessonID)
        UserDefaults.standard.set(Array(completedLessonIDs), forKey: storageKey)
    }

    func resetAllProgress() {
        completedLessonIDs.removeAll()
        UserDefaults.standard.removeObject(forKey: storageKey)
    }
}
