# AccessDiary: guide for AI assistants and contributors

Read this first. It describes how the project works now, the rules for changing it, and what comes next.
[CHANGELOG.md](CHANGELOG.md) records what changed and why. The code is the final authority if they disagree.

## What the app is

An offline iPhone app where a person with a disability records what blocked or helped them at a place, so they know what to expect when they go back. The main idea:

> It remembers what worked for you, and tells you whether you can count on it again.

It is being built for the Apple Swift Student Challenge 2027.

## Rules for every change

1. **Work on one area at a time.** No unrelated refactors, renames or restyling.
2. **Never lose user data.** Existing records must keep opening. Discuss any SwiftData model change first.
3. **Stay offline.** No accounts, network calls, analytics or third-party packages.
4. **Don't overclaim.** The app describes past visits. It never says a place is safe, accessible or unchanged, and gives no medical conclusions.
5. **Treat missing details as unknown,** never as good news.
6. **Keep sample and personal records distinguishable** everywhere, including exports.
7. **Look Apple-native:** system blue, system type, four tabs. Use the tokens in `AccessTheme`.
8. **Accessibility is part of done:** VoiceOver labels, Dynamic Type up to accessibility sizes, dark mode, Reduce Motion, 44pt targets, and never colour alone.
9. **Test before saying it works,** and say plainly what was not tested.
10. **Log AI help.** The competition requires all AI use to be disclosed. End each work session with a summary the owner can add to their AI-use log.
11. **Leave submission answers to the owner.** Don't draft the competition's written responses.

## Layout

| Path | Contents |
| --- | --- |
| `Packages/AccessDiaryCore/` | Models and decision logic, with no UI. Unit tested. |
| `AccessDiary/App/` | App entry, startup, tabs, preferences |
| `AccessDiary/Features/` | One folder per screen area |
| `AccessDiary/DesignSystem/` | Colours, cards, badges |
| `AccessDiary/Services/` | PDF export, image resizing, haptics |
| `AccessDiaryTests/` | App-level tests |
| `AccessDiaryUITests/` | Accessibility audit of the main screens |
| `TESTING.md` | Checks to do by hand, on an iPhone and with people |
| `project.yml` | XcodeGen source for `AccessDiary.xcodeproj` |

**Data model:** `Place` → `Visit` → `Encounter` (one stage or moment) → `EnvironmentFactor` (barrier or facilitator) and `PhotoEvidence`. `FunctionalGoal` can link to a place.

**Support dependability:** `predictable` (a fixed ramp), `variable` (a chair that may be taken), `uncertain` (a guard who may not be there).

## Decision logic

| Type | Job |
| --- | --- |
| `RouteEngine` | Picks the most dependable recorded journey at a place and says why |
| `PreparationEngine` | Summarises all observations at a place |
| `VisitComparisonEngine` | Compares visits |
| `InsightsEngine` | Counts recurring patterns |
| `ConsultationSummaryFormatter` | Builds the shareable report |
| `SampleDataSeeder` | Adds and removes the bundled sample story |

### How `RouteEngine` decides

A stage is as dependable as the **least** dependable thing that helped. Help from an unrecorded person counts as uncertain.

A journey with a stage that couldn't be completed is never recommended. The others are compared in this order, and the first difference decides:

1. Includes the entrance
2. Fewest stages where the outcome wasn't recorded
3. Fewest stages with uncertain support
4. Fewest stages where what helped wasn't recorded
5. Fewest stages with variable support
6. Most complete record
7. Fewest barriers
8. Most recent

Keep these guarantees:

- A route is always one real visit. Never combine stages from different visits.
- A stage missing from one visit is assumed to be as hard as its worst record on another.
- Personal journeys replace sample ones. They are never ranked together.
- With no multi-stage journey, `selectRoute` returns `nil` and the screen shows the general summary.

**Open question for the owner:** uncertain help currently outweighs any number of barriers. They may decide it should depend on how hard the barriers are, which the app doesn't record yet. Don't change this without asking.

## Interface rules

These keep every screen looking and moving the same way. The values live in `AccessTheme.swift`.

| Part | Rule |
| --- | --- |
| Spacing | Use `Space` (2, 4, 8, 12, 16, 24), not raw numbers. 16 inside cards and at screen edges, 12 between cards, 24 between sections. |
| Corners | `cardCornerRadius` for cards, `innerCornerRadius` for boxes inside them, capsules for buttons and badges |
| Type | SF Pro text styles only. Sections `.title3.bold()`, card titles `.headline`, reading text `.subheadline`, details `.footnote`. `.caption` is for badges only. |
| Supporting text | `AccessTheme.secondaryText`, not `.secondary`, which is too pale at small sizes |
| Motion | `AccessTheme.motion`, skipped when Reduce Motion is on. Tappable cards use `CardButtonStyle`. |
| Badges | Use `badgeWrapping()` and `AccessTheme.badgeShape`. A badge forced onto one line makes the whole page too wide at the largest text. |
| Pickers in forms | Add `roomyPicker()`, so long answers aren't cut short at very large text |
| White text on blue | Use `AccessTheme.primaryFill` behind it, not `primary`, which is pale in dark mode with Increase Contrast |
| Long titles | Add `.fixedSize(horizontal: false, vertical: true)` where a title sits beside a badge, or it can be cut off |
| Icons beside text | `minWidth`, never a fixed `width`, so they don't overlap large text |

### Keep it familiar

The app should feel like Mail, Notes or Settings, so nobody has to learn it.

- **One job per tab:** Journal (record and look back), Places (prepare), Goals (goals and patterns), Share (summaries). Settings opens from the gear in the Journal.
- **Use standard parts:** grouped lists whose rows open a page, + to add, ••• for edit and delete, a menu for filters. Add a custom control only when it clearly helps, as the stage path in a visit does.
- **Show the main thing first.** Put optional fields and extra detail one tap away, with a label that says what is there. Don't remove them.
- **Use everyday words:** "What Helped", not "facilitator"; "May Not Be There", not "uncertain support". Change only display labels. The raw values are saved in people's records.
- **Difficult and helped always look the same:** red warning triangle and green thumbs-up (`FactorKind.symbolName`), in the form, visits and Before You Go. Keep the words in the normal text colour, because red text on iPhone suggests deleting.
- **Reuse** `VisitRow` and `PlaceRow` for visits and places in any list.

## Behaviour that is easy to break

- **Launch:** `Info.plist` sets the launch screen, and `LaunchLoadingView` copies it exactly. Change both together. Keep `INFOPLIST_FILE` in `project.yml`.
- **Editing a visit** updates existing records through `RecordExperienceSheet.apply`. Don't delete and recreate them.
- **Deleting a record:** a page must not read it afterwards. `isDeleted` guards the page that deletes it, and `RecordPage` guards the same record open in another tab. Wrap any new page about one record in `RecordPage`.
- **Recording form starting values** are set once (`hasSetStartingValues`). `onAppear` runs again after a full-page choice and would erase what was entered.
- **`EncounterOutcome.notRecorded`** means the person didn't say. Never count it as completed, and never pre-select another answer.
- **Photo buttons in the form** are plain buttons. A tap gesture added to `PhotosPicker` stopped it opening.
- **`DisclosureGroup` accessibility:** put labels and hints on its label view. On the group itself they replace the text of everything inside.
- **Journey Replay** (titled "Visit" on screen) shows the visit with `JourneyPathStage`, and `EncounterDetailsView` for one stage or a single moment. Weak points come from `RouteEngine.support`, so Replay and Before You Go always agree. `RouteEngine.supportGap` says what a record leaves out; show it rather than hiding it.
- **Compare Visits** uses `RouteEngine.support` too. Independent and fixed-feature support count as equally dependable, so the comparison never scores the person. A missing detail gives "not enough recorded", never better or worse. Single moments are compared only when their activity areas match.
- **Don't use `LazyVStack` for visits.** It left visible cards out of the VoiceOver order. The Journal is now a `List`.
- **What Helped / What Was Difficult** opens with `.sheet(item:)`. With a separate true/false flag it could open the wrong one.
- **Guided story:** `GuidedStory` loads the samples into its own in-memory store. Never point it at the person's records. Its advice comes from `RouteEngine`, so changing the clinic sample or the ranking can change the story; `guidedStoryTellsTheTruth` guards it.
- **Text fields:** use `PromptField`, not `TextField`. A plain one loses its spoken name once filled in and cuts long prompts short.
- **Tap areas:** put `.frame(minHeight: 44)` and `.contentShape(Rectangle())` on the button's label. On the button itself they don't make it easier to tap.
- **Choosing several items:** `FactorSelection` starts with what the stage already has, and the sheet returns the whole list for that kind, not only the new items. Keep each item's `existingID`, or editing would replace saved records. A helper with no saved answer shows "Not Recorded".
- **Add Next Stage** suggests the next stage after the last one (`suggestedStage`), never an earlier one.
- **Summary and PDF:** an unanswered detail is "Not Recorded" or left out, never a default. `exportKeepsUnknownsUnknown` guards it.
- **PDF colours are fixed,** because system label colours turn white in dark mode.
- **A generated PDF is cleared** when any export option changes.
- **Sample dates** are calculated so weekdays match the sample notes.

## Build and test

After adding, moving or removing source files, run `xcodegen generate`. Change build settings in `project.yml`, not only in Xcode.

```zsh
# Core logic, from the project folder
(cd Packages/AccessDiaryCore && swift test)

# App tests: replace the name with an installed simulator
xcodebuild test -project AccessDiary.xcodeproj -scheme AccessDiary -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
# Accessibility audit, about 4 minutes. Run it after changing a screen, on one simulator only.
# Put TEST_RUNNER_AUDIT_LARGE=1 in front for dark mode with the largest text (AX5), and look at the pictures it saves.
xcodebuild test -project AccessDiary.xcodeproj -scheme AccessibilityAudit -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -parallel-testing-enabled NO
```

Don't delete the app from a real iPhone to reset it: that erases the owner's records.

## Status and plan

| Step | Status |
| --- | --- |
| 1. Trustworthy exports, editable visits | Done |
| 2. Route logic | Done |
| 3a. Route-first Before You Go | Done, awaiting the owner's review |
| Interface polish: type, spacing, colour, motion | Done, awaiting the owner's review |
| 3b. Journey Replay as a path, stage by stage | Done, awaiting the owner's review |
| 3c. Compare Visits side by side, stage by stage | Done, awaiting the owner's review |
| Simpler, more familiar interface | Done, awaiting the owner's review |
| 4. Camera, delete a place, unanswered outcomes and blank stage warning | Done, awaiting the owner's review. The camera still needs trying on a real iPhone. |
| Choose several difficulties or helpers at once | Done, awaiting the owner's review |
| 5a. Guided three-minute story | Done, awaiting the owner's review |
| 5b. Final app icon | Postponed by the owner. A temporary icon they supplied is in place. |
| 6a. Accessibility audit and fixes in the simulator | Done, awaiting the owner's review |
| Finishing pass: summary, PDF, editing places and goals, Erase All | Done, awaiting the owner's review |
| Largest text, Increase Contrast and Reduce Motion | Done, awaiting the owner's review |
| "How hard was it?", Quick Add and Reset Samples | Next |
| Clinic drawing in the guided story | After that |
| 6b. VoiceOver, Airplane Mode, camera and PDF on a real iPhone | Next, by the owner, using `TESTING.md` |
| 6c. Feedback from 3 to 5 people | Not started |

**Known issues:** none recorded.

Update this table, the changelog and the open question whenever a step is finished.
