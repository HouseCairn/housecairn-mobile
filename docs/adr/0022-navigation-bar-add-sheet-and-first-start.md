# 0022. A bar of To do, Home, "+", Stock and More, a sheet of additions, and the ways after the first home

- Status: proposed, amends [0010](0010-three-ways-to-use-the-app.md) and
  [0011](0011-design-from-the-web-app.md)
- Date: 2026-12-26

## Context

The web application changed its navigation and its first use
([web ADR 0104](https://github.com/HouseCairn/housecairn/blob/main/docs/adr/0104-a-bar-of-to-do-home-stock-and-more-and-a-sheet-of-additions.md)):
people read "Projects" and "Budget" as a works application, the stock was two taps away, every
list had its own add button. The phone kept the old bar (Today, Rooms, Projects, Budget, More), so
the two differed. The first screen of the app asked how to use it (alone, household sync, a
server) before any value, which the text review of 2026-12 counted among the main obstacles.

## Decision

**The bar has five entries, the same words as the web**: To do, Home, "+", Stock, More (French: À
faire, Maison, Ajouter, Stock, Plus). Four are sections with a navigator of their own, as before;
the "+" is not a section and never stays selected.

- **To do** is the former Today, unchanged inside.
- **Home** is the former Rooms: its rooms as tiles (name, state as a pill, type and items, next
  task with its date), tabs Rooms and Equipment, and under the tiles **Also in this home**, three
  rows to Equipment, Projects and Budget, which open as screens of Home, with their own help and
  their own tabs. The stock left the tabs of Home.
- **Stock** is the stock of the current home, at the root of a section. Its icon carries the number
  of articles to buy from one on (99+ past 99); nothing at zero. A screen reader says the label of
  the destination once, then the count as its hint ("Stock", "Tab 4 of 5", "2 to buy"): the badge
  says nothing of its own, so that the word is not repeated.
- **More** keeps its rows.

**The "+" opens a sheet of five entries**, in the web's order: a task, a problem to report, a piece
of equipment, a project, something to restock. Each is the form that already exists and opens on
the navigator of the section on screen, so Back returns where the person was; the forms that make a
record go on to its page, as the add buttons of the lists do. The sheet is the sheet of iOS on an
iPhone and a bottom sheet on Android, as the ⓘ sheets (ADR 0011). Without a home, or on an
archived home, nothing can be added and the "+" does nothing. The phone has no read-only role, so
the web's sheet of one entry has no counterpart.

**The first start has two steps, and the ways come second.** The first screen asks the name of the
first home (one field, starting with the default name); Continue stores `sync_mode` = `alone` and
makes the home, as every phone starts. The second screen is the former first-start screen with
the same three choices, now shown once the person has a home to keep:

| Choice | What happens | After Back |
| --- | --- | --- |
| Alone (default), Continue | the app opens on To do | n/a |
| Household sync, Continue | the app opens, then Household sync opens over it | the phone is alone, with its home; More offers Household sync |
| My HouseCairn server, Continue | the address of the server opens over the choice | the choice is shown again; Back from the choice is not offered, so only Continue leaves it |
| The app closed before choosing | the next start opens the app, alone | More offers the three ways |

The choice screen is not stored: it is shown once, after the first home, and never again. A phone
that has homes and no stored way (an install of lot 2) never sees either screen and is alone,
as before. The server way keeps its rule: nothing is stored before its confirmation. At the first
start the confirmation treats the phone as empty when the ways are still being chosen, its only
home is the one just named and nothing was added to it, and the server has homes: Connect brings
the server's homes in place of that home, with no export and no word to type, as on a phone with
no home. A phone whose home has received anything keeps the confirmation of ADR 0010, which names
the homes of the phone and asks to keep them or the server's. With no home on the server, the
phone's own home is what it can send, and the confirmation says so as before.

## Consequences

- The bar and the words are those of the web. The Budget screen still says "Budget" where the web
  says "Costs", and the stock screen has no "To buy" section at its top yet: both follow with the
  mobile counterparts of those web changes.
- A person who used Projects and Budget in the bar needs one more tap; their screens, tabs and
  addresses are unchanged.
- Every way of the first start is reachable from More at any time, with or without a home
  (a phone on a server with no home still shows the ways).
- The three screens that read the old section names (tests, help pages, the glossary check) follow
  the new names. The glossary copy of the web keeps "Today" and "Rooms" until the pin of the web
  release moves.
