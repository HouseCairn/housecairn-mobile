# Writing for the screens

The rules of every text the app shows, in English and in French. They are the same for the web
application and the mobile app; the maintainer approved them on 2026-12-12, after a content
audit found that 56 % of the words of the app were paragraphs explaining how it works, on the
screens people see first. Where a screen and these rules disagree, the screen is
wrong. Visual rules are in [ADR 0011](adr/0011-design-from-the-web-app.md).

## Principles

1. **A screen shows the action and the state.** The title is enough; one line of introduction at
   most (12 words), and only when the title does not say what the screen is for.
2. **A label does not explain itself.** The line under an item of a list or a menu shows a state
   (the current home, *On*, *2 waiting*) or nothing. Subtitles of More: 5 words at most.
3. **Explanations open on demand.** The **?** of the bar opens the documentation of the screen;
   an **ⓘ** opens a short sheet (`HcInfoButton`, below), for example "How it is calculated".
4. **Speak of what the person does, not of the machinery** of the app. Encryption, the relay,
   the store and the rules of a calculation belong in the help.
5. **Privacy is said once, when it matters, in one short sentence.** "What the relay sees"
   stays, on demand.
6. **An empty state** is one sentence that says what to do, and the button that does it.
7. **A form field** has a help of 12 words at most, only when an example is not enough; an
   example in the field replaces an explanation; the unit and the currency are in the field.
8. **An error or a message** says what happened, then what to do: two short sentences at most,
   no technical cause on the screen.
9. **One state, one wording**, everywhere, web and mobile. Nothing announces a feature that does
   not exist yet.
10. **Legal and safety texts stay**, as short as they can be: the renewal of a subscription, the
    links to the privacy policy and the terms, the recovery code, the confirmation before a
    deletion.
11. **The same rules in English and French.** French at most 20 % longer; a title fits on one
    line at 320 px. A test refuses any text of more than 25 words, except a list of exceptions
    (legal, help sheets).

The name shown everywhere is **HouseCairn**. Technical identifiers keep their case
(`housecairn_mobile`, `app.housecairn.mobile`), and so does the attribution that `NOTICE`
imposes ("Housecairn, by Robvred"), which is the licence's text.

## The help sheet (ⓘ)

`HcInfoButton(subject: …, text: …)` (`lib/design/info.dart`) is the ⓘ to put beside a figure, a
field or a choice. It is a 48 px target, read by screen readers as "*subject*: more
information", and opens the sheet of the platform (the sheet of iOS on an iPhone, the bottom
sheet of Material on Android) with *subject* as its title, *text*, and a Close button. The sheet
holds three sentences at most. Its text is an ARB message listed in `helpSheets` of
`test/writing_rules_test.dart`, which may be longer than 25 words.

What leaves a screen and is still useful goes into a sheet or the documentation, not away:
the details of the three ways to use the app are in the sheets of their ⓘ, and what the app lock
does beyond its line is in the sheet of its own. In the family settings, the sheet of *Instant
sync* says what wakes the phone and what happens without it; on the recovery code, the sheet
says what the code alone gives and why it stays out of photos and the clipboard. What the relay
can and cannot know stays on its own page, opened from the relay address and from Settings: the
one place where privacy is said in full (principle 5).

In the budget, the rule of a figure is in the sheet of an ⓘ beside a muted *How it is counted*
(`BudgetRule`, `lib/ui/budget_parts.dart`), or beside the period of Last 12 months, one sheet
per notion: Spent, By nature, Last 12 months, what each tab counts, Cost a year, and Committed
on the page of a project. An empty tab
says what to do and has the button that does it (Add a task, Add a project). The tab Upkeep
shows no Committed nor Used: committed is the sum of the accepted quotes of a budget line of a
project, so a task of the upkeep has none, and its Used is its Paid. Only the rows go; every
figure is worked out as before. For the same reason the gauge of the tab Upkeep says
**x % paid**, in the words of the web, while the projects and the rooms keep **x % used**: the share is
the same, worked out the same way, and the sheet of the tab says what the gauge shows.

In a form, a field is helped by its example or not at all. The details of a done task say
one rule under the cost, *Empty: the planned amount is used.*, and show that planned amount as
the hint of the empty field, rather than six variants of how the plan, the stock and the amount
typed combine. The currency stays beside an amount (principle 7): *Cost each time, in EUR.*,
*In EUR. Used to estimate task costs.*, *Price in EUR.*

An error says what happened, then what to do, and keeps its cause off the screen: *The server
does not recognise this phone. Sign in again.* rather than the id the server knows it by. With
a server, the sync screen shows its state and its problems, not how the sync works (that is
[ADR 0018](adr/0018-background-sync.md)). The confirmation before the first sync says, in one
sentence, that the server, its admins and its backups see everything in these homes
([ADR 0010](adr/0010-three-ways-to-use-the-app.md) lists what *everything* is). A backup keeps
what protects the data: the file is encrypted and cannot be opened without its passphrase, a
restore never writes over a home already on the phone, and a plain http:// address is shown
as not encrypted before anything is sent.

## The test

`test/writing_rules_test.dart` measures every message of the ARB files by its longest form (a
plural counts its longest branch, a placeholder one word) and fails on:

- a message of more than 25 words, unless it is in `legal` (with its reason) or in
  `helpSheets`;
- a French message of 8 English words or more that is more than 20 % longer than its English,
  in words **and** in characters (a French that takes more words but no more room, as
  *de bout en bout* for *end-to-end*, does not read longer);
- a help sheet of more than three sentences;
- a key of these lists that is no longer a message, or a key in both lists.

There is no waiting list any more: every message meets the rules, and a new one must too.

## The lots

The audit rewrote 156 messages; they shipped by screen, most seen first, one pull request each.
All the lots are done; the test kept a waiting list per lot until lot T5 emptied the last one.

| Lot | Screens | State |
| --- | --- | --- |
| T0 | These rules, the ⓘ, the test | Done |
| T1 | First start (the three ways), Today, More, settings (app lock, reminders, barcodes) | Done |
| T2 | Family sync, subscription, what the relay sees | Done |
| T3 | Budget: its rules move to ⓘ sheets beside the figures | Done |
| T4 | Done task, lists and forms | Done |
| T5 | Personal server, backup, then the remaining error messages | Done |
