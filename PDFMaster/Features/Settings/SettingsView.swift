import SwiftUI

struct SettingsView: View {
    @AppStorage("settings.appLockEnabled") private var appLockEnabled = false
    @AppStorage("ocr.languages") private var ocrLanguagesCSV = "en-US"
    @AppStorage("settings.appearance") private var appearanceMode = 0
    @AppStorage("settings.pdfQuality") private var pdfQuality = PDFQuality.balanced.rawValue
    @State private var showLanguagePicker = false
    @State private var selectedLanguages: Set<OCRLanguage> = []

    private var languageSummary: String {
        selectedLanguages.isEmpty ? "None" : selectedLanguages.sorted { $0.name < $1.name }.map(\.name).joined(separator: ", ")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Preferences") {
                    Picker("Appearance", selection: $appearanceMode) {
                        Text("System").tag(0)
                        Text("Light").tag(1)
                        Text("Dark").tag(2)
                    }
                    Picker("PDF Quality", selection: $pdfQuality) {
                        ForEach(PDFQuality.allCases) { Text($0.rawValue).tag($0.rawValue) }
                    }
                    Button { showLanguagePicker = true } label: {
                        HStack {
                            Text("OCR Languages")
                                .foregroundStyle(.primary)
                            Spacer()
                            Text(languageSummary)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                }
                Section("Security") {
                    Toggle("App Lock", isOn: $appLockEnabled)
                    NavigationLink("Privacy Settings") {
                        Text("All documents are stored locally in the app container. iCloud-ready services can be added behind the storage protocols without changing feature screens.")
                            .padding()
                            .navigationTitle("Privacy")
                    }
                }
                Section("Support") {
                    Link("Help & Support", destination: URL(string: "mailto:support@pdfmasterai.example")!)
                    Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .onAppear {
                selectedLanguages = Set(ocrLanguagesCSV.components(separatedBy: ",").compactMap { code in OCRLanguage.all.first(where: { $0.code == code }) })
            }
            .onChange(of: selectedLanguages) { _, langs in
                ocrLanguagesCSV = langs.map(\.code).joined(separator: ",")
            }
            .sheet(isPresented: $showLanguagePicker) {
                OCRLanguagePickerSheet(selectedLanguages: $selectedLanguages)
            }
        }
    }
}
