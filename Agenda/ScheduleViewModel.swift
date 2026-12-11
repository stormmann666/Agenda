//
//  ScheduleViewModel.swift
//  Agenda
//
//  Created by Codex on 27/11/25.
//

import SwiftUI
import UIKit

protocol FocusStorageProvider {
    func loadFocuses() -> [FocusItem]
    func saveFocuses(_ focuses: [FocusItem])
}

protocol FocusRemoteService {
    func importFocuses() async throws -> [FocusItem]
    func exportFocuses(_ focuses: [FocusItem]) async throws
    func createFocus(_ focus: FocusItem) async throws
    func updateFocus(_ focus: FocusItem) async throws
    func deleteFocus(_ focusID: UUID) async throws
    func updateCategoryMappings(_ categories: [TaskCategory])
    func canonicalFocusID(for id: UUID) -> UUID
}

extension FocusRemoteService {
    func canonicalFocusID(for id: UUID) -> UUID { id }
    func updateCategoryMappings(_ categories: [TaskCategory]) { }
}

protocol TaskCategoryRemoteService {
    func importCategories() async throws -> [TaskCategory]
    func createCategory(_ category: TaskCategory) async throws
    func updateCategory(_ category: TaskCategory) async throws
    func deleteCategory(_ categoryID: UUID) async throws
}

struct TaskCategory: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var colorHex: String

    init(id: UUID = UUID(), name: String, colorHex: String) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
    }

    var color: Color {
        Color(hex: colorHex)
    }
}

struct TaskItem: Identifiable, Codable, Hashable {
    let id: UUID
    var categoryID: UUID
    var startIndex: Int
    var duration: Int
    var isCompleted: Bool
    var focusID: UUID?
    var isFocusIndeterminate: Bool

    init(id: UUID = UUID(),
         categoryID: UUID,
         startIndex: Int,
         duration: Int,
         isCompleted: Bool = false,
         focusID: UUID? = nil,
         isFocusIndeterminate: Bool = false) {
        self.id = id
        self.categoryID = categoryID
        self.startIndex = startIndex
        self.duration = duration
        self.isCompleted = isCompleted
        self.focusID = focusID
        self.isFocusIndeterminate = isFocusIndeterminate
    }

    enum CodingKeys: String, CodingKey {
        case id, categoryID, startIndex, duration, isCompleted, focusID, isFocusIndeterminate
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        categoryID = try container.decode(UUID.self, forKey: .categoryID)
        startIndex = try container.decode(Int.self, forKey: .startIndex)
        duration = try container.decode(Int.self, forKey: .duration)
        isCompleted = try container.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false
        focusID = try container.decodeIfPresent(UUID.self, forKey: .focusID)
        isFocusIndeterminate = try container.decodeIfPresent(Bool.self, forKey: .isFocusIndeterminate) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(categoryID, forKey: .categoryID)
        try container.encode(startIndex, forKey: .startIndex)
        try container.encode(duration, forKey: .duration)
        try container.encode(isCompleted, forKey: .isCompleted)
        try container.encodeIfPresent(focusID, forKey: .focusID)
        try container.encode(isFocusIndeterminate, forKey: .isFocusIndeterminate)
    }
}

enum FocusKind: String, Codable, CaseIterable, Identifiable {
    case project
    case once
    case daily

    var id: Self { self }

    var title: String {
        switch self {
        case .project: "Proyecto"
        case .once: "Una vez"
        case .daily: "Cada día"
        }
    }
}

struct FocusCompletion: Codable, Hashable {
    let day: Date
    let taskID: UUID?
    let minutes: Int
}

struct FocusItem: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var expectedMinutes: Int?
    var actualMinutes: Int?
    var isCompleted: Bool?
    var taskIDs: [UUID]
    var proposedCategoryID: UUID?
    var priority: Int
    let kind: FocusKind
    var completions: [FocusCompletion]

    var quickFocusTargetMinutes: Int? {
        guard kind != .project, let expectedMinutes, expectedMinutes > 0 else { return nil }
        return expectedMinutes
    }

    init(id: UUID = UUID(),
         name: String,
         expectedMinutes: Int? = nil,
         actualMinutes: Int? = nil,
         isCompleted: Bool? = nil,
         taskIDs: [UUID] = [],
         proposedCategoryID: UUID? = nil,
         priority: Int = 0,
         kind: FocusKind = .project,
         completions: [FocusCompletion] = []) {
        self.id = id
        self.name = name
        self.expectedMinutes = expectedMinutes
        self.actualMinutes = actualMinutes
        self.isCompleted = isCompleted
        self.taskIDs = taskIDs
        self.proposedCategoryID = proposedCategoryID
        self.priority = max(0, min(priority, 5))
        self.kind = kind
        self.completions = completions
    }

    enum CodingKeys: String, CodingKey {
        case id, name, expectedMinutes, actualMinutes, isCompleted, taskIDs, assignedTaskID, proposedCategoryID, priority
        case kind, completions
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        expectedMinutes = try container.decodeIfPresent(Int.self, forKey: .expectedMinutes)
        actualMinutes = try container.decodeIfPresent(Int.self, forKey: .actualMinutes)
        isCompleted = try container.decodeIfPresent(Bool.self, forKey: .isCompleted)
        if let decodedTaskIDs = try container.decodeIfPresent([UUID].self, forKey: .taskIDs) {
            taskIDs = decodedTaskIDs
        } else if let legacyID = try container.decodeIfPresent(UUID.self, forKey: .assignedTaskID) {
            taskIDs = [legacyID]
        } else {
            taskIDs = []
        }
        proposedCategoryID = try container.decodeIfPresent(UUID.self, forKey: .proposedCategoryID)
        priority = (try container.decodeIfPresent(Int.self, forKey: .priority)) ?? 0
        kind = try container.decodeIfPresent(FocusKind.self, forKey: .kind) ?? .project
        completions = try container.decodeIfPresent([FocusCompletion].self, forKey: .completions) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(expectedMinutes, forKey: .expectedMinutes)
        try container.encodeIfPresent(actualMinutes, forKey: .actualMinutes)
        try container.encodeIfPresent(isCompleted, forKey: .isCompleted)
        try container.encode(taskIDs, forKey: .taskIDs)
        try container.encodeIfPresent(proposedCategoryID, forKey: .proposedCategoryID)
        try container.encode(priority, forKey: .priority)
        if kind != .project {
            try container.encode(kind, forKey: .kind)
            try container.encode(completions, forKey: .completions)
        }
    }
}

struct TimelineBlock: Identifiable {
    let index: Int
    let span: Int
    let task: TaskItem?
    let startDate: Date

    var id: Int { index }
}

struct FocusScheduleProposal: Identifiable, Hashable {
    let id: UUID
    let focusID: UUID
    let categoryID: UUID
    let startIndex: Int
    let duration: Int

    init(id: UUID = UUID(),
         focusID: UUID,
         categoryID: UUID,
         startIndex: Int,
         duration: Int) {
        self.id = id
        self.focusID = focusID
        self.categoryID = categoryID
        self.startIndex = startIndex
        self.duration = duration
    }
}

struct AvoidedScheduleWindow: Identifiable, Equatable {
    let id: UUID
    var start: Date
    var end: Date

    init(id: UUID = UUID(), referenceDate: Date = Date(), startHour: Int = 13, endHour: Int = 14) {
        self.init(id: id, referenceDate: referenceDate, startMinutes: startHour * 60, endMinutes: endHour * 60)
    }

    init(id: UUID = UUID(), referenceDate: Date = Date(), startMinutes: Int, endMinutes: Int) {
        self.id = id
        start = Self.date(on: referenceDate, at: startMinutes) ?? referenceDate
        end = Self.date(on: referenceDate, at: endMinutes) ?? referenceDate
    }

    var startMinutes: Int {
        let components = Calendar.current.dateComponents([.hour, .minute], from: start)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }

    var endMinutes: Int {
        let calendar = Calendar.current
        if end > start, !calendar.isDate(start, inSameDayAs: end), end == calendar.startOfDay(for: end) {
            return 24 * 60
        }
        let components = calendar.dateComponents([.hour, .minute], from: end)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }

    func range(on day: Date) -> Range<Date>? {
        guard startMinutes < endMinutes,
              let startOnDay = Self.date(on: day, at: startMinutes),
              let endOnDay = Self.date(on: day, at: endMinutes),
              startOnDay < endOnDay else { return nil }
        return startOnDay..<endOnDay
    }

    private static func date(on day: Date, at minutes: Int) -> Date? {
        let calendar = Calendar.current
        if minutes == 24 * 60 {
            return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: day))
        }
        return calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)
    }
}

private struct PersistedAvoidedScheduleWindow: Codable {
    let startMinutes: Int
    let endMinutes: Int
}

private struct SchedulePause: Codable {
    let startedAt: Date
    var appliedBlocks: Int
}

private struct PausedSchedule: Codable {
    let tasks: [TaskItem]
    let pause: SchedulePause
}

private struct FocusScheduleCandidate {
    let focus: FocusItem
    let categoryID: UUID
    var remainingBlocks: Int?

    var priority: Int { focus.kind == .project ? focus.priority : 3 }
}

final class ScheduleViewModel: ObservableObject {
    static let blockMinutes = 5
    static let defaultManualFocusMinutes = 20
    static let manualFocusMinuteRange = blockMinutes...90

    static func isValidManualFocusDuration(_ minutes: Int) -> Bool {
        manualFocusMinuteRange.contains(minutes) && minutes.isMultiple(of: blockMinutes)
    }
    private let categoryService: TaskCategoryRemoteService
    static var blocksPerHour: Int { max(1, 60 / blockMinutes) }
    private static let appGroupID = "group.com.antoniomunoz.Agenda"
    @Published var categories: [TaskCategory] {
        didSet {
            updateFocusServiceResolver()
        }
    }
    @Published private(set) var categoryRefreshError: String?
    @Published private(set) var categoryMutationError: String?
    private var categoryMutationTask: Task<Void, Never>?
    @Published private(set) var isRefreshingCategories = false
    @Published private(set) var categoriesLastRefreshedAt: Date?
    private var categoryRefreshVersion = 0
    @Published var tasks: [TaskItem]
    @Published private var pause: SchedulePause?
    @Published var dayLogs: [ScheduleDayLog]
    @Published var focuses: [FocusItem]

    @Published private(set) var dayStart: Date
    var dayEnd: Date
    var isPaused: Bool { pause != nil }

    private let avoidedWindowsStorageKey = "agenda.autoFocus.avoidedWindows"
    private let wakeUpKey = "agenda.wakeUpAnchor"
    private let tasksKey = "agenda.tasks.storage"
    private let categoriesKey = "agenda.categories.storage"
    private let dayLogsKey = "agenda.dayLogs.storage"
    private let blockVersionKey = "agenda.blockMinutes.version"
    private let legacyBlockMinutes = 15
    private let focusesKey = "agenda.focuses.storage"
    private var calendar: Calendar
    private let defaults: UserDefaults
    private let fallbackDefaults = UserDefaults.standard
    private let focusService: FocusRemoteService
    private let focusCache: FocusStorageProvider?
    private let quickFocusStorage: UserDefaultsFocusStorage

    private static let quickFocusCategory = TaskCategory(
        id: UUID(uuidString: "2CB33BF9-26D7-4E20-80DD-D2B81C7B0896")!,
        name: "Focus", colorHex: "#697386"
    )

    init(defaults: UserDefaults = UserDefaults(suiteName: ScheduleViewModel.appGroupID) ?? .standard,
         calendar: Calendar = Calendar.current,
         focusService: FocusRemoteService? = SupabaseFocusService.shared,
         categoryService: TaskCategoryRemoteService? = SupabaseTaskCategoryService.shared,
         now: Date = Date()) {
        //en focuservice cabiamos el DB o local
        
        
        var normalizedCalendar = calendar
        normalizedCalendar.timeZone = TimeZone.current
        self.calendar = normalizedCalendar
        self.defaults = defaults
        let resolvedFocusService = focusService ?? UserDefaultsFocusStorage(defaults: defaults, key: focusesKey)
        self.focusService = resolvedFocusService
        self.categoryService = categoryService ?? SupabaseTaskCategoryService.shared
        self.focusCache = resolvedFocusService as? FocusStorageProvider
        self.quickFocusStorage = UserDefaultsFocusStorage(defaults: defaults, key: "agenda.quickFocuses.storage")
        categories = []
        tasks = []
        dayLogs = []
        focuses = []

        let candidateStart = Self.dailyStart(for: now, calendar: self.calendar)
        let stored = defaults.object(forKey: wakeUpKey) as? Date
        var previousDayStart: Date?
        let initialStart: Date
        if let stored, stored >= candidateStart {
            initialStart = stored
        } else {
            previousDayStart = stored
            initialStart = candidateStart
        }
        dayStart = initialStart
        let nextMidnight = self.calendar.startOfDay(for: self.calendar.date(byAdding: .day, value: 1, to: initialStart) ?? initialStart)
        dayEnd = nextMidnight

        migrateLegacyDataIfNeeded()

        categories = loadCategories()
        updateFocusServiceResolver()
        //focuses = loadCachedFocuses()
        let taskData = defaults.data(forKey: tasksKey)
        let pausedSchedule = taskData.flatMap { try? JSONDecoder().decode(PausedSchedule.self, from: $0) }
        let storedTasks = pausedSchedule?.tasks ?? taskData.flatMap { try? JSONDecoder().decode([TaskItem].self, from: $0) }
        var loadedTasks = normalizeLoadedTasks(storedTasks ?? [])
        var loadedLogs = loadDayLogs()

        let storedBlockVersion: Int
        if defaults.object(forKey: blockVersionKey) == nil {
            storedBlockVersion = legacyBlockMinutes
        } else {
            let value = defaults.integer(forKey: blockVersionKey)
            storedBlockVersion = value == 0 ? Self.blockMinutes : value
        }

        if storedBlockVersion != Self.blockMinutes {
            loadedTasks = convert(tasks: loadedTasks, from: storedBlockVersion, to: Self.blockMinutes, clampToDay: true)
            loadedLogs = loadedLogs.map { log in
                let converted = convert(tasks: log.tasks, from: storedBlockVersion, to: Self.blockMinutes, clampToDay: false)
                return ScheduleDayLog(id: log.id, date: log.date, tasks: converted)
            }
            if let data = try? JSONEncoder().encode(loadedTasks) {
                defaults.set(data, forKey: tasksKey)
            }
            if let data = try? JSONEncoder().encode(loadedLogs) {
                defaults.set(data, forKey: dayLogsKey)
            }
        }
        defaults.set(Self.blockMinutes, forKey: blockVersionKey)

        dayLogs = loadedLogs
        if let previousDayStart {
            archiveDay(date: previousDayStart, tasks: loadedTasks)
            tasks = []
            saveTasks()
        } else {
            tasks = loadedTasks
        }
        defaults.set(initialStart, forKey: wakeUpKey)
        focuses = quickFocusStorage.loadFocuses()
        cleanupFocusAssignments()
        if previousDayStart == nil {
            pause = pausedSchedule?.pause
            updatePause(at: now)
        }
    }

    var totalBlocks: Int {
        max(1, Int(dayEnd.timeIntervalSince(dayStart) / Double(Self.blockMinutes * 60)))
    }

    func timelineBlocks() -> [TimelineBlock] {
        timelineBlocks(for: dayStart)
    }

    func timelineBlocks(for date: Date) -> [TimelineBlock] {
        let blocksCount = totalBlocks(for: date)
        guard blocksCount > 0 else { return [] }
        let dayTasks = timelineTasks(for: date)
        let baseStart = timelineDayStart(for: date)
        var blocks: [TimelineBlock] = []
        var pointer = 0
        let sortedTasks = dayTasks.sorted { $0.startIndex < $1.startIndex }

        while pointer < blocksCount {
            if let task = sortedTasks.first(where: { $0.startIndex == pointer }) {
                let startDate = baseStart.addingTimeInterval(Double(pointer * Self.blockMinutes) * 60)
                blocks.append(TimelineBlock(index: pointer, span: task.duration, task: task, startDate: startDate))
                pointer += task.duration
            } else {
                let startDate = baseStart.addingTimeInterval(Double(pointer * Self.blockMinutes) * 60)
                blocks.append(TimelineBlock(index: pointer, span: 1, task: nil, startDate: startDate))
                pointer += 1
            }
        }

        return blocks
    }

    func label(for index: Int) -> String {
        label(for: index, on: dayStart)
    }

    func label(for index: Int, on date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: self.date(for: index, on: date))
    }

    func date(for index: Int) -> Date {
        date(for: index, on: dayStart)
    }

    func date(for index: Int, on date: Date) -> Date {
        let start = timelineDayStart(for: date)
        return start.addingTimeInterval(Double(index * Self.blockMinutes) * 60)
    }

    func category(for id: UUID) -> TaskCategory? {
        if id == Self.quickFocusCategory.id { return Self.quickFocusCategory }
        return categories.first { $0.id == id }
    }

    func categoryID(named name: String) -> UUID? {
        categories.first {
            $0.name.caseInsensitiveCompare(name) == .orderedSame
        }?.id
    }

    func isHourBoundaryBlock(index: Int) -> Bool {
        isHourBoundaryBlock(index: index, on: dayStart)
    }

    func isHourBoundaryBlock(index: Int, on date: Date) -> Bool {
        let blockMinutes = Self.blockMinutes
        guard blockMinutes > 0 else { return false }
        let minutesFromStart = index * blockMinutes
        let start = timelineDayStart(for: date)
        let targetDate = start.addingTimeInterval(Double(minutesFromStart * 60))
        let minute = calendar.component(.minute, from: targetDate)
        return minute == 0
    }

    func hourNumber(for index: Int) -> Int {
        hourNumber(for: index, on: dayStart)
    }

    func hourNumber(for index: Int, on date: Date) -> Int {
        let minutesFromStart = index * Self.blockMinutes
        let start = timelineDayStart(for: date)
        let targetDate = start.addingTimeInterval(Double(minutesFromStart * 60))
        return calendar.component(.hour, from: targetDate)
    }

    func endCurrentDay() {
        guard let nextStart = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return }
        startNewDay(at: nextStart)
    }

    func advanceDayIfNeeded(at date: Date = Date()) {
        let currentStart = Self.dailyStart(for: date, calendar: calendar)
        if currentStart > dayStart {
            startNewDay(at: currentStart)
        }
    }

    private func startNewDay(at nextStart: Date) {
        archiveDay(date: dayStart, tasks: tasks)
        pause = nil
        mutateTasks { tasks in
            tasks.removeAll()
        }
        dayEnd = timelineDayEnd(for: nextStart)
        dayStart = nextStart
        defaults.set(dayStart, forKey: wakeUpKey)
    }

    @discardableResult
    func addTask(at index: Int, category: TaskCategory, duration: Int = 1) -> TaskItem? {
        let newTask = TaskItem(categoryID: category.id, startIndex: index, duration: duration)
        guard canPlace(start: index, duration: newTask.duration) else { return nil }
        mutateTasks { tasks in
            tasks.append(newTask)
            tasks.sort { $0.startIndex < $1.startIndex }
        }
        return newTask
    }

    func canPlace(start: Int, duration: Int, ignoring taskID: UUID? = nil) -> Bool {
        guard start >= 0 else { return false }
        let end = start + duration
        guard end <= totalBlocks else { return false }
        for task in tasks where task.id != taskID {
            let taskEnd = task.startIndex + task.duration
            if (start < taskEnd) && (end > task.startIndex) {
                return false
            }
        }
        return true
    }

    func move(task: TaskItem, by delta: Int) {
        guard delta != 0 else { return }
        let newStart = max(0, min(totalBlocks - task.duration, task.startIndex + delta))
        move(task: task, to: newStart)
    }

    func move(task: TaskItem, to startIndex: Int) {
        update(taskID: task.id) { mutable in
            let clamped = max(0, min(totalBlocks - mutable.duration, startIndex))
            guard canPlace(start: clamped, duration: mutable.duration, ignoring: mutable.id) else { return }
            mutable.startIndex = clamped
        }
    }

    func resize(task: TaskItem, newDuration: Int) {
        guard newDuration >= 1 else { return }
        update(taskID: task.id) { mutable in
            guard canPlace(start: mutable.startIndex, duration: newDuration, ignoring: mutable.id) else { return }
            mutable.duration = newDuration
        }
    }

    func setCategory(_ category: TaskCategory, for task: TaskItem) {
        update(taskID: task.id) { mutable in
            mutable.categoryID = category.id
        }
    }

    func toggleCompletion(for task: TaskItem) {
        guard let currentTask = self.task(with: task.id) else { return }
        update(taskID: task.id) { mutable in
            mutable.isCompleted.toggle()
        }

        if currentTask.isCompleted {
            mutateFocuses { focuses in
                for index in focuses.indices where focuses[index].kind != .project {
                    focuses[index].completions.removeAll { $0.taskID == currentTask.id }
                }
            }
        }
        if let focusID = currentTask.focusID,
           let focus = focus(with: focusID) {
            if focus.kind == .project {
                logFocusUsage(focus, minutes: currentTask.duration * Self.blockMinutes)
            } else if !currentTask.isCompleted {
                recordQuickFocusCompletion(focus, task: currentTask)
            }
        }
    }

    func delete(task: TaskItem) {
        mutateTasks { tasks in
            tasks.removeAll { $0.id == task.id }
        }
        if let focusID = task.focusID {
            mutateFocuses { focuses in
                if let index = focuses.firstIndex(where: { $0.id == focusID }) {
                    focuses[index].taskIDs.removeAll { $0 == task.id }
                }
            }
        }
    }

    func task(with id: UUID) -> TaskItem? {
        tasks.first { $0.id == id }
    }

    func focus(with id: UUID) -> FocusItem? {
        focuses.first { $0.id == id }
    }

    func addFocus(name: String,
                  expectedMinutes: Int? = nil,
                  actualMinutes: Int? = nil,
                  proposedCategoryID: UUID? = nil,
                  priority: Int = 0,
                  kind: FocusKind = .project) -> FocusItem {
        let id = UUID()
        let newFocus = FocusItem(id: kind == .project ? focusService.canonicalFocusID(for: id) : id,
                                 name: name.isEmpty ? "Nuevo focus" : name,
                                 expectedMinutes: expectedMinutes,
                                 actualMinutes: actualMinutes,
                                 proposedCategoryID: proposedCategoryID,
                                 priority: priority,
                                 kind: kind)
        mutateFocuses { focuses in
            focuses.append(newFocus)
        }
        return newFocus
    }

    func updateFocus(_ focus: FocusItem) {
        mutateFocuses { focuses in
            guard let index = focuses.firstIndex(where: { $0.id == focus.id }) else { return }
            focuses[index] = focus
        }
    }

    func importFocuses(from text: String) {
        let importedFocuses = QuickFocusImportLine.parse(text).map { line in
            let kind = line.kind
            let id = UUID()
            return FocusItem(id: kind == .project ? focusService.canonicalFocusID(for: id) : id,
                             name: line.name,
                             expectedMinutes: line.minutes,
                             actualMinutes: kind == .project ? 0 : nil,
                             priority: kind == .project ? 1 : 0,
                             kind: kind)
        }
        guard !importedFocuses.isEmpty else { return }
        mutateFocuses { $0.append(contentsOf: importedFocuses) }
    }

    func deleteFocus(_ focus: FocusItem) {
        mutateFocuses { focuses in
            focuses.removeAll { $0.id == focus.id }
        }
        mutateTasks { tasks in
            for index in tasks.indices where tasks[index].focusID == focus.id {
                tasks[index].focusID = nil
                tasks[index].isFocusIndeterminate = false
            }
        }
    }

    func assignFocus(_ focus: FocusItem, to task: TaskItem?) {
        guard let task = task,
              let taskEntity = self.task(with: task.id) else { return }
        if focus.kind != .project {
            guard let currentFocus = self.focus(with: focus.id),
                  canAssignQuickFocus(currentFocus, to: taskEntity) else { return }
        }
        let taskID = task.id
        let previousFocusID = taskEntity.focusID

        mutateTasks { tasks in
            guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return }
            tasks[index].focusID = focus.id
            tasks[index].isFocusIndeterminate = false
        }

        mutateFocuses { focuses in
            guard let index = focuses.firstIndex(where: { $0.id == focus.id }) else { return }
            if !focuses[index].taskIDs.contains(taskID) {
                focuses[index].taskIDs.append(taskID)
            }
        }

        if let previous = previousFocusID, previous != focus.id {
            mutateFocuses { focuses in
                if let index = focuses.firstIndex(where: { $0.id == previous }) {
                    focuses[index].taskIDs.removeAll { $0 == taskID }
                }
            }
        }
    }

    @discardableResult
    func scheduleFocusAtCurrentTime(_ focus: FocusItem,
                                    minutes: Int? = nil,
                                    referenceDate: Date = Date()) -> TaskItem? {
        if focus.kind != .project {
            guard let current = self.focus(with: focus.id),
                  !isFocusDone(current), pendingQuickFocusTask(for: current) == nil else { return nil }
            let minutes = minutes ?? preferredManualScheduleMinutes(for: current)
            guard Self.isValidManualFocusDuration(minutes),
                  minutes <= maximumManualScheduleMinutes(for: current) else { return nil }
            let duration = minutes / Self.blockMinutes
            guard let startIndex = nextAvailableStart(after: referenceDate, duration: duration) else { return nil }
            let category = current.proposedCategoryID.flatMap { self.category(for: $0) } ?? Self.quickFocusCategory
            let task = TaskItem(categoryID: category.id, startIndex: startIndex, duration: duration, focusID: current.id)
            mutateTasks { tasks in
                tasks.append(task)
                tasks.sort { $0.startIndex < $1.startIndex }
            }
            return task
        }
        let minutes = minutes ?? Self.defaultManualFocusMinutes
        guard Self.isValidManualFocusDuration(minutes) else { return nil }
        let duration = minutes / Self.blockMinutes
        guard let categoryID = focus.proposedCategoryID,
              let category = category(for: categoryID) else { return nil }
        print("[ScheduleViewModel] Scheduling focus using category id: \(categoryID)")
        guard let startIndex = nextAvailableStart(after: referenceDate, duration: duration) else { return nil }
        guard let newTask = addTask(at: startIndex, category: category, duration: duration) else { return nil }
        assignFocus(focus, to: newTask)
        return task(with: newTask.id)
    }

    /// Builds a non-destructive plan for pending focuses.
    /// Existing boxes are never moved and already scheduled, unfinished focus time
    /// is deducted so running the planner repeatedly does not duplicate work.
    func proposeFocusSchedule(from referenceDate: Date = Date(),
                              minimumSessionMinutes: Int = 15,
                              maximumSessionMinutes: Int = 30,
                              oneSessionPerRound: Bool = false,
                              maximumConsecutiveSameCategory: Int = 2,
                              breakMinutes: Int = 0,
                              avoiding avoidedTimeRanges: [Range<Date>] = []) -> [FocusScheduleProposal] {
        guard let firstBlock = blockIndex(for: referenceDate, rounding: .up) else { return [] }
        let minimumBlocks = max(1, Int(ceil(Double(minimumSessionMinutes) / Double(Self.blockMinutes))))
        let maximumBlocks = max(minimumBlocks, Int(ceil(Double(maximumSessionMinutes) / Double(Self.blockMinutes))))
        let breakBlocks = max(0, Int(ceil(Double(breakMinutes) / Double(Self.blockMinutes))))

        var candidates = focuses.compactMap { focus -> FocusScheduleCandidate? in
            guard !isFocusDone(focus) else { return nil }
            let proposedCategory = focus.proposedCategoryID.flatMap { category(for: $0) }
            if focus.kind != .project {
                guard pendingQuickFocusTask(for: focus) == nil else { return nil }
                let category = proposedCategory ?? Self.quickFocusCategory
                let sessionBlocks = min(remainingQuickFocusBlocks(for: focus) ?? maximumBlocks, maximumBlocks)
                return FocusScheduleCandidate(focus: focus, categoryID: category.id, remainingBlocks: sessionBlocks)
            }
            guard focus.priority > 0 else { return nil }
            guard let category = proposedCategory ?? (oneSessionPerRound ? Self.quickFocusCategory : nil) else {
                return nil
            }
            guard let expected = focus.expectedMinutes, expected > 0 else {
                return oneSessionPerRound
                    ? FocusScheduleCandidate(focus: focus, categoryID: category.id, remainingBlocks: nil)
                    : nil
            }
            let scheduledMinutes = tasks
                .filter { $0.focusID == focus.id && !$0.isCompleted }
                .reduce(0) { $0 + $1.duration * Self.blockMinutes }
            let remainingMinutes = expected - (focus.actualMinutes ?? 0) - scheduledMinutes
            guard remainingMinutes > 0 else { return nil }
            let remainingBlocks = Int(ceil(Double(remainingMinutes) / Double(Self.blockMinutes)))
            return FocusScheduleCandidate(focus: focus, categoryID: category.id, remainingBlocks: remainingBlocks)
        }
        .sorted { lhs, rhs in
            if lhs.priority != rhs.priority { return lhs.priority > rhs.priority }
            let lhsBlocks = lhs.remainingBlocks ?? maximumBlocks
            let rhsBlocks = rhs.remainingBlocks ?? maximumBlocks
            if lhsBlocks != rhsBlocks { return lhsBlocks < rhsBlocks }
            return lhs.focus.name.localizedCaseInsensitiveCompare(rhs.focus.name) == .orderedAscending
        }

        let freeRanges = freeScheduleRanges(startingAt: firstBlock, avoiding: avoidedTimeRanges)
        if oneSessionPerRound {
            return proposeFocusRounds(candidates, in: freeRanges, minimumBlocks: minimumBlocks,
                                      maximumBlocks: maximumBlocks, breakBlocks: breakBlocks)
        }

        // Build sessions in rounds. Every eligible focus receives one session
        // before any focus receives its second, so priority 1 work is not starved
        // by a long, higher-priority focus.
        typealias Session = (focusID: UUID, categoryID: UUID, duration: Int, canSplit: Bool)
        var pendingSessions: [Session] = []
        while candidates.contains(where: { ($0.remainingBlocks ?? 0) > 0 }) {
            for index in candidates.indices {
                guard let remaining = candidates[index].remainingBlocks, remaining > 0 else { continue }
                let duration = min(remaining, maximumBlocks)
                let candidate = candidates[index]
                pendingSessions.append((candidate.focus.id, candidate.categoryID, duration, candidate.focus.kind == .project))
                candidates[index].remainingBlocks = remaining - duration
            }
        }

        // Alternate categories when the configured streak is reached and a different type is available.
        let consecutiveLimit = max(1, maximumConsecutiveSameCategory)
        var orderedSessions: [Session] = []
        var lastCategoryID: UUID?
        var consecutiveCount = 0
        while !pendingSessions.isEmpty {
            var selectedIndex = 0
            if let lastCategoryID,
               consecutiveCount >= consecutiveLimit,
               let alternativeIndex = pendingSessions.firstIndex(where: { $0.categoryID != lastCategoryID }) {
                selectedIndex = alternativeIndex
            }
            let session = pendingSessions.remove(at: selectedIndex)
            if session.categoryID == lastCategoryID {
                consecutiveCount += 1
            } else {
                lastCategoryID = session.categoryID
                consecutiveCount = 1
            }
            orderedSessions.append(session)
        }

        var proposals: [FocusScheduleProposal] = []
        var mutableRanges = freeRanges
        for session in orderedSessions {
            var remaining = session.duration
            for index in mutableRanges.indices where remaining > 0 {
                var range = mutableRanges[index]
                let duration = min(remaining, range.count)
                guard duration > 0,
                      session.canSplit || duration == remaining,
                      duration >= minimumBlocks || remaining < minimumBlocks else { continue }
                proposals.append(FocusScheduleProposal(focusID: session.focusID,
                                                       categoryID: session.categoryID,
                                                       startIndex: range.lowerBound,
                                                       duration: duration))
                let taskEnd = range.lowerBound + duration
                let nextStart = min(range.upperBound, taskEnd + breakBlocks)
                range = nextStart..<range.upperBound
                remaining -= duration
                mutableRanges[index] = range
            }
        }
        return proposals
    }

    private func proposeFocusRounds(_ sortedCandidates: [FocusScheduleCandidate],
                                    in freeRanges: [Range<Int>],
                                    minimumBlocks: Int,
                                    maximumBlocks: Int,
                                    breakBlocks: Int) -> [FocusScheduleProposal] {
        var candidates = sortedCandidates
        var ranges = freeRanges[...]
        var sessionCounts = Dictionary(grouping: tasks.compactMap(\.focusID), by: { $0 }).mapValues(\.count)
        var proposals: [FocusScheduleProposal] = []

        // Projects with fewer sessions get their turn first. The candidate order
        // breaks ties by priority and includes blocks already on today's agenda.
        while !ranges.isEmpty, let index = candidates.indices.min(by: {
            sessionCounts[candidates[$0].focus.id, default: 0] < sessionCounts[candidates[$1].focus.id, default: 0]
        }) {
            let candidate = candidates[index]
            let sessionBlocks = min(candidate.remainingBlocks ?? maximumBlocks, maximumBlocks)
            let requiredBlocks = candidate.focus.kind == .project ? min(sessionBlocks, minimumBlocks) : sessionBlocks
            guard let rangeIndex = ranges.firstIndex(where: { $0.count >= requiredBlocks }) else {
                candidates.remove(at: index)
                continue
            }
            let range = ranges[rangeIndex]
            let duration = min(sessionBlocks, range.count)
            proposals.append(FocusScheduleProposal(focusID: candidate.focus.id,
                                                   categoryID: candidate.categoryID,
                                                   startIndex: range.lowerBound,
                                                   duration: duration))
            let nextStart = min(range.upperBound, range.lowerBound + duration + breakBlocks)
            ranges = ranges[rangeIndex...]
            ranges[rangeIndex] = nextStart..<range.upperBound

            sessionCounts[candidate.focus.id, default: 0] += 1
            if let remaining = candidate.remainingBlocks {
                if remaining == duration {
                    candidates.remove(at: index)
                } else {
                    candidates[index].remainingBlocks = remaining - duration
                }
            }
        }
        return proposals
    }

    /// Reassigns start times to an explicitly ordered preview while preserving
    /// every proposal's focus, category and duration.
    func reflowFocusSchedule(_ orderedProposals: [FocusScheduleProposal],
                             from referenceDate: Date = Date(),
                             breakMinutes: Int = 0,
                             avoiding avoidedTimeRanges: [Range<Date>] = []) -> [FocusScheduleProposal]? {
        guard !orderedProposals.isEmpty else { return [] }
        guard let firstBlock = blockIndex(for: referenceDate, rounding: .up) else { return nil }
        let breakBlocks = max(0, Int(ceil(Double(breakMinutes) / Double(Self.blockMinutes))))
        let freeRanges = freeScheduleRanges(startingAt: firstBlock, avoiding: avoidedTimeRanges)
        var result: [FocusScheduleProposal] = []
        var scheduleCursor = firstBlock
        for proposal in orderedProposals {
            guard let range = freeRanges.first(where: {
                let candidateStart = max($0.lowerBound, scheduleCursor)
                return candidateStart + proposal.duration <= $0.upperBound
            }) else { return nil }
            let start = max(range.lowerBound, scheduleCursor)
            result.append(FocusScheduleProposal(id: proposal.id,
                                                focusID: proposal.focusID,
                                                categoryID: proposal.categoryID,
                                                startIndex: start,
                                                duration: proposal.duration))
            scheduleCursor = start + proposal.duration + breakBlocks
        }
        return result
    }

    private func freeScheduleRanges(startingAt firstBlock: Int,
                                    avoiding avoidedTimeRanges: [Range<Date>],
                                    reservations: [TaskItem]? = nil,
                                    minimumGap: Int = 2) -> [Range<Int>] {
        var occupied = (reservations ?? tasks).map { $0.startIndex..<($0.startIndex + $0.duration) }
        let blockSeconds = Double(Self.blockMinutes * 60)
        for avoidedTimeRange in avoidedTimeRanges where !avoidedTimeRange.isEmpty {
            let rawStart = Int(floor(avoidedTimeRange.lowerBound.timeIntervalSince(dayStart) / blockSeconds))
            let rawEnd = Int(ceil(avoidedTimeRange.upperBound.timeIntervalSince(dayStart) / blockSeconds))
            let start = max(0, min(totalBlocks, rawStart))
            let end = max(0, min(totalBlocks, rawEnd))
            if start < end { occupied.append(start..<end) }
        }

        var freeRanges: [Range<Int>] = []
        var cursor = firstBlock
        for range in occupied.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            guard range.upperBound > cursor else { continue }
            let gapEnd = min(range.lowerBound, totalBlocks)
            if gapEnd - cursor >= minimumGap {
                freeRanges.append(cursor..<gapEnd)
            }
            cursor = range.upperBound
            if cursor >= totalBlocks { break }
        }
        if totalBlocks - cursor >= minimumGap {
            freeRanges.append(cursor..<totalBlocks)
        }
        return freeRanges
    }

    func focusScheduleFits(_ proposals: [FocusScheduleProposal],
                           from referenceDate: Date,
                           avoiding avoidedTimeRanges: [Range<Date>] = [],
                           reservations: [TaskItem]? = nil) -> Bool {
        guard !proposals.isEmpty else { return true }
        guard let firstBlock = blockIndex(for: referenceDate, rounding: .up) else { return false }
        let freeRanges = freeScheduleRanges(startingAt: firstBlock, avoiding: avoidedTimeRanges, reservations: reservations)
        var nextStart = firstBlock

        for proposal in proposals.sorted(by: { $0.startIndex < $1.startIndex }) {
            guard proposal.startIndex >= nextStart,
                  proposal.startIndex < totalBlocks,
                  proposal.duration > 0,
                  proposal.duration <= totalBlocks - proposal.startIndex else { return false }
            let endIndex = proposal.startIndex + proposal.duration
            guard freeRanges.contains(where: {
                $0.contains(proposal.startIndex) && endIndex <= $0.upperBound
            }) else { return false }
            nextStart = endIndex
        }
        return true
    }

    /// Applies a previously generated plan only if every proposed interval is
    /// still valid. This prevents a stale preview from overwriting newer boxes.
    @discardableResult
    func applyFocusSchedule(_ proposals: [FocusScheduleProposal],
                            from referenceDate: Date = Date(),
                            avoiding avoidedTimeRanges: [Range<Date>] = []) -> Bool {
        guard !proposals.isEmpty,
              focusScheduleFits(proposals, from: referenceDate, avoiding: avoidedTimeRanges) else { return false }
        var newTasks: [TaskItem] = []
        var createdByFocus: [UUID: [UUID]] = [:]
        var scheduledFocusIDs = Set(tasks.lazy.filter { !$0.isCompleted }.compactMap(\.focusID))

        for proposal in proposals.sorted(by: { $0.startIndex < $1.startIndex }) {
            guard let focus = focus(with: proposal.focusID), !isFocusDone(focus),
                  category(for: proposal.categoryID) != nil else { return false }
            if focus.kind != .project {
                guard proposal.duration <= (remainingQuickFocusBlocks(for: focus) ?? totalBlocks),
                      scheduledFocusIDs.insert(focus.id).inserted else { return false }
            }
            let task = TaskItem(categoryID: proposal.categoryID,
                                startIndex: proposal.startIndex,
                                duration: proposal.duration,
                                focusID: proposal.focusID)
            newTasks.append(task)
            createdByFocus[proposal.focusID, default: []].append(task.id)
        }

        mutateTasks { tasks in
            tasks.append(contentsOf: newTasks)
            tasks.sort { $0.startIndex < $1.startIndex }
        }
        mutateFocuses { focuses in
            for index in focuses.indices {
                guard let createdIDs = createdByFocus[focuses[index].id] else { continue }
                focuses[index].taskIDs.append(contentsOf: createdIDs.filter { !focuses[index].taskIDs.contains($0) })
            }
        }
        return true
    }

    func logFocusUsage(_ focus: FocusItem, minutes: Int) {
        guard minutes > 0 else { return }
        mutateFocuses { focuses in
            guard let index = focuses.firstIndex(where: { $0.id == focus.id }) else { return }
            let current = focuses[index].actualMinutes ?? 0
            focuses[index].actualMinutes = current + minutes
        }
    }

    func completeFocus(_ focus: FocusItem) {
        if focus.kind != .project {
            if let current = self.focus(with: focus.id), !isFocusDone(current) {
                toggleQuickFocus(current)
            }
            return
        }
        mutateFocuses { focuses in
            guard let index = focuses.firstIndex(where: { $0.id == focus.id }) else { return }
            focuses[index].isCompleted = true
        }
        Task {
            try? await focusService.deleteFocus(focus.id)
        }
    }

    func isFocusDone(_ focus: FocusItem) -> Bool {
        if focus.kind == .project { return focus.isCompleted == true }
        if let target = focus.quickFocusTargetMinutes {
            return completedQuickFocusMinutes(for: focus) >= target
        }
        return focus.kind == .once ? !focus.completions.isEmpty : focus.completions.contains { $0.day == dayStart }
    }

    func completedQuickFocusMinutes(for focus: FocusItem) -> Int {
        focus.completions.lazy
            .filter { focus.kind == .once || $0.day == self.dayStart }
            .reduce(0) { $0 + $1.minutes }
    }

    private func remainingQuickFocusBlocks(for focus: FocusItem) -> Int? {
        guard let target = focus.quickFocusTargetMinutes else { return nil }
        let remaining = max(0, target - completedQuickFocusMinutes(for: focus))
        let (blocks, remainder) = remaining.quotientAndRemainder(dividingBy: Self.blockMinutes)
        return blocks + (remainder == 0 ? 0 : 1)
    }

    func maximumManualScheduleMinutes(for focus: FocusItem) -> Int {
        let maximum = Self.manualFocusMinuteRange.upperBound
        guard let remaining = remainingQuickFocusBlocks(for: focus) else { return maximum }
        return min(maximum / Self.blockMinutes, remaining) * Self.blockMinutes
    }

    func preferredManualScheduleMinutes(for focus: FocusItem) -> Int {
        let preferred = focus.quickFocusTargetMinutes.flatMap { Self.isValidManualFocusDuration($0) ? $0 : nil }
        return min(preferred ?? Self.defaultManualFocusMinutes, maximumManualScheduleMinutes(for: focus))
    }

    func pendingQuickFocusTask(for focus: FocusItem) -> TaskItem? {
        tasks.first { $0.focusID == focus.id && !$0.isCompleted }
    }

    var pendingQuickFocuses: [FocusItem] {
        focuses.filter { $0.kind != .project && !isFocusDone($0) }
    }

    var completedQuickFocusesToday: [FocusItem] {
        focuses.filter { focus in
            focus.kind != .project && isFocusDone(focus) && focus.completions.contains { $0.day == dayStart }
        }
    }

    func canAssignQuickFocus(_ focus: FocusItem, to task: TaskItem) -> Bool {
        task.focusID == focus.id || (!task.isCompleted && !isFocusDone(focus) && pendingQuickFocusTask(for: focus) == nil)
    }

    func toggleQuickFocus(_ focus: FocusItem) {
        guard let current = self.focus(with: focus.id), current.kind != .project else { return }
        if isFocusDone(current), let completion = current.completions.last(where: { $0.day == dayStart }) {
            if let taskID = completion.taskID, let task = task(with: taskID), task.isCompleted {
                toggleCompletion(for: task)
            } else {
                var updated = current
                if let index = updated.completions.lastIndex(of: completion) {
                    updated.completions.remove(at: index)
                }
                updateFocus(updated)
            }
        } else if let task = pendingQuickFocusTask(for: current) {
            toggleCompletion(for: task)
        } else if current.quickFocusTargetMinutes == nil {
            recordQuickFocusCompletion(current, task: nil)
        }
    }

    private func recordQuickFocusCompletion(_ focus: FocusItem, task: TaskItem?) {
        guard !isFocusDone(focus) else { return }
        var updated = focus
        updated.completions.append(FocusCompletion(day: dayStart, taskID: task?.id,
                                                   minutes: (task?.duration ?? 0) * Self.blockMinutes))
        updateFocus(updated)
    }

    func clearFocus(for task: TaskItem) {
        var removedFocusID: UUID?
        update(taskID: task.id) { mutable in
            removedFocusID = mutable.focusID
            mutable.focusID = nil
            mutable.isFocusIndeterminate = false
        }
        if let focusID = removedFocusID {
            mutateFocuses { focuses in
                if let index = focuses.firstIndex(where: { $0.id == focusID }) {
                    focuses[index].taskIDs.removeAll { $0 == task.id }
                }
            }
        }
    }

    func setTaskFocusIndeterminate(_ task: TaskItem, isIndeterminate: Bool) {
        var removedFocusID: UUID?
        update(taskID: task.id) { mutable in
            if isIndeterminate {
                removedFocusID = mutable.focusID
                mutable.focusID = nil
                mutable.isFocusIndeterminate = true
            } else {
                mutable.isFocusIndeterminate = false
            }
        }
        if let focusID = removedFocusID {
            mutateFocuses { focuses in
                if let index = focuses.firstIndex(where: { $0.id == focusID }) {
                    focuses[index].taskIDs.removeAll { $0 == task.id }
                }
            }
        }
    }

    @MainActor
    func updateCategory(_ category: TaskCategory) {
        guard let index = categories.firstIndex(where: { $0.id == category.id }) else { return }
        mutateCategories { categories in
            categories[index] = category
        }
        syncCategoryUpdate(category)
    }

    @MainActor
    func addCategory() {
        let color = Color.randomAccent().hexString
        let newCategory = TaskCategory(name: "Nueva tarea", colorHex: color)
        mutateCategories { categories in
            categories.append(newCategory)
        }
        syncCategoryCreation(newCategory)
    }

    @MainActor
    func addCategory(name: String, color: Color) {
        let newCategory = TaskCategory(name: name.isEmpty ? "Nueva tarea" : name,
                                       colorHex: color.hexString)
        mutateCategories { categories in
            categories.append(newCategory)
        }
        syncCategoryCreation(newCategory)
    }

    @MainActor
    @discardableResult
    func deleteCategory(_ category: TaskCategory) -> Task<Void, Never> {
        enqueueCategoryMutation {
            try await self.categoryService.deleteCategory(category.id)
            self.mutateCategories { categories in
                categories.removeAll { $0.id == category.id }
            }
            self.mutateTasks { tasks in
                tasks.removeAll { $0.categoryID == category.id }
            }
        }
    }

    func clearAllTasks() {
        mutateTasks { tasks in
            tasks.removeAll()
        }
    }

    func clearTasks(from date: Date) {
        guard let cutoff = blockIndex(for: date, rounding: .up) else { return }
        mutateTasks { tasks in
            tasks.removeAll { $0.startIndex >= cutoff }
            for index in tasks.indices {
                let blocksBeforeCutoff = cutoff - tasks[index].startIndex
                tasks[index].duration = min(tasks[index].duration, blocksBeforeCutoff)
            }
        }
    }

    func hasTasksToPostpone(at date: Date) -> Bool {
        guard date >= dayStart, let block = blockIndex(for: date) else { return false }
        return tasks.contains { $0.startIndex + $0.duration > block }
    }

    func startPause(at date: Date = Date()) {
        guard pause == nil, hasTasksToPostpone(at: date) else { return }
        pause = SchedulePause(startedAt: date, appliedBlocks: 0)
        updatePause(at: date)
    }

    func resumeSchedule(at date: Date = Date()) {
        guard pause != nil else { return }
        updatePause(at: date)
        pause = nil
        saveTasks()
    }

    func updatePause(at date: Date = Date()) {
        guard var activePause = pause else { return }
        guard activePause.startedAt >= dayStart, activePause.startedAt < dayEnd, date < dayEnd else {
            pause = nil
            saveTasks()
            return
        }
        let blockSeconds = Double(Self.blockMinutes * 60)
        let elapsed = max(0, date.timeIntervalSince(activePause.startedAt))
        let elapsedBlocks = max(1, Int(ceil(elapsed / blockSeconds)))
        let remainingBlocks = elapsedBlocks - activePause.appliedBlocks
        guard remainingBlocks > 0 else { return }
        let startedAt = activePause.startedAt
        activePause.appliedBlocks = elapsedBlocks
        pause = activePause
        postponeTasks(from: startedAt, by: remainingBlocks)
    }

    func postponeTasks(from date: Date, by blocks: Int) {
        guard blocks > 0, date >= dayStart, let firstBlock = blockIndex(for: date) else { return }
        let pastTasks = tasks.filter { $0.startIndex + $0.duration <= firstBlock }
        let avoidedRanges = loadAvoidedTimeWindows().compactMap { $0.range(on: dayStart) }
        let freeRanges = freeScheduleRanges(startingAt: 0, avoiding: avoidedRanges,
                                            reservations: pastTasks, minimumGap: 1)
        var upcoming = tasks.filter { $0.startIndex + $0.duration > firstBlock }
            .sorted { $0.startIndex < $1.startIndex }

        // Skipping a forbidden interval at each step gives the same result after reopening.
        for _ in 0..<blocks {
            if upcoming.isEmpty { break }
            var nextStart = 0
            upcoming = upcoming.compactMap { task in
                var shifted = task
                let earliestStart = max(task.startIndex + 1, nextStart)
                guard let range = freeRanges.first(where: {
                    max(earliestStart, $0.lowerBound) + task.duration <= $0.upperBound
                }) else { return nil }
                shifted.startIndex = max(earliestStart, range.lowerBound)
                nextStart = shifted.startIndex + task.duration
                return shifted
            }
        }
        mutateTasks { $0 = (pastTasks + upcoming).sorted { $0.startIndex < $1.startIndex } }
    }

    func shiftTasks(from startIndex: Int, by delta: Int) {
        guard delta > 0 else { return }
        mutateTasks { tasks in
            for index in tasks.indices {
                if tasks[index].startIndex >= startIndex {
                    let newStart = min(max(0, totalBlocks - tasks[index].duration), tasks[index].startIndex + delta)
                    tasks[index].startIndex = newStart
                }
            }
            tasks.sort { $0.startIndex < $1.startIndex }
        }
    }

    func shiftGroup(startingFrom task: TaskItem, by delta: Int) {
        guard delta != 0 else { return }
        mutateTasks { tasks in
            guard tasks.contains(where: { $0.id == task.id }) else { return }
            let group = tasks.filter { $0.startIndex >= task.startIndex }
            guard !group.isEmpty else { return }
            let sortedGroup = group.sorted { $0.startIndex < $1.startIndex }
            let prevEnd = tasks
                .filter { $0.startIndex < task.startIndex }
                .map { $0.startIndex + $0.duration }
                .max() ?? 0
            let groupMinStart = sortedGroup.first?.startIndex ?? task.startIndex
            let groupMaxEnd = sortedGroup.map { $0.startIndex + $0.duration }.max() ?? (task.startIndex + task.duration)

            if delta > 0 {
                guard groupMaxEnd + delta <= totalBlocks else { return }
            } else {
                guard groupMinStart + delta >= prevEnd else { return }
            }

            for index in tasks.indices where tasks[index].startIndex >= task.startIndex {
                tasks[index].startIndex += delta
            }
            tasks.sort { $0.startIndex < $1.startIndex }
        }
    }

    func adjustTaskPosition(for task: TaskItem, by deltaBlocks: Int) {
        guard deltaBlocks != 0,
              let current = self.task(with: task.id) else { return }

        if deltaBlocks > 0 {
            let previousStart = current.startIndex
            move(task: current, by: deltaBlocks)
            if let updated = self.task(with: current.id),
               updated.startIndex == previousStart {
                shiftGroup(startingFrom: current, by: deltaBlocks)
            }
        } else {
            move(task: current, by: deltaBlocks)
        }
    }

    func adjustTaskDuration(for task: TaskItem, by deltaBlocks: Int) {
        guard let current = self.task(with: task.id) else { return }
        let maxDuration = totalBlocks - current.startIndex
        let proposed = current.duration + deltaBlocks
        let newDuration = min(maxDuration, max(1, proposed))
        guard newDuration != current.duration else { return }
        resize(task: current, newDuration: newDuration)
    }

    func adjustTaskEndTime(for task: TaskItem, to endDate: Date) {
        let blockSeconds = Double(Self.blockMinutes) * 60
        mutateTasks { tasks in
            guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
            let startIndex = tasks[index].startIndex
            let startDate = self.date(for: startIndex)
            guard endDate > startDate else { return }
            let elapsed = endDate.timeIntervalSince(startDate)
            guard elapsed > 0 else { return }
            let rawBlocks = elapsed / blockSeconds
            let desiredBlocks = Int(ceil(rawBlocks))
            let clamped = max(1, min(tasks[index].duration, desiredBlocks))
            guard clamped != tasks[index].duration else { return }
            tasks[index].duration = clamped
            tasks.sort { $0.startIndex < $1.startIndex }
        }
    }

    func finishTask(_ task: TaskItem, at date: Date) {
        adjustTaskEndTime(for: task, to: date)
    }

    private func update(taskID: UUID, updateBlock: (inout TaskItem) -> Void) {
        mutateTasks { tasks in
            guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return }
            var mutable = tasks[index]
            updateBlock(&mutable)
            tasks[index] = mutable
        }
    }

    private func mutateTasks(_ transform: (inout [TaskItem]) -> Void) {
        var updated = tasks
        transform(&updated)
        tasks = updated
        saveTasks()
        cleanupFocusAssignments()
    }

    private func mutateCategories(_ transform: (inout [TaskCategory]) -> Void) {
        var updated = categories
        transform(&updated)
        categories = updated
        saveCategories()
    }

    private func mutateFocuses(_ transform: (inout [FocusItem]) -> Void) {
        var updated = focuses
        transform(&updated)
        applyFocusChanges(updated)
    }

    func loadAvoidedTimeWindows() -> [AvoidedScheduleWindow] {
        guard let data = defaults.data(forKey: avoidedWindowsStorageKey),
              let stored = try? JSONDecoder().decode([PersistedAvoidedScheduleWindow].self, from: data) else {
            return []
        }
        return stored.compactMap { item in
            guard item.startMinutes >= 0,
                  item.endMinutes <= 24 * 60,
                  item.startMinutes < item.endMinutes else { return nil }
            return AvoidedScheduleWindow(startMinutes: item.startMinutes, endMinutes: item.endMinutes)
        }
    }

    func saveAvoidedTimeWindows(_ windows: [AvoidedScheduleWindow]) {
        let stored = windows.compactMap { window -> PersistedAvoidedScheduleWindow? in
            guard window.start < window.end else { return nil }
            return PersistedAvoidedScheduleWindow(startMinutes: window.startMinutes,
                                                  endMinutes: window.endMinutes)
        }
        guard let data = try? JSONEncoder().encode(stored) else { return }
        defaults.set(data, forKey: avoidedWindowsStorageKey)
    }

    private func loadCategories() -> [TaskCategory] {
        guard
            let data = defaults.data(forKey: categoriesKey),
            let decoded = try? JSONDecoder().decode([TaskCategory].self, from: data)
        else {
            return Self.defaultCategories
        }
        return decoded
    }

    private func normalizeLoadedTasks(_ tasks: [TaskItem]) -> [TaskItem] {
        tasks.filter { $0.duration > 0 }.map { task in
            var mutable = task
            if mutable.startIndex + mutable.duration > totalBlocks {
                mutable.startIndex = max(0, totalBlocks - mutable.duration)
            }
            return mutable
        }.sorted { $0.startIndex < $1.startIndex }
    }

    private func saveTasks() {
        let encoder = JSONEncoder()
        let data: Data?
        if let pause {
            data = try? encoder.encode(PausedSchedule(tasks: tasks, pause: pause))
        } else {
            data = try? encoder.encode(tasks)
        }
        if let data { defaults.set(data, forKey: tasksKey) }
    }

    private func saveCategories() {
        guard let data = try? JSONEncoder().encode(categories) else { return }
        defaults.set(data, forKey: categoriesKey)
    }

    @MainActor
    @discardableResult
    private func enqueueCategoryMutation(_ operation: @escaping @MainActor () async throws -> Void) -> Task<Void, Never> {
        // A refresh must not restore a row while its deletion/update is still pending.
        categoryRefreshVersion += 1
        isRefreshingCategories = false
        let previous = categoryMutationTask
        let task = Task { @MainActor in
            await previous?.value
            do {
                try await operation()
                self.categoryMutationError = nil
            } catch {
                self.categoryMutationError = "No se pudo guardar el cambio del tipo. \(error.localizedDescription)"
            }
        }
        categoryMutationTask = task
        return task
    }

    @MainActor
    private func syncCategoryCreation(_ category: TaskCategory) {
        enqueueCategoryMutation {
            try await self.categoryService.createCategory(category)
        }
    }

    @MainActor
    private func syncCategoryUpdate(_ category: TaskCategory) {
        enqueueCategoryMutation {
            try await self.categoryService.updateCategory(category)
        }
    }

    private func loadCachedFocuses() -> [FocusItem] {
        focusCache?.loadFocuses() ?? []
    }

    private func applyFocusChanges(_ updated: [FocusItem], shouldSyncRemote: Bool = true) {
        guard updated != focuses else { return }
        let previous = focuses
        focuses = updated
        let quickFocuses = updated.filter { $0.kind != .project }
        if quickFocuses != previous.filter({ $0.kind != .project }) {
            quickFocusStorage.saveFocuses(quickFocuses)
        }
        let previousProjects = previous.filter { $0.kind == .project }
        let updatedProjects = updated.filter { $0.kind == .project }
        if previousProjects != updatedProjects {
            focusCache?.saveFocuses(updatedProjects)
            if shouldSyncRemote { syncFocuses(previous: previousProjects, updated: updatedProjects) }
        }
    }

    private func syncFocuses(previous: [FocusItem], updated: [FocusItem]) {
        let service = focusService
        Task {
            do {
                let previousMap = Dictionary(uniqueKeysWithValues: previous.map { ($0.id, $0) })
                let updatedIDs = Set(updated.map { $0.id })
                for focus in updated {
                    if let existing = previousMap[focus.id] {
                        if existing != focus {
                            try await service.updateFocus(focus)
                        }
                    } else {
                        try await service.createFocus(focus)
                    }
                }
                for removed in previous where !updatedIDs.contains(removed.id) {
                    try await service.deleteFocus(removed.id)
                }
            } catch {
                #if DEBUG
                print("Focus sync failed: \(error)")
                #endif
            }
        }
    }

    @MainActor
    func refreshCategoriesFromRemote() async {
        categoryRefreshVersion += 1
        let version = categoryRefreshVersion
        isRefreshingCategories = true
        defer {
            if version == categoryRefreshVersion { isRefreshingCategories = false }
        }
        do {
            await categoryMutationTask?.value
            let remoteCategories = try await categoryService.importCategories()
            guard version == categoryRefreshVersion else { return }
            // The remote snapshot is authoritative, including deletions and an empty table.
            categories = remoteCategories
            saveCategories()
            categoryRefreshError = nil
            categoriesLastRefreshedAt = Date()
        } catch {
            guard version == categoryRefreshVersion else { return }
            categoryRefreshError = "No se pudieron actualizar los tipos. \(error.localizedDescription)"
        }
    }

    @MainActor
    func refreshFromRemote() async {
        // Focuses resolve their type names against the latest category list.
        await refreshCategoriesFromRemote()
        await refreshFocusesFromRemote()
    }

    @MainActor
    func refreshFocusesFromRemote() async {
        do {
            let remoteFocuses = try await focusService.importFocuses()
            var merged: [FocusItem] = []
            var aliases: [UUID: UUID] = [:]
            for local in focuses {
                guard local.kind == .project else {
                    merged.append(local)
                    continue
                }
                let canonicalID = focusService.canonicalFocusID(for: local.id)
                if canonicalID != local.id { aliases[local.id] = canonicalID }
                var normalized = FocusItem(id: canonicalID,
                                           name: local.name,
                                           expectedMinutes: local.expectedMinutes,
                                           actualMinutes: local.actualMinutes,
                                           isCompleted: local.isCompleted,
                                           taskIDs: local.taskIDs,
                                           proposedCategoryID: local.proposedCategoryID,
                                           priority: local.priority)
                if let index = merged.firstIndex(where: { $0.id == canonicalID }) {
                    let existing = merged[index]
                    normalized.taskIDs = existing.taskIDs + normalized.taskIDs.filter { !existing.taskIDs.contains($0) }
                    normalized.isCompleted = (existing.isCompleted == true || normalized.isCompleted == true)
                        ? true : (existing.isCompleted ?? normalized.isCompleted)
                    merged[index] = normalized
                } else {
                    merged.append(normalized)
                }
            }
            for var focus in remoteFocuses {
                if let index = merged.firstIndex(where: { $0.id == focus.id }) {
                    // Supabase does not store these local scheduling fields.
                    focus.taskIDs = merged[index].taskIDs
                    focus.isCompleted = merged[index].isCompleted
                    merged[index] = focus
                } else {
                    merged.append(focus)
                }
            }
            if !aliases.isEmpty {
                tasks = tasks.map { task in
                    var updated = task
                    if let id = task.focusID, let canonicalID = aliases[id] { updated.focusID = canonicalID }
                    return updated
                }
                saveTasks()
                dayLogs = dayLogs.map { log in
                    let updatedTasks = log.tasks.map { task in
                        var updated = task
                        if let id = task.focusID, let canonicalID = aliases[id] { updated.focusID = canonicalID }
                        return updated
                    }
                    return ScheduleDayLog(id: log.id, date: log.date, tasks: updatedTasks)
                }
                saveDayLogs()
            }
            applyFocusChanges(merged, shouldSyncRemote: false)
            cleanupFocusAssignments()
        } catch {
            #if DEBUG
            print("Focus import failed: \(error)")
            #endif
        }
    }

    private func updateFocusServiceResolver() {
        guard let supabaseService = focusService as? SupabaseFocusService else { return }
        supabaseService.setCategoryResolver { [weak self] typeName in
            guard let categories = self?.categories else { return nil }
            return categories.first {
                $0.name.caseInsensitiveCompare(typeName) == .orderedSame
            }?.id
        }
        supabaseService.setCategoryNameResolver { [weak self] identifier in
            self?.category(for: identifier)?.name
        }
    }

    private func nextAvailableStart(after date: Date, duration: Int) -> Int? {
        guard var candidate = blockIndex(for: date) else { return nil }
        while candidate <= totalBlocks - duration {
            if canPlace(start: candidate, duration: duration) {
                return candidate
            }
            if let blocking = taskOccupying(block: candidate) {
                candidate = blocking.startIndex + blocking.duration
            } else {
                candidate += 1
            }
        }
        return nil
    }

    private func blockIndex(for date: Date, rounding: FloatingPointRoundingRule = .down) -> Int? {
        let blockSeconds = Double(Self.blockMinutes) * 60
        let diff = max(0, date.timeIntervalSince(dayStart))
        let index = Int((diff / blockSeconds).rounded(rounding))
        guard index < totalBlocks else { return nil }
        return index
    }

    private func taskOccupying(block index: Int) -> TaskItem? {
        guard index >= 0 else { return nil }
        return tasks.first { task in
            index >= task.startIndex && index < task.startIndex + task.duration
        }
    }

    private func cleanupFocusAssignments() {
        guard !focuses.isEmpty else { return }
        let validIDs = Set(tasks.map { $0.id })
        var updated = focuses
        var changed = false
        for index in updated.indices {
            let focus = updated[index]
            let filtered = focus.kind == .project
                ? focus.taskIDs.filter { validIDs.contains($0) }
                : tasks.filter { $0.focusID == focus.id }.map(\.id)
            if filtered != focus.taskIDs {
                updated[index].taskIDs = filtered
                changed = true
            }
        }
        if changed {
            applyFocusChanges(updated)
        }
    }

    private func convert(tasks: [TaskItem], from oldMinutes: Int, to newMinutes: Int, clampToDay: Bool) -> [TaskItem] {
        guard oldMinutes > 0, newMinutes > 0, oldMinutes != newMinutes else { return tasks }
        var converted = tasks.map { task -> TaskItem in
            var updated = task
            let startMinutes = task.startIndex * oldMinutes
            let durationMinutes = task.duration * oldMinutes
            updated.startIndex = max(0, Int(floor(Double(startMinutes) / Double(newMinutes))))
            updated.duration = max(1, Int(ceil(Double(durationMinutes) / Double(newMinutes))))
            return updated
        }
        if clampToDay {
            let maxStart = max(0, totalBlocks - 1)
            for index in converted.indices {
                converted[index].startIndex = min(converted[index].startIndex, maxStart)
                if converted[index].startIndex + converted[index].duration > totalBlocks {
                    converted[index].duration = max(1, totalBlocks - converted[index].startIndex)
                }
            }
        }
        converted.sort { $0.startIndex < $1.startIndex }
        return converted
    }

    private func migrateLegacyDataIfNeeded() {
        guard defaults !== fallbackDefaults else { return }

        func copyIfNeeded(key: String) {
            if defaults.object(forKey: key) == nil,
               let value = fallbackDefaults.object(forKey: key) {
                defaults.set(value, forKey: key)
            }
        }

        copyIfNeeded(key: tasksKey)
        copyIfNeeded(key: categoriesKey)
        copyIfNeeded(key: dayLogsKey)
        copyIfNeeded(key: focusesKey)
        copyIfNeeded(key: wakeUpKey)
        copyIfNeeded(key: blockVersionKey)
    }

    private func archiveDay(date: Date, tasks: [TaskItem]) {
        let dayStart = calendar.startOfDay(for: date)
        if dayLogs.contains(where: { calendar.isDate($0.date, inSameDayAs: dayStart) }) {
            return
        }
        let log = ScheduleDayLog(date: dayStart, tasks: tasks)
        dayLogs.append(log)
        dayLogs.sort { $0.date > $1.date }
        saveDayLogs()
    }

    private func loadDayLogs() -> [ScheduleDayLog] {
        guard
            let data = defaults.data(forKey: dayLogsKey),
            let decoded = try? JSONDecoder().decode([ScheduleDayLog].self, from: data)
        else {
            return []
        }
        return decoded
    }

    private func saveDayLogs() {
        guard let data = try? JSONEncoder().encode(dayLogs) else { return }
        defaults.set(data, forKey: dayLogsKey)
    }

    private static let defaultCategories: [TaskCategory] = [
        TaskCategory(name: "IA", colorHex: "#9874ff"),
        TaskCategory(name: "IA app", colorHex: "#2a9d8f"),
        TaskCategory(name: "IA teoría", colorHex: "#e76f51"),
        TaskCategory(name: "Bolsa", colorHex: "#f4a261"),
        TaskCategory(name: "Fondo", colorHex: "#f7b267"),
        TaskCategory(name: "FatherFondo", colorHex: "#118ab2"),
        TaskCategory(name: "Bolsa teoría", colorHex: "#8ecae6")
    ]
}

struct ScheduleDayLog: Identifiable, Codable {
    let id: UUID
    let date: Date
    let tasks: [TaskItem]

    init(id: UUID = UUID(), date: Date, tasks: [TaskItem]) {
        self.id = id
        self.date = date
        self.tasks = tasks
    }

    struct FocusStatistics {
        let totalHours: Double
        let focusedHours: Double
        let indeterminateFocusHours: Double
        let unfocusedHours: Double
    }

    func focusStatistics(blockMinutes: Int = ScheduleViewModel.blockMinutes) -> FocusStatistics {
        let blockHours = Double(blockMinutes) / 60.0
        var total: Double = 0
        var focused: Double = 0
        var indeterminate: Double = 0
        var unfocused: Double = 0

        for task in tasks {
            let hours = Double(task.duration) * blockHours
            total += hours
            if task.isFocusIndeterminate {
                indeterminate += hours
            } else if task.focusID != nil {
                focused += hours
            } else {
                unfocused += hours
            }
        }

        return FocusStatistics(totalHours: total,
                               focusedHours: focused,
                               indeterminateFocusHours: indeterminate,
                               unfocusedHours: unfocused)
    }
}

struct UserDefaultsFocusStorage: FocusStorageProvider {
    let defaults: UserDefaults
    let key: String

    func loadFocuses() -> [FocusItem] {
        guard
            let data = defaults.data(forKey: key),
            let decoded = try? JSONDecoder().decode([FocusItem].self, from: data)
        else {
            return []
        }
        return decoded
    }

    func saveFocuses(_ focuses: [FocusItem]) {
        guard let data = try? JSONEncoder().encode(focuses) else { return }
        defaults.set(data, forKey: key)
    }
}

extension UserDefaultsFocusStorage: FocusRemoteService {
    func importFocuses() async throws -> [FocusItem] {
        loadFocuses()
    }

    func exportFocuses(_ focuses: [FocusItem]) async throws {
        saveFocuses(focuses)
    }

    func createFocus(_ focus: FocusItem) async throws {
        var current = loadFocuses()
        current.append(focus)
        saveFocuses(current)
    }

    func updateFocus(_ focus: FocusItem) async throws {
        var current = loadFocuses()
        if let index = current.firstIndex(where: { $0.id == focus.id }) {
            current[index] = focus
            saveFocuses(current)
        }
    }

    func deleteFocus(_ focusID: UUID) async throws {
        var current = loadFocuses()
        current.removeAll { $0.id == focusID }
        saveFocuses(current)
    }
}

private extension Date {
    func roundedDownToBlock(minutes: Int, calendar: Calendar) -> Date {
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: self)
        guard let hour = comps.hour, let minute = comps.minute else {
            return self
        }
        let totalMinutes = hour * 60 + minute
        let rounded = (totalMinutes / minutes) * minutes
        let newHour = rounded / 60
        let newMinute = rounded % 60
        var updated = comps
        updated.hour = newHour
        updated.minute = newMinute
        return calendar.date(from: updated) ?? self
    }
}

extension ScheduleViewModel {
    private static func dailyStart(for date: Date, calendar: Calendar) -> Date {
        var components = calendar.dateComponents([.year, .month, .day], from: date)
        components.hour = 5
        components.minute = 00
        components.second = 0
        components.nanosecond = 0
        guard let anchor = calendar.date(from: components) else {
            return date
        }
        if date >= anchor {
            return anchor
        } else {
            return calendar.date(byAdding: .day, value: -1, to: anchor) ?? anchor
        }
    }

    func timelineDayStart(for date: Date) -> Date {
        Self.dailyStart(for: date, calendar: calendar)
    }

    func timelineDayEnd(for date: Date) -> Date {
        let start = timelineDayStart(for: date)
        let nextDay = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        return calendar.startOfDay(for: nextDay)
    }

    func totalBlocks(for date: Date) -> Int {
        let start = timelineDayStart(for: date)
        let end = timelineDayEnd(for: date)
        return max(1, Int(end.timeIntervalSince(start) / Double(Self.blockMinutes * 60)))
    }

    func timelineTasks(for date: Date) -> [TaskItem] {
        if calendar.isDate(date, inSameDayAs: dayStart) {
            return tasks
        }
        if let log = dayLogs.first(where: { calendar.isDate($0.date, inSameDayAs: date) }) {
            return log.tasks
        }
        return []
    }

    func isCurrentDay(_ date: Date) -> Bool {
        calendar.isDate(date, inSameDayAs: dayStart)
    }

    func focusStats(for date: Date) -> ScheduleDayLog.FocusStatistics {
        let tasks = timelineTasks(for: date)
        let log = ScheduleDayLog(date: timelineDayStart(for: date), tasks: tasks)
        return log.focusStatistics(blockMinutes: Self.blockMinutes)
    }
}

extension Color {
    init(hex: String) {
        var hexValue = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        if hexValue.count == 3 {
            let chars = Array(hexValue)
            hexValue = "\(chars[0])\(chars[0])\(chars[1])\(chars[1])\(chars[2])\(chars[2])"
        }

        var int = UInt64()
        Scanner(string: hexValue).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hexValue.count {
        case 8:
            (a, r, g, b) = (int >> 24, (int >> 16) & 0xff, (int >> 8) & 0xff, int & 0xff)
        default:
            (a, r, g, b) = (255, (int >> 16) & 0xff, (int >> 8) & 0xff, int & 0xff)
        }
        self.init(.sRGB,
                  red: Double(r) / 255,
                  green: Double(g) / 255,
                  blue: Double(b) / 255,
                  opacity: Double(a) / 255)
    }

    var hexString: String {
        guard let components = UIColor(self).cgColor.components else { return "#000000" }
        let r: CGFloat
        let g: CGFloat
        let b: CGFloat
        if components.count >= 3 {
            r = components[0]
            g = components[1]
            b = components[2]
        } else {
            r = components[0]
            g = components[0]
            b = components[0]
        }
        return String(format: "#%02X%02X%02X",
                      Int(r * 255),
                      Int(g * 255),
                      Int(b * 255))
    }

    static func randomAccent() -> Color {
        Color(hue: Double.random(in: 0...1),
              saturation: 0.4,
              brightness: 0.9)
    }
}
