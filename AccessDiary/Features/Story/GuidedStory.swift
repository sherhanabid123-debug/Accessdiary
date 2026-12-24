import AccessDiaryCore
import Foundation
import SwiftData

/// The sample clinic visits, retold in the order they happened.
/// It has its own temporary copy of the samples, so it never reads or changes the person's records
/// and still works after the samples are removed from the Journal.
@MainActor
struct GuidedStory {
    /// Keeps the temporary records alive while the story is on screen.
    private let container: ModelContainer

    let firstVisit: Visit
    let secondVisit: Visit
    let firstEntrance: Encounter
    let secondEntrance: Encounter
    /// What Before You Go says when only the first visit has been recorded.
    let adviceAfterFirstVisit: RouteSelection
    /// What it says once the second visit is there too.
    let adviceAfterBothVisits: RouteSelection
    let entranceComparison: StageComparison

    /// Returns `nil` if the samples can't be prepared or no longer tell this story.
    static func load() -> GuidedStory? {
        guard let container = try? AccessDiarySchema.makeContainer(inMemory: true),
              (try? SampleDataSeeder.resetSampleData(context: container.mainContext)) != nil,
              let places = try? container.mainContext.fetch(FetchDescriptor<Place>()),
              let clinic = places.first(where: { $0.category == .healthcare && $0.visits.count >= 2 }),
              let first = clinic.sortedVisitsNewestFirst.last,
              let second = clinic.sortedVisitsNewestFirst.first,
              let firstEntrance = first.encounters.first(where: { $0.journeyStage == .entrance }),
              let secondEntrance = second.encounters.first(where: { $0.journeyStage == .entrance }),
              let before = RouteEngine.selectRoute(from: [first]),
              let after = RouteEngine.selectRoute(from: [first, second]),
              let comparison = VisitComparisonEngine.compare(first, second)
                .stages.first(where: { $0.stage == .entrance })
        else { return nil }

        return GuidedStory(
            container: container,
            firstVisit: first,
            secondVisit: second,
            firstEntrance: firstEntrance,
            secondEntrance: secondEntrance,
            adviceAfterFirstVisit: before,
            adviceAfterBothVisits: after,
            entranceComparison: comparison
        )
    }
}

/// One screen of the story.
enum StoryPage: Int, CaseIterable {
    case firstVisit, question, secondVisit, comparison, answer, yourTurn

    var title: String {
        switch self {
        case .firstVisit: return "Getting In, With Help"
        case .question: return "What If the Guard Isn’t There?"
        case .secondVisit: return "A Different Way In"
        case .comparison: return "What Changed"
        case .answer: return "Ready for Next Time"
        case .yourTurn: return "Your Turn"
        }
    }

    var text: String {
        switch self {
        case .firstVisit:
            return "A person who uses leg braces and a crutch visits a clinic. They get in because a security guard happens to be nearby. This is what they recorded."
        case .question:
            return "They have to go back. Before You Go looks at that visit and points out the part that may not work again."
        case .secondVisit:
            return "This time they use the ramp at the east entrance. Nobody has to steady them."
        case .comparison:
            return "The two entrances, side by side. AccessDiary compares how dependable the help was. It never scores the person."
        case .answer:
            return "Before You Go now points to the ramp, because a ramp is more likely to be there than a person who happened to help."
        case .yourTurn:
            return "Record what was difficult and what helped. Next time, AccessDiary reminds you what worked, and whether you can count on it again."
        }
    }

    var next: StoryPage? { StoryPage(rawValue: rawValue + 1) }
    var previous: StoryPage? { StoryPage(rawValue: rawValue - 1) }
}
