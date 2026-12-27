# 0025. The last screens follow the mock-up too

- Status: proposed, amends [0024](0024-screens-the-mock-up-does-not-draw.md)
- Date: 2026-12-27

## Context

ADR 0024 listed what the first pass left in the earlier look, after the web's pull requests 278
(Projects, Costs, Equipment, stock, the settings of the home) and 285 (the forms, the
confirmations, the settings and the account pages). This one takes that list: a person going from
Home to a report, a contractor, a stock item, Costs or a form should not change language on the
way.

## Decision

**One main action, the others in one fold.** A report has **Make it a task** as its one button;
**Mark as resolved**, **Close without action** and **Reopen** are in the fold *More actions* under
it. A contractor's card has **Call**; **Write** and **Delete** are in its fold. A stock item has
the movement as its main action; **Edit the stock item**, the QR label and **Report a problem**
are in the fold under it. The page of a home has **Archive this home** and **Delete this home** in
one fold. Putting an existing task in a project is in the fold of the project. Every gesture is
still there, one tap further.

**A plain add link.** A secondary add under a list is `HcAddLink`, the web's `.add-link`: a plus
and a label in the primary colour, not a second boxed button (Add a supplier, Add a task to the
project, Add a budget line, Add a quote, Add a link, Set the yearly budget). **Add a project**
keeps its button, with the plus.

**A deletion is a line.** `HcDeleteButton` draws the web's `.danger-link` (a bin and the label in
the danger colour, centred); the confirmation it opens has the one danger button.

**Nothing empty is drawn.** A list with nothing in it (the compatible items, the suppliers and the
movements of a stock item; the tasks, the budget lines, the quotes and the links of a project) has
no heading and no empty sentence, unless there is something to add to it.

**Costs, in figures.** The card of the year is two figures (the yearly budget, or what is planned,
and what is left), the gauge with its phrase under it, and one sentence on the year. The figures of
a row of a table are two by two, the label small above each, and the gauge takes a line
(`HcFigureGrid`, the web's `.figures` and `.table-stack td`). The card of the yearly budget of
Projects is the same two figures and is drawn only when a budget is set. At a text size of 1.3 or
more the figures go one under the other.

**The rows of Projects** say their first room, their tasks done out of all with a thin bar, and
their planned amount; high priority and what is left are pills. **See the costs** is in the fold
when a yearly budget is set.

**The forms** have the icon of what they are about on their title, as the web's. A contractor's
form is the name and the trade, then the fold *More details* (phone, e-mail, address, note); a
stock item's form has its dimensions and its place in the same fold. A fold opens by itself when
one of its fields holds something, and when a refused field is in it.

**The screens of settings met once** (the server address, the export and the import, the family
invitation, joining, devices and the recovery) have the icon of their kind on their title and the
list of the other screens, instead of a bar with a title.

## Not done in this change

- The CSV file of Costs: the app has no export of a table, so the link has nothing to open.
- The reception of the works: the app has no such screen.
- The link and the photo of a project open in a dialog and a sheet, not in place: a form that
  opens under the add link would be a new interaction on a phone.
- The confirmation of the server, the subscription, the choice of who one is and the recovery
  code (their own layout, a column with an action fixed under it), the photos, the sheets and the
  scanner keep the earlier look.
- A snack bar that stays while a screen reader is on is not done (ADR 0024 already says so).

## Consequences

The yearly budget card of Costs no longer shows a third figure (what is paid or committed): the
sentence under the gauge says what is paid and what is committed on projects. The yearly budget card of
Projects is two figures (the amounts planned for the projects in progress and paid so far are no
longer shown) and is not drawn without a yearly budget, as on the web (#278). A contractor is
deleted from the fold of its card only, as on the web: its form has no Delete line. Tests that tapped a gesture now in a fold unfold
the fold first (`openFold`).
