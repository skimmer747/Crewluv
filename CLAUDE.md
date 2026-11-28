# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository. **All code must read as if written by a senior Apple engineer — idiomatic Swift, precise API usage, and uncompromising adherence to Apple's Human Interface Guidelines and platform conventions.**

## Code Quality Standards — Non-Negotiable

### Swift Language Rules
- Write **modern, idiomatic Swift**. Use the latest Swift language features available for our deployment target (iOS 17.0+).
- Prefer `let` over `var`. Default to immutability. Every `var` must justify its existence.
- Use **value types** (`struct`, `enum`) over reference types (`class`) unless you need identity, inheritance, or reference semantics.
- Use Swift's type system aggressively: `enum` with associated values over stringly-typed data, `Result` types, strong typedefs via wrapper structs when disambiguation matters.
- Use **guard** for early exits. Never nest deeply — flat code reads better.
- Prefer `if let` / `guard let` shorthand (Swift 5.7+). Never force-unwrap (`!`) unless the invariant is provable and documented.
- Use trailing closure syntax. Use implicit `return` for single-expression closures and computed properties.
- Prefer `[weak self]` with `guard let self` in closures that capture `self` on reference types.
- Use **Access Control** intentionally: `private` by default, `internal` only when needed across files in the module, never `public`/`open` unless building a framework API.
- Follow **Swift API Design Guidelines** exactly: clarity at the point of use, fluent English phrasing, no abbreviations, argument labels that read as grammar (e.g., `insert(_:at:)`, `distance(from:to:)`).
- Name booleans as assertions: `isLoading`, `hasAccepted`, `shouldRefresh` — never `loading`, `accepted`, `refresh`.
- Use `// MARK: -` to organize file sections. Group lifecycle, public API, private helpers, and protocol conformances.

### SwiftUI Rules
- Build views as **small, composable, single-responsibility** structs. Extract subviews aggressively — no view body should exceed ~30 lines.
- Use `@State` for local/transient state, `@Binding` for parent-owned state, `@Environment` for dependency injection, `@Observable` (iOS 17+) for shared mutable models.
- Never put business logic in views. Views describe **what**, not **how**. All logic belongs in models, services, or dedicated view models.
- Use `.task {}` for async work on view appearance. Prefer structured concurrency (`async/await`, `TaskGroup`) over callbacks or Combine.
- Prefer Apple's built-in components (`List`, `NavigationStack`, `Sheet`, `Alert`) over custom reimplementations. Match system behavior before customizing.
- Use **SF Symbols** for iconography. Use system semantic colors (`Color.primary`, `.secondary`, `.accentColor`) and dynamic type (never hardcoded font sizes) unless design requires it.
- Support **Dark Mode**, **Dynamic Type**, and **accessibility** out of the box. Use `.accessibilityLabel()`, `.accessibilityHint()`, and `.accessibilityValue()` on all interactive elements.
- Animations should use **spring-based** timing (`.spring()`, `.snappy`, `.bouncy`) or `.default` — never arbitrary durations unless matching a specific motion spec. Keep animations subtle and purposeful.

### Apple Human Interface Guidelines
- Follow the [Apple HIG](https://developer.apple.com/design/human-interface-guidelines/) at all times.
- Respect **safe areas**, **layout margins**, and system spacing. Never hardcode padding/margin values when system defaults exist.
- Use **standard navigation patterns**: `NavigationStack` for hierarchical content, `TabView` for top-level sections, modal sheets for focused tasks.
- Confirmation dialogs for destructive actions. Swipe-to-delete should use `.destructive` role.
- Error states must be user-friendly — no raw error messages, technical jargon, or stack traces shown to users. Provide recovery actions.
- Empty states should be helpful, not blank. Tell the user what to do next.
- Loading states must be present and use appropriate indicators (skeleton views, `ProgressView`).

### Concurrency & Performance
- Use **Swift Concurrency** (`async`/`await`, `actor`, `@Sendable`) exclusively. No completion handlers in new code. No Combine unless interfacing with APIs that require it.
- Mark classes that manage mutable shared state as `actor` or use `@MainActor` appropriately.
- All UI updates on `@MainActor`. Never dispatch to main queue manually — use `@MainActor` annotation instead.
- Avoid blocking the main thread. Long operations (network, disk, parsing) must be async.
- Use `Task` with proper cancellation handling. Check `Task.isCancelled` in loops.

### Error Handling
- Use typed `throws` when the error set is known. Use `do`/`catch` with pattern matching on specific errors before catching generically.
- Log errors with context via `DebugLog`. Never silently swallow errors — at minimum log them.
- CloudKit errors should be handled with specific `CKError.Code` matching (`.networkFailure`, `.zoneBusy`, `.userDeletedZone`, etc.).
- Present user-facing errors with clear language and actionable next steps.

### Code Structure
- One primary type per file. The file name matches the type name.
- Extensions for protocol conformances go in the same file unless the conformance is substantial.
- Keep files under ~300 lines. If a file grows beyond that, decompose it.
- Group related functionality in `// MARK: -` sections within files.

## Project Overview

CrewLuve is a SwiftUI iOS app (iOS 17.0+) that allows pilots' partners and family members to track their real-time status via CloudKit sharing. The app receives read-only status updates from the Duty pilot scheduling app through a dedicated CloudKit zone.

## Development Commands

### Build and Run
```bash
# Open project in Xcode
open Crewluv.xcodeproj

# Build from command line
xcodebuild -project Crewluv.xcodeproj -scheme Crewluv -destination 'platform=iOS Simulator,name=iPhone 15' build

# Run tests
xcodebuild test -project Crewluv.xcodeproj -scheme Crewluv -destination 'platform=iOS Simulator,name=iPhone 15'
```

### Code Organization
Use Xcode for all development tasks. The project follows iOS development conventions with clean separation of concerns.

## Architecture

### Core Design Pattern
- **Service Layer Pattern**: Business logic separated into dedicated service classes
- **CloudKit Sharing**: Uses `PartnerBeaconZone` for one-way data sync from Duty app
- **Feature-Based Structure**: Views organized by feature area (Welcome, Status) rather than by type

### Key Components

#### CloudKit Integration (`Services/CloudKitShareManager.swift`)
- Handles CloudKit share acceptance from URL links
- Manages zone owner persistence in UserDefaults
- Container ID: `iCloud.com.toddanderson.duty`
- Zone: `PartnerBeaconZone`

#### Status Management (`Services/PilotStatusSource.swift`)
- The one place that reads the pilot's status, whoever asks: the screen, a push or the background refresh
- Reads Crewlu Cloud's partner door once this device is connected there (`Services/PartnerCloud/`), and the shared CloudKit zone otherwise
- Hands each new status to the alerts (`StatusChangeNotifier`) once
- `PartnerStatusReceiver` is the screen's model: it shows how every read went, and hands on the legs with the real plane's times where Crewlu Cloud has seen a flight (`LiveLegs`)
- When the pilot gets home (`TripStateResolver+HomeArrival.swift`) goes trip by trip, as the website's `arrivalTarget` does: the trip's own last arrival home, else its ride home before the next trip, else the next trip's while the pilot stays away. Never by gaps between legs: a commuter home for a few hours between trips is home. The "Back Home In" card and the alerts read it, and Crewlu Cloud's partner-push copies it (`homeArrival`), held together by the shared alert cases
- Refreshes on coming to the front, on pull-to-refresh and the refresh button, on silent pushes, in the background refresh, and every 60 seconds while in front on Crewlu Cloud

#### Alerts (`Services/StatusChangeNotifier.swift`, `CrewluveAlerts/`)
- `StatusChangeNotifier` compares each new status with the last one and keeps its snapshot. It names each alert by its kind, in `AlertWording`'s words, with the same rules as Crewlu Cloud's partner-push: the shared cases in `CrewluvTests/Fixtures/PartnerSummary/alert-cases.json` hold both to them
- On iCloud the app posts its own alerts. On Crewlu Cloud they come as alert pushes once Crewlu Cloud has accepted this device's push registration (`AlertPushes`). Until then, and for a read a hidden push asked for, the app posts its own
- An alert push carries only its kind. The helper target, `CrewluveAlerts` (a notification service extension), reads the status with this device's key and writes the kind's words, or a plain line (`AlertPushWriter`). It builds 16 of the app's files through Target Membership, reads the key from Crewluve's own Keychain group, and only reads
- The helper's 16 files must stay safe in an app extension and compile with only each other: a file one of them comes to need joins the helper too (tick `CrewluveAlerts` in its Target Membership)
- The app keeps its Keychain items in its own app ID's group, the helper's one group. Don't give the app a `keychain-access-groups` entitlement unless that group stays first, or new items land where the helper can't read them
- The helper names that group `$(TeamIdentifierPrefix)com.ToddAnderson.Crewluv` (`CrewluveAlerts/CrewluveAlerts.entitlements`): Crewluve's app ID prefix is the team id. With `$(AppIdentifierPrefix)` it missed the app's items, since Xcode signs the helper with the team's wildcard app ID whenever its entitlements allow, and that one has another prefix. Edit the file, not Xcode's Keychain Sharing list, which writes `$(AppIdentifierPrefix)`

#### Connecting (`App/LinkRouter.swift`, `Services/PartnerJoiner.swift`)
- `LinkRouter` takes every link the app is given, and the welcome screen's paste box: Crewluve's own `https://crewluve.crewlu.net/join#t=…` and `#c=…` links (`PartnerLink`) go to the joiner, and iCloud share links to `CloudKitShareManager`
- `PartnerJoiner` joins Crewlu Cloud with an invite link or a 6-character code from another device, asking first when the link is from another pilot
- `CrewluCloudDevice` (`Services/PartnerCloud/`) is this device on Crewlu Cloud: its key, joining with a pending key, switching, Disconnect and hand-off codes. Each switch and each forget moves its generation on, so an answer for a key the device has let go of changes nothing
- Logs show Crewluve's links only by host and path: what follows the `#` is a secret

#### Data Model (`Models/SharedPilotStatus.swift`)
- Privacy-conscious: excludes crew names, hotel details, pay info
- CloudKit-optimized struct (not SwiftData)
- Includes flight info, location, timers, and trip progress

#### Trip Map (`Services/TripMap/`, `Views/TripMap/`)
- The status screen's map (moving map spec `docs/superpowers/specs/2026-11-13-crewluve-moving-map-design.md`): the whole trip on the ground with a marker for what the pilot is doing where they are, the next trip from home, and the plane in the air. In flight it takes the location card's place; on the ground it sits above it. While the pilot is away it draws the trip under way, by its id, with the drives and jumpseats within 12 hours of its flights, and between trips the flight or drive in motion (`TripMapLegs`, as the website's `tripMapFor`): never legs chained by how close they fall, so a commuter home for a few hours between trips sees one trip
- What the pilot is doing, and the replay's pace (activity markers design `docs/superpowers/specs/2026-11-14-trip-map-activity-markers-and-quick-layovers-design.md`): a bed on a layover, an hourglass at a turn, a briefcase at base and a house at home (`TripActivity`, `TripMapMarkers.Pilot`). Each wait between moving legs is named by the CrewLu ground leg that overlaps it most (`GroundStop`, `TripWait`, `TripMap+Activity`); with none, it's home at the home airport, base at the base airport, and elsewhere 8 hours or more is a layover. A pilot waiting at base for a trip shows at base (base waits and card framing design `docs/superpowers/specs/2026-11-14-trip-map-base-waits-and-card-framing-design.md`). Quick layovers (`@AppStorage` `tripMapQuickLayovers`, on by default) hurries a replay through each wait, a second a day and never under 3 s, with the trip's clock still running through it. The timeline is the app's own bar (`TripTimelineBar`, `TripTimeline`), measured in replay time and colored by what the pilot is doing, and VoiceOver reads it as a slider. The full-screen map's `TimelineView` updates up to 60 times a second while a replay plays, and once a second otherwise
- Built on `MKMapView` (`TripMapView`, a `UIViewRepresentable` run by `TripMapCoordinator`), drawn the way CrewLu's moving map is. The markers are MapKit annotations whose views host the SwiftUI markers in a `UIHostingController` with no safe area (`TripMapAnnotationView`): with one, SwiftUI moved each marker down by the status bar's height on the full-screen map. The night and the route lines are `CAShapeLayer`s in `TripMapShapesView`, kept just under MapKit's annotation container by `TripMapShapesController` and given new outlines on every update. MapKit overlays can't move, only be replaced, and each replacement flashes: don't put anything that changes over time back in an overlay
- North stays up and the map never tilts, so `PlaneHeading` aims the plane from coordinates alone and `MapProjection` (CrewLu's `FlatMapFit`) places everything from three points the map is asked about. The camera is `TripMapCamera`: a pan, pinch or double tap makes it the family's until they recenter. With Follow the plane on (`@AppStorage` `tripMapFollowsPlane`, off at first, the airplane button on the full-screen map, for the card too), a flight's frame is its plane, a tail of 10% of the flight behind it and the way ahead to the destination, never under 300 miles across (`TripMapFollow`), handed to the map as a plain value on each tick: the map's camera controller glides toward it on every display frame, its middle and zoom together, catching up in about a second (`TripMapGlide`), so SwiftUI redraws nothing for it; a pan or pinch stops it until recenter (follow the plane design `docs/superpowers/specs/2026-11-17-follow-the-plane-design.md`). `TripMapClearance` keeps the map's framing and Apple's logo clear of the facts sheet or panel, and of the card's chips, through the map's layout margins alone: MapKit fits `setVisibleMapRect` inside them, so padding the camera for the sheet or panel as well counts it twice. MapKit won't zoom out past its own limit, so a trip much wider than the map can be cut off: after each framing the camera slides the pilot's ground marker into view if it's outside the margins (`TripMapSlide`)
- The logic is `nonisolated` and tested: `TripMap` (which legs, the mode, where the pilot is), `MapLeg+Tracking` (how the flight between its gates is known, and whether it's on the ground at its departure airport), `FlightNow` and `NarrativeFlight` (what the timeline's line and the status sentence say of it), `TripMap+Activity` (what the pilot is doing at any moment), `TripActivity`, `TripMapDrawing` (what to draw at an instant), `TripMapLine` (a route as flat-map points), `TripMapCamera`, `TripMapClearance`, `TripMapSlide` (how far the camera slides to keep the pilot in view), `TripMapMarker`'s placements, `FlightProgress` (the schedule's plane, with taxi allowances), `TripReplayClock` (the pace, Quick layovers, and positions in replay time), `TripTimeline` (the bar's blocks), `TripTimelineTrack`, `TripMapWording`. The maths in `Utils/` (`NightShade`, `PlaneHeading`, `MapFit`, `MapProjection`, `GreatCircle`) came from CrewLu's moving map with its tests
- `CrewluvTests/Fixtures/TripMap/progress-cases.json` holds the schedule's plane to the same answers as the website, `replay-cases.json` the replay's pace with Quick layovers on and off and the waits' lengths, and `activity-cases.json` what the pilot is doing at any moment: change both copies of each together
- The real plane's engine (Stage 3 spec `docs/superpowers/specs/2026-11-14-crewluve-moving-map-stage3-live-design.md`) is in `Services/TripMap/Live/`. `FlightPlan` is the schedule's plan the real plane is measured against, and `flown(along:)` is that plan as the plane flies it: at the plane's own speed for 2 hours of its cruise on from where it was last seen, and the schedule's after that, once ten minutes of its cruise have been seen (best guesses after a long gap design `docs/superpowers/specs/2026-11-17-crewluve-best-guesses-after-a-long-gap-design.md`). The landing estimate, the ghost and the record all fly that one. `FlightPath` is a flight's path, real once the plane has been seen in the air, and `FlightRecord` where it was at any moment. `LiveProgress` is the real plane at one moment: live, estimated or landed, its landing estimate and label, where the ghost flies, and the leg's real times. `LiveFlightSource` asks Crewlu Cloud's `partner_live` once when the screen comes to the front and every 30 seconds while a flight's window is open (`LiveWindow`). The call is `LiveFlightDoor`, apart from `PartnerDoor`, so none of the helper's 16 files needs the live plane's types. A plane on the ground near its departure airport whose trail has climbed 1,000 ft has flown and come back (`LiveFlight.isBack`, air return design `docs/superpowers/specs/2026-11-17-air-return-design.md`): its phase is `returned`, with no ghost and the leg held open as for a plane still at the gate, and it reads "Returned to Rockford" on the bar, in the popup, the facts, under the timeline (`FlightNow`, which also names "On the ground in", "Landed in", "Scheduled to fly to" and "Should be flying to") and in the status sentence. A path and its record are made from the trail's latest try (`LiveFlight.latestTry`), so a second takeoff starts the path afresh
- `CrewluvTests/Fixtures/TripMap/live-cases.json` holds the real plane to the same answers as the website. It's written by `node scripts/live-cases/generate.mjs` from a reference apart from both: change the reference, never the JSON, then copy the JSON to the website
- The real plane on the map (plan `docs/superpowers/plans/2026-11-15-moving-map-stage3b2-app-map.md`, Stage 3 spec §5 to §7). `PartnerStatusReceiver` owns the `LiveFlightSource`, tells it when the screen comes to the front and leaves it, and resolves again at each of its answers. One landing time: before anything reads the legs, `LiveLegs` gives each flight with live data the real plane's times in place of the schedule's, and moves the waits either side to meet them, so the status, the map and every card agree. A leg keeps its delay, and its times are written so the delay moves them to the real ones. Legs that are one flight (the same number, departure airport and scheduled departure) share its one answer, which Crewlu Cloud gives under the first of their ids. Alerts read the status source, so they stay on the schedule. `MapFlight` is a flight's plan, path and record made together, on `MapLeg.flight`. `FlightDrawing` draws a flight from its `LiveProgress`: the real path, solid where the plane was seen and dotted where it wasn't, the real plane (faded while it's an estimate) and the schedule's ghost. A dotted line is written from the plane's side back: the map lays dots from a line's last place, so that place mustn't move. A moment of the replay shows the real plane alone, where its record has it, and the replay's clock keeps its moment through each new answer (`TripReplayClock.carried`). A landing time that's the real plane's estimate reads "about" (`MapLeg.isArrivalEstimated`, and `LiveLegs.estimatedArrival` for the status screen's cards). The Schedule tab's list takes the flights too: `LiveLegs.forTheSchedule` shows a live flight's real times where the real plane has moved them, and `LiveLegs.estimatedArrivals` says which rows read "about"
- The facts (Stage 2 spec `docs/superpowers/specs/2026-11-13-crewluve-moving-map-stage2-facts-design.md`) are in `Services/TripMap/Facts/`. `LegStory` works out each flight's places and closest point to home once, as fractions along its route; `TripFacts` answers the headline, the rows and the recap at any moment from the stories, so replay needs nothing extra. `LegStoryStore`, owned by the status screen, builds the stories off the main actor
- The facts on the real path (plan `docs/superpowers/plans/2026-11-15-moving-map-stage3b3-app-facts.md`, Stage 3 spec §8, best guesses design `docs/superpowers/specs/2026-11-15-crewluve-facts-best-guesses-design.md`). `MapLeg.plane(at:isReplay:)` is where the facts have the plane (`PlanePosition`): the real one wherever the map draws it, by `FlightDrawing`'s rule, which `PlanePositionTests` holds it to. `MapLeg+Course.swift` gives a leg its path and its times, by its record or by the schedule. `MapLeg`'s own `progress(at:)` and `position(at:)` stay the schedule's. `LegStory` is made along the leg's path and read by distance, since a real path grows. Every event is told: one where nobody saw the plane (`MapLeg.isSeen(atDistance:)`) is a best guess (`Milestone.isEstimate`), and its time reads "about". A plane out of sight is read where the map flies it on, in the same plain words, with "Last tracked near …" under it ("tracked", never "seen", so a family doesn't fear the plane is missing). Past 2 hours out of range (`PlanePosition.guessHorizon`), the guess can be hundreds of miles off: what's below names only an ocean, with no city (`Geography.Place.isOcean`), and an event guessed more than 2 hours after the last sighting waits until the plane is tracked again, or the flight is over (`TripFacts.milestones(on:at:)`). `LegStoryStore` makes a real path's story again as the path grows, at most once a minute, and keeps one set of sun events to a flight, which shows until the next is ready: don't key them by the leg's times again, or the sky row blinks at each new landing estimate. The plane's row is `AircraftTypeNames`' name and the registration, with the height and speed only while the plane is seen in the air now. `TripFacts.isReplay` says the moments are a replay's. adsb.lol is credited under the facts (`FactsFooter`) whenever a flight with live data shows
- The list puts each flight's newest event first and sets the flight between its gates apart, "In the air now", or "By the schedule" while it's not tracked live (`TripSoFarList`). The latest event (design `docs/superpowers/specs/2026-11-15-crewluve-latest-event-design.md`, `TripFacts.latestEvent(at:)`) shows large until the next, in the card's top corner and under the full-screen map's pill (`LatestEventBanner`). Beside it the headline leaves events out (`includesEvents: false`); the shared cases read it with them. The key to the real plane and its ghost (which plane design `docs/superpowers/specs/2026-11-16-crewluve-which-plane-design.md`, `PlaneKey`) shares that corner (`TripMapCorner`): beside the banner where the two fit, else just under it, going by the widest "when" the banner can show (`TripMapCornerPlacement`). Neither takes a tap. On the full-screen map a tap on a plane opens its popup (`PlanePopupWords`, `TripMapPopupController`): the real plane, the ghost, or the schedule's own plane, alone while a flight has no real plane, which reads "UPS207 · by the schedule", not tracked live and maybe still at the gate, so a family doesn't take a late flight's schedule plane for the real one taking off. Only the planes' views are enabled, and a selected one keeps its place in the stack. Every word says how the flight between its gates is known now (live or scheduled design `docs/superpowers/specs/2026-11-25-crewluve-live-or-scheduled-design.md`), by one rule in `MapLeg+Tracking.swift`: `MapLeg.tracking(at:)` (`FlightTracking`: live, a best guess, not tracked live, or waiting for Crewlu Cloud's first answer since the screen came up, `LiveFlightSource.hasAnswered`) and `MapLeg.atDeparture(at:)` (`AtDeparture`: due by the schedule before its takeoff, the real plane at its gate, still there after the plan's takeoff, or back after an air return). The pill and the card's bar say "Live · 12 min ahead" or "Not tracked live", and nothing while waiting; the facts lead with a source row; a flight by the schedule alone reads "Should be flying to" under the timeline, "By the schedule" in the list, and "about" on its events; and a flight on the ground at its departure airport never reads as flying: "Scheduled to take off about 3:14 PM L", "On the ground in Louisville", "Still on the ground in Louisville", now only, in the facts, under the timeline and in the status sentence. The status sentence reads one value, `NarrativeFlight` (`LiveLegs.narrativeFlight`, worked out by `PartnerStatusReceiver`). A real plane down at its arrival airport before the gate (`MapFlight.hasLanded`, `MapLeg.isLandedBeforeGate`) reads "Landed in Anchorage", now only, in the same places: the facts, with "2,788 mi flown" and "Reaches the gate at …" and no sky row, the list's tag "Landed", under the timeline, on the card's bar ("At the gate 8:47 AM", `TripMapWording.barArrival`) and in the status sentence (`NarrativeFlight.landed`) (landed before the gate design `docs/superpowers/specs/2026-11-17-landed-before-gate-design.md`)
- The facts show in `FactsSheet` (iPhone, SwiftUI's sheet with three stops, the small one measured to fit) or `FactsPanel` (iPad and landscape), on the card's chip in flight, and as the recap card for a day after a trip ends, once the pilot is home. Weather on landing (`LandingWeather`, WeatherKit) is fetched only while the full-screen map is open, with Apple's attribution under the rows
- Airports come from `AirportDataProvider`'s own table, whose city names are CrewLu's spellings, else from `Crewluv/Resources/airports.json` (`AirportList`), a copy of the website's `public/data/airports.json` (its `npm run airports`): copy it again whenever the website rebuilds it. The map drops a leg to an airport it can't place, as Sydney's were while the table alone was asked
- `Crewluv/Resources/TripMap/geography.json` is made from Natural Earth by `node scripts/build-geography.mjs`, whose downloaded sources go in the ignored `scripts/natural-earth/`. `comparisons.json` is written by hand. `CrewluvTests/Fixtures/TripMap/facts-cases.json` holds the facts to the website's answers: change both copies together

### App Flow
1. **Onboarding**: User taps the pilot's invite link, or types a code from another of their devices, and `PartnerJoiner` connects to Crewlu Cloud. A pilot on an older CrewLu sends a CloudKit share link instead
2. **Share Processing**: `CloudKitShareManager` handles a CloudKit share's acceptance
3. **Status Sync**: `PilotStatusSource` reads the pilot's status, and `PartnerStatusReceiver` displays it
4. **Refresh**: On coming to the front, pull-to-refresh and the refresh button, silent pushes, the background refresh, and every 60 seconds while in front on Crewlu Cloud

## File Structure

```
Crewluv/
├── App/                      # App lifecycle and URL handling
│   ├── CrewluvApp.swift     # Main entry point
│   └── LinkRouter.swift     # Where each opened or pasted link goes
├── Views/                    # SwiftUI views by feature
│   ├── Welcome/             # Onboarding screens
│   ├── TripMap/             # The trip map card and full-screen map
│   └── Status/              # Status display
├── Models/                   # Data models
│   └── SharedPilotStatus.swift
├── Services/                 # Business logic
│   ├── CloudKitShareManager.swift    # CloudKit share operations
│   ├── PilotStatusSource.swift       # Reads the status, from Crewlu Cloud or iCloud
│   ├── PartnerStatusReceiver.swift   # The status screen's model
│   ├── PartnerJoiner.swift           # Joining with an invite link or a code
│   ├── TripMap/                      # The trip map's model, drawing, clock and words
│   │   ├── Live/                     # The real plane: its plan, path, record and progress, and asking for it
│   │   └── Facts/                    # The facts: geography, stories, sky, totals, words
│   └── PartnerCloud/                 # Crewlu Cloud's partner door, and this device on it
├── Resources/                # airports.json, a copy of the website's airport list
│   └── TripMap/             # geography.json and comparisons.json
└── Utils/                    # Utilities
    └── DebugLog.swift       # DEBUG-only logging
CrewluveAlerts/               # The alert pushes' helper, a notification service extension
└── NotificationService.swift # Writes each alert push's words with the app's AlertPushWriter
```

## CloudKit Configuration

### Container Setup
- Container: `iCloud.com.toddanderson.duty`
- Database: Shared CloudKit database
- Zone: `PartnerBeaconZone` (shared from Duty app)
- Record Type: `SharedPilotStatus`

### Share Workflow
1. Pilot creates share in Duty app
2. Partner receives share URL (iMessage/manual)
3. CrewLuve accepts share and stores zone owner
4. App fetches status from shared zone

## Testing Strategy

- Unit tests in `CrewluvTests/`. The helper target has none of its own: its logic is `AlertPushWriter`, in the app's folder, which `CrewluvTests` tests
- UI tests in `CrewluvUITests/`
- CloudKit sharing can be tested with iOS Simulator
- Debug logging available in DEBUG builds via `DebugLog.swift`
- Test naming: `test_<methodOrBehavior>_<scenario>_<expectedResult>()`
- Prefer `XCTAssertEqual` over `XCTAssertTrue` for better failure messages

## Dependencies

- **iOS 17.0+** required
- **CloudKit** for data sharing
- **SwiftUI** for UI
- **No external package dependencies** — prefer Apple frameworks. Only add a third-party dependency if it solves a problem no Apple API addresses and the maintenance burden is justified.

## Adding New Features

### New View
Create in appropriate feature directory under `Views/[FeatureName]/`. Decompose into small subviews. Ensure Dark Mode and Dynamic Type support from the start.

### New Service
Add to `Services/` directory following existing patterns. Use `actor` for services that manage mutable state. Expose async APIs.

### New Model
Add to `Models/` directory. Use `struct` with `Sendable` conformance. Consider CloudKit compatibility. Validate data at the boundary, trust it internally.

## Privacy and Security

- Only essential flight information is shared
- No crew names, hotel details, or pay information
- One-way sync (CrewLuve is read-only)
- CloudKit handles authentication and sharing permissions
