//
//  ContentView.swift
//  Flippin
//
//  Created by Eric Wuerschmidt on 11/12/25.
//

import SwiftUI

struct ContentView: View {
    let viewModel = ContentViewModel()
    
    var body: some View {
        VStack {
            Spacer()
            switch viewModel.gameState {
            case .start(let allOptions, let preferences):
                streakPickerSection(options: allOptions, selectedOptions: preferences.selectedOptions)
            case .firstPick(let preference):
                VStack {
                    Text(preference.display)
                    Text("Roll to get started!")
                }
            case .streakActive(let streakPreference, let streak):
                VStack {
                    Text(streakPreference.display)
                    Text("\(streak.count) rolls")
                    Text("\(streak.map { $0.rawValue }.joined(separator: ", "))")
                }
            case .streakEnded(_, let streak, let lastRoll):
                VStack {
                    Text("Game over")
                    Text("\(streak.count) successful rolls")
                    Text("\((streak + [lastRoll]).map { $0.rawValue }.joined(separator: ", "))")
                }
            }
            
            Spacer()
            
            actionButton
        }
        .padding()
    }
    
    private var actionButton: some View {
        Button {
            switch viewModel.gameState {
            case .start:
                viewModel.submitPreferences()
            case .firstPick, .streakActive:
                viewModel.flip()
            case .streakEnded:
                viewModel.restart()
            }
        } label: {
            HStack {
                Spacer()
                switch viewModel.gameState {
                case .start:
                    Text("Submit preference")
                case .firstPick, .streakActive:
                    Text("Roll!")
                case .streakEnded:
                    Text("Restart")
                }
                Spacer()
            }
            .padding(.vertical, 20)
            .background {
                Capsule()
                    .foregroundStyle(Color.blue.opacity(0.4))
            }
        }
        .disabled(!viewModel.gameState.interactive)
    }
    
    private func streakPickerSection(options: [Option], selectedOptions: [Option]) -> some View {
        HStack(spacing: 20) {
            ForEach(options, id: \.self) { option in
                StreakPickerButton(selected: selectedOptions.contains(option), option: option) { preference in
                    viewModel.setStreakPreference(option: preference)
                }
            }
        }
    }
}

struct StreakType: View {
    let selected: Bool
    let option: PreferenceType
    let onTap: (PreferenceType) -> ()
    
    var body: some View {
        Button {
            onTap(option)
        } label: {
            Text(option.shortDisplay)
                .padding(15)
                .background {
                    Rectangle()
                        .foregroundStyle(Color.green.opacity(selected ? 0.7 : 0.4))
                }
        }
    }
}

struct StreakPickerButton: View {
    
    let selected: Bool
    let option: Option
    let onTap: (Option) -> ()
    
    var body: some View {
        Button {
            onTap(option)
        } label: {
                Text(option.rawValue.first?.uppercased() ?? "")
                .padding(15)
                .background {
                    Circle()
                        .foregroundStyle(Color.green.opacity(selected ? 0.7 : 0.4))
                }
        }
    }
}

@Observable
final class ContentViewModel {
    let options: [Option]
    var gameState: GameState
    
    init(options: [Option] = Option.allCases) {
        self.options = options
        self.gameState = .start(allOptions: options, preference: .only(options: []))
    }
    
    func flip() {
        switch gameState {
        case .firstPick(let streakPreference):
            internalFlip(preference: streakPreference, streak: [])
        case .streakActive(let streakPreference, let streak):
            internalFlip(preference: streakPreference, streak: streak)
        case .start, .streakEnded:
            // Invalid state
            break
        }
        
    }
    
    private func internalFlip(preference: PreferenceType, streak: [Option]) {
        guard let option = options.randomElement() else { return }
        switch preference {
        case .only(let options):
            if options.contains(option) {
                var mutableStreak = streak
                mutableStreak.append(option)
                gameState = .streakActive(preference: preference, streak: mutableStreak)
            } else {
                gameState = .streakEnded(preference: preference, streak: streak, lastRoll: option)
            }
        case .anythingBut(let options):
            if !options.contains(option) {
                var mutableStreak = streak
                mutableStreak.append(option)
                gameState = .streakActive(preference: preference, streak: mutableStreak)
            } else {
                gameState = .streakEnded(preference: preference, streak: streak, lastRoll: option)
            }
        }
    }
    
    func setStreakPreference(option: Option) {
        if case let .start(_, preferences) = gameState {
            var mutablePreferences: [Option] = []
            if preferences.selectedOptions.contains(option) {
                mutablePreferences = preferences.selectedOptions
                mutablePreferences.removeAll(where: { $0 == option })
            } else {
                mutablePreferences = preferences.selectedOptions
                mutablePreferences.append(option)
            }
            gameState = .start(allOptions: options, preference: preferences.setOptions(options: mutablePreferences))
        }
    }
    
    func submitPreferences() {
        if case let .start(_, preferences) = gameState {
            gameState = .firstPick(preference: preferences)
        }
    }
    
    func restart() {
        gameState = .start(allOptions: options, preference: .only(options: []))
    }
    
    
}

enum GameState {
    case start(allOptions: [Option], preference: PreferenceType)
    case firstPick(preference: PreferenceType)
    case streakActive(preference: PreferenceType, streak: [Option])
    case streakEnded(preference: PreferenceType, streak: [Option], lastRoll: Option)
    
    var interactive: Bool {
        switch self {
        case .start(let allOptions, let preferences):
            return !preferences.selectedOptions.isEmpty && preferences.selectedOptions.count != allOptions.count
        case .firstPick, .streakActive, .streakEnded:
            return true
        }
    }
}

enum PreferenceType {
    case only(options: [Option])
    case anythingBut(options: [Option])
    
    var selectedOptions: [Option] {
        switch self {
        case .only(let options):
            return options
        case .anythingBut(let options):
            return options
        }
    }
    
    var validOptions: [Option] {
        switch self {
        case .only(let options):
            return options
        case .anythingBut(let options):
            return Option.allCases.filter { !options.contains($0) }
        }
    }
    
    var display: String {
        "\(shortDisplay) \(selectedOptions.map { "\($0.rawValue)s" }.joined(separator: ", "))"
    }
    
    func setOptions(options: [Option]) -> PreferenceType {
        switch self {
        case .only:
            return .only(options: options)
        case .anythingBut:
            return .anythingBut(options: options)
        }
    }
    
    var shortDisplay: String {
        switch self {
        case .only:
            return "Only"
        case .anythingBut:
            return "Anything but"
        }
    }
}

enum Option: String, CaseIterable {
    case one = "1"
    case two = "2"
    case three = "3"
    case four = "4"
    case five = "5"
    case six = "6"
}


#Preview {
    ContentView()
}
