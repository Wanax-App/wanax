import SwiftUI

/// One line under a site's title: open or closed today, free or the ticket price.
/// The state of the day leads in semibold; black and white leaves weight to tell it apart.
struct VisitStatusLine: View {
    @Environment(SiteStore.self) private var store
    let site: Site

    var body: some View {
        if let info = store.visiting?.sites[site.id] {
            TimelineView(.everyMinute) { context in
                let now = ScreenshotScene.demoDate ?? context.date
                let status = status(info, on: now)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: icon(info.day(now)))
                        .foregroundStyle(.secondary)
                        .lineIcon()
                    Text(line(status))
                }
                .font(.detail)
                .accessibilityElement(children: .combine)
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

    /// «Open until 20:00» in semibold, then «· 20 €» in grey.
    private func line(_ status: (state: String, extras: [String])) -> AttributedString {
        var line = AttributedString(status.state)
        line.font = Font.detail.weight(.semibold)
        if !status.extras.isEmpty {
            var extras = AttributedString(" · " + status.extras.joined(separator: " · "))
            extras.foregroundColor = .secondary
            line += extras
        }
        return line
    }

    private func icon(_ day: VisitInfo.Day) -> String {
        if case .open = day { "clock" } else { "clock.badge.xmark" }
    }

    private func status(_ info: VisitInfo, on date: Date) -> (state: String, extras: [String]) {
        var state: String
        var extras: [String] = []
        switch info.day(date) {
        case let .open(open, close, free):
            // Times are zero-padded "HH:mm", so they compare as text; the clock is Greek time.
            let now = Self.athensClock.string(from: date)
            if now < open {
                state = String(localized: "Opens today at \(open)", bundle: .chosen)
            } else if now < close {
                state = String(localized: "Open until \(close)", bundle: .chosen)
            } else {
                state = String(localized: "Closed now · today \(open)–\(close)", bundle: .chosen)
            }
            if free && now < close { extras.append(String(localized: "free today", bundle: .chosen)) }
        case .closed:
            state = String(localized: "Closed today", bundle: .chosen)
        }
        if info.isFree {
            extras.append(String(localized: "free admission", bundle: .chosen))
        } else if let price = info.lowestPrice {
            extras.append(price.formatted(.currency(code: "EUR").presentation(.narrow).precision(.fractionLength(0)).locale(Locale(identifier: AppLanguage.code))))
        }
        return (state, extras)
    }
}

/// «Visiting»: hours through the year, tickets, what the ticket covers, time needed and free days,
/// with the official source and the date it was checked. Facts sit in a grouped block, as in a
/// place card in Maps; the conditions follow in small print.
struct VisitCard: View {
    @Environment(SiteStore.self) private var store
    let site: Site

    var body: some View {
        if let guide = store.visiting, let info = guide.sites[site.id] {
            VStack(alignment: .leading, spacing: 12) {
                Text("Visiting")
                    .font(.sectionTitle)
                    .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: 14) {
                    VisitStatusLine(site: site)
                    Divider()
                    tickets(info)
                    Divider()
                    hours(info)
                    Divider()
                    Text("Time needed: \(info.duration.resolved)")
                        .font(.detail)
                }
                .groupBox()

                VStack(alignment: .leading, spacing: 6) {
                    Text("Last entry \(info.lastAdmission ?? guide.rules.lastAdmission) minutes before closing. Closed on \(guide.rules.closedOn.resolved).")
                    if !info.isFree {
                        Text("Free entry: \(guide.rules.freeDays.resolved).")
                    }
                    Text("Hours and prices can change; check before you go.")
                    Link(destination: info.source) {
                        Label {
                            Text("Hellenic Heritage, checked \(checkedDate(guide.rules.checked))")
                        } icon: {
                            Image(systemName: "arrow.up.right")
                        }
                        .labelStyle(TrailingIconLabelStyle())
                    }
                    .foregroundStyle(.primary)
                    .padding(.top, 2)
                }
                .font(.label)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
            }
            .pageMargin()
        }
    }

    private func tickets(_ info: VisitInfo) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Tickets")
                .font(.label)
                .foregroundStyle(.secondary)
            ForEach(Array(info.tickets.enumerated()), id: \.offset) { _, ticket in
                VStack(alignment: .leading, spacing: 1) {
                    if let label = ticket.label {
                        Text(label.resolved).font(.detail).foregroundStyle(.secondary)
                    }
                    if let full = ticket.full {
                        Text(prices(full: full, reduced: ticket.reduced))
                    } else {
                        Text("Free admission")
                    }
                }
            }
            if let includes = info.includes {
                Text("Includes: \(includes.resolved)")
                    .font(.detail)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
        }
    }

    private func hours(_ info: VisitInfo) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Opening hours")
                .font(.label)
                .foregroundStyle(.secondary)
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 6) {
                ForEach(Array(info.periods.enumerated()), id: \.offset) { _, period in
                    GridRow {
                        Group {
                            if period.from == "01-01" && period.to == "12-31" {
                                Text("All year")
                            } else {
                                Text(verbatim: "\(dayMonth(period.from)) – \(dayMonth(period.to))")
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        VStack(alignment: .trailing, spacing: 1) {
                            if let open = period.open, let close = period.close {
                                Text(verbatim: "\(open)–\(close)").monospacedDigit()
                            } else {
                                Text(period.byAppointment == true ? "By appointment" : "Closed")
                            }
                            ForEach(period.days ?? [], id: \.self) { own in
                                Text(verbatim: "\(weekdays(own.on)) \(own.open)–\(own.close)")
                                    .font(.label)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            if !period.closed.isEmpty {
                                Text("Closed on \(weekdays(period.closed))")
                                    .font(.label)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .gridColumnAlignment(.trailing)
                    }
                    .font(.detail)
                }
            }
        }
    }

    private var locale: Locale { Locale(identifier: AppLanguage.code) }

    private func prices(full: Double, reduced: Double?) -> String {
        let style = FloatingPointFormatStyle<Double>.Currency(code: "EUR").presentation(.narrow).precision(.fractionLength(0)).locale(locale)
        let fullText = String(localized: "Full \(full.formatted(style))", bundle: .chosen)
        guard let reduced else { return fullText }
        return fullText + " · " + String(localized: "reduced \(reduced.formatted(style))", bundle: .chosen)
    }

    /// "04-01" → "1 April" / «1 квітня».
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
        return days.map { names[$0 % 7] }.joined(separator: ", ")
    }

    private func checkedDate(_ text: String) -> String {
        let parser = DateFormatter()
        parser.dateFormat = "yyyy-MM-dd"
        guard let date = parser.date(from: text) else { return text }
        return date.formatted(Date.FormatStyle(date: .long, time: .omitted).locale(locale))
    }
}

/// Text first, then a small icon: for links that leave the app («↗»).
struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            configuration.title
            configuration.icon
                .imageScale(.small)
                .accessibilityHidden(true)
        }
    }
}
