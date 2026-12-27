# 0024. The screens the mock-up does not draw follow its language

- Status: proposed, amends [0023](0023-screens-of-the-validated-mock-up.md) and
  [0011](0011-design-from-the-web-app.md)
- Date: 2026-12-27

## Context

ADR 0023 brought To do, Home, a room, a task, Stock and the first start to the validated mock-up.
The web did the same for the screens the mock-up does not draw (web pull request 278: Projects,
Costs, Equipment, an item, Stock, the settings of the home): an icon on the titles and on the rows,
a label for a state, one main action a screen, the other gestures in one fold. The phone kept the
former look on those screens, so a person going from Home to a project or to an item changed
language.

## Decision

**An icon on the title.** `HcScaffold` takes an `icon`; the first line of the list draws it in the
square of a tile before the title (`HcTitleIcon`, `HcIconTitle`). The screens that have one: Projects,
the comparison of projects, the yearly budget, Costs, Equipment's item, a stock item, Contractors,
a contractor, Problems reported, a report, Homes, QR labels, Notifications, the Guide, About, the
lock of the app, the list of all the tasks, the common tasks. The roots of the bar (To do, Home,
Stock, More) keep a plain title, as the mock-up draws them, and a room keeps the icon of its kind.

**An icon on the row.** The rows of Projects, Equipment, all of Stock, Contractors, Problems reported and
Homes start with the icon of what they are, alone, in the primary colour and without a square (the
web's `.row-icon`); only a title has the tile. The other rows stay without an icon, as the validated
mock-up draws them and as the web leaves them: To buy (also in a room), the items and the stock of a
room, the tasks and the quotes of a project.

**A state is a label.** A problem reported says open, closed or resolved in a pill, in the colour of
its page, not in the line of text.

**One main action, the others in one fold.** On Projects, Add a project is the button; Compare
projects and Set the yearly budget are in the fold More actions. On an item, the common tasks,
the QR label and Report a problem are in the same fold, closed as a room's; Edit stays in the bar and
Add a task under the tasks. Nothing is removed: every gesture is one tap further, and the fold is
read by screen readers as a button that is expanded or not.

**A project** starts with the icon of a project before its title, in its head card.

## Not done in this change

The forms (a title and fields, the web's pull request 285); the costs as two figures and a gauge, with
the figures of a table row two by two and the CSV link with its icon; the rows of Projects (first
room, progress n/m with its bar) and See the costs in the fold of Projects; the stock item (the
gestures other than the movement in a fold, the empty lists not drawn); the report (Make it a task as
the only button, closing in the fold); the home's settings (the icons of the settings, the folds);
the project's empty sections not drawn; the contractor's Delete in a fold; the plus icon on the add
buttons; the sheets and the scanner; the screens of settings that a person meets once (the server,
the backup, the family, the subscription, the lock); and the photos. They keep the earlier look and
are listed in the pull request.

## Consequences

A person who has been working with the web sees on the phone the same icons on the same screens, except for what the list above says is not done. The
fold of Projects and of an item costs one tap to Compare, Set the budget, Make a QR label or Report
a problem, which are rare gestures. Tests that tapped those buttons unfold the fold first.
