//
//  CockpitDateHeader.swift
//  DailyFlightPlan
//
// The Cockpit's date header: previous/next day arrows around a tappable date.
import SwiftUI

struct CockpitDateHeader: View {
    let viewModel: DayViewModel
    let date: Date
    /// Offered to VoiceOver as a "Search" action, since the pull-down gesture isn't reachable.
    let onSearch: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            arrowButton(systemImage: "chevron.left") {
                withAnimation(.easeInOut(duration: 0.25)) { viewModel.goToYesterday() }
            }
            DatePickerButton(
                selectedDate: Binding(
                    get: { viewModel.selectedDate },
                    set: { newDate in
                        withAnimation(.easeInOut(duration: 0.3)) { viewModel.navigate(to: newDate) }
                    }
                ),
                isToday: viewModel.isToday,
                onSelectToday: {
                    withAnimation(.easeInOut(duration: 0.3)) { viewModel.goToToday() }
                }
            ) {
                labelText
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("Choose Date")
            .accessibilityAction(named: "Search", onSearch)
            arrowButton(systemImage: "chevron.right") {
                withAnimation(.easeInOut(duration: 0.25)) { viewModel.goToTomorrow() }
            }
        }
        .padding(.vertical, 8)
    }

    private func arrowButton(systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(CockpitStyle.ink)
                .frame(width: 40, height: 40)
        }
        .buttonStyle(.plain)
        .background(CockpitStyle.surface)
        .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
        .background {
            Rectangle().fill(CockpitStyle.shadow).offset(x: 2, y: 3)
        }
    }

    private var labelText: some View {
        let isToday = Calendar.current.isDateInToday(date)
        let isTomorrow = Calendar.current.isDateInTomorrow(date)
        let isYesterday = Calendar.current.isDateInYesterday(date)
        return VStack(spacing: 4) {
            // Date sits above the weekday, alongside the Today/Tomorrow/Yesterday label if any
            HStack(spacing: 6) {
                Text(date.formatted(.dateTime.month(.abbreviated).day()))
                    .font(CockpitStyle.mono(.subheadline))
                    .cockpitUppercase()
                    .foregroundStyle(CockpitStyle.muted)
                if isToday {
                    Text("Today")
                        .font(CockpitStyle.mono(.caption, weight: .bold))
                        .cockpitUppercase()
                        .foregroundStyle(CockpitStyle.inkOnHighlighter)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(CockpitStyle.highlighter)
                } else if isTomorrow || isYesterday {
                    Text(isTomorrow ? "Tomorrow" : "Yesterday")
                        .font(CockpitStyle.mono(.caption, weight: .bold))
                        .cockpitUppercase()
                        .foregroundStyle(CockpitStyle.muted)
                }
            }
            Text(date.formatted(.dateTime.weekday(.wide)))
                .font(CockpitStyle.mono(.largeTitle, weight: .bold))
                .cockpitUppercase()
                .foregroundStyle(CockpitStyle.ink)
        }
    }
}

#if DEBUG

#Preview("Today") {
    CockpitPreviewCanvas {
        CockpitDateHeader(viewModel: DayViewModel(), date: .now, onSearch: {})
    }
}

#endif
