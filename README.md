# HouseCairn mobile

**Your home's upkeep, remembered for you, on your phone, offline first.**

HouseCairn remembers the recurring upkeep of each room and appliance, keeps your repairs and
projects with their quotes and contractors, and shows what your home costs you in a year.

This repository is the phone app, for iOS and Android. It works on its own: no account, no
server, no network needed. **The iPhone beta is open on TestFlight; the app is not on the App
Store or Google Play yet** (see [Status](#status)).

**[Join the iPhone beta](https://testflight.apple.com/join/eygTuxTT)** (TestFlight required)
&nbsp;·&nbsp;
**[Try the web application's demo](https://demo.housecairn.app)** (in a browser)

![status: beta](https://img.shields.io/badge/status-beta-orange.svg)

<p align="center">
  <img src="test/goldens/r9_today_en_390.png" width="200"
       alt="The To do screen of the app, rendered by its screenshot test with test data: a card saying 1 thing overdue and 1 to do this week, a line saying 1 item to buy for Sand the walls, then Test the smoke alarms, 3 days late, under Overdue, Descale the kettle under This week, and Sand the walls and Change the hood filter under Later, each with a round Done button, above the bar with To do, Home, Add, Stock and More.">
  <img src="test/goldens/r11_projects_en_390_x1.png" width="200"
       alt="The Projects screen of the app, rendered by its screenshot test with test data: the tabs In progress, Ideas and Finished, a Budget 2026 card with a yearly budget of 4,000.00 euros and 4,000.00 left, then one project in progress, Repaint the kitchen, in the Kitchen, 1 of 2 steps done, planned 890.00 euros, high priority, 890.00 left, above an Add a project button.">
  <img src="test/goldens/r11_costs_en_390_x1.png" width="200"
       alt="The Costs screen of the app, rendered by its screenshot test with test data: the tabs Summary, Rooms, Projects and Upkeep, the year 2026, a Budget 2026 card with a yearly budget of 4,000.00 euros and 4,000.00 left, 0 % paid or committed, a line on the upkeep planned and what is committed or paid on projects, then the costs by nature, starting with Materials.">
</p>

<sub>To do, Projects and Costs, rendered by the app's screenshot test (`test/goldens/`), with
test data, not on a phone.</sub>

## What it does

- **Upkeep, with nothing to remember**: tasks that come back on a date or after the last time,
  in season only if you like, a reminder the day before, and **Done** in one tap.
- **Repairs and projects**: problems to report, projects with their steps, quotes and
  contractors.
- **The budget of the year**: a yearly budget for the projects and the upkeep, and what each
  task costs in a year.
- **Stock and To buy**: what a task needs leaves the stock when you tap **Done**, and what runs
  low goes to the To buy list.
- **Several homes**: a main home, a second home, a rented flat, in one app.

The bar at the bottom has **To do**, **Home**, **Add**, **Stock** and **More**.

### One example: descaling the espresso machine

<img src="test/goldens/task_materials_en_x2.png" width="200" align="right"
     alt="What a task needs, in the app, rendered by its screenshot test with test data: a main filter, one needed and two in stock, with a field to add another stock item.">

The example the [web application](https://github.com/HouseCairn/housecairn) follows in its
documentation, as it runs on the phone today:

1. A task, *Descaling*, every three months after the last time.
2. It belongs to the *Espresso machine* of the kitchen.
3. It uses one water filter, taken from the stock each time you tap **Done**.
4. The stock goes down, and the filter is marked **To buy** before you run out.
5. The filter at 7.90 is counted in the estimate of each time, and the **Upkeep** tab of
   **Costs** lists the task with its **Cost a year**, 31.60, four times the estimate.

<sub>The image is rendered by the app's screenshot test (`test/goldens/`), with test data.</sub>

<br clear="right">

## What it is

- **Standalone.** The data lives on the phone, in SQLite. The app works fully with no
  network, no account and no server. It does not need a HouseCairn server.
- **Free.** The app itself is free: every feature that runs on one phone costs nothing.
- **Private.** No telemetry, no analytics, no crash reports, no advertising, no tracker
  ([store privacy](docs/store-privacy.md)).
- **Household sync, paid by subscription.** The phones of one household share all their homes,
  photos included, through a relay that stores and forwards **end-to-end encrypted** data it
  cannot read. The hosted relay will run in the European Union.
- **Open.** App and relay are open source. The hosted relay is sold; to host everything
  yourself, use your own HouseCairn server.
- **One code base**, Flutter, for both platforms.
- **Documented protocol.** The sync protocol is versioned and written down so that another
  server, a HouseCairn server later, can play the relay.

The web application does more than the phone shows today. Not in the first version of the app:
the logbook PDF, the reception of the works, the readings of tasks that come back by use, the
Home Assistant integration, the connectors of the web application (Paperless-ngx, Sure,
Apprise) and calendar feeds.

## Status

**Beta on iPhone, not published.** The iPhone beta is open to anyone on
[TestFlight](https://testflight.apple.com/join/eygTuxTT) (iPhone, TestFlight required). The app
is not on the App Store or Google Play, and no Android build is published. Merged so far, from
the [plan](docs/plan.md): the foundations (lot 1: the Flutter project for Android and iOS, the
app shell, English and French, the continuous integration with an Android APK and an
unsigned iOS build on every pull request), the data, the recurrence and several homes with
the To do, Task and Homes screens (lot 2a), the look of the web application (lot 2d), and
the rooms, equipment, contractors, common tasks, photos and local reminders (lot 2b),
the stock with what the tasks need (lot 3a), and the projects, quotes, budget and
real cost (lot 3b), then, with a HouseCairn server, the sync of rows (lots 4 to 4b) and of
photos and files (lot 4c). Household sync through the relay is still to come. How to build and
test: [CONTRIBUTING.md](CONTRIBUTING.md).

| Document | What it settles |
| --- | --- |
| [docs/spec.md](docs/spec.md) | Scope of v1: what is taken from the HouseCairn model, simplified or left out; screens; reminders; encrypted export |
| [docs/adr/](docs/adr/) | Decisions: stack and packages, local storage, sync, encryption, relay, subscription, license, several homes in one family space |
| [docs/protocol.md](docs/protocol.md) | Sync and relay protocol, precise enough for another server to implement |
| [docs/threat-model.md](docs/threat-model.md) | What is protected, from whom, and what is not |
| [docs/masvs.md](docs/masvs.md) | The OWASP MASVS checklist (profile MAS-L1, and MAS-P), each requirement with its proof, and the gaps |
| [docs/plan.md](docs/plan.md) | Lots 1 to 9, with acceptance criteria, and the questions still open |
| [docs/store-screenshots.md](docs/store-screenshots.md) | The App Store screenshots, drawn from the code on a demo home, and how to regenerate them |

## Related

- [HouseCairn/housecairn](https://github.com/HouseCairn/housecairn): the self-hosted web
  application, whose data model this app follows.
- [HouseCairn/housecairn-relay](https://github.com/HouseCairn/housecairn-relay): the relay of
  household sync, in development.
- Documentation of the web application: <https://docs.housecairn.app>.

## The HouseCairn repositories

- [housecairn](https://github.com/HouseCairn/housecairn): the web application, to install first.
- [home-assistant-addons](https://github.com/HouseCairn/home-assistant-addons): HouseCairn as a Home Assistant app (add-on).
- [home-assistant-housecairn](https://github.com/HouseCairn/home-assistant-housecairn): the Home Assistant integration (HACS).
- [housecairn-mobile](https://github.com/HouseCairn/housecairn-mobile): the phone app for iOS and Android, iPhone beta on TestFlight, not on the stores yet (this repository).
- [housecairn-relay](https://github.com/HouseCairn/housecairn-relay): the relay for the end-to-end encrypted household sync of the phone app, in development.
- [website](https://github.com/HouseCairn/website): the site <https://housecairn.app>.

Website: <https://housecairn.app>. Documentation, in English and French:
<https://docs.housecairn.app>.

## How it is made

HouseCairn is developed with an AI coding agent, under human review. Each pull request is
reviewed by a second AI model, then read and merged by the human maintainer, who is
responsible for what enters the repository. Every pull request states which AI tool and model
were used.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md): the CLA of the project and a `Signed-off-by` on every
commit.

## License

HouseCairn mobile is free software under the GNU Affero General Public License, version 3 only
(`AGPL-3.0-only`), as the web application: see [LICENSE](LICENSE), and [NOTICE](NOTICE) for the
copyright and the additional terms (author attribution, trademark) under section 7
([ADR 0007](docs/adr/0007-license.md)).
