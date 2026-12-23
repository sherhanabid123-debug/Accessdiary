import CoreGraphics
import Foundation
import ImageIO
import SwiftData
import UniformTypeIdentifiers

/// Populates and manages clearly labeled sample data for first-time exploration and judging.
@MainActor
public enum SampleDataSeeder {
    private enum SamplePhotoScene {
        case stepsWithoutHandrail
        case sideEntranceRamp
        case restBenchFoyer
    }

    private static let initialSeedFlagKey = "ad.hasCompletedInitialSampleSeed"

    public static func seedIfEmpty(
        context: ModelContext,
        referenceDate: Date = Date(),
        defaults: UserDefaults = .standard
    ) throws {
        guard !defaults.bool(forKey: initialSeedFlagKey) else { return }

        let placeCount = try context.fetchCount(FetchDescriptor<Place>())
        let visitCount = try context.fetchCount(FetchDescriptor<Visit>())
        let goalCount = try context.fetchCount(FetchDescriptor<FunctionalGoal>())
        guard placeCount == 0 && visitCount == 0 && goalCount == 0 else {
            // Existing install already has data: mark seeded without inserting sample records.
            defaults.set(true, forKey: initialSeedFlagKey)
            return
        }

        try insertSampleStory(context: context, referenceDate: referenceDate)
        defaults.set(true, forKey: initialSeedFlagKey)
    }

    public static func resetSampleData(
        context: ModelContext,
        referenceDate: Date = Date(),
        defaults: UserDefaults = .standard
    ) throws {
        try clearSampleData(context: context)
        try insertSampleStory(context: context, referenceDate: referenceDate)
        defaults.set(true, forKey: initialSeedFlagKey)
    }

    public static func clearSampleData(context: ModelContext) throws {
        let sampleGoals = try context.fetch(
            FetchDescriptor<FunctionalGoal>(predicate: #Predicate { $0.isSampleData == true })
        )
        for goal in sampleGoals {
            context.delete(goal)
        }

        let sampleVisits = try context.fetch(
            FetchDescriptor<Visit>(predicate: #Predicate { $0.isSampleData == true })
        )
        for visit in sampleVisits {
            context.delete(visit)
        }

        let samplePlaces = try context.fetch(
            FetchDescriptor<Place>(predicate: #Predicate { $0.isSampleData == true })
        )
        for place in samplePlaces {
            if place.visits.contains(where: { !$0.isSampleData }) {
                place.isSampleData = false
            } else {
                context.delete(place)
            }
        }

        try context.save()
    }

    public static func hasSampleData(context: ModelContext) throws -> Bool {
        let descriptor = FetchDescriptor<Place>(predicate: #Predicate { $0.isSampleData == true })
        return try context.fetchCount(descriptor) > 0
    }

    /// Latest date at least `days` before `referenceDate` whose Gregorian weekday (1 = Sunday) is accepted.
    static func sampleDate(
        atLeast days: Int,
        before referenceDate: Date,
        hour: Int,
        minute: Int,
        isAcceptedWeekday: (Int) -> Bool
    ) -> Date {
        let calendar = Calendar(identifier: .gregorian)
        for offset in days..<(days + 7) {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: referenceDate),
                  isAcceptedWeekday(calendar.component(.weekday, from: day)) else { continue }
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }
        return referenceDate
    }

    private static func insertSampleStory(context: ModelContext, referenceDate: Date) throws {
        // Dates move with the install date, so pick weekdays and times that match each visit's notes.
        let firstClinicDate = sampleDate(atLeast: 21, before: referenceDate, hour: 10, minute: 0) { (2...6).contains($0) }
        let secondClinicDate = sampleDate(atLeast: 3, before: referenceDate, hour: 9, minute: 30) { (2...6).contains($0) }
        let mallDate = sampleDate(atLeast: 9, before: referenceDate, hour: 14, minute: 30) { $0 == 7 }

        // MARK: - Place 1: City General Outpatient Clinic (2 visits for Before You Go + Comparison)
        let clinic = Place(
            name: "City General Outpatient Clinic",
            category: .healthcare,
            notes: "Main entrance has exterior steps; East Side Entrance near Parking Bay B has step-free access.",
            isSampleData: true,
            createdAt: firstClinicDate,
            updatedAt: secondClinicDate
        )
        context.insert(clinic)

        // Visit 1: 21 days ago (relied on uncertain human help at main steps)
        let clinicVisit1 = Visit(
            place: clinic,
            visitedAt: firstClinicDate,
            title: "Initial Physiotherapy Review",
            contextNote: "Morning rain made concrete steps slick; arrived via main drop-off.",
            mobilityAidSummary: "KAFOs + single forearm crutch",
            energyContext: .moderateFatigue,
            isSampleData: true
        )
        context.insert(clinicVisit1)

        let cv1Parking = Encounter(
            visit: clinicVisit1,
            stageOrder: 0,
            journeyStage: .parking,
            activityAttempted: "Walking from accessible parking bay to front plaza",
            activityCategory: .walkingDistance,
            outcome: .completedWithDeviceOrFeature,
            notes: "Longer than expected distance from main visitor lot to front doors.",
            futureConsideration: "Check if closer Bay B drop-off is open before morning appointments.",
            recordedAt: firstClinicDate,
            isSampleData: true
        )
        context.insert(cv1Parking)
        context.insert(EnvironmentFactor(
            encounter: cv1Parking,
            kind: .barrier,
            domain: .distanceEndurance,
            label: "Long exposed walkway (~90m)",
            detail: "Minimal cover during rain"
        ))
        context.insert(EnvironmentFactor(
            encounter: cv1Parking,
            kind: .facilitator,
            domain: .physicalAccess,
            label: "Smooth dropped curb cut",
            supportSource: .fixedFeature,
            dependability: .predictable
        ))

        let cv1Entrance = Encounter(
            visit: clinicVisit1,
            stageOrder: 1,
            journeyStage: .entrance,
            activityAttempted: "Climbing 4 main entrance steps and opening heavy door",
            activityCategory: .stairsAndSteps,
            outcome: .completedWithHumanSupport,
            notes: "Main entrance has four concrete steps with no handrail. Security guard steadied my arm and held the heavy pull door.",
            futureConsideration: "Do not rely on main entrance alone — security guard may not be stationed outside next visit.",
            recordedAt: firstClinicDate,
            isSampleData: true
        )
        context.insert(cv1Entrance)
        context.insert(EnvironmentFactor(
            encounter: cv1Entrance,
            kind: .barrier,
            domain: .physicalAccess,
            label: "4 concrete steps without handrail"
        ))
        context.insert(EnvironmentFactor(
            encounter: cv1Entrance,
            kind: .barrier,
            domain: .doorsHardware,
            label: "Heavy spring pull door"
        ))
        context.insert(EnvironmentFactor(
            encounter: cv1Entrance,
            kind: .facilitator,
            domain: .humanSupport,
            label: "Security guard physical assistance",
            supportSource: .staffAssistance,
            dependability: .uncertain,
            detail: "Guard happened to be near the foyer and helped up the steps"
        ))
        if let stepsData = renderSampleIllustration(.stepsWithoutHandrail) {
            context.insert(PhotoEvidence(
                encounter: cv1Entrance,
                imageData: stepsData,
                caption: "Main entrance steps (no handrail)",
                accessibilityDescription: "Diagram showing four grey entrance steps leading to a closed door with no handrail on either side.",
                capturedAt: firstClinicDate
            ))
        }

        // Visit 2: 3 days ago (adapted via East Side Ramp — predictable facilitator)
        let clinicVisit2 = Visit(
            place: clinic,
            visitedAt: secondClinicDate,
            title: "Follow-Up Appointment (East Entrance)",
            contextNote: "Dry weather; parked near Bay B after reviewing previous visit notes.",
            mobilityAidSummary: "KAFOs + single forearm crutch",
            energyContext: .rested,
            isSampleData: true
        )
        context.insert(clinicVisit2)

        let cv2Parking = Encounter(
            visit: clinicVisit2,
            stageOrder: 0,
            journeyStage: .parking,
            activityAttempted: "Arriving via Bay B closer to East wing",
            activityCategory: .walkingDistance,
            outcome: .completedWithDeviceOrFeature,
            notes: "Much shorter approach (~25m) on flat paving.",
            futureConsideration: "Continue using Bay B whenever available.",
            recordedAt: secondClinicDate,
            isSampleData: true
        )
        context.insert(cv2Parking)
        context.insert(EnvironmentFactor(
            encounter: cv2Parking,
            kind: .facilitator,
            domain: .distanceEndurance,
            label: "Short flat path from Bay B",
            supportSource: .personalStrategy,
            dependability: .predictable
        ))

        let cv2Entrance = Encounter(
            visit: clinicVisit2,
            stageOrder: 1,
            journeyStage: .entrance,
            activityAttempted: "Using East Side Ramp and automatic sliding door",
            activityCategory: .enteringBuilding,
            outcome: .adaptedAlternative,
            notes: "Entered without needing anyone to steady me. Slight sideways slope at base of ramp required slower pace.",
            futureConsideration: "East Side Ramp + sliding door works reliably without assistance.",
            recordedAt: secondClinicDate,
            isSampleData: true
        )
        context.insert(cv2Entrance)
        context.insert(EnvironmentFactor(
            encounter: cv2Entrance,
            kind: .facilitator,
            domain: .physicalAccess,
            label: "Step-free ramp with dual handrails",
            supportSource: .fixedFeature,
            dependability: .predictable
        ))
        context.insert(EnvironmentFactor(
            encounter: cv2Entrance,
            kind: .facilitator,
            domain: .doorsHardware,
            label: "Automatic sliding entrance door",
            supportSource: .fixedFeature,
            dependability: .predictable
        ))
        context.insert(EnvironmentFactor(
            encounter: cv2Entrance,
            kind: .barrier,
            domain: .physicalAccess,
            label: "Slight cross-slope at ramp base"
        ))
        if let rampData = renderSampleIllustration(.sideEntranceRamp) {
            context.insert(PhotoEvidence(
                encounter: cv2Entrance,
                imageData: rampData,
                caption: "East Side step-free ramp with handrails",
                accessibilityDescription: "Diagram showing a gentle sloped ramp with continuous handrails leading to an automatic sliding glass door.",
                capturedAt: secondClinicDate
            ))
        }

        let cv2Interior = Encounter(
            visit: clinicVisit2,
            stageOrder: 2,
            journeyStage: .interior,
            activityAttempted: "Resting in reception waiting area before check-in",
            activityCategory: .seatingAndRest,
            outcome: .completedWithDeviceOrFeature,
            notes: "Padded chairs with armrests near check-in helped conserve energy, though seats were nearly full at 9:30 AM.",
            recordedAt: secondClinicDate,
            isSampleData: true
        )
        context.insert(cv2Interior)
        context.insert(EnvironmentFactor(
            encounter: cv2Interior,
            kind: .facilitator,
            domain: .seatingRest,
            label: "Armrest chairs near reception",
            supportSource: .movableFeature,
            dependability: .variable
        ))

        // MARK: - Place 2: Westfield Civic Centre (6-Stage Journey Replay)
        let mall = Place(
            name: "Westfield Civic Centre",
            category: .shopping,
            notes: "Large shopping complex; smooth interior tiles once inside, but North entrance door is heavy.",
            isSampleData: true,
            createdAt: mallDate,
            updatedAt: mallDate
        )
        context.insert(mall)

        let mallVisit = Visit(
            place: mall,
            visitedAt: mallDate,
            title: "Afternoon Errands Journey",
            contextNote: "Busy Saturday afternoon; carried a light backpack instead of hand bag.",
            mobilityAidSummary: "KAFOs + bilateral crutches",
            energyContext: .moderateFatigue,
            isSampleData: true
        )
        context.insert(mallVisit)

        let mallStages: [(JourneyStage, String, ActivityCategory, EncounterOutcome, String, String, [(FactorKind, ICFEnvironmentDomain, String, SupportSource?, SupportDependability?)])] = [
            (
                .parking,
                "Exiting car and crossing Level 2 car park",
                .walkingDistance,
                .completedWithDeviceOrFeature,
                "Level 2 lift lobby was close, though concrete expansion joints caught crutch tip once.",
                "Use Level 2 Row C near lift lobby.",
                [
                    (.barrier, .physicalAccess, "Wide concrete expansion joints", nil, nil),
                    (.facilitator, .wayfinding, "Close parking near Lift Lobby C", .personalStrategy, .predictable)
                ]
            ),
            (
                .pathway,
                "Walking along outdoor approach plaza",
                .walkingDistance,
                .completedWithDeviceOrFeature,
                "Even paving stones, slight incline toward North Atrium.",
                "Allow extra 5 minutes for approach incline.",
                [
                    (.barrier, .physicalAccess, "Gentle uphill slope to plaza", nil, nil),
                    (.facilitator, .physicalAccess, "Even slip-resistant paving", .fixedFeature, .predictable)
                ]
            ),
            (
                .entrance,
                "Opening North Atrium manual glass door",
                .doorsAndHardware,
                .completedWithHumanSupport,
                "Heavy glass door opens outward with strong closer; a shopper held it open while I stepped through.",
                "Try South Entrance automatic doors next visit.",
                [
                    (.barrier, .doorsHardware, "Heavy outward-swinging glass door", nil, nil),
                    (.facilitator, .humanSupport, "Passerby held entrance door", .passerbyAssistance, .uncertain)
                ]
            ),
            (
                .activityArea,
                "Navigating pharmacy and grocery aisle",
                .sensoryEnvironment,
                .completedWithDeviceOrFeature,
                "Smooth polished floor made crutch walking predictable, but loud background music and narrow display stands increased effort.",
                "Visit earlier on weekdays when aisles are quieter.",
                [
                    (.facilitator, .physicalAccess, "Smooth level interior flooring", .fixedFeature, .predictable),
                    (.barrier, .sensoryEnvironment, "Crowded aisles & loud overhead audio", nil, nil)
                ]
            ),
            (
                .restArea,
                "Taking a 10-minute seated rest by Central Court",
                .seatingAndRest,
                .completedWithDeviceOrFeature,
                "Wooden bench with back support allowed recovery before heading back to the car.",
                "Central Court benches fill quickly after 2 PM.",
                [
                    (.facilitator, .seatingRest, "Central Court bench with backrest", .movableFeature, .variable)
                ]
            ),
            (
                .exit,
                "Exiting via South Automatic Sliding Doors",
                .enteringBuilding,
                .adaptedAlternative,
                "Found automatic sliding doors at the South exit — far easier than pushing the North door.",
                "Park near South Entrance on future visits.",
                [
                    (.facilitator, .doorsHardware, "South automatic sliding doors", .fixedFeature, .predictable)
                ]
            )
        ]

        for (index, item) in mallStages.enumerated() {
            let enc = Encounter(
                visit: mallVisit,
                stageOrder: index,
                journeyStage: item.0,
                activityAttempted: item.1,
                activityCategory: item.2,
                outcome: item.3,
                notes: item.4,
                futureConsideration: item.5,
                recordedAt: mallDate,
                isSampleData: true
            )
            context.insert(enc)
            for factorSpec in item.6 {
                context.insert(EnvironmentFactor(
                    encounter: enc,
                    kind: factorSpec.0,
                    domain: factorSpec.1,
                    label: factorSpec.2,
                    supportSource: factorSpec.3,
                    dependability: factorSpec.4
                ))
            }
            if item.0 == .restArea, let benchData = renderSampleIllustration(.restBenchFoyer) {
                context.insert(PhotoEvidence(
                    encounter: enc,
                    imageData: benchData,
                    caption: "Central Court rest bench",
                    accessibilityDescription: "Diagram of a wooden bench with back support positioned beside a wide smooth corridor.",
                    capturedAt: mallDate
                ))
            }
        }

        // MARK: - Functional Goals
        let goal1 = FunctionalGoal(
            title: "Enter City General Clinic via step-free East Side Ramp",
            rationale: "Avoid relying on someone being at the main front steps.",
            preferredStrategy: "Park at Bay B and use East Side Ramp with dual handrails + automatic sliding door.",
            status: .achieved,
            relatedPlace: clinic,
            relatedActivityCategory: .enteringBuilding,
            createdAt: firstClinicDate,
            updatedAt: secondClinicDate,
            isSampleData: true
        )
        context.insert(goal1)

        let goal2 = FunctionalGoal(
            title: "Complete Westfield errands with planned rest stop and automatic exit",
            rationale: "Reduce upper-limb strain from heavy North door and fatigue in long corridors.",
            preferredStrategy: "Use South automatic entrance/exit and pause at Central Court bench midway.",
            status: .active,
            relatedPlace: mall,
            relatedActivityCategory: .walkingDistance,
            createdAt: mallDate,
            updatedAt: mallDate,
            isSampleData: true
        )
        context.insert(goal2)

        try context.save()
    }

    /// Generates clean offline JPEG architectural illustrations so sample records display visual evidence out of the box.
    private static func renderSampleIllustration(_ scene: SamplePhotoScene) -> Data? {
        let width = 800
        let height = 500
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        // Warm off-white background
        ctx.setFillColor(CGColor(red: 0.95, green: 0.96, blue: 0.97, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

        // Sky / top accent band
        ctx.setFillColor(CGColor(red: 0.87, green: 0.91, blue: 0.95, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 260, width: width, height: 240))

        switch scene {
        case .stepsWithoutHandrail:
            // Building facade & closed door
            ctx.setFillColor(CGColor(red: 0.78, green: 0.81, blue: 0.85, alpha: 1))
            ctx.fill(CGRect(x: 160, y: 210, width: 480, height: 240))
            ctx.setFillColor(CGColor(red: 0.25, green: 0.33, blue: 0.44, alpha: 1))
            ctx.fill(CGRect(x: 340, y: 210, width: 120, height: 190))

            // Four steps without handrails
            for step in 0..<4 {
                let inset = CGFloat(step) * 28
                let y = CGFloat(90 + step * 30)
                ctx.setFillColor(CGColor(red: 0.62 - CGFloat(step) * 0.05, green: 0.65 - CGFloat(step) * 0.05, blue: 0.69 - CGFloat(step) * 0.05, alpha: 1))
                ctx.fill(CGRect(x: 190 + inset, y: y, width: 420 - inset * 2, height: 28))
            }

            // Amber warning callout circle
            ctx.setFillColor(CGColor(red: 0.85, green: 0.45, blue: 0.12, alpha: 1))
            ctx.fillEllipse(in: CGRect(x: 560, y: 360, width: 64, height: 64))
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            ctx.fill(CGRect(x: 588, y: 388, width: 8, height: 24))
            ctx.fillEllipse(in: CGRect(x: 587, y: 372, width: 10, height: 10))

        case .sideEntranceRamp:
            // Building facade & sliding door
            ctx.setFillColor(CGColor(red: 0.80, green: 0.85, blue: 0.84, alpha: 1))
            ctx.fill(CGRect(x: 120, y: 220, width: 560, height: 230))
            ctx.setFillColor(CGColor(red: 0.14, green: 0.47, blue: 0.44, alpha: 1))
            ctx.fill(CGRect(x: 470, y: 220, width: 140, height: 190))
            ctx.setFillColor(CGColor(red: 0.72, green: 0.89, blue: 0.88, alpha: 1))
            ctx.fill(CGRect(x: 486, y: 232, width: 50, height: 174))
            ctx.fill(CGRect(x: 544, y: 232, width: 50, height: 174))

            // Gentle sloped ramp
            ctx.setFillColor(CGColor(red: 0.56, green: 0.62, blue: 0.66, alpha: 1))
            ctx.beginPath()
            ctx.move(to: CGPoint(x: 120, y: 120))
            ctx.addLine(to: CGPoint(x: 470, y: 220))
            ctx.addLine(to: CGPoint(x: 620, y: 220))
            ctx.addLine(to: CGPoint(x: 620, y: 120))
            ctx.closePath()
            ctx.fillPath()

            // Continuous teal handrail
            ctx.setStrokeColor(CGColor(red: 0.08, green: 0.42, blue: 0.40, alpha: 1))
            ctx.setLineWidth(10)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: 130, y: 178))
            ctx.addLine(to: CGPoint(x: 468, y: 274))
            ctx.strokePath()
            for x in [150, 260, 370, 460] {
                let t = CGFloat(x - 130) / 338.0
                let topY = 178 + t * (274 - 178)
                let botY = 120 + t * (220 - 120)
                ctx.beginPath()
                ctx.move(to: CGPoint(x: CGFloat(x), y: botY))
                ctx.addLine(to: CGPoint(x: CGFloat(x), y: topY))
                ctx.strokePath()
            }

        case .restBenchFoyer:
            // Smooth interior corridor floor
            ctx.setFillColor(CGColor(red: 0.86, green: 0.87, blue: 0.89, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: 180))

            // Bench backrest & seat
            ctx.setFillColor(CGColor(red: 0.54, green: 0.36, blue: 0.22, alpha: 1))
            ctx.fill(CGRect(x: 200, y: 215, width: 400, height: 65))
            ctx.fill(CGRect(x: 190, y: 165, width: 420, height: 34))

            // Bench legs & armrests
            ctx.setFillColor(CGColor(red: 0.24, green: 0.26, blue: 0.29, alpha: 1))
            ctx.fill(CGRect(x: 220, y: 105, width: 22, height: 60))
            ctx.fill(CGRect(x: 558, y: 105, width: 22, height: 60))
            ctx.fill(CGRect(x: 190, y: 199, width: 20, height: 48))
            ctx.fill(CGRect(x: 590, y: 199, width: 20, height: 48))
        }

        guard let cgImage = ctx.makeImage() else { return nil }
        let mutableData = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(mutableData, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        let options = [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary
        CGImageDestinationAddImage(dest, cgImage, options)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return mutableData as Data
    }
}
