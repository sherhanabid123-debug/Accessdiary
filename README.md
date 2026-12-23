# AccessDiary — Every Experience Matters

**Version:** V1.0  
**Platform:** iOS 18.0+ (Swift 6, SwiftUI, SwiftData)  
**Target:** Apple Swift Student Challenge 2027

AccessDiary is a privacy-first, offline iPhone companion designed to help people with disabilities document, remember, understand, and prepare for the environmental barriers and facilitators they encounter in everyday life—and communicate those real-world experiences clearly with rehabilitation professionals.

---

## Core Idea

Even when a person completes an activity in the community, that success does not automatically mean the environment is independently accessible or that the same support will be available next time. AccessDiary preserves what happened, what helped, and how dependable that support is across visits:

**Experience → Documentation → Reflection → Preparation → Revisit → Reassessment**

---

## Key Features (V1.0)

- **Dual-Mode Capture:** Low-friction **Quick Moment** logging or connected **Multi-Stage Journey** recording (`Parking → Approach Pathway → Entrance → Interior → Activity Area → Rest Area → Exit`), with preset ICF-informed environmental barriers/facilitators and supporting photos.
- **Support Dependency & Uncertainty:** Distinguishes `Predictable` fixed features or personal equipment from `Variable` shared features (like benches) and `Uncertain` human assistance (like a security guard or passerby).
- **Before You Go:** Leads with the most dependable journey already recorded at a place, stop by stop, and explains why it was chosen. It then lists reminders and past observations, and makes clear that current conditions are unverified.
- **Journey Replay:** Step-by-step replay of multi-stage visits with stage pills, Previous/Next controls, photo descriptions, and Reduced Motion support.
- **Context-Preserving Visit Comparison:** Contrasts repeated visits to the same place while preserving mobility equipment, energy context, and surrounding notes—without making unsupported medical claims.
- **Functional Goals & Explainable Patterns:** Personal participation goals linked to places and transparent count-backed insights (including Swift Charts frequency breakdowns).
- **Offline Rehabilitation Summary Export:** User-controlled on-device PDF and text summaries (`PDFKit` / `UIGraphicsPDFRenderer`) ready to share with physiotherapists, occupational therapists, or caregivers.
- **Bundled 3-Minute Sample Story:** Pre-seeded sample places (`City General Outpatient Clinic` and `Westfield Civic Centre`) clearly marked with **Sample** badges and removable without affecting personal records.

---

## Project Guide

- [AGENTS.md](AGENTS.md): how the project works, rules for changes, and the current plan. Start here if you are an AI assistant or new to the code.
- [CHANGELOG.md](CHANGELOG.md): what changed, why, and what was tested.

---

## Project Structure

- `Packages/AccessDiaryCore/` — Portable Swift 6 + SwiftData models, deterministic domain engines (`RouteEngine`, `PreparationEngine`, `VisitComparisonEngine`, `InsightsEngine`, `ConsultationSummaryFormatter`, `SampleDataSeeder`), and Swift Testing unit tests.
- `AccessDiary/` — Native iOS SwiftUI application, accessible design system, PDF exporter, image downsampling, and feature views.
- `AccessDiaryTests/` — iOS test target.
- `project.yml` — XcodeGen specification for `AccessDiary.xcodeproj`.

---

## Running & Testing

1. Open `AccessDiary.xcodeproj` in Xcode (iOS 18.0+ deployment target).
2. Select your signing team under **Signing & Capabilities** to run on an iPhone, or run in an iOS Simulator.
3. Run core domain unit tests from Terminal:
   ```zsh
   cd Packages/AccessDiaryCore && swift test
   ```
