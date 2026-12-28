# Changelog

## Round 20: a day off keeps the run

- “Take today off” now also keeps your run when it is alive and a streak freeze is left: the day counts as covered, so the run carries on tomorrow even if you never open the app today. It costs one of the month's freezes, and the week row, the bulletin and the widgets treat it like any freeze day.
- Write a page anyway on the same day and the cover is taken back: the page counts normally and the freeze returns.

## Round 19: quiet days

- Once today's page or scene round is written, a reminder that had already arrived is now cleared too, and nothing more comes until tomorrow (the 21:00 last call included).
- “Take today off” on Today silences the rest of today's reminders. It doesn't touch your run: if you write no page, a streak freeze covers the day when you're back, as for any missed day. “I changed my mind” undoes it.

## Round 18: privacy manifests and an accessibility pass

- Privacy manifests for the app and the widget: no tracking, no data collected, and the one required-reason API used (the app's own saved settings).
- Settings can show the French words with every listening question, in pages, scenes and exams, without costing marks or counting as help.
- Scene answer boxes grow with the text size, and the class table copes with large text. See ACCESSIBILITY.md for what was checked and what needs a real device.

## Round 17: la classe

- A virtual class of nine imaginary classmates, marked with the same rules as your bulletin (days, quests, Friday test). Their results for each finished week are worked out once and saved, so they never change afterwards.
- The Cahier shows your place last week, a mark to chase (the classmate just above you, or your own best week) and what you'd need on Friday's test to reach it. A class screen shows the whole table, lets you tap a classmate to compare, and lists your place week by week.
- Settings can hide the class. Pass an exam and you join a new class with new classmates.

## Round 16: stickers, the bac blanc and small fixes

- Three new gommettes: Fondateur (credited with the entrance exam at launch, given to existing learners too), Très bien (16 or more on an exam) and Brevet.
- After the brevet, the Cahier offers a repeatable bac blanc: one round of each scene at Rapide, with only your best score kept.
- An exam re-sit that beats your best mark now says "Nouveau record !", and the result shows your best when this sitting was lower.
- Bons points on the class card are written with a thousands separator again; "À suivre" no longer promises classes that now exist.

## Round 15: exams and the class in the Cahier

- The Cahier's top card now shows your class, how far you are, and the next exam (or why it isn't open yet). Passed exams list their mention, with a Re-sit button to raise it.
- Scene exams run their rounds one after another with no points and no effect on your speeds; the entrance exam is ten one-try questions. The result shows the mark, the mention and, after a fail, a revision page and a retry.
- Still to come: the Fondateur gommette and the bac blanc.

## Round 14: classes and exams (rules only)

- Your class now follows what you can do: chapters cleared in primaire, then an entrance exam and one exam per collège class (the 3e exam is the brevet). Passing is 10 out of 20, with mentions up to Très bien.
- A failed exam never costs progress and can be retaken after a revision page; a passed exam can be re-sat to raise its mention. Learners who had already cleared every chapter are credited with the entrance exam.
- No screens yet: the Cahier still shows the points level until the exam screens arrive.

## Round 13: Une date

- A fourth scene: hear a date in a sentence, write the day, tap the month by name, and from Normal add the year. Dates are always real (month lengths, leap years), days stay within what you've unlocked, and years need all of 0 to 100.
- The day and the last two digits of the year feed your number chart.

## Round 12: fair first report cards

- Weeks from before the bulletin existed are no longer graded (they had no Friday test or quests, so they scored 6/20 for a full week of pages). Grading starts with the week the bulletin first ran, and the old cards are cleared once.

## Round 11: bulletins in the Cahier

- The Cahier lists the last six weekly bulletins: grade, teacher's remark and a line for days, quests and test.
- Today's “This week” row now runs Monday to Sunday, to match the bulletin.

## Round 10: the Friday test

- Friday to Sunday, Today shows “Le contrôle”: ten questions, one try each, on numbers you met this week (topped up from ones you know). It's 40% of the bulletin, gives no points and never touches your run.
- A test closed halfway saves nothing and can be started again.

## Round 9: the bulletin, part 1 (rules)

- A weekly report card out of 20: attendance 30%, daily quests 30%, Friday test 40%. Weeks run Monday to Sunday; frozen days and days before you started are left out.
- Finished weeks are written automatically (the last 12 are kept) and are part of backups. The Friday test and the Cahier screen come next.

## Round 8: backup

- Settings: "Back up my progress" shares one JSON file (Files, AirDrop, Mail); "Restore from a backup" reads it back after a check and a confirmation.
- A file that isn't a backup, or comes from a newer app, changes nothing. Restoring keeps the replaced progress aside on the phone.

## Round 7: the quest on the widget and in reminders

- The medium and rectangular widgets and the daily reminder now show the day's quest, up to two weeks ahead.
- `WidgetSnapshot.swift` is now a single file in `Shared/`; the duplicate and its check script are gone.

## Fixes after round 6

- The shaky-numbers quest: the daily page now always includes the numbers still to be got right.
- "Reset all progress" now clears scene best marks and opened speeds too.
- The widgets now target iOS 17.0, like the app (was 17.6).
- Docs: widget setup, README verification notes and roadmap, and the build order in PLAN.md.

## Round 6: the daily quest (le devoir du jour)

One optional quest a day, on top of the daily page. It never affects your run. Finishing it pays +30 bons points, once.
The plan for what comes next is in PLAN.md.

- **Eight kinds of quest:** a page with no ratures, a page marked 16 or more, two pages, your three shakiest numbers
  right first try, ten numbers you hear, a scene round, 15/20 in a scene round, and a scene round without a Pardon.
- **The pick** depends only on the date and on what is open to you, and never repeats yesterday's kind. Scene quests wait
  for the Scènes tab, and listening quests need a French voice.
- **Today** gets a "Devoir du jour" card with the task, the progress and a start button. When it is done the card shows a
  "Fait" stamp. The lesson and scene result screens say when a page or round finished the quest.
- **Cahier:** a "Devoirs du jour" section with a stamp for each of the last 14 days.
- **Saved** with your profile (last 120 days). A quest log that can't be read is dropped, so it can never cost you your progress.
- A scene round now remembers its Pardons and peeks across all five items.
- **Fixes:** the folded-corner widget was unreadable on a tinted or clear Home Screen (the flap swallowed its number), so
  there it is now an outline; the speed chips on the scene cards no longer wrap ("Nor-mal"); the Cahier's "À suivre" list
  no longer lists things that are already built; and the "Excellent !" remark no longer repeats itself in English.
- New: `PLAN.md`, the school-year plan.

## Round 5: Scènes (real-life numbers)

- **Today's page widget redesigned around the run.** The Home Screen widget (medium and small) now looks like a page
  from a school book: your run is written on a folded page corner (*30 jours de suite*), the date is on a strip of washi
  tape, the week is a sheet of coloured gommettes, and there are a few pen doodles. "Page done" gets a tick. The mark out of
  20, the red "Vu" stamp and the level bar are gone, and the Lock Screen version no longer shows the mark either. Streak
  freezes left this month show as a small envelope.

A new **Scènes** tab. Each scene is audio first: a French voice says a number inside a real sentence and you write it
down. Details are in the README ("Scènes").

- **Au téléphone:** phone numbers in pairs, five pair boxes.
- **L'heure:** times on the 24-hour clock (*quinze heures trente-cinq*), with the feminine forms (*une heure vingt et une*,
  *vingt et une heures*) and *zéro heure* for midnight. An hour box and a minute box.
- **À la caisse:** prices from a baguette to the rent. A till-style pad takes euros, a comma and two digits of centimes.
  Hundreds (rents, train fares) wait until all of 0 to 100 is unlocked.
- Three speeds (Lent, Normal, Rapide), 15 out of 20 to open the next.
- "Pardon ?" costs a mark and says the sentence slowly, a piece at a time with pauses; the second Pardon is slower and
  pauses longer.
- **Read along at Lent:** the French is on screen while you listen at Lent, for learners new to French. It can be
  switched off on the scene's card.
- A round counts as a page (points, run, log) and feeds your number mastery.
- New number engine, `LargeNumber.swift`, spells any number up to 10^18 (*deux cents*, *deux cent un*, *deux cent mille*).
  In French, *billion* means 10^12.
- Scene progress is saved separately from your main profile.

## Round 4: streak freezes, safer saves, tests

- **Streak freezes** replace "earn a mot d'excuse every 7 days". You get **three free per calendar month**. Each covers
  one missed day, up to three missed days in a row, and each missed day counts against its own month. When you come
  back, Today shows **Use a freeze** or **Let it go**. If you ignore the card and write a page, the freeze is applied
  for you.
- **Saved data is protected.** If the saved profile can't be read (for example after a change to a model), a copy is
  parked under a separate key instead of being overwritten by a blank profile. The same applies to the Scènes data.
- **Widget extension:** now its own target (`FrancNumeroWidgets/`), with its deployment target set to iOS 17 and iPhone only.
- **Unit tests** now run in Xcode (a Unit Testing Bundle target): lesson rules, streaks and freezes, number spelling,
  saved-data safety and the scene rules.
- Removed the dead "you earned a mot d'excuse" code.

## Round 3: widgets

Three widgets covering the Home Screen and Lock Screen. Setup is in **WIDGETS.md**.

| Widget | Sizes | Idea |
|--------|-------|------|
| **Today's page** | Small, Medium, Lock Screen circular / rectangular / inline | The run as a bookmark ribbon, the week as hand-stamped circles, a red **"Vu"** stamp and mark once the page is written. A nudge from 18:00 and a **"Last call !"** from 21:00 when a run is at risk. The Lock Screen ring has one arc per day. |
| **Un nombre** | Small, Medium, Lock Screen circular / rectangular / inline | Passive learning: a new number every three hours from *your* weak, due and new numbers, with how it's built. An arrow for another, a tap to open it, and a setting for what it draws from. |
| **Le Tableau** | Medium, Large | The 101-number mastery chart on the Home Screen, with level, run and the chapter you're on. |

How it's wired:
- The app writes a small snapshot into a shared App Group folder and refreshes the widgets after a finished page,
  a torn page, a test-out and each new day. Widgets work out their state from the date, so they stay right after
  midnight without the app running.
- Widget taps deep-link into the app (`francnumero://number/77`, `lesson`, `tableau`, ...). The one project-file change
  is `INFOPLIST_FILE = Config/AppInfo.plist`, which registers that scheme.
- Without the App Group the app is unaffected and the widgets show "Open FrancNumero". "Un nombre" still works from a built-in list.
- Tinted and clear Home Screens (iOS 18) and the Lock Screen's single-tint rendering are handled.

## Round 2: your feedback

| # | You asked for | What changed | Where to tune it |
|---|---------------|--------------|------------------|
| 5 | Take "unlock all" away from beginners | Hidden until level **CM2** (1,400 bons points). Until then Settings explains why. Added a **chapter test-out** instead (below). | `Levels.unlockAllLevel` |
| 6 | Progress bar fills before the marks | The bar now counts *finished* questions, so it is empty at the start and **reaches 100% on the last answer**. The last button reads **"See my mark"**. The fill is animated. | `LessonEngine.progress` |
| 4 | Slower sound, with breaks | Slow mode speaks in chunks with a **0.85 s pause** at the number's natural joints (*soixante … dix-sept*, *quatre-vingt … onze*) at a slower rate. Numbers up to 29 and *dix-huit / dix-neuf* stay whole so liaisons aren't broken. | `SpeechService.Tuning` |
| 2 | Know which questions get two tries and which one | **Per question.** Typed and built answers always get two. Multiple choice gets two while a number is new or shaky and **one once it is solid**. Guided pages always give two. Tests give one. A small label shows "Two tries", "Last try" or "One try". | `SessionBuilder.tries` |
| 1 | Teach writing numbers in words | Two new exercises: **Écrire** (see digits, type the words) and **Transcrire** (hear it, type the words). At most two per page, only for numbers you already know. A one-time **spelling rules card** appears right before the first one. Every chapter has a **"Writing it"** note. Accent slips and one-letter typos are **near misses**: free, and they don't use a try. A different real number (*dix* for *six*) is never forgiven. | `FrenchNumber.judge` |
| 7 | Sounds and vibration | Four synthesised sounds: pen **strike**, pen **circling the mark**, page **tear**, stamp **thump**. Custom vibration patterns for the **torn page** and for **excellent marks (18 and up)**. Settings toggles for both. | `Tools/make_sounds.py`, `Haptics.swift` |
| n/a | Both unlock options for #5 | **Test-out**: on any unlocked chapter you haven't cleared, take ten questions, one try each. Eight right opens the next chapter. One attempt a day, no penalty, no points, no streak. | `SessionBuilder.testPassMark` |

### Details worth knowing

- **Strikes stay worth one.** The tries rule changes how many chances a question has, not how heavy a strike is. A one-try miss is a rature immediately.
- **Sounds follow the silent switch.** Sound effects are played as system sounds, so iOS mutes them on silent. Spoken French deliberately ignores the switch.
- **Test-out and the teens.** The teens chapter has nine numbers, so its test repeats one in another format. Every test has ten questions.
- **A pass always clears the chapter.** Numbers the test didn't contradict count as known (they still return in reviews), so passing can never leave a chapter stuck just under the clearing threshold.
- **Not built yet:** lighting up the anatomy chips as each part is spoken in slow mode, and the large-number chapters (#3, parked).
