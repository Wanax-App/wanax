import SwiftUI

/// One line under a site's title: open or closed today, free or the ticket price.
struct VisitStatusLine: View {
    @Environment(SiteStore.self) private var store
    let site: Site

    var body: some View {
        if let info = store.visiting?.sites[site.id] {
            TimelineView(.everyMinute) { context in
                let now = ScreenshotScene.demoDate ?? context.date
                HStack(spacing: 6) {
                    Image(systemName: icon(info.day(now)))
                    Text(status(info, on: now))
                }
                .font(.label)
                .foregroundStyle(.secondary)
            }
        }
    }

    private static let athensClock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = VisitInfo.athens.timeZone
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private func icon(_ day: VisitInfo.Day) -> String {
        if case .open = day { "clock" } else { "clock.badge.xmark" }
    }

    private func status(_ info: VisitInfo, on date: Date) -> String {
        var parts: [String] = []
        switch info.day(date) {
        case let .open(open, close, free):
            // Times are zero-padded "HH:mm", so they compare as text; the clock is Greek time.
            let now = Self.athensClock.string(from: date)
            if now < open {
                parts.append(String(localized: "Opens today at \(open)", bundle: .chosen))
            } else if now < close {
                parts.append(String(localized: "Open until \(close)", bundle: .chosen))
            } else {
                parts.append(String(localized: "Closed now · today \(open)–\(close)", bundle: .chosen))
            }
            if free && now < close { parts.append(String(localized: "free today", bundle: .chosen)) }
        case .closed:
            parts.append(String(localized: "Closed today", bundle: .chosen))
        }
        if info.isFree {
            parts.append(String(localized: "free admission", bundle: .chosen))
        } else if let price = info.lowestPrice {
            parts.append(price.formatted(.currency(code: "EUR").precision(.fractionLength(0)).locale(Locale(identifier: AppLanguage.code))))
        }
        return parts.joined(separator: " · ")
    }
}

/// «Visiting»: hours through the year, tickets, what the ticket covers, time needed and free days,
/// with the official source and the date it was checked.
struct VisitCard: View {
    @Environment(SiteStore.self) private var store
    let site: Site

    var body: some View {
        if let guide = store.visiting, let info = guide.sites[site.id] {
            VStack(alignment: .leading, spacing: 14) {
                Text("Visiting")
                    .font(.sectionTitle)
                VisitStatusLine(site: site)

                VStack(alignment: .leading, spacing: 6) {
                    CaptionLabel(text: String(localized: "Tickets", bundle: .chosen))
                    ForEach(Array(info.tickets.enumerated()), id: \.offset) { _, ticket in
                        VStack(alignment: .leading, spacing: 2) {
                            if let label = ticket.label {
                                Text(label.resolved).font(.detail).foregroundStyle(.secondary)
                            }
                            if let full = ticket.full {
                                Text(prices(full: full, reduced: ticket.reduced)).font(.reading)
                            } else {
                                Text("Free admission").font(.reading)
                            }
                        }
                    }
                    if let includes = info.includes {
                        Text("Includes: \(includes.resolved)")
                            .font(.detail)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    CaptionLabel(text: String(localized: "Opening hours", bundle: .chosen))
                    ForEach(Array(info.periods.enumerated()), id: \.offset) { _, period in
                        HStack(alignment: .firstTextBaseline) {
                            Group {
                                if period.from == "01-01" && period.to == "12-31" {
                                    Text("All year")
                                } else {
                                    Text(verbatim: "\(dayMonth(period.from)) – \(dayMonth(period.to))")
                                }
                            }
                            .font(.detail)
                            Spacer(minLength: 12)
                            VStack(alignment: .trailing, spacing: 1) {
                                if let open = period.open, let close = period.close {
                                    Text(verbatim: "\(open)–\(close)").font(.detail).monospacedDigit()
                                }
                                if !period.closed.isEmpty {
                                    Text("Closed on \(weekdays(period.closed))")
                                        .font(.label)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                Text("Time needed: \(info.duration.resolved)")
                    .font(.detail)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Last entry \(guide.rules.lastAdmission) minutes before closing. Closed on \(guide.rules.closedOn.resolved).")
                    if !info.isFree {
                        Text("Free entry: \(guide.rules.freeDays.resolved).")
                    }
                    Text("Hours and prices can change; check before you go.")
                    Link(destination: info.source) {
                        Text("Hellenic Heritage, checked \(checkedDate(guide.rules.checked))")
                            .underline()
                    }
                }
                .font(.label)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20)
        }
    }

    private var locale: Locale { Locale(identifier: AppLanguage.code) }

    private func prices(full: Double, reduced: Double?) -> String {
        let style = FloatingPointFormatStyle<Double>.Currency(code: "EUR").precision(.fractionLength(0)).locale(locale)
        let fullText = String(localized: "Full \(full.formatted(style))", bundle: .chosen)
        guard let reduced else { return fullText }
        return fullText + " · " + String(localized: "reduced \(reduced.formatted(style))", bundle: .chosen)
    }

    /// "04-01" → "1 April" / «1 апреля».
    private func dayMonth(_ monthDay: String) -> String {
        let parts = monthDay.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2, let date = VisitInfo.athens.date(from: DateComponents(year: 2001, month: parts[0], day: parts[1])) else { return monthDay }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = VisitInfo.athens.timeZone
        formatter.setLocalizedDateFormatFromTemplate("dMMMM")
        return formatter.string(from: date)
    }

    /// ISO weekdays (1 Monday … 7 Sunday) as names in the reader's language.
    private func weekdays(_ days: [Int]) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        let names = calendar.standaloneWeekdaySymbols // Sunday first
        return days.map { names[$0 % 7].lowercased() }.joined(separator: ", ")
    }

    private func checkedDate(_ text: String) -> String {
        let parser = DateFormatter()
        parser.dateFormat = "yyyy-MM-dd"
        guard let date = parser.date(from: text) else { return text }
        return date.formatted(Date.FormatStyle(date: .long, time: .omitted).locale(locale))
    }
}
