import SwiftUI

/// The dates shown here include both endpoints. Library chips store the
/// midnight after the last day, even across a daylight saving change.
struct BrowserLibraryDateRange: View {
    // MARK: - Variables

    let field: LibraryField
    let apply: (LibraryChip) -> Void
    @State private var start: Date
    @State private var end: Date
    @State private var selectingEnd = false

    // MARK: - Initializers

    init(field: LibraryField, editing: LibraryChip?, apply: @escaping (LibraryChip) -> Void) {
        self.field = field
        self.apply = apply
        let today = Calendar.autoupdatingCurrent.startOfDay(for: .now)
        _start = State(initialValue: editing?.start ?? today)
        _end = State(
            initialValue: editing?.until.map { Calendar.autoupdatingCurrent.startOfDay(for: $0.addingTimeInterval(-1)) }
                ?? today)
    }

    // MARK: - Actions - Drawing

    var body: some View {
        VStack(spacing: CrestSpacing.small) {
            #if os(macOS)
                Picker("Date Range", selection: $selectingEnd) {
                    Text("From \(start, format: .dateTime.month().day())").tag(false)
                    Text("Through \(end, format: .dateTime.month().day())").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                DatePicker(
                    selection: selectingEnd ? $end : $start,
                    in: (selectingEnd ? start : Date.distantPast)...Date.now,
                    displayedComponents: .date
                ) {
                    if selectingEnd { Text("Through") } else { Text("From") }
                }
                .labelsHidden()
                .datePickerStyle(.graphical)
                .fixedSize()
            #else
                DatePicker("From", selection: $start, in: ...Date.now, displayedComponents: .date)
                DatePicker("Through", selection: $end, in: start...Date.now, displayedComponents: .date)
            #endif
            Divider()
            HStack {
                Spacer()
                Button("Apply Range", action: applyRange)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, CrestSpacing.small)
        .padding(.vertical, CrestSpacing.extraSmall)
        .onChange(of: start) {
            if end < start { end = start }
        }
    }

    // MARK: - Actions - Filtering

    private func applyRange() {
        let calendar = Calendar.autoupdatingCurrent
        let first = calendar.startOfDay(for: start)
        guard let until = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: end)),
            first < until
        else { return }
        apply(LibraryChip(field: field, choice: nil, value: "", excluded: false, start: first, until: until))
    }
}
