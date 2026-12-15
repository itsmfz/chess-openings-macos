![Chess Openings Trainer](docs/assets/banner.svg)

A native macOS app for learning a line, recalling it on the board and reviewing missed moves with spaced repetition.

**SwiftUI · macOS 13+ · XcodeGen**

## Try a line

| Opening | First three moves | What to watch |
|---|---|---|
| Italian Game | `1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5` | The bishop on c4 targets f7. |
| Queen’s Gambit | `1. d4 d5 2. c4 e6 3. Nc3 Nf6` | Count the attackers and defenders of d5. |
| English Opening | `1. c4 e5 2. Nc3 Nf6 3. g3 d5` | Compare central control from the flank. |

The public edition ships with three original annotated examples and a short continuation for each. [Explore the data](ChessOpeningsTrainer/Resources/openings.json).

## Features

| Mode | How to use it |
| --- | --- |
| Learn | Follow the annotated moves with optional text-to-speech. Explore a side line in the [variation tree](ChessOpeningsTrainer/Views/VariationTreeView.swift). |
| Practice | Replay the line from memory and ask for a hint when a position feels unfamiliar. |
| Quiz | Test recall, then use [progress](ChessOpeningsTrainer/Views/ProgressView.swift) to return to weak openings. |

The board can flip automatically to the player’s side. Coordinates and manual flipping are available for studying from either perspective.

## Build and run

Requires Xcode and [`xcodegen`](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`).

```sh
xcodegen generate
open ChessOpeningsTrainer.xcodeproj   # then Run, or:
xcodebuild -project ChessOpeningsTrainer.xcodeproj -scheme ChessOpeningsTrainer \
  -configuration Debug build
```

## How it works

The [board model](ChessOpeningsTrainer/Models/ChessBoard.swift) represents positions, the [quiz session](ChessOpeningsTrainer/Models/QuizSession.swift) manages recall and the [review scheduler](ChessOpeningsTrainer/Models/SpacedRepetition.swift) tracks repetition.

