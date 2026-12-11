import Foundation
import NaturalLanguage

nonisolated struct CuratedIcon: Identifiable, Hashable, Sendable {
    let symbol: String
    let label: String
    let category: IconCategory
    let keywords: [String]

    var id: String { symbol }
}

nonisolated enum IconCategory: String, CaseIterable, Identifiable, Sendable {
    case routines = "Routines"
    case work = "Work & Study"
    case wellness = "Health & Movement"
    case home = "Home & Errands"
    case food = "Food & Social"
    case creative = "Creative & Travel"

    var id: String { rawValue }
}

nonisolated enum IconSuggestionEngine {
    static let catalog: [CuratedIcon] = [
        // Routines
        CuratedIcon(symbol: "sun.max.fill", label: "Morning", category: .routines, keywords: ["wake", "rise", "shine", "morning", "sunrise"]),
        CuratedIcon(symbol: "moon.stars.fill", label: "Bedtime", category: .routines, keywords: ["sleep", "bed", "wind", "down", "night", "rest"]),
        CuratedIcon(symbol: "alarm.fill", label: "Alarm", category: .routines, keywords: ["alarm", "timer", "reminder", "schedule"]),
        CuratedIcon(symbol: "shower.fill", label: "Shower", category: .routines, keywords: ["shower", "bath", "wash", "hygiene", "get ready"]),
        CuratedIcon(symbol: "sparkles", label: "Routine", category: .routines, keywords: ["routine", "plan", "replan", "review", "tidy"]),
        CuratedIcon(symbol: "cup.and.saucer.fill", label: "Coffee", category: .routines, keywords: ["coffee", "tea", "matcha", "latte", "break"]),

        // Work & Study
        CuratedIcon(symbol: "laptopcomputer", label: "Deep Work", category: .work, keywords: ["work", "code", "coding", "laptop", "computer", "dev", "project", "build"]),
        CuratedIcon(symbol: "book.fill", label: "Read / Study", category: .work, keywords: ["study", "read", "book", "exam", "homework", "chapter", "notes"]),
        CuratedIcon(symbol: "pencil.and.outline", label: "Write", category: .work, keywords: ["write", "essay", "journal", "draft", "blog"]),
        CuratedIcon(symbol: "envelope.fill", label: "Email", category: .work, keywords: ["email", "inbox", "mail", "reply", "messages"]),
        CuratedIcon(symbol: "video.fill", label: "Call / Meeting", category: .work, keywords: ["meeting", "zoom", "call", "sync", "standup", "interview"]),
        CuratedIcon(symbol: "graduationcap.fill", label: "Class / Lecture", category: .work, keywords: ["class", "lecture", "school", "university", "course"]),
        CuratedIcon(symbol: "checklist", label: "Checklist", category: .work, keywords: ["todo", "tasks", "admin", "organize", "list"]),
        CuratedIcon(symbol: "dollarsign.circle.fill", label: "Finance", category: .work, keywords: ["pay", "bill", "rent", "bank", "budget", "tax", "invoice"]),

        // Health & Movement
        CuratedIcon(symbol: "figure.run", label: "Run", category: .wellness, keywords: ["run", "jog", "cardio", "marathon"]),
        CuratedIcon(symbol: "figure.walk", label: "Walk", category: .wellness, keywords: ["walk", "stroll", "steps", "outside"]),
        CuratedIcon(symbol: "dumbbell.fill", label: "Workout", category: .wellness, keywords: ["gym", "workout", "lift", "weights", "exercise", "fitness"]),
        CuratedIcon(symbol: "figure.mind.and.body", label: "Yoga / Meditate", category: .wellness, keywords: ["yoga", "meditate", "breathe", "mindfulness", "stretch"]),
        CuratedIcon(symbol: "pills.fill", label: "Meds / Doctor", category: .wellness, keywords: ["meds", "medicine", "pill", "vitamin", "doctor", "dentist", "therapy"]),
        CuratedIcon(symbol: "drop.fill", label: "Hydrate", category: .wellness, keywords: ["water", "hydrate", "drink"]),
        CuratedIcon(symbol: "heart.fill", label: "Self-Care", category: .wellness, keywords: ["care", "health", "wellness", "journal"]),

        // Home & Errands
        CuratedIcon(symbol: "cart.fill", label: "Groceries", category: .home, keywords: ["grocery", "groceries", "shop", "shopping", "store", "market"]),
        CuratedIcon(symbol: "washer.fill", label: "Laundry", category: .home, keywords: ["laundry", "wash", "clothes", "fold"]),
        CuratedIcon(symbol: "house.fill", label: "Clean Home", category: .home, keywords: ["clean", "vacuum", "dishes", "kitchen", "room", "chores"]),
        CuratedIcon(symbol: "leaf.fill", label: "Plants", category: .home, keywords: ["plant", "garden", "water plants"]),
        CuratedIcon(symbol: "pawprint.fill", label: "Pet Care", category: .home, keywords: ["dog", "cat", "pet", "vet", "walk dog"]),
        CuratedIcon(symbol: "shippingbox.fill", label: "Package / Errand", category: .home, keywords: ["package", "mail", "post", "errand", "deliver", "pickup"]),

        // Food & Social
        CuratedIcon(symbol: "fork.knife", label: "Meal", category: .food, keywords: ["breakfast", "lunch", "dinner", "eat", "meal", "cook", "cooking"]),
        CuratedIcon(symbol: "person.2.fill", label: "Friends / Hangout", category: .food, keywords: ["friend", "friends", "date", "family", "hangout", "party", "visit"]),
        CuratedIcon(symbol: "phone.fill", label: "Phone Call", category: .food, keywords: ["call", "mom", "dad", "phone"]),
        CuratedIcon(symbol: "gift.fill", label: "Gift / Birthday", category: .food, keywords: ["birthday", "gift", "present", "celebrate"]),

        // Creative & Travel
        CuratedIcon(symbol: "paintbrush.fill", label: "Design / Art", category: .creative, keywords: ["design", "draw", "paint", "art", "sketch", "figma"]),
        CuratedIcon(symbol: "music.note", label: "Music", category: .creative, keywords: ["music", "guitar", "piano", "practice", "listen", "podcast"]),
        CuratedIcon(symbol: "camera.fill", label: "Photo", category: .creative, keywords: ["photo", "camera", "shoot", "video"]),
        CuratedIcon(symbol: "gamecontroller.fill", label: "Gaming / Relax", category: .creative, keywords: ["game", "gaming", "play", "relax", "chill", "movie"]),
        CuratedIcon(symbol: "car.fill", label: "Drive / Commute", category: .creative, keywords: ["drive", "car", "commute", "uber"]),
        CuratedIcon(symbol: "tram.fill", label: "Transit", category: .creative, keywords: ["train", "bus", "metro", "subway", "transit"]),
        CuratedIcon(symbol: "airplane", label: "Flight / Travel", category: .creative, keywords: ["flight", "fly", "travel", "trip", "airport", "pack"])
    ]

    nonisolated static func suggestSymbol(for title: String) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return "checklist" }

        let tokens = trimmed
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }

        // 1. Direct keyword & substring match (instant, deterministic)
        var bestExact: (symbol: String, score: Int)?
        for item in catalog {
            var score = 0
            for keyword in item.keywords {
                if trimmed == keyword {
                    score += 10
                } else if tokens.contains(keyword) {
                    score += 6
                } else if trimmed.contains(keyword) {
                    score += 3
                }
            }
            if score > (bestExact?.score ?? 0) {
                bestExact = (item.symbol, score)
            }
        }
        if let bestExact, bestExact.score > 0 {
            return bestExact.symbol
        }

        // 2. Semantic fallback via Apple NaturalLanguage word embeddings
        if let embedding = NLEmbedding.wordEmbedding(for: .english) {
            var bestSemantic: (symbol: String, distance: Double)?
            for token in tokens {
                guard embedding.contains(token) else { continue }
                for item in catalog {
                    for keyword in item.keywords {
                        guard !keyword.contains(" "), embedding.contains(keyword) else { continue }
                        let dist = embedding.distance(between: token, and: keyword)
                        if dist < (bestSemantic?.distance ?? 1.05) {
                            bestSemantic = (item.symbol, dist)
                        }
                    }
                }
            }
            if let bestSemantic {
                return bestSemantic.symbol
            }
        }

        return "checklist"
    }
}
