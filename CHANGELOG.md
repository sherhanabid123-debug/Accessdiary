# Changelog

Newest first. Each entry says what changed, why, and what was checked.

## 25 December 2026

### Largest text, Increase Contrast and Reduce Motion

Earlier checks at "very large text" used AX3, two steps below the largest size. At the largest, AX5, three screens were wider than the iPhone and lost words at both edges.

**Fixed**

- **Cut-off screens:** page 2 of the guided story, Everything Recorded, and Charts and Details. A badge that could not wrap pushed them too wide. Badges now wrap at very large text.
- **Shortened choices:** "Oth...ace" now reads "Other Place". At very large text, choices in the forms open as their own page, as they already did for What Helped.
- **Increase Contrast:** our red, green, orange, blue-grey and grey now have stronger versions, at 7:1 or more. Main buttons are a deeper blue in dark mode, where white on pale blue was hard to read.
- **Starting values** in the recording form are set only once. Returning from a full-page choice would otherwise have switched Whole Visit back to One Moment and removed stages. This was found and fixed before release.

**Why:** the people this app is for are the most likely to use these settings.

**The check is stricter:** it uses AX5, fails if anything is wider than the screen, and covers New Place and Whole Visit. It was run on the old version first and caught exactly the three broken screens.

**Saved data:** no change. At normal settings the app looks the same.

**Files:** `AccessTheme`, the badges, `RecordExperienceSheet`, `FactorPickerSheet`, `PlacesTabView`, `PlaceDetailView`, `GoalsPatternsTabView`, the screens with a main button, and `AccessibilityAuditTests`

**Checked:** 51 tests, and the accessibility check at normal size and at AX5. Screenshots at AX5 with Increase Contrast. With Reduce Motion on, story pages change in one frame instead of fading over about ten. **Not checked:** a real iPhone, or VoiceOver.

## 24 December 2026

### Finishing pass: summary, editing and Erase All

Parts of the app that had never been checked were tried from start to finish on a throwaway simulator.

**Fixed**

- **Unknown help:** the shared summary wrote "Predictable" when nobody had said how dependable a helper was. It now says "Not Recorded".
- **PDF:** headings are blue like the app and stay with the text below them, very long notes are no longer cut off, pages are numbered, the page is A4 outside the US, and the file name uses the date.
- **Preview as Text** is plain text, without `##` and `**`.
- **Unanswered energy** is left out, and a place without visits says so.
- **Erase All** also clears the equipment typed in Settings, as "All data erased" promises.
- **Goals** no longer says "0 recorded visits, 0 moments" when empty.

**Added:** Edit Place and Edit Goal, in the same ••• menu as visits. Before, a typo meant deleting the record. Samples can't be edited. Delete Goal moved into that menu.

**Why:** a therapist may rely on the summary, so a guess must never look like an answer.

**Saved data:** no model change.

**Files:** `ConsultationSummaryFormatter`, `ConsultationPDFExporter`, `ShareTabView`, `SettingsView`, `GoalsPatternsTabView`, `PlacesTabView`, `PlaceDetailView` and both test files

**Checked:** 51 tests, 2 of them new. In the simulator: recording, adding and editing a place and a goal, changing a goal's status, deleting it, the finished PDF, the share sheet, Erase All and reopening, iPhone sideways, and the main screens on an iPad mini. **Not checked:** a real iPhone, the camera, VoiceOver, Reduce Motion.

### Step 6, part 1: accessibility check and fixes

Apple's accessibility audit now runs on 26 screen views, in normal text and in dark mode with very large text. The pictures it takes were also looked at one by one.

**Fixed**

- **Tap areas:** Remove in the form, Open All and All Places only reacted on the icon or words. They are now at least 44 points high.
- **Remove Photo** has its own button area, so a tap elsewhere in that row can't remove the photo.
- **Contrast:** in light mode, orange, green and red are slightly darker, so small text on their soft backgrounds reaches 4.5:1. Orange was 4.0:1 or less.
- **Text fields** keep a spoken name after they are filled in, and show the whole question at very large text (`PromptField`).
- **The chart** shows a symbol beside each bar, not only a colour. At very large text it becomes a list.
- **Very large text:** the visit title, the Next button and the choices for what helped are no longer squeezed or cut off.
- **Erase All** also deletes PDFs left in temporary storage.

**Why:** the app is for people with disabilities, so these problems matter more here than in most apps.

**Offline:** the code contains no network calls, web addresses or outside packages. Airplane Mode on an iPhone is still to be tried.

**Saved data:** no model change.

**Files:** new `DesignSystem/PromptField.swift`, `AccessDiaryUITests/AccessibilityAuditTests.swift`, `TESTING.md` and the `AccessibilityAudit` scheme; changes in `AccessTheme`, `FactorChipView`, `ConsultationPDFExporter`, the form, visit, journal, places, goals and settings screens, and `AccessDiaryAppTests.swift`

**Checked:** 49 tests, 2 of them new, and the audit at both text sizes. One audit warning, "Potentially inaccessible text", appeared on the recording form in 1 of 6 runs without naming anything, so it is printed instead of failing the test; listen to that form with VoiceOver. **Not checked:** listening with VoiceOver, a real iPhone, Airplane Mode, the camera, tapping Remove Photo or Erase All by hand, other people using the app. System blue text is about 3.5:1 on white; it is Apple's own colour and gets darker with Increase Contrast.

### Step 5, part 1: the guided story

- **See How It Works** replaces the written Quick Tour. In six short pages it follows two sample clinic visits: getting in with a guard's help, the warning before going back, the ramp, what changed, the new advice, and then the person's turn.
- It opens by itself once, only if there are no personal visits. After that it is in the Journal (while samples are there) and always in Settings. It has no timer and can be skipped.
- The last page leads to Record a Visit, the Share tab, or the app itself.

**Fixed:** with very large text, the "May Not Be There" label made the Before You Go route wider than the screen. Stages now use the full width at those sizes.

**Why:** a judge has about three minutes, and the written tour left them to find the main idea themselves.

**How it stays honest:** the pages use the app's real views and `RouteEngine`, first with one visit and then with both, so the advice really changes. The story has its own temporary copy of the samples and never touches saved records.

**Saved data:** no model change. One new preference, `ad.hasSeenStory`.

**Files:** new `Features/Story/GuidedStory.swift` and `GuidedStoryView.swift`; removed `QuickTourView.swift`; `JournalTabView.swift`, `SettingsView.swift`, `AppPreferences.swift`, `RecommendedRouteView.swift`, `VisitComparisonView.swift`, `AccessDiaryAppTests.swift`

**Checked:** 47 tests, 1 of them new. In the simulator: opening by itself once, all six pages in light mode and in dark mode with very large text, going back, skipping, recording and sharing from the last page, and opening it from Settings with the samples removed. **Not checked:** a real iPhone, listening with VoiceOver, Reduce Motion, how long it takes someone new.

### Choose several difficulties or helpers at once

- **Add What Was Difficult** and **Add What Helped** now let you tick everything that applies and add it all together. Your own description is added with the ticked items.
- Each ticked helper shows its own "Will it be there next time?" answer, which can be changed there.
- Items already added show as ticked, so nothing is added twice. Unticking one removes it.
- **Edit** on an added item corrects it or adds a note.
- Notes ("More about it") now appear in the form and in the saved visit. They were saved before, but never shown there.
- The keyboard closes when the form is scrolled or a list is opened. It used to come back and cover what was just added.

**Why:** the owner found that only one item could be chosen each time, so recording three meant opening the list three times.

**Saved data:** no model change. Editing an item updates its existing record. An older helper with no answer shows "Not Recorded", not "Usually There".

**Files:** `FactorPickerSheet.swift`, `RecordExperienceSheet.swift`, `FactorChipView.swift`, `JourneyPathView.swift`, `AccessDiaryAppTests.swift`

**Checked:** 46 tests, 2 of them new. In the simulator: adding two helpers, then three difficulties including a described one; adding a note; saving; removing one by editing the visit; Before You Go; and the helper list in dark mode with very large text. **Not checked:** a real iPhone, listening with VoiceOver, an older helper with no answer on screen.

### Step 4: camera, deleting a place, and an honest recording form

- **Take Photo** opens the iPhone camera from the form. The photo is saved only in the visit, not in the photo library. If camera access is off, the app says how to turn it on.
- **Delete Place** is in the ••• menu on a place. It first says how many visits go with it. Linked goals are kept.
- **How Did It Go?** starts unanswered. If skipped, the visit says "Outcome Not Recorded". The full answer shows at very large text sizes.
- **Stages with no description** now give a warning before saving. They used to be dropped silently, with their photos and notes.
- An unrecorded outcome never counts as completed. In Before You Go, those journeys rank below ones with every outcome recorded. In Compare Visits, they give "not enough recorded".

**Fixed:**

- The photo library button did nothing when tapped, so photos could not be added.
- Tall photos were stretched in the PDF.
- A page left open in another tab kept showing a visit, place or goal after it was deleted.

**Why:** the form could save an answer the person never gave, and could lose what they had entered.

**Saved data:** no model change. `notRecorded` is a new value in the existing outcome text, and older records are unchanged. Outcome text the app doesn't recognise now reads as not recorded.

**Files:** new `CameraPicker.swift` and `DeletedRecord.swift`; `RecordExperienceSheet.swift`, `PlaceDetailView.swift`, `DomainEnums.swift`, `Encounter.swift`, `RouteEngine.swift`, `VisitComparisonEngine.swift`, `PreparationEngine.swift`, `ConsultationPDFExporter.swift`, `project.yml`, and the screens that show outcomes

**Checked:** 44 tests. In the simulator: adding a library photo, the blank stage warning, saving, deleting a place while its visit was open in another tab, and the form in dark mode with very large text. **Not checked:** taking a real photo or the camera permission messages (the simulator has no camera picture), a finished PDF, listening with VoiceOver.

### Add What Was Difficult and Add What Helped look different

- In the recording form, the first row now has a red warning triangle and the second a green thumbs-up. These are the same icons used in saved visits and Before You Go.

**Why:** the owner found that the rows looked identical and could only be told apart by reading them.

**Files:** `RecordExperienceSheet.swift`

**Checked:** 35 tests. In the simulator: light mode, dark mode with very large text, and that each row opens its own list. **Not checked:** a real iPhone, listening with VoiceOver.

### Simpler, more familiar interface

The app now uses the standard iPhone layout: lists whose rows open a page. No feature was removed. Some moved:

| Feature | Where it is now |
| --- | --- |
| Usual equipment, recording mode, vibration, samples, erase | Settings (gear in the Journal) |
| Sample walkthrough | Take a Quick Tour, in the Journal |
| Place filters | Filter menu at the top of Places |
| More Details and older observations at a place | Everything Recorded Here |
| Other visits at a place | Visits, on the same page, each with its support note |
| Goal status, plan, reason and delete | Tap the goal |
| Pattern charts | Charts and Details, in Goals |
| Photo, notes, reminder and kind of activity | Photo, Notes & Reminder (Optional) in the form |
| Moving or removing a stage | ••• on the stage |

- Tabs are Journal, Places, Goals and Share. Share only makes summaries.
- "Quick Moment" and "Multi-Stage Journey" are now "One Moment" and "Whole Visit". Labels throughout use everyday words. Saved values are unchanged.
- Text sizes are unchanged.

**Fixed:**

- Add What Helped could open the list of difficulties.
- Add Next Stage could suggest parking after the entrance.

**Why:** screens mixed several jobs, showed every option at once and used specialist terms.

**Files:** every screen in `Features/` except Compare Visits and the stage path; new `SettingsView.swift` and `QuickTourView.swift`; `RehabPrivacyTabView.swift` became `ShareTabView.swift`; `DomainEnums.swift` and `InsightsEngine.swift` (wording only)

**Checked:** 35 tests (1 new). In the simulator: all four tabs, Settings, the tour, filtering, a goal page, charts, creating a PDF, removing and re-adding samples, and the empty Journal and Goals; and recording, reordering, editing and deleting a two-stage visit. Journal, Places, Goals and the top of the form were also checked in dark mode with very large text. **Not checked:** adding a photo, saving a visit at a new place, changing or deleting a goal, Erase All, opening the PDF, listening with VoiceOver, Reduce Motion, a real iPhone.

### Step 3c: Compare Visits stage by stage

- The two visits sit side by side, and each stage says how its support differed: more dependable, less dependable, similar, only recorded once, or not completed.
- A short "What Changed" summary comes first, with a reminder that differences aren't about physical capacity alone.
- It opens on two visits worth comparing: personal before sample, and full journeys before single moments.
- Each visit is marked if it is a sample. The visit chooser appears only when there are more than two visits.

**Fixed:**

- When a stage was recorded twice in one visit, only the first outcome was shown, which could hide a failed attempt.
- Two single moments were compared even when they were about different activities.
- Blank equipment or energy was treated as a difference. Blank now means unknown.

**Why:** the old screen listed changes in outcome labels, without saying whether the support was any more dependable.

**Files:** `VisitComparisonEngine.swift`, `RouteEngine.swift`, `VisitComparisonView.swift`

**Checked:** 34 tests (5 new, 1 updated). In the simulator: the sample clinic visits, light and dark mode, very large text, the text VoiceOver would speak, and choosing a third visit. **Not checked:** listening with VoiceOver, Reduce Motion, a real iPhone. Less dependable, not completed, repeated stages and matching single moments are covered by tests only.

### Step 3b: Journey Replay as a path

- A visit is now one vertical path. The current stage opens in place, and the others stay visible with their outcome, barriers and any weak point.
- Next and Previous stay above the tab bar, and Next names the stage it leads to. Any stage can be tapped, and Open All shows everything.
- With very large text, the marker moves above the text so the details get the full width.
- If someone helped but wasn't named, Replay and Before You Go now say so. Before, a stage with another helper recorded, such as a ramp, showed only that helper.
- Fixed a mistake from the interface polish: some visits in the Journal were visible but missing for VoiceOver.

**Why:** stages were in a sideways strip and shown one at a time, so the journey couldn't be seen as a whole.

**Files:** `JourneyPathView.swift` (new), `JourneyReplayView.swift`, `RouteEngine.swift`, `RecommendedRouteView.swift`, `JournalTabView.swift`

**Checked:** 29 tests (2 new). In the simulator: all three sample journeys, light and dark mode, very large text, the text VoiceOver would speak, and creating, opening and deleting a personal single moment. **Not checked:** listening with VoiceOver, Reduce Motion, a real iPhone, photos in a stage, a stage that couldn't be completed, or a personal multi-stage visit.

### Temporary app icon

- Added the owner's logo as the app icon while the app is being developed. It was only resized, to 1024 x 1024. To replace it, swap `AppIcon.png` in `AppIcon.appiconset`.

**Checked:** 27 tests, and the icon on the simulator's Home Screen in light mode. **Not checked:** dark and tinted Home Screens, or a real iPhone.

### Interface polish

- One shared set of spacing, corner, type, colour and motion rules now covers every screen. They are listed in [AGENTS.md](AGENTS.md).
- Small text is larger, and supporting text is darker.
- Tappable cards respond to touch, and Before You Go cards in the Journal zoom into their place. Both respect Reduce Motion.
- Journal: the sample notice is one line, so more of the user's own content fits on the first screen.
- Places: the filters no longer flatten the top of the list, and fade at the edge.
- Before You Go: "Sample" is no longer repeated on every line when all of a place's records are samples. It still appears on each line when sample and personal records are mixed.
- Goals: removed the second "New Goal" button. The + at the top does the same job.
- Rehab & Privacy: places, options and actions are separate, with a clear Create PDF button.
- Compare Visits: the visit menus and summary boxes line up.
- Fixed titles being cut off beside a badge, and icons overlapping very large text.

**Why:** similar elements used many slightly different sizes and gaps, and small grey text was hard to read.

**Checked:** 27 tests. In the simulator: all four tabs, the record form, a place, Journey Replay, Compare Visits and creating a PDF; Journal, Compare Visits and Journey Replay in dark mode; the four tabs and the top of the record form with very large text. **Not checked:** VoiceOver, Reduce Motion, a real iPhone, or how smooth the animations feel.

### Step 3a: Before You Go leads with a route

- A place now opens with the most dependable recorded journey, stop by stop, with the reason it was chosen.
- Each stop shows what helped, what to watch out for, and whether support may be missing next time.
- If even the best visit relied on uncertain help, a warning says so at the top.
- Other visits are listed below with the reason they may be harder to repeat.
- The earlier summary moved into More Details. Places with no full journey still show it directly.
- Fixed VoiceOver reading every item inside More Details as "More details".

**Why:** the summary listed everything ever noted and left the user to work out what to do.

**Files:** `RecommendedRouteView.swift` (new), `PlaceDetailView.swift`

**Checked:** both sample places in the simulator, in light mode, and one in dark mode with very large text. **Not checked:** VoiceOver, a real iPhone, a personal multi-stage visit, or a place where no journey was completed.

### Launch screen

- Replaced the blank white launch screen with a matching light and dark one.
- Storage starts opening during app start rather than after the first frame.

**Why:** the launch screen was never configured, so iOS showed plain white. Total launch time is about the same, because most of it is iOS starting the app.

### Step 2: route logic

- Added `RouteEngine`, which ranks recorded journeys by how dependable their support was. The rules are in [AGENTS.md](AGENTS.md).

**Why:** a visit that worked because someone happened to help isn't a dependable plan.

**Checked:** 11 unit tests.

### Step 1: trustworthy records and exports

- PDFs are readable when exported in dark mode.
- Sample records are labelled in exports, and left out by default once a personal visit exists.
- Only goals for the chosen places are exported.
- An outdated PDF can't be shared after options change.
- Personal visits can be edited or deleted.
- Sample visit dates match their notes.

**Checked:** unit tests, plus creating, editing, exporting and deleting a visit in the simulator. **Not checked:** editing photos or multi-stage visits on screen.

## 23 December 2026

- Prototype 01.5: refined interface, Apple-native theme, background startup.
- Fixed personal visits being lost when sample data was cleared.
- New records default to the latest personal place or a new one.
- Sample data is added only on first launch.
- Resized photos stay within 1600 pixels.
- Save errors are shown instead of being ignored.
- Added startup timing and refined Before You Go.

## 7 December 2026

- First working version.
