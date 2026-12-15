import Foundation

// SM-2 spaced repetition algorithm
struct SM2 {
    // quality: 0–5 (0-1=failure, 2=hard, 3=okay, 4=good, 5=perfect)
    static func nextInterval(
        previousInterval: Int,
        easeFactor: Double,
        quality: Int
    ) -> (interval: Int, newEaseFactor: Double, nextDate: Date) {
        let q = Double(quality)
        let newEF = max(1.3, easeFactor + 0.1 - (5.0 - q) * (0.08 + (5.0 - q) * 0.02))

        let interval: Int
        if quality < 3 {
            interval = 1
        } else if previousInterval == 0 {
            interval = 1
        } else if previousInterval == 1 {
            interval = 6
        } else {
            interval = Int(Double(previousInterval) * newEF)
        }

        let nextDate = Calendar.current.date(byAdding: .day, value: interval, to: Date())!
        return (interval, newEF, nextDate)
    }

    static func qualityFromScore(_ score: Double) -> Int {
        switch score {
        case 0.9...: 5
        case 0.75...: 4
        case 0.6...: 3
        case 0.4...: 2
        default: 1
        }
    }
}

extension OpeningProgress {
    mutating func recordQuizResult(score: Double, previousInterval: Int = 0, easeFactor: Double = 2.5) {
        quizScores.append(score)
        timesQuizzed += 1
        lastStudied = Date()

        let quality = SM2.qualityFromScore(score)
        let result = SM2.nextInterval(
            previousInterval: previousInterval,
            easeFactor: easeFactor,
            quality: quality
        )
        nextReviewDate = result.nextDate
        masteryPercent = min(100, masteryPercent + score * 20)
    }

    mutating func recordStudySession() {
        timesStudied += 1
        lastStudied = Date()
        masteryPercent = min(100, masteryPercent + 5)
    }

    mutating func recordPracticeSession(correct: Int, total: Int) {
        timesStudied += 1
        lastStudied = Date()
        let frac = total > 0 ? Double(correct) / Double(total) : 0
        masteryPercent = min(100, masteryPercent + frac * 10)   // lighter than quiz (hints shown)
    }

    var isDueForReview: Bool {
        guard let next = nextReviewDate else { return true }
        return Date() >= next
    }
}
