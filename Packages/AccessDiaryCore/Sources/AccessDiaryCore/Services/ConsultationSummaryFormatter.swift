import Foundation

public struct ConsultationPhotoItem: Sendable {
    public let caption: String
    public let accessibilityDescription: String
    public let imageData: Data

    public init(caption: String, accessibilityDescription: String, imageData: Data) {
        self.caption = caption
        self.accessibilityDescription = accessibilityDescription
        self.imageData = imageData
    }
}

public struct ConsultationEncounterSummary: Sendable {
    public let stageName: String
    public let activityAttempted: String
    public let outcomeLabel: String
    public let barriers: [String]
    public let facilitators: [String]
    public let notes: String
    public let futureConsideration: String
    public let photos: [ConsultationPhotoItem]
}

public struct ConsultationVisitSummary: Sendable {
    public let title: String
    public let visitedAt: Date
    public let mobilityAidSummary: String
    /// Empty when the person didn't say.
    public let energyContextLabel: String
    public let contextNote: String
    public let isSample: Bool
    public let encounters: [ConsultationEncounterSummary]
}

public struct ConsultationPlaceSection: Sendable {
    public let placeName: String
    public let categoryName: String
    public let uncertainWarnings: [String]
    public let visits: [ConsultationVisitSummary]
}

public struct ConsultationGoalSummary: Sendable {
    public let title: String
    public let statusLabel: String
    public let preferredStrategy: String
    public let relatedPlaceName: String?
    public let isSample: Bool
}

public struct ConsultationReport: Sendable {
    public let generatedAt: Date
    public let disclaimer: String
    public let placeSections: [ConsultationPlaceSection]
    public let goals: [ConsultationGoalSummary]
}

/// Builds a user-controlled, structured summary for rehabilitation discussions.
public enum ConsultationSummaryFormatter {
    public static func buildReport(
        places: [Place],
        goals: [FunctionalGoal],
        includePhotos: Bool,
        includeSampleData: Bool = true,
        generatedAt: Date = Date()
    ) -> ConsultationReport {
        let includedPlaces = includeSampleData ? places : places.filter(\.hasPersonalContent)

        let placeSections: [ConsultationPlaceSection] = includedPlaces.map { place in
            let includedVisits = place.sortedVisitsNewestFirst.filter { includeSampleData || !$0.isSampleData }
            let brief = PreparationEngine.makeBrief(placeName: place.name, visits: includedVisits)
            let warnings = brief.uncertainSupportWarnings.map { warning in
                warning.source == .sample ? "[Sample] \(warning.message)" : warning.message
            }

            let visitSummaries: [ConsultationVisitSummary] = includedVisits.map { visit in
                let encSummaries: [ConsultationEncounterSummary] = visit.orderedEncounters.map { enc in
                    let barrierTexts = enc.barriers.map { "\($0.label) (\($0.domain.displayName))" }
                    let facTexts = enc.facilitators.map { fac in
                        // An unanswered detail must never read as good news.
                        let dep = fac.dependability?.shortLabel ?? "Not Recorded"
                        return "\(fac.label) [\(dep)]"
                    }
                    let photos: [ConsultationPhotoItem] = includePhotos
                        ? enc.photos.map {
                            ConsultationPhotoItem(
                                caption: $0.caption,
                                accessibilityDescription: $0.accessibilityDescription,
                                imageData: $0.imageData
                            )
                        }
                        : []

                    return ConsultationEncounterSummary(
                        stageName: enc.journeyStage.displayName,
                        activityAttempted: enc.activityAttempted,
                        outcomeLabel: enc.outcome.displayName,
                        barriers: barrierTexts,
                        facilitators: facTexts,
                        notes: enc.notes,
                        futureConsideration: enc.futureConsideration,
                        photos: photos
                    )
                }

                return ConsultationVisitSummary(
                    title: visit.title,
                    visitedAt: visit.visitedAt,
                    mobilityAidSummary: visit.mobilityAidSummary,
                    energyContextLabel: visit.energyContext == .unspecified ? "" : visit.energyContext.displayName,
                    contextNote: visit.contextNote,
                    isSample: visit.isSampleData,
                    encounters: encSummaries
                )
            }

            return ConsultationPlaceSection(
                placeName: place.name,
                categoryName: place.category.displayName,
                uncertainWarnings: warnings,
                visits: visitSummaries
            )
        }

        // Only share goals for the places the user chose, plus goals not tied to any place.
        let includedPlaceIDs = Set(includedPlaces.map(\.id))
        let includedGoals = goals.filter { goal in
            guard includeSampleData || !goal.isSampleData else { return false }
            guard let relatedPlace = goal.relatedPlace else { return true }
            return includedPlaceIDs.contains(relatedPlace.id)
        }

        let goalSummaries = includedGoals.map { goal in
            ConsultationGoalSummary(
                title: goal.title,
                statusLabel: goal.status.displayName,
                preferredStrategy: goal.preferredStrategy,
                relatedPlaceName: goal.relatedPlace?.name,
                isSample: goal.isSampleData
            )
        }

        let containsSampleRecords = goalSummaries.contains(where: \.isSample)
            || placeSections.contains { $0.visits.contains(where: \.isSample) }
        var disclaimer = "Prepared by the user from personal AccessDiary observations to support rehabilitation and planning discussions. Not a clinical assessment or safety determination."
        if containsSampleRecords {
            disclaimer += " Items marked [Sample] are bundled demonstration records, not the user's own experiences."
        }

        return ConsultationReport(
            generatedAt: generatedAt,
            disclaimer: disclaimer,
            placeSections: placeSections,
            goals: goalSummaries
        )
    }

    /// The same summary as plain text, readable as it is in a message or a note.
    public static func renderPlainText(from report: ConsultationReport) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none

        var lines: [String] = ["AccessDiary Summary", "Made on \(formatter.string(from: report.generatedAt))", "", report.disclaimer]

        if !report.goals.isEmpty {
            lines += ["", "PERSONAL GOALS"]
            for goal in report.goals {
                let placePart = goal.relatedPlaceName.map { " (\($0))" } ?? ""
                lines.append("• \(goal.isSample ? "[Sample] " : "")\(goal.title) — \(goal.statusLabel)\(placePart)")
                if !goal.preferredStrategy.isEmpty {
                    lines.append("   How: \(goal.preferredStrategy)")
                }
            }
        }

        for section in report.placeSections {
            lines += ["", "\(section.placeName.uppercased()) (\(section.categoryName))"]
            for warning in section.uncertainWarnings {
                lines.append("Support note: \(warning)")
            }
            if section.visits.isEmpty {
                lines.append("No visits recorded yet.")
            }
            for visit in section.visits {
                lines += ["", "\(visit.isSample ? "[Sample] " : "")\(visit.title) — \(formatter.string(from: visit.visitedAt))"]
                if !visit.mobilityAidSummary.isEmpty {
                    lines.append("Equipment: \(visit.mobilityAidSummary)")
                }
                if !visit.energyContextLabel.isEmpty {
                    lines.append("Energy: \(visit.energyContextLabel)")
                }
                if !visit.contextNote.isEmpty {
                    lines.append("Conditions: \(visit.contextNote)")
                }
                for enc in visit.encounters {
                    lines.append("• \(enc.stageName): \(enc.activityAttempted) [\(enc.outcomeLabel)]")
                    if !enc.barriers.isEmpty {
                        lines.append("   Barriers: \(enc.barriers.joined(separator: "; "))")
                    }
                    if !enc.facilitators.isEmpty {
                        lines.append("   Facilitators: \(enc.facilitators.joined(separator: "; "))")
                    }
                    if !enc.notes.isEmpty {
                        lines.append("   Notes: \(enc.notes)")
                    }
                    if !enc.futureConsideration.isEmpty {
                        lines.append("   Next time: \(enc.futureConsideration)")
                    }
                    for photo in enc.photos {
                        let words = [photo.caption, photo.accessibilityDescription].filter { !$0.isEmpty }
                        lines.append("   Photo: \(words.isEmpty ? "No description" : words.joined(separator: " — "))")
                    }
                }
            }
        }

        return lines.joined(separator: "\n")
    }
}
