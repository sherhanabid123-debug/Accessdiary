# Changelog

Newest first. Each entry says what changed, why, and what was checked.

## 24 December 2026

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
