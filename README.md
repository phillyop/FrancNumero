# FrancNumero: French numbers, from 0 to 100 and into real life

A daily French-numbers trainer built as a school exercise book. It is meant to sit
beside Duolingo or any course, and cover the part they rush.

**Widgets:** Home Screen (small, medium, large) and Lock Screen. See **WIDGETS.md**.

**Scènes:** real-life listening practice (phone numbers, prices and the clock). See "Scènes" below.

**Devoir du jour:** one optional quest a day, on top of the daily page. See "Le devoir du jour" below.

**Where it is heading:** see **PLAN.md** (the school year: weekly report card, classes, a class to compete in).

## Open it

1. Unzip, then double-click **`FrancNumero.xcodeproj`**.
2. Pick an **iPhone simulator** (or your phone) and press **Run (⌘R)**.
3. First time on a real iPhone: Xcode → *FrancNumero target → Signing & Capabilities*. Your team is already set.

Open it with the same Xcode you used to create FrancNumero (the project file is in that Xcode's format). The app runs on iOS 17 or later, iPhone only.

**If you'd rather keep your existing project:** quit Xcode, then replace your `FrancNumero/`
source folder with the one in this zip. Delete any template `ContentView.swift` or old
`FrancNumeroApp.swift` first, or you'll get two `@main` entries. The project uses a
synchronized folder, so every file in `FrancNumero/` is included automatically.

**If the build reports errors:** this code was written and checked without an Xcode install
(see "What was and wasn't verified" below). Copy the first red error into a chat with me and it
is usually a one-line fix.

## How a page works

Every question has a number of **tries**, shown on screen ("Two tries", "Last try", "One try"):

| Question | Tries |
|----------|-------|
| Typed or built answers | Always 2 |
| Multiple choice, number new or shaky | 2 |
| Multiple choice, number solid | 1 |
| Guided pages (below) | 2 everywhere |
| Chapter test-out | 1 everywhere |

| You do | What happens |
|--------|--------------|
| Answer right | **+10** points. |
| Miss with a try left | **No penalty.** A hint appears, the wrong choice is struck out, you try again for **+5**. |
| Miss on your last try | The answer is **crossed out in red pen** (a *rature*), the correction is shown, 0 points. |
| A typo or missing accent in a typed answer | A **near miss**: free, and it doesn't use a try. |
| Three ratures | **The page is torn.** Points from that page are lost. You read the correction, then start a **clean page** where those numbers come first. |
| Two torn pages in a day | Pages turn **gentle**: two tries everywhere, hints up front, no tearing, half points. |

The progress bar fills as you finish questions and is full on your last answer, just before the mark.
The score is a school mark out of 20 (two marks for a clean answer, one after a hint), with a teacher's
remark. Today's first page earns full points; extra pages earn half, so replaying can't be farmed.

**Skipping ahead.** Chapters open as you learn. If you already know one, open it on the Tableau and
**test out**: ten questions, one try each, eight right opens the next chapter (one attempt a day).
"Unlock all chapters" appears in Settings only from level CM2.

**Sound and touch.** The pen strikes, circles your mark, the page tears and the stamp lands, each with
a sound and vibration. Both can be switched off in Settings. Sound effects respect the silent switch.

## The exercise types

- **Lire**: see digits, pick the French words.
- **Déchiffrer**: see French words, pick the digits.
- **Écouter**: hear it, pick the digits.
- **Construire**: assemble the French from word tiles (this is where the base-20 logic clicks).
- **Dictée**: hear it, type the digits on an in-app keypad.
- **Écrire**: see digits, type the French words.
- **Transcrire**: hear it, type the French words.

New numbers always get a **teaching card** first. It shows the anatomy (*soixante-dix-sept = 60 + 17*) and the rule.
Typed-in-words exercises (at most two a page, only for numbers you already know) are preceded once by a
**spelling rules card**. Wrong answers are the confusions real learners make: 16/60, 17/71, 77/97, 77/67.

## Scènes: numbers in real life

A fourth tab, **Scènes**, practises numbers the way French people actually say them: inside a sentence, at speed.
Every item is audio first. The words stay hidden until you answer.

| Scene | What you hear | What you write |
|-------|---------------|----------------|
| **Au téléphone** | A number read in pairs: *zéro six, douze, trente-quatre, cinquante-six, soixante-dix-huit* | Five pair boxes |
| **À la caisse** | A price: *douze euros cinquante*, *deux euros cinq*, *mille deux cents euros* | A till display: euros, a comma, two digits of centimes (no comma means whole euros) |
| **L'heure** | A time on the 24-hour clock: *quinze heures trente-cinq*, *une heure vingt et une*, *zéro heure quinze* | An hour box, an h, and a minute box (08 h 00 for *huit heures*) |

- **Three speeds:** Lent, Normal, Rapide. Scoring 15 out of 20 on one opens the next.
- **Pardon ?** says the sentence again slowly, a piece at a time with real pauses (and slower still the second time). There are two per item and each costs a mark. **Show me the words** caps that item at 1 mark.
- **Read along at Lent:** at the Lent speed the French stays on screen while you listen, so a complete beginner can follow. It costs no marks but counts as a helped answer for your mastery. Switch it off on the card to test your ear; Normal and Rapide always hide the words.
- **Scoring:** a clean first-listen answer is 4 marks; partial credit counts (four pairs of five is 3 marks, right euros with wrong centimes is 2). Five items make a mark out of 20.
- **A round counts as a page:** points, your run and the day's log. Pairs and prices from 10 to 99 feed your number mastery, and generated numbers are weighted toward the ones you know least.
- **Gating:** scenes use only numbers you have unlocked. They open once 11 to 19 is unlocked. Rents and train fares (hundreds) wait until all of 0 to 100 is unlocked, then one appears in every round of prices.
- **Not built yet:** dates, famous years, and "Mes vrais chiffres" (your own phone number and birthday).

Where to tune it: `SceneTier.Tuning` (the three speeds, and the speed and pauses of the two Pardons), `PhoneScene.frames`, `PriceScene.frames` and `TimeScene.frames` (the sentences), `PriceScene.centsPool` (which centimes appear), `SceneTier.passMark`.
The French spelling of any number up to 10^18 is `Scenes/LargeNumber.swift`.

## Le devoir du jour

An optional daily quest, shown as a card on **Today**, on top of the daily page. It never touches your run.
Finishing it pays **+30 bons points**, once a day, and earns a stamp in the **Cahier** ("Devoirs du jour").

- **Eight kinds:** a page with no ratures; a page marked 16 or more; two pages; get your three shakiest numbers right
  first try; write ten numbers you hear; finish a scene round; reach 15/20 in a scene round; finish a scene round without
  a Pardon.
- **The pick** depends only on the date and on what is open to you. It never repeats yesterday's kind, and quests that
  need the Scènes tab or a French voice only appear when those are available.
- **Where to tune it:** `QuestRules` (the reward, the marks needed, the listening target) and `QuestPlanner` in
  `Models/Quests.swift`. The card is `Views/Home/QuestCard.swift`.
- **Not built yet:** the quest on the widget and in the reminder notifications.

The plan for what comes after this is in **PLAN.md**.

## Project layout

```
FrancNumero/
├── FrancNumero.xcodeproj
├── FrancNumero/                  (everything in here is compiled automatically)
│   ├── FrancNumeroApp.swift
│   ├── Models/    FrenchNumber · Curriculum · Exercise · LessonEngine · Streak · Rewards · Quests
│   ├── Store/     AppData · AppStore
│   ├── Scenes/    LargeNumber · SceneModels · SceneFactory · SceneStore
│   ├── Services/  SpeechService · NotificationManager · SoundEffects · Haptics
│   ├── Widgets/   WidgetSnapshot (shared with the extension) · WidgetSync
│   ├── Design/    Theme · PaperBackground · Components
│   ├── Views/     Home · Lesson · Tableau · Cahier · Onboarding · Scenes
│   ├── Sounds/                    (four synthesised effects)
│   └── Assets.xcassets            (adaptive colours, app icon)
├── FrancNumeroWidgets/            the widget extension (its own target; Shared/ holds the one file it shares with the app)
├── Config/AppInfo.plist           registers the francnumero:// link scheme widgets use
├── WIDGETS.md                     what the widgets do and how to add them (about 5 minutes)
├── FrancNumeroTests/              unit tests (a Unit Testing Bundle target; Cmd+U)
├── Tools/make_sounds.py           regenerates the sound effects (needs numpy and scipy)
├── Tools/check_widget_files.py    keeps the two copies of the shared widget file identical
├── CHANGELOG.md                   what changed, round by round
├── PLAN.md                        the school-year plan: where the app is heading
├── AUDIT.md                       what was wrong and what changed
└── README.md
```

All game rules live in `Models/` and contain no UI. `LessonEngine` is a plain value type, so
the retry, rature, torn-page and grading rules can be tested without launching the app.

## What was and wasn't verified

I had no Xcode or Swift compiler in my environment, so **the app has not been built by me**. (You built
and ran round 1 successfully, which confirms the project file and the approach.) What was checked this round:

- `project.pbxproj` unchanged since round 1; the new sounds sit in the synchronized folder, so nothing needed registering.
- All 26 Swift files parse with a Swift grammar; every `Type.member` reference resolves; every colour and sound name exists; every `switch` over the exercise kinds is exhaustive.
- The game rules were ported to Python and run through scenario and property tests: all 10,201 typed-answer pairs
  (a different real number is never forgiven as a typo), slow-speech chunking for 0 to 100, the tries rules, near-miss
  handling, the progress bar (empty at the start, full on the last answer, never backwards), the session builder
  (typed-words limits, spelling card placement), the test-out in every chapter (a pass always clears it) and simulated
  learners at 60%, 80% and 95% accuracy.
- The sounds were checked numerically (levels, no clipping, no clicks at the edges, small-speaker energy) and by spectrogram.

Widgets (round 3): the widget code parses, references nothing from the app, and its one shared file is
identical in both targets. The run, week and rotation logic was checked against the app's own rules on
5,000 random states. The widget target itself has to be added in Xcode (see WIDGETS.md).

**What I could not check:** type errors that only the compiler sees, and **how anything sounds or feels**. I can't hear the
sounds or feel the vibrations, and the simulator has no haptics, so test those on a real iPhone. If a sound is off, the
knobs are in `Tools/make_sounds.py`, and the slow-speech rate and pause are in `SpeechService.Tuning`.

## Since round 3

Rounds 4 to 6 were built and run on a real iPhone (see CHANGELOG.md). The unit tests (143 at the time of writing)
cover the lesson rules, the streak and freeze rules, the number spelling engine, saved-data safety, the scene rules and
the daily quest. The scenes' voice, speeds and layouts were judged by ear and eye on the phone, which no test can do.

## Roadmap (also shown on the Cahier tab)

Counting, the first three real-life scenes (phone numbers, prices, the clock) and the daily quest are built. Next:
dates and days, famous years, then the school year (a weekly report card, classes from CP to Terminale, and a class to
compete in). The details and the open decisions are in **PLAN.md**. Speaking practice (speech recognition) is a good
candidate once the listening side is proven.
