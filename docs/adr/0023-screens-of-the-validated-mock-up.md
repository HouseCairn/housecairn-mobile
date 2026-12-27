# 0023. The screens follow the validated mock-up: state of the home, round Done, tiles, To buy

- Status: proposed, amends [0022](0022-navigation-bar-add-sheet-and-first-start.md) and
  [0011](0011-design-from-the-web-app.md)
- Date: 2026-12-26

## Context

The web application brought To do, Home, a room, a task, Stock and the first screen to the layout of a
mock-up that its maintainer validated (web pull request 274). The phone had the same bar since ADR
0022 but kept the former insides: To do opened on a block of buttons, Done was a labelled button on
every row, the rooms were rows of text, and the stock had no list of what to buy.

## Decision

**To do.** The page opens on the state of the home in one sentence (a ring, "1 thing overdue", "3 to do
this week"), then one line when something is to buy, which opens Stock. The sections are the web's:
Overdue, This week, Later (a week is seven days from today), then No date and In season. Each row
shows the room and the item, a pill with the date and, for a task that comes back, a pill with how
often. **Done is a round button**, stronger when the task is due or late, and its label is read by
screen readers; a late row is not tinted, its pill, its round button and its section say it. The big Add a task button is gone, the "+" adds; the tabs and Report a problem sit
under the lists. Skip and Postpone are on a long press of the row and as actions for screen readers,
and as buttons on the page of the task. Today looks two months ahead, as the web does
(`DEFAULT_HORIZON`), instead of one week.

**Home.** A line under the title ("6 rooms · 1 overdue"), the four views as chips (Rooms, Equipment,
Projects, Costs; the last two are their own screens), and the rooms as tiles with the icon of their
kind, tinted by their state, in two columns, in one when the text is large. The Budget screen is
titled Costs, as on the web. A tile says its room's name and state, not its type or its count of items (the icon says the type, as in the mock-up).

**Stock.** A line says what it is. **To buy** is the first section: what ran low and what the tasks
due within thirty days need more than there is, each with where, how much is left, why and a quantity
to get, and **Bought**, which opens a sheet that asks how many were bought, the quantity to get first;
**Put back in stock** enters it in the ledger, with an undo that takes it back by an exit. Under the heading a line says what the list is made of (without the mock-up's "and what the household added by hand", which the phone does not store), and **Share the list** shows it as plain text and hands it to the share sheet of the system. The tab of the articles at or below their threshold is **Running low** (the web's tab), not To buy: the section above counts the tasks of the next thirty days too. The line of a material of a task has **Bought** beside Remove while the stock is short, with the same sheet. The count of the badge of the bar and of the line of To do is the length of that list. What
the web adds by hand (an article asked for with a quantity) needs a field that the phone does not
store yet and is not here.

**A room** has the icon of its kind before its name; its tasks are the rows of To do, its projects are
bands that say what the project plans and how many tasks it has, what is to buy for it comes next, and the empty sections are not drawn. Every other action is in
one fold, closed as the web's (Other actions). **A task** shows its place as a line of links above its title, Done at the full width,
Postpone and Skip side by side, the other actions in a fold, its project as a band, what it needs
before how to do it.

**The first start** opens on the promise of the app ("Your home's upkeep, remembered for you.") and
its three lines under the cairn drawn large, with the name of the first home, Create my home and **See
an example home**, which makes the example home of the guide, filled in, and opens the guide on it; the
first home is still to make when the person comes back. The name field has no autofocus: the keyboard
would hide the promise.

**The bar.** The "+" is a round button that stands out of the bar; To do carries the number of tasks
overdue on its icon, as Stock carries the articles to buy; the bar of a root shows the cairn and the name
of the home, with a chevron and the choice of the home from two active homes (`homes/current.py`), in
place of the brand. A row writes its date with the weekday in the form of the language ("Thu, Nov 26" in English, "jeu. 26 nov." in French), the year only when it is not the current one.

## Consequences

The phone and the web say the same things in the same order. A person who has been working with the
web sees nothing new on the phone, and the other way round. The costs: a longer horizon makes To do
longer on a home with many tasks, and the rows lose the menu button, whose two actions are one long
press away.

The measure of the web that `test/web_parity_test.dart` compares the app with is the one of v0.7.0,
which has none of these screens. To do, the list of all the tasks, a room, an item and Stock are
listed in its `ahead`, as Home is, and the tests of their own screens check them until the pin moves
to the release that has them.
