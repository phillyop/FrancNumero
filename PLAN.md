# The school year: where FrancNumero is heading

*Written 13 December 2026. The daily quest is built. Everything after it is agreed in principle but not built yet.*

## The idea

FrancNumero started as a number trainer built like a school exercise book. The next step is to make it feel like a
whole school year: you come in every day, there is homework, a report card at the end of the week, and you move up a
class when you pass. The aim stays the same: understand and use French numbers with real French people.

## The layers

Each layer builds on the one before it. The first four work entirely on the phone.

| # | Layer | What it is | Status |
|---|-------|------------|--------|
| 1 | **Présence** | Any page or scene round keeps your run. Three free streak freezes a month. | Built |
| 2 | **Le devoir du jour** | One optional quest a day. It never touches the streak. | Built (below) |
| 3 | **Le bulletin** | A grade out of 20 each week, with the teacher's remark. | Planned |
| 4 | **Les classes** | CP up to Terminale, moved up by passing a class exam. | Planned |
| 5 | **La classe** | A weekly class of about 20 learners to compare yourself with. | Planned (virtual first) |

## 2. Le devoir du jour (built)

One quest a day, optional, worth 30 bons points. It is an extra reason to come back, never a way to lose your run.

| Quest | What counts |
|-------|-------------|
| Page with no ratures | A finished page with zero ratures |
| High mark | A finished page marked 16 or more out of 20 |
| Two pages | Two finished pages in a day |
| Shaky numbers | Your three shakiest numbers (seen, not yet solid) right first try, in any exercise |
| Listening | Ten correct answers where you hear French and write something down |
| Scene round | Finish a round in the Scènes tab |
| Scene high mark | 15 out of 20 in a scene round |
| Scene without Pardon | A scene round with no Pardon and no peek at the words |

How it behaves:

- **Choosing.** The quest depends only on the date and on what is open to you, so the app and (later) the widget agree.
  It never repeats yesterday's kind. Scene quests wait until the Scènes tab is open. Listening and no-Pardon quests need a
  French voice. The shaky-numbers quest needs three numbers you have seen but not mastered. Those three are fixed when the
  quest is set, before your first answer of the day.
- **Reward.** +30 bons points, paid once a day. Missing a day costs nothing.
- **Guided pages** (the gentle mode after two torn pages) count as pages, but never as clean or high-scoring ones.
- **Where it shows.** A card on Today (with progress and a start button), a line on the result screen when a page or
  round finishes it, and a "Devoirs du jour" section in the Cahier with a stamp for each of the last 14 days.
- **Saved** with your profile, last 120 days kept. A quest log that can't be read is dropped without touching the rest.
- **Also shown** on the medium and rectangular widgets and in the daily reminder.

Code: `Models/Quests.swift` (the rules, the daily pick, the log), the hooks in `Store/AppStore.swift`, and
`Views/Home/QuestCard.swift`. The numbers to tune (reward, marks needed, the listening target) are in `QuestRules`.

## 3. Le bulletin (built)

A grade out of 20 for each week, Monday to Sunday, with a teacher's remark, kept in the Cahier.

Starting defaults, to be tuned once we have real weeks of data:

- 30% **attendance**: the days you showed up (a page or a scene round).
- 30% **homework**: the daily quests you finished.
- 40% **weekly test**: a short one-try test that opens on Friday.

Still to decide: what the weekly test contains, what the grade does when you skip the test, and whether a day covered by
a streak freeze counts as present.

## 4. Les classes

Your class shows what you can do, not how long you have played. Points stay as a lifetime total of *bons points*, but they
no longer decide your class.

| Stage | Classes | How you move up |
|-------|---------|-----------------|
| Primaire | CP to CM2 | Clear a chapter on the Tableau: 0 to 10 takes CP to CE1, 11 to 19 CE1 to CE2, 20 to 39 CE2 to CM1, 40 to 69 CM1 to CM2. CM2 is the big year, 70 to 100, and ends with an entrance exam for 6e. |
| Collège | 6e to 3e | Each class is one scene: 6e Au téléphone, 5e À la caisse, 4e L'heure, 3e Une date. You pass a class by sitting its exam: two rounds of that scene, one at Normal and one at Rapide. The exam of 3e is the **brevet**, one round of each of the four scenes. |
| Lycée | 2nde to Terminale | Later, once the content exists (big numbers and maths said aloud), ending with a baccalauréat exam. Nobody is sent here before it is built. |

**Exams**

- **Sitting one:** you need the earlier exam passed and the scene passed at Normal (15 out of 20). The entrance exam needs every
  chapter cleared.
- **Pass mark:** 10 out of 20. The ceiling is high: **mentions** Passable (10 to 11), Assez bien (12 to 13), Bien (14 to 15) and
  Très bien (16 or more).
- **Beat your score:** a passed exam can be sat again at any time, with new questions, to raise your mention. Only the best is kept.
- **Failing is a *rattrapage*, not a repeated class:** you get a short revision page built from the numbers you missed, then you
  can try again straight away or another day. Failing never costs your run, points or class, and there are no demotions.

**Existing learners.** Anyone who had already cleared every chapter when classes arrived is credited with the entrance exam
and starts in 6e, then can sit the Collège exams one after another to find their real class. Their points become a
*Fondateur* gommette and a lifetime total.

**After the brevet.** Until Lycée exists, a repeatable "bac blanc" high-score round keeps the top learners playing.

**Still needs a native French speaker:** the maths phrasing (*au carré*, *trois quarts*, and so on).

## 5. La classe

Learners ranked by weekly grade, in a class of about 20 at a similar level.

- **First version: a virtual class.** A cast of clearly fictional classmates whose weekly grades are drawn around your
  level. It is labelled honestly and never passed off as real people.
- **A real class needs:** accounts and a server that matches people; scoring the server can trust, because offline scores
  can be faked; child-safety rules, since many learners will be under 18 (no free-text names, no chat, a way to report and
  block); a paid Apple Developer account for Game Center or iCloud; and a change to the privacy label, which today says
  the app collects nothing.

## Guardrails

- **Kind first, firm second.** No demotions and no public shaming.
- **Short.** The daily page stays about three or four minutes. Homework is optional.
- **Rankings can be hidden.** You can compare yourself only with your own earlier weeks.
- **Never a way to lose progress.** Saved data is protected against unreadable changes.

## Build order

1. Daily quest. **Done**: the rules, wiring into the app, the card on Today and the stamps in the Cahier.
2. Quest text on the widget and in reminders. **Done.**
3. Backup or export of progress. **Done** (manual file; iCloud sync needs the paid account).
4. The weekly bulletin.
5. The Date scene (the brevet needs it). **Done.**
6. Real classes with exams, starting with Collège.
   - 6a. The class and exam rules, saved results and credit for existing learners. **Done** (no screens yet).
   - 6b. The exam screens, the class in the Cahier and the rattrapage page. **Done** (unchecked on a phone).
   - 6c. The Fondateur gommette and the bac blanc. **Done** (unchecked on a phone).
7. The virtual class. **Done** (unchecked on a phone).
8. A real class, only if the rest proves itself.

## Decisions waiting

- The bulletin's weights and the weekly test format.
- Whether the Lycée maths content is worth the work before dates and years are done.
- Whether a real class is ever wanted.
