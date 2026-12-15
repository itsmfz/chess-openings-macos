import SwiftUI

@main
struct ChessOpeningsTrainerApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .frame(minWidth: 1100, minHeight: 720)
                .background(Color.black)
                .preferredColorScheme(.dark)
        }
        .defaultSize(width: 1200, height: 750)
        .defaultPosition(.center)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("View") {
                Button("Progress") {
                    appState.navigationPath.append(AppRoute.progress)
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])
                Button("Universal Quiz") {
                    appState.navigationPath.append(AppRoute.universalQuiz)
                }
                .keyboardShortcut("u", modifiers: [.command, .shift])
            }
        }

        Settings {
            SettingsView()
                .environmentObject(appState)
        }
    }
}

// MARK: — Root

struct RootView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NavigationStack(path: $appState.navigationPath) {
            HomeView()
                .navigationDestination(for: AppRoute.self) { route in
                    switch route {
                    case .learn(let o):    LearnView(opening: o)
                    case .practice(let o): PracticeView(opening: o)
                    case .quiz(let o):     QuizView(opening: o)
                    case .progress:        ProgressDashboardView()
                    case .universalQuiz:   UniversalQuizView()
                    case .home:            HomeView()
                    }
                }
        }
        .toolbar(.hidden)
        .background(Color.black)
        .background(WindowConfigurator())
    }
}

// MARK: — Settings

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("SETTINGS")
                .font(.system(size: 11, weight: .regular))
                .tracking(3)
                .foregroundStyle(DS.secondary)
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 16)

            DSBorder()

            Form {
                Section("Board") {
                    Toggle("Show Coordinates", isOn: $appState.showCoordinates)
                    Toggle("Auto-flip to Player's Side", isOn: $appState.autoFlip)
                }
            }
            .formStyle(.grouped)
            .padding(.horizontal, 4)
        }
        .frame(width: 360, height: 200)
        .background(Color.black)
        .preferredColorScheme(.dark)
    }
}
