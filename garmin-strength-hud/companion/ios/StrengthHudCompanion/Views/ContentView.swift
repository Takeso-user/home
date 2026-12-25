import SwiftUI

struct ContentView: View {

    @ObservedObject var garmin: GarminCompanionManager
    @ObservedObject var speaker: VoiceSpeaker

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                // Watch connection card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Circle()
                            .fill(garmin.isConnected ? Color.green : Color.orange)
                            .frame(width: 12, height: 12)
                        Text(garmin.statusText)
                            .font(.headline)
                            .foregroundColor(.white)
                        Spacer()
                    }

                    Text("App ID: \(GarminCompanionManager.watchAppUUIDString)")
                        .font(.caption2)
                        .foregroundColor(.gray)

                    HStack(spacing: 12) {
                        Button {
                            garmin.openGarminDevicePicker()
                        } label: {
                            Label("Выбрать часы", systemImage: "applewatch.radiowaves.left.and.right")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.cyan)

                        Button {
                            speaker.speak("Осталось 10 секунд. Готовься к подходу 2 из 4. Тяга верхнего блока 50 килограммов.")
                        } label: {
                            Label("Тест голоса", systemImage: "headphones")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(.green)
                    }
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(14)

                // Voice controls
                VStack(spacing: 12) {
                    Toggle(isOn: Binding(
                        get: { !speaker.isMuted },
                        set: { speaker.isMuted = !$0 }
                    )) {
                        Label("Голосовые подсказки в наушники", systemImage: "speaker.wave.2.fill")
                    }

                    HStack {
                        Text("Скорость речи")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Slider(value: $speaker.speechRate, in: 0.42...0.62, step: 0.02)
                            .tint(.green)
                    }
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(14)

                // Live incoming prompt history
                VStack(alignment: .leading, spacing: 8) {
                    Text("Последние подсказки с часов")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    if garmin.eventLog.isEmpty {
                        Text("Запустите тренировку Strength HUD на Fenix 7X — здесь появятся все голосовые события.")
                            .font(.footnote)
                            .foregroundColor(.gray)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 8)
                    } else {
                        List(garmin.eventLog) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(item.event.uppercased())
                                        .font(.caption2.bold())
                                        .foregroundColor(.cyan)
                                    Spacer()
                                    Text(Self.timeFormatter.string(from: item.timestamp))
                                        .font(.caption2)
                                        .foregroundColor(.gray)
                                }
                                Text(item.text)
                                    .font(.subheadline)
                                    .foregroundColor(.white)
                            }
                            .listRowBackground(Color.clear)
                        }
                        .listStyle(.plain)
                    }
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(14)

                Spacer(minLength: 0)
            }
            .padding()
            .navigationTitle("Strength HUD Voice")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
