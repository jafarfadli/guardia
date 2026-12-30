import Foundation

/// One month as a sheet: how many days before the first, how many weeks, which day is today.
struct Month: Equatable {
    let title: String, days: [String], lead: Int, count: Int, today: Int, sunday: Int
    var weeks: Int { (lead + count + 6) / 7 }

    init(_ date: Date, _ cal: Calendar) {
        let c = cal.dateComponents([.year, .month, .day], from: date), first = cal.date(from: DateComponents(year: c.year, month: c.month, day: 1)) ?? date
        let names = ["Januari", "Februari", "Maret", "April", "Mei", "Juni", "Juli", "Agustus", "September", "Oktober", "November", "Desember"], week = ["Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"]
        title = "\(names[(c.month ?? 1) - 1]) \(c.year ?? 0)"
        let start = cal.firstWeekday - 1
        days = (0..<7).map { week[(start + $0) % 7] }
        sunday = (7 - start) % 7
        lead = (cal.component(.weekday, from: first) - 1 - start + 7) % 7
        count = cal.range(of: .day, in: .month, for: date)?.count ?? 30
        today = c.day ?? 1
    }
}
