nonisolated enum BackupRetention {
    static let dailyCount = 7
    static let monthlyCount = 12

    static func expired(_ days: Set<Day>) -> Set<Day> {
        let newestFirst = days.sorted(by: >)
        var months: [YearMonth: Day] = [:]
        for day in newestFirst where months[day.yearMonth] == nil {
            months[day.yearMonth] = day
        }
        let monthly = months.sorted { $0.key > $1.key }.prefix(monthlyCount).map(\.value)
        return days.subtracting(newestFirst.prefix(dailyCount)).subtracting(monthly)
    }
}
