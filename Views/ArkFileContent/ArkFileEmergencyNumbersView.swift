// This file is part of Kiwix for iOS & macOS.
//
// Kiwix is free software; you can redistribute it and/or modify it
// under the terms of the GNU General Public License as published by
// the Free Software Foundation; either version 3 of the License, or
// any later version.
//
// Kiwix is distributed in the hope that it will be useful, but
// WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with Kiwix; If not, see https://www.gnu.org/licenses/.

#if os(iOS)
import SwiftUI

/// Common emergency phone numbers, deliberately kept off the home screen so
/// dialing always takes an intentional tap here plus iOS's own call
/// confirmation — no accidental 911 calls from a scrolling thumb.
struct ArkFileEmergencyNumbersView: View {
    @Environment(\.openURL) private var openURL

    struct EmergencyNumber: Identifiable {
        let name: String
        let displayNumber: String
        let dialString: String
        let detail: String
        let systemImage: String

        var id: String { dialString }
    }

    static let numbers: [EmergencyNumber] = [
        EmergencyNumber(
            name: "Emergency Services",
            displayNumber: "911",
            dialString: "911",
            detail: "For immediate danger, serious illness or injury, fire or a crime in progress. Give your location first.",
            systemImage: "cross.circle.fill"
        ),
        EmergencyNumber(
            name: "Poison Control",
            displayNumber: "1-800-222-1222",
            dialString: "18002221222",
            detail: "Call right away for suspected poisoning. If the person collapses, has a seizure, cannot wake up or has trouble breathing, call 911 first.",
            systemImage: "cross.vial.fill"
        ),
        EmergencyNumber(
            name: "Suicide & Crisis Lifeline",
            displayNumber: "988",
            dialString: "988",
            detail: "Call or text for crisis support. This button starts a call. For immediate physical danger, call 911.",
            systemImage: "heart.circle.fill"
        )
    ]

    var body: some View {
        List {
            Section {
                Text(
                    "These numbers are for the U.S. Elsewhere, use local emergency numbers. Call opens "
                        + "\(ArkFileDeviceCopy.compatibleCallingService). "
                        + "Calls require service. If a call fails, try another phone or send someone for help. The Survival Guide works offline."
                )
                    .font(.caption)
                    .foregroundStyle(Color.arkTextMuted)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
            }
            Section {
                ForEach(Self.numbers) { number in
                    HStack(spacing: 12) {
                        Image(systemName: number.systemImage)
                            .font(.title3)
                            .foregroundStyle(.red)
                            .frame(width: 34)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(number.name)
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundStyle(Color.arkTextPrimary)
                            Text(number.displayNumber)
                                .font(.headline)
                                .monospacedDigit()
                                .foregroundStyle(Color.arkTextPrimary)
                            Text(number.detail)
                                .font(.caption2)
                                .foregroundStyle(Color.arkTextMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        Button {
                            if let url = URL(string: "tel:\(number.dialString)") {
                                openURL(url)
                            }
                        } label: {
                            Label("Call", systemImage: "phone.fill")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red)
                        .accessibilityLabel("Call \(number.name) at \(number.displayNumber)")
                    }
                    .padding(.vertical, 4)
                }
            } footer: {
                Text("Write these numbers on paper too — a dead battery takes this list with it. Add your local non-emergency line, utility outage line, and out-of-area contact to your paper plan.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Emergency Numbers")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
