# Accessibility notes

What has been checked, what was changed, and what still needs a real device.

## Checked in the code

- **Colour contrast** (WCAG, measured from the colour assets): text colours pass AA (4.5:1) on the page and on
  the raised paper in both light and dark mode. The lowest are the red pen on the page in light mode (4.7:1) and
  muted ink on the page in light mode (5.3:1).
- **Reduce Motion:** the page tear, the circled mark and the stamps skip their animations when it is on.
- **VoiceOver labels:** the keypads, answer boxes, month buttons, the week row, marks and stamps carry labels.
- **Large text:** fonts scale with Dynamic Type. The scene answer boxes now grow with the text size too, up to a
  cap so that two still fit on a phone.

## Added

- **Show the words with every listening question** (Settings). The French words appear under the speaker in
  pages and in scene rounds and exams, at every speed. Unlike Read along it never counts as help, so marks and
  your number chart are unaffected. It is for people with hearing difficulties or in quiet places.
- **Privacy manifests** for the app and the widget, declaring no tracking, no data collected and the one
  required-reason API used (the app's own saved settings, reason CA92.1).

## Still to do on a real iPhone

- Go through a whole page, a scene round and an exam with VoiceOver on.
- Try the largest accessibility text size on the scene pads, the class table and the exam screens.
- Try Increase Contrast and Bold Text, and the widgets on a tinted Home Screen.
- Ask a native French speaker to read the words shown for the listening questions.
