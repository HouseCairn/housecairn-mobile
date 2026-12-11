import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// Name of the app, shown by the system and on the About screen. A name, not translated.
  ///
  /// In en, this message translates to:
  /// **'Housecairn'**
  String get appTitle;

  /// Section of the bottom bar: what to do, and when. Web catalogue: Aujourd'hui.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get navToday;

  /// Section of the bottom bar: where, and with what. Web catalogue: Pièces.
  ///
  /// In en, this message translates to:
  /// **'Rooms'**
  String get navRooms;

  /// Section of the bottom bar: which works. Web catalogue: Projets.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get navProjects;

  /// Section of the bottom bar: for how much. Web catalogue: Budget.
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get navBudget;

  /// Section of the bottom bar: everything else. Web catalogue: Plus.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// Heading of the group Help of the More screen. Web catalogue: Aide.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get moreHelpGroup;

  /// Entry of More and title of the About screen. Web catalogue: À propos.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// Author attribution required by the NOTICE file (AGPL-3.0 section 7(b)). Never translated, never changed.
  ///
  /// In en, this message translates to:
  /// **'Housecairn, by Robvred'**
  String get aboutAttribution;

  /// Version of the app on the About screen. Web catalogue: version %(version)s.
  ///
  /// In en, this message translates to:
  /// **'Version {version} ({build})'**
  String aboutVersion(String version, String build);

  /// Licence of the app. Web catalogue: Logiciel libre sous licence AGPL-3.0.
  ///
  /// In en, this message translates to:
  /// **'Free software under the AGPL-3.0 licence.'**
  String get aboutLicence;

  /// Link to the source code of the app on the About screen. Web catalogue (core): (same).
  ///
  /// In en, this message translates to:
  /// **'Source code and security reports on GitHub.'**
  String get aboutSourceLink;

  /// How the app is made. Web catalogue: Développé avec un agent IA, sous revue humaine.
  ///
  /// In en, this message translates to:
  /// **'Developed with an AI agent, under human review.'**
  String get aboutAi;

  /// Button that opens the licences of the packages the app includes.
  ///
  /// In en, this message translates to:
  /// **'Open source licences'**
  String get aboutLicences;

  /// Link that opens the privacy policy of the app and of the hosted relay on the project site, in the browser. Same words as the title of the page.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get legalPrivacy;

  /// Link that opens the terms of use of the app and of family sync on the project site, in the browser. Same words as the title of the page.
  ///
  /// In en, this message translates to:
  /// **'Terms of use'**
  String get legalTerms;

  /// Heading of the links of the About screen. Web catalogue (core): Liens.
  ///
  /// In en, this message translates to:
  /// **'Links'**
  String get aboutLinks;

  /// Link of the About screen. Web catalogue (core): Site web.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get linkWebsite;

  /// Link of the About screen. Web catalogue (core): Documentation.
  ///
  /// In en, this message translates to:
  /// **'Documentation'**
  String get linkDocs;

  /// Link of the About screen. Web catalogue (core): Code de l'application.
  ///
  /// In en, this message translates to:
  /// **'Application code'**
  String get linkAppCode;

  /// Link of the About screen. Web catalogue (core): Module Home Assistant.
  ///
  /// In en, this message translates to:
  /// **'Home Assistant app'**
  String get linkAddon;

  /// Link of the About screen. Web catalogue (core): Intégration Home Assistant.
  ///
  /// In en, this message translates to:
  /// **'Home Assistant integration'**
  String get linkIntegration;

  /// Link of the About screen. Web catalogue (core): Application mobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile application'**
  String get linkMobile;

  /// The Android store on the About screen; the web writes it untranslated.
  ///
  /// In en, this message translates to:
  /// **'Android'**
  String get linkAndroid;

  /// Pill of a link of the About screen without an address yet. Web catalogue (core): Bientôt.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get comingSoon;

  /// Row of the About screen that gives the address of the public iPhone beta, to invite someone.
  ///
  /// In en, this message translates to:
  /// **'iPhone beta (TestFlight)'**
  String get aboutBeta;

  /// Action of the iPhone beta row: opens its address in the browser of the phone.
  ///
  /// In en, this message translates to:
  /// **'Open the link'**
  String get aboutBetaOpen;

  /// Action of the iPhone beta row: copies its address, to send it to someone.
  ///
  /// In en, this message translates to:
  /// **'Copy the link'**
  String get aboutBetaCopy;

  /// Message shown once the address of the iPhone beta is copied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get aboutBetaCopied;

  /// Message when the phone has no app to open the address of the iPhone beta.
  ///
  /// In en, this message translates to:
  /// **'Nothing on this phone can open this link.'**
  String get aboutBetaCannotOpen;

  /// Heading of the group Home of More (web: core/more.py, msgctxt "group of More").
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get moreHomeGroup;

  /// Heading of the group Me of More (web: core/more.py).
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get moreMeGroup;

  /// Subtitle of Reports in More (web: core/more.py).
  ///
  /// In en, this message translates to:
  /// **'Problems reported in this home'**
  String get moreReportsText;

  /// Subtitle of Contractors in More (web: core/more.py).
  ///
  /// In en, this message translates to:
  /// **'The people and companies who work on the home'**
  String get moreContractorsText;

  /// Subtitle of My homes in More (web: core/more.py).
  ///
  /// In en, this message translates to:
  /// **'Add a home or open another one'**
  String get moreHomesText;

  /// Entry of Me in More, and title of its screen (web: core/more.py).
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// Subtitle of Notifications in More. The web says where and when reminders go; the phone has only its own alarms.
  ///
  /// In en, this message translates to:
  /// **'When the phone reminds you of a task'**
  String get moreNotificationsText;

  /// Entry of More and title of the Homes screen. Web catalogue: Mes logements.
  ///
  /// In en, this message translates to:
  /// **'My homes'**
  String get homes;

  /// The name beside the cairn in the bar of a section root, and the label of the brand for screen readers (web: shell/brand.html, instance name). A name, not translated; written HouseCairn here, Housecairn (appTitle) in running text.
  ///
  /// In en, this message translates to:
  /// **'HouseCairn'**
  String get brandName;

  /// Tooltip and label of the help button of the app bar, which opens the page of the documentation that describes the screen. Web catalogue: Aide sur cette page.
  ///
  /// In en, this message translates to:
  /// **'Help for this page'**
  String get helpTooltip;

  /// Tooltip of the home selector of the app bar.
  ///
  /// In en, this message translates to:
  /// **'Choose a home'**
  String get homeSelectorTooltip;

  /// Choice of the home selector on Today: the tasks of every active home. Web catalogue: Tous les logements.
  ///
  /// In en, this message translates to:
  /// **'All homes'**
  String get allHomes;

  /// Group of Today: tasks whose date has passed. Web catalogue: En retard.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get todayOverdue;

  /// Group of Today: tasks due today. Web catalogue: Aujourd'hui.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get todayToday;

  /// Group of Today: tasks due within the coming week. Web catalogue: À venir.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get todayComingUp;

  /// Group of Today, and the date of a task that has none. Web catalogue: Sans date.
  ///
  /// In en, this message translates to:
  /// **'No date'**
  String get todayNoDate;

  /// Shown on Today when no task is due.
  ///
  /// In en, this message translates to:
  /// **'Nothing to do for now.'**
  String get todayEmpty;

  /// Date of a task on its screen and in its reminder (not on Today, where the pill is the date alone).
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String dueOn(String date);

  /// Date of a postponed task on Today, and message after postponing. Web catalogue: Reportée.
  ///
  /// In en, this message translates to:
  /// **'Postponed to {date}'**
  String postponedTo(String date);

  /// Button that marks a task done in one tap. Web catalogue: Fait.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get actionDone;

  /// Tooltip of the menu of a task on Today.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get actionMore;

  /// Closes a task without doing it this time. Web catalogue: Ignorer cette fois.
  ///
  /// In en, this message translates to:
  /// **'Skip this time'**
  String get actionSkip;

  /// Moves a task to a later day. Web catalogue: Reporter.
  ///
  /// In en, this message translates to:
  /// **'Postpone'**
  String get actionPostpone;

  /// Message of the undo bar after a task was marked done.
  ///
  /// In en, this message translates to:
  /// **'Done: {title}'**
  String doneMessage(String title);

  /// Message of the undo bar after a task was skipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped: {title}'**
  String skippedMessage(String title);

  /// Action of the undo bar: takes back the last done or skip. Web catalogue: Annuler.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// Button and title of the screen that creates a task. Web catalogue: Nouvelle tâche.
  ///
  /// In en, this message translates to:
  /// **'New task'**
  String get newTask;

  /// Button after a list of tasks that creates a task. Web catalogue: Ajouter une tâche.
  ///
  /// In en, this message translates to:
  /// **'Add a task'**
  String get addTask;

  /// Title of the screen of an existing task. Web catalogue: Tâche.
  ///
  /// In en, this message translates to:
  /// **'Task'**
  String get task;

  /// Field of the task form, the only one required. Web catalogue: Titre.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get taskTitle;

  /// Field of the task form. Web catalogue: Échéance.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get taskDueDate;

  /// Button of the task form that opens the calendar.
  ///
  /// In en, this message translates to:
  /// **'Choose a date'**
  String get taskChooseDate;

  /// Button of the task form that removes the due date.
  ///
  /// In en, this message translates to:
  /// **'Remove the date'**
  String get taskClearDate;

  /// Field of the task form. Web catalogue: Répétition.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get repeat;

  /// Choice of Repeat. Web catalogue: Une fois.
  ///
  /// In en, this message translates to:
  /// **'Once'**
  String get repeatOnce;

  /// Choice of Repeat. Web catalogue: Date fixe.
  ///
  /// In en, this message translates to:
  /// **'Fixed date'**
  String get repeatFixed;

  /// Choice of Repeat. Web catalogue: Après la dernière fois.
  ///
  /// In en, this message translates to:
  /// **'After the last time'**
  String get repeatAfterLast;

  /// Field of the task form: the interval of the repetition. Web catalogue: tous les.
  ///
  /// In en, this message translates to:
  /// **'Every'**
  String get repeatEvery;

  /// Unit of the repetition. Web catalogue: jours.
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get unitDays;

  /// Unit of the repetition. Web catalogue: semaines.
  ///
  /// In en, this message translates to:
  /// **'weeks'**
  String get unitWeeks;

  /// Unit of the repetition. Web catalogue: mois.
  ///
  /// In en, this message translates to:
  /// **'months'**
  String get unitMonths;

  /// Unit of the repetition. Web catalogue: ans.
  ///
  /// In en, this message translates to:
  /// **'years'**
  String get unitYears;

  /// Field of the task form. Web catalogue: Saison.
  ///
  /// In en, this message translates to:
  /// **'Season'**
  String get season;

  /// Choice of Season: no season.
  ///
  /// In en, this message translates to:
  /// **'Whole year'**
  String get seasonWholeYear;

  /// Choice of Season. Web catalogue: Printemps.
  ///
  /// In en, this message translates to:
  /// **'Spring'**
  String get seasonSpring;

  /// Choice of Season. Web catalogue: Été.
  ///
  /// In en, this message translates to:
  /// **'Summer'**
  String get seasonSummer;

  /// Choice of Season. Web catalogue: Automne.
  ///
  /// In en, this message translates to:
  /// **'Autumn'**
  String get seasonAutumn;

  /// Choice of Season. Web catalogue: Hiver.
  ///
  /// In en, this message translates to:
  /// **'Winter'**
  String get seasonWinter;

  /// Choice of Season, for a task whose season has its own months. Web catalogue: Mois personnalisés.
  ///
  /// In en, this message translates to:
  /// **'Custom months'**
  String get seasonCustom;

  /// Field of the task form. Web catalogue: Notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get taskNotes;

  /// Heading of the preview of the next five dates of a task that repeats.
  ///
  /// In en, this message translates to:
  /// **'Next dates'**
  String get taskNextDates;

  /// Heading of the past occurrences of a task. Web catalogue: Historique.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get taskHistory;

  /// A past occurrence that was done.
  ///
  /// In en, this message translates to:
  /// **'Done on {date}'**
  String historyDone(String date);

  /// A past occurrence that was skipped. Web catalogue: Ignorée.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get historySkipped;

  /// Button that saves a form. Web catalogue: Enregistrer.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Button that closes a dialog without change. Web catalogue: Annuler.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Button of the date or list picker of iOS that keeps the choice (design lot D5). The word iOS shows in that place: OK in French.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get pickerDone;

  /// Heading of the archived homes on the Homes screen.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get homesArchived;

  /// Button and title of the screen that creates a home.
  ///
  /// In en, this message translates to:
  /// **'New home'**
  String get newHome;

  /// Button after the list of homes that creates a home. Web catalogue: Ajouter un logement.
  ///
  /// In en, this message translates to:
  /// **'Add a home'**
  String get addHome;

  /// Field of the home form. Web catalogue: Nom.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get homeName;

  /// Field of the home form. Web catalogue: Devise.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get homeCurrency;

  /// Field of the home form: it drives the predefined seasons. Web catalogue: Hémisphère.
  ///
  /// In en, this message translates to:
  /// **'Hemisphere'**
  String get homeHemisphere;

  /// Choice of Hemisphere. Web catalogue: Nord.
  ///
  /// In en, this message translates to:
  /// **'Northern'**
  String get hemisphereNorth;

  /// Choice of Hemisphere. Web catalogue: Sud.
  ///
  /// In en, this message translates to:
  /// **'Southern'**
  String get hemisphereSouth;

  /// Button that archives a home: hidden from Today and the selector, read only.
  ///
  /// In en, this message translates to:
  /// **'Archive this home'**
  String get homeArchive;

  /// Button that brings an archived home back.
  ///
  /// In en, this message translates to:
  /// **'Bring this home back'**
  String get homeUnarchive;

  /// Shown on the settings of an archived home.
  ///
  /// In en, this message translates to:
  /// **'This home is archived: it is read only.'**
  String get homeArchivedNotice;

  /// Button that deletes a home, after its name is typed. Web catalogue: Supprimer.
  ///
  /// In en, this message translates to:
  /// **'Delete this home'**
  String get homeDelete;

  /// Title of the dialog that deletes a home.
  ///
  /// In en, this message translates to:
  /// **'Delete {home}?'**
  String homeDeleteTitle(String home);

  /// Body of the dialog that deletes a home.
  ///
  /// In en, this message translates to:
  /// **'Every task, room, item and photo of this home is deleted from this phone, for good. Type the name of the home to confirm.'**
  String get homeDeleteBody;

  /// Button of the dialog that deletes a home.
  ///
  /// In en, this message translates to:
  /// **'Delete for good'**
  String get homeDeleteConfirm;

  /// Name of the home made at the first start; the person can rename it.
  ///
  /// In en, this message translates to:
  /// **'My home'**
  String get firstHomeName;

  /// Error: the name of a home or the title of a task is empty.
  ///
  /// In en, this message translates to:
  /// **'Give it a name or a title.'**
  String get errTitleRequired;

  /// Error: a text is longer than allowed.
  ///
  /// In en, this message translates to:
  /// **'This text is too long.'**
  String get errTooLong;

  /// Error of the task form. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'This interval is out of range.'**
  String get errIntervalOutOfRange;

  /// Error of the task form. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'Give the first and the last month of the season.'**
  String get errSeasonMonths;

  /// Error of the task form. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'A task that repeats on a fixed date needs a date.'**
  String get errFixedNeedsDate;

  /// Error: a date too far away. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'Choose a date within 100 years of today.'**
  String get errDateOutOfRange;

  /// Error: a completion date in the future. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'The date cannot be in the future.'**
  String get errFutureDate;

  /// Error: a postponement to a past day. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'Choose a date that is not in the past.'**
  String get errPastDate;

  /// Error. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'This occurrence is already closed.'**
  String get errAlreadyClosed;

  /// Error. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'Only a task that was marked done or skipped can be undone.'**
  String get errNotClosed;

  /// Error of undo. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'The next occurrence has been changed since: it cannot be undone any more.'**
  String get errNextChanged;

  /// Error: a change in an archived home.
  ///
  /// In en, this message translates to:
  /// **'This home is archived: it is read only.'**
  String get errHomeArchived;

  /// Error of archive and delete.
  ///
  /// In en, this message translates to:
  /// **'The last active home can be neither archived nor deleted.'**
  String get errLastActiveHome;

  /// Error of the dialog that deletes a home.
  ///
  /// In en, this message translates to:
  /// **'Type the exact name of the home.'**
  String get errNameMismatch;

  /// Error of the home form. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'Use an ISO 4217 code, such as EUR.'**
  String get errCurrencyInvalid;

  /// Error: the row was deleted meanwhile.
  ///
  /// In en, this message translates to:
  /// **'This no longer exists.'**
  String get errNotFound;

  /// Pill of a task due today, on Today and on its screen (web: the pill "Today" of tasks/_due.html).
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get dueToday;

  /// Pill of a task due yesterday (web: "%(counter)s day late").
  ///
  /// In en, this message translates to:
  /// **'1 day late'**
  String get dayLate;

  /// Pill of a task due two days ago or more (web: "%(counter)s days late").
  ///
  /// In en, this message translates to:
  /// **'{count} days late'**
  String daysLate(int count);

  /// Kind of a room. Web catalogue: Salon.
  ///
  /// In en, this message translates to:
  /// **'Living room'**
  String get roomKindLiving;

  /// Kind of a room. Web catalogue: Cuisine.
  ///
  /// In en, this message translates to:
  /// **'Kitchen'**
  String get roomKindKitchen;

  /// Kind of a room. Web catalogue: Salle de bain.
  ///
  /// In en, this message translates to:
  /// **'Bathroom'**
  String get roomKindBathroom;

  /// Kind of a room. Web catalogue: Chambre.
  ///
  /// In en, this message translates to:
  /// **'Bedroom'**
  String get roomKindBedroom;

  /// Kind of a room. Web catalogue: Couloir.
  ///
  /// In en, this message translates to:
  /// **'Hallway'**
  String get roomKindHallway;

  /// Kind of a room. Web catalogue: Bureau.
  ///
  /// In en, this message translates to:
  /// **'Office'**
  String get roomKindOffice;

  /// Kind of a room. Web catalogue: Local technique.
  ///
  /// In en, this message translates to:
  /// **'Utility room'**
  String get roomKindUtility;

  /// Kind of a room. Web catalogue: Garage.
  ///
  /// In en, this message translates to:
  /// **'Garage'**
  String get roomKindGarage;

  /// Kind of a room. Web catalogue: Cave.
  ///
  /// In en, this message translates to:
  /// **'Cellar'**
  String get roomKindCellar;

  /// Kind of a room. Web catalogue: Grenier.
  ///
  /// In en, this message translates to:
  /// **'Attic'**
  String get roomKindAttic;

  /// Kind of a room. Web catalogue: Extérieur.
  ///
  /// In en, this message translates to:
  /// **'Outdoor'**
  String get roomKindOutdoor;

  /// Kind of a room. Web catalogue: Autre.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get roomKindOther;

  /// Kind of an item. Web catalogue: Équipement.
  ///
  /// In en, this message translates to:
  /// **'Equipment'**
  String get itemKindEquipment;

  /// Kind of an item. Web catalogue: Surface.
  ///
  /// In en, this message translates to:
  /// **'Surface'**
  String get itemKindSurface;

  /// Trade of a contractor. Web catalogue: Plombier.
  ///
  /// In en, this message translates to:
  /// **'Plumber'**
  String get tradePlumber;

  /// Trade of a contractor. Web catalogue: Électricien.
  ///
  /// In en, this message translates to:
  /// **'Electrician'**
  String get tradeElectrician;

  /// Trade of a contractor. Web catalogue: Chauffagiste.
  ///
  /// In en, this message translates to:
  /// **'Heating engineer'**
  String get tradeHeatingEngineer;

  /// Trade of a contractor. Web catalogue: Couvreur.
  ///
  /// In en, this message translates to:
  /// **'Roofer'**
  String get tradeRoofer;

  /// Trade of a contractor. Web catalogue: Menuisier.
  ///
  /// In en, this message translates to:
  /// **'Carpenter'**
  String get tradeCarpenter;

  /// Trade of a contractor. Web catalogue: Peintre.
  ///
  /// In en, this message translates to:
  /// **'Painter'**
  String get tradePainter;

  /// Trade of a contractor. Web catalogue: Maçon.
  ///
  /// In en, this message translates to:
  /// **'Mason'**
  String get tradeMason;

  /// Trade of a contractor. Web catalogue: Jardinier.
  ///
  /// In en, this message translates to:
  /// **'Gardener'**
  String get tradeGardener;

  /// Trade of a contractor. Web catalogue: Serrurier.
  ///
  /// In en, this message translates to:
  /// **'Locksmith'**
  String get tradeLocksmith;

  /// Trade of a contractor. Web catalogue: Ramoneur.
  ///
  /// In en, this message translates to:
  /// **'Chimney sweep'**
  String get tradeChimneySweep;

  /// Trade of a contractor. Web catalogue: Autre.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get tradeOther;

  /// Category of a photo. Web catalogue: Général.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get photoCategoryGeneral;

  /// Category of a photo. Web catalogue: Derrière les murs.
  ///
  /// In en, this message translates to:
  /// **'Behind the walls'**
  String get photoCategoryBehindWalls;

  /// Category of a photo. Web catalogue: Avant les travaux.
  ///
  /// In en, this message translates to:
  /// **'Before the work'**
  String get photoCategoryBefore;

  /// Category of a photo. Web catalogue: Après les travaux.
  ///
  /// In en, this message translates to:
  /// **'After the work'**
  String get photoCategoryAfter;

  /// Category of a photo. Web catalogue: Autre.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get photoCategoryOther;

  /// Label of the name field of a room, an item or a contractor.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get fieldName;

  /// Label of the kind of a room or an item. Web catalogue: Type.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get fieldType;

  /// Label of a notes field. Web catalogue: Notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get fieldNotes;

  /// Button that opens the form of what is shown. Web catalogue: Modifier.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// Button that deletes what is shown. Web catalogue: Supprimer.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// Heading of the tasks of a room, an item or a contractor. Web catalogue: Tâches.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get tasks;

  /// Shown when a room or an item has no task.
  ///
  /// In en, this message translates to:
  /// **'No task yet.'**
  String get tasksEmpty;

  /// Button that creates a room. Web catalogue: Ajouter une pièce.
  ///
  /// In en, this message translates to:
  /// **'Add a room'**
  String get addRoom;

  /// Title of the form that creates a room.
  ///
  /// In en, this message translates to:
  /// **'New room'**
  String get newRoom;

  /// Title of the screen of a room and label of the room of a task. Web catalogue: Pièce.
  ///
  /// In en, this message translates to:
  /// **'Room'**
  String get room;

  /// Shown when a home has no room. Web catalogue: Aucune pièce pour l'instant.
  ///
  /// In en, this message translates to:
  /// **'No room yet.'**
  String get roomsEmpty;

  /// Second line of a room in the list: its kind and how many items it has.
  ///
  /// In en, this message translates to:
  /// **'{kind} · {count, plural, one{{count} item} other{{count} items}}'**
  String roomSummary(String kind, int count);

  /// Button that opens the form of a room. Web catalogue: Modifier la pièce.
  ///
  /// In en, this message translates to:
  /// **'Edit the room'**
  String get editRoom;

  /// Button and title of the confirmation that deletes a room. Web catalogue: Supprimer la pièce.
  ///
  /// In en, this message translates to:
  /// **'Delete the room'**
  String get deleteRoom;

  /// Text of the confirmation that deletes a room.
  ///
  /// In en, this message translates to:
  /// **'The room, its items and their photos are deleted from this phone. Its tasks are kept, with no room.'**
  String get deleteRoomBody;

  /// Heading of what was used and fitted in a room. Web catalogue: Mémoire de la pièce.
  ///
  /// In en, this message translates to:
  /// **'Room memory'**
  String get roomMemory;

  /// Shown when a room has no memory. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'Nothing noted yet: paint, floor and wall coverings, and what runs behind the walls.'**
  String get roomMemoryEmpty;

  /// Button of the memory of a room: opens its form. Web catalogue: Modifier la mémoire.
  ///
  /// In en, this message translates to:
  /// **'Edit the memory'**
  String get editMemory;

  /// Field of the room memory. Web catalogue: Couleur de la peinture.
  ///
  /// In en, this message translates to:
  /// **'Paint colour'**
  String get paintColour;

  /// Field of the room memory. Web catalogue: Marque de la peinture.
  ///
  /// In en, this message translates to:
  /// **'Paint brand'**
  String get paintBrand;

  /// Field of the room memory. Web catalogue: Référence de la peinture.
  ///
  /// In en, this message translates to:
  /// **'Paint reference'**
  String get paintReference;

  /// Field of the room memory. Web catalogue: Lot de la peinture.
  ///
  /// In en, this message translates to:
  /// **'Paint batch'**
  String get paintBatch;

  /// Field of the room memory. Web catalogue: Revêtement de sol.
  ///
  /// In en, this message translates to:
  /// **'Floor covering'**
  String get floorCovering;

  /// Field of the room memory. Web catalogue: Revêtement de mur.
  ///
  /// In en, this message translates to:
  /// **'Wall covering'**
  String get wallCovering;

  /// Field of the room memory. Web catalogue: Notes de mémoire.
  ///
  /// In en, this message translates to:
  /// **'Memory notes'**
  String get memoryNotes;

  /// Heading of the items of a room. Web catalogue: Éléments.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get items;

  /// Button that creates an item. Web catalogue: Ajouter un élément.
  ///
  /// In en, this message translates to:
  /// **'Add an item'**
  String get addItem;

  /// Shown when a room has no item. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'No item in this room yet.'**
  String get itemsEmpty;

  /// Title of the form that creates an item.
  ///
  /// In en, this message translates to:
  /// **'New item'**
  String get newItem;

  /// Title of the screen of an item. Web catalogue: Élément.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get item;

  /// Button that opens the form of an item. Web catalogue: Modifier l'élément.
  ///
  /// In en, this message translates to:
  /// **'Edit the item'**
  String get editItem;

  /// Button and title of the confirmation that deletes an item. Web catalogue: Supprimer l'élément.
  ///
  /// In en, this message translates to:
  /// **'Delete the item'**
  String get deleteItem;

  /// Text of the confirmation that deletes an item.
  ///
  /// In en, this message translates to:
  /// **'The item and its photos are deleted from this phone. Its tasks are kept, with no item.'**
  String get deleteItemBody;

  /// Field of an item.
  ///
  /// In en, this message translates to:
  /// **'Brand'**
  String get itemBrand;

  /// Field of an item.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get itemModel;

  /// Line of an item that has a brand or a model. Web catalogue: Marque, modèle.
  ///
  /// In en, this message translates to:
  /// **'Brand, model'**
  String get itemBrandModel;

  /// Field of an item. Web catalogue: Numéro de série.
  ///
  /// In en, this message translates to:
  /// **'Serial number'**
  String get itemSerial;

  /// Field of an item. Web catalogue: Posé le.
  ///
  /// In en, this message translates to:
  /// **'Installed on'**
  String get itemInstalledOn;

  /// Field of an item. Web catalogue: fin de garantie.
  ///
  /// In en, this message translates to:
  /// **'Warranty ends on'**
  String get itemWarrantyEndsOn;

  /// Line of an item that has a warranty. Web catalogue: Garantie.
  ///
  /// In en, this message translates to:
  /// **'Warranty'**
  String get itemWarranty;

  /// Pill of an item whose warranty ended. Web catalogue: terminée le.
  ///
  /// In en, this message translates to:
  /// **'ended on {date}'**
  String warrantyEnded(String date);

  /// Pill of an item under warranty. Web catalogue: jusqu'au.
  ///
  /// In en, this message translates to:
  /// **'until {date}'**
  String warrantyUntil(String date);

  /// Heading of the contract of an item. Web catalogue: Contrat d'entretien.
  ///
  /// In en, this message translates to:
  /// **'Maintenance contract'**
  String get maintenanceContract;

  /// Field of the contract of an item: one of the contractors of the home.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get contractProvider;

  /// Choice of no contractor.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get contractNone;

  /// Field of the contract of an item.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get contractNumber;

  /// Field of the contract of an item.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get contractLink;

  /// Heading of the links of an item. Web catalogue: Liens.
  ///
  /// In en, this message translates to:
  /// **'Links'**
  String get links;

  /// Field of a link.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get linkLabel;

  /// Field of a link: the web address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get linkAddress;

  /// Button that adds a link to an item.
  ///
  /// In en, this message translates to:
  /// **'Add a link'**
  String get addLink;

  /// Button that removes a link of an item.
  ///
  /// In en, this message translates to:
  /// **'Remove the link'**
  String get removeLink;

  /// Heading of the photos of a room or an item. Web catalogue: Photos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get photos;

  /// Button that adds a photo. Web catalogue: Ajouter une photo.
  ///
  /// In en, this message translates to:
  /// **'Add a photo'**
  String get addPhoto;

  /// Choice of the camera.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get photoTake;

  /// Choice of the gallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from the gallery'**
  String get photoPick;

  /// Shown when a room or an item has no photo. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'No photo yet.'**
  String get photosEmpty;

  /// Spoken label of a photo in the grid.
  ///
  /// In en, this message translates to:
  /// **'Photo, {category}'**
  String photoLabel(String category);

  /// Field of a photo. Web catalogue: Catégorie.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get photoCategoryField;

  /// Field of a photo. Web catalogue: Légende.
  ///
  /// In en, this message translates to:
  /// **'Caption'**
  String get photoCaption;

  /// Button that deletes a photo.
  ///
  /// In en, this message translates to:
  /// **'Delete the photo'**
  String get photoDelete;

  /// Message after a photo was deleted.
  ///
  /// In en, this message translates to:
  /// **'Photo deleted.'**
  String get photoDeleted;

  /// Placeholder of a photo whose file is not on this phone.
  ///
  /// In en, this message translates to:
  /// **'Photo not on this phone'**
  String get photoNotHere;

  /// Message when the person refused the camera or the gallery.
  ///
  /// In en, this message translates to:
  /// **'Housecairn is not allowed to use the camera or the photos. You can allow it in the settings of your phone.'**
  String get photoDenied;

  /// Message when the phone has no camera.
  ///
  /// In en, this message translates to:
  /// **'This phone has no camera to use. You can pick a photo from the gallery instead.'**
  String get photoNoCamera;

  /// Entry of More and title of the screen of contractors. Web catalogue: Intervenants.
  ///
  /// In en, this message translates to:
  /// **'Contractors'**
  String get contractors;

  /// Shown when a home has no contractor. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'No contractor yet. People and companies who work in this home, with their trade and how to reach them, are kept here.'**
  String get contractorsEmpty;

  /// Button that creates a contractor. Web catalogue: Ajouter un intervenant.
  ///
  /// In en, this message translates to:
  /// **'Add a contractor'**
  String get addContractor;

  /// Title of the form that creates a contractor.
  ///
  /// In en, this message translates to:
  /// **'New contractor'**
  String get newContractor;

  /// Title of the screen of a contractor.
  ///
  /// In en, this message translates to:
  /// **'Contractor'**
  String get contractor;

  /// Field of a contractor. Web catalogue: Métier.
  ///
  /// In en, this message translates to:
  /// **'Trade'**
  String get contractorTrade;

  /// Field of a contractor with the trade Other. Web catalogue: quel métier.
  ///
  /// In en, this message translates to:
  /// **'Which trade'**
  String get contractorTradeOther;

  /// Field of a contractor. Web catalogue: Téléphone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get contractorPhone;

  /// Field of a contractor. Web catalogue: Adresse e-mail.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get contractorEmail;

  /// Field of a contractor. Web catalogue: Adresse.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get contractorAddress;

  /// Field of a contractor. Web catalogue: Note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get contractorNote;

  /// Button that calls a contractor.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get contractorCall;

  /// Button that writes to a contractor.
  ///
  /// In en, this message translates to:
  /// **'Send an e-mail'**
  String get contractorWrite;

  /// Shown when no task names a contractor. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'No task is linked to this contractor.'**
  String get contractorNoTasks;

  /// Message when the phone has no app to call or to write.
  ///
  /// In en, this message translates to:
  /// **'Nothing on this phone can open this.'**
  String get contractorCannotOpen;

  /// Button and title of the confirmation that deletes a contractor.
  ///
  /// In en, this message translates to:
  /// **'Delete the contractor'**
  String get deleteContractor;

  /// Text of the confirmation that deletes a contractor.
  ///
  /// In en, this message translates to:
  /// **'The contractor is deleted from this phone. The items and tasks that named them are kept, with no contractor.'**
  String get deleteContractorBody;

  /// Entry of More and title of the screen of task templates. Web catalogue: Ajouter depuis un modèle.
  ///
  /// In en, this message translates to:
  /// **'Add from a template'**
  String get addFromTemplate;

  /// Introduction of the screen of task templates.
  ///
  /// In en, this message translates to:
  /// **'Common tasks of a home, with an indicative interval and its source. Tick those you need: each becomes a task of the current home, which you can change afterwards.'**
  String get templatesIntro;

  /// Field of the screen of task templates: the room the tasks are attached to.
  ///
  /// In en, this message translates to:
  /// **'Room (optional)'**
  String get templatesRoom;

  /// Choice of no room.
  ///
  /// In en, this message translates to:
  /// **'No room'**
  String get templatesNoRoom;

  /// Field of the screen of task templates.
  ///
  /// In en, this message translates to:
  /// **'First due date (optional)'**
  String get templatesDue;

  /// Button of the screen of task templates. Web catalogue: Ajouter les tâches.
  ///
  /// In en, this message translates to:
  /// **'Add the tasks'**
  String get templatesAdd;

  /// Message when no template is ticked.
  ///
  /// In en, this message translates to:
  /// **'Tick at least one template.'**
  String get templatesNoneTicked;

  /// Message after tasks were made from templates.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 task added.} other{{count} tasks added.}}'**
  String templatesAdded(int count);

  /// Mention of a template that is the rule of one country. Web catalogue: règle de.
  ///
  /// In en, this message translates to:
  /// **'rule of {region}'**
  String templateRegion(String region);

  /// Interval of a template. Web catalogue (tasks): tous les jours, tous les %(count)s jours.
  ///
  /// In en, this message translates to:
  /// **'every {count, plural, one{day} other{{count} days}}'**
  String templateEveryDays(int count);

  /// Interval of a template. Web catalogue (tasks): toutes les semaines, toutes les %(count)s semaines.
  ///
  /// In en, this message translates to:
  /// **'every {count, plural, one{week} other{{count} weeks}}'**
  String templateEveryWeeks(int count);

  /// Interval of a template. Web catalogue (tasks): tous les mois, tous les %(count)s mois.
  ///
  /// In en, this message translates to:
  /// **'every {count, plural, one{month} other{{count} months}}'**
  String templateEveryMonths(int count);

  /// Interval of a template. Web catalogue (tasks): tous les ans, tous les %(count)s ans.
  ///
  /// In en, this message translates to:
  /// **'every {count, plural, one{year} other{{count} years}}'**
  String templateEveryYears(int count);

  /// Link to the source of the interval of a template. Web catalogue (tasks): source.
  ///
  /// In en, this message translates to:
  /// **'source'**
  String get templateSourceLink;

  /// Line of the notes of a task made from a template. Web catalogue: Matériel.
  ///
  /// In en, this message translates to:
  /// **'Material: {list}.'**
  String templateMaterial(String list);

  /// Line of the notes of a task made from a template. Web catalogue: Intervalle d'après.
  ///
  /// In en, this message translates to:
  /// **'Interval from: {title}, {url}'**
  String templateSource(String title, String url);

  /// Entry of More: notifications of the tasks to do.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get reminders;

  /// Explains reminders on the Reminders row.
  ///
  /// In en, this message translates to:
  /// **'The phone reminds you the day before a task is due, at 8:00, and again until it is done. Nothing is sent from the phone.'**
  String get remindersExplain;

  /// Message when the person refused notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications are not allowed. You can allow them in the settings of your phone.'**
  String get remindersDenied;

  /// Title of a reminder when the family has two homes or more.
  ///
  /// In en, this message translates to:
  /// **'{home}: {task}'**
  String reminderTitleHome(String home, String task);

  /// Title of the daily summary of the tasks that have no reminder of their own.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 more task to do} other{{count} more tasks to do}}'**
  String reminderSummaryTitle(int count);

  /// Line of the daily summary: the tasks of one home.
  ///
  /// In en, this message translates to:
  /// **'{home}: {count, plural, one{1 task} other{{count} tasks}}'**
  String reminderSummaryLineHome(String home, int count);

  /// Line of the daily summary with one home.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 task} other{{count} tasks}}'**
  String reminderSummaryLine(int count);

  /// Name of the notification channel on Android.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get remindersChannel;

  /// Message of a refusal. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'Digits, spaces and + ( ) - . / only.'**
  String get errPhoneInvalid;

  /// Message of a refusal. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get errEmailInvalid;

  /// Message of a refusal. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'Enter a web address that starts with http:// or https://.'**
  String get errUrlInvalid;

  /// Message of a refusal. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'At most 10 links.'**
  String get errTooManyLinks;

  /// Message of a refusal. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'Say which trade.'**
  String get errTradeOther;

  /// Message of a refusal. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'Choose a value from the list.'**
  String get errChoiceInvalid;

  /// Message of a refusal. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'This is not in this home.'**
  String get errNotInHome;

  /// Message of a refusal. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'At most 30 photos here.'**
  String get errTooManyPhotos;

  /// Message of a refusal. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'This file is not a photo the app can read.'**
  String get errPhotoUnreadable;

  /// Message of a refusal. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'This photo is too large (20 MiB at most).'**
  String get errPhotoTooLarge;

  /// Refusal: a quantity or an amount that is not a number of the model (max_digits 10, decimal_places 2).
  ///
  /// In en, this message translates to:
  /// **'Give a number, with at most two decimals.'**
  String get errQuantityInvalid;

  /// Web catalogue (stock or tasks): La quantité doit être supérieure à zéro.
  ///
  /// In en, this message translates to:
  /// **'The quantity must be more than zero.'**
  String get errQuantityNotPositive;

  /// Web catalogue (stock or tasks): Il n'y en a que %(available)s en stock.
  ///
  /// In en, this message translates to:
  /// **'Only {available} in stock.'**
  String errStockShort(String available);

  /// Web catalogue (stock or tasks): Dites de quelle unité il s'agit.
  ///
  /// In en, this message translates to:
  /// **'Say which unit.'**
  String get errUnitOther;

  /// Web catalogue (stock or tasks): Cet article figure déjà sur la tâche.
  ///
  /// In en, this message translates to:
  /// **'This stock item is already listed on the task.'**
  String get errMaterialListed;

  /// Web catalogue (stock or tasks): Une tâche liste %(max)s articles au plus.
  ///
  /// In en, this message translates to:
  /// **'A task lists at most 50 stock items.'**
  String get errTooManyMaterials;

  /// Title of the stock section, a tab of Rooms as on the web. Web catalogue (stock or tasks): Matériel.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get stock;

  /// Web catalogue (stock or tasks): Rechercher par nom, référence ou fournisseur.
  ///
  /// In en, this message translates to:
  /// **'Search by name, reference or supplier'**
  String get stockSearch;

  /// Tab of the stock list: every article, beside Low stock. Web catalogue (stock or tasks): Tous.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get stockTabAll;

  /// Web catalogue (stock or tasks): Aucun article pour l'instant.
  ///
  /// In en, this message translates to:
  /// **'No stock item yet.'**
  String get stockEmpty;

  /// Web catalogue (stock or tasks): Aucun article ne correspond.
  ///
  /// In en, this message translates to:
  /// **'No stock item matches.'**
  String get stockNoMatch;

  /// Web catalogue (stock or tasks): Ajouter un article.
  ///
  /// In en, this message translates to:
  /// **'Add a stock item'**
  String get addArticle;

  /// Web catalogue (stock or tasks): Ajouter l'article.
  ///
  /// In en, this message translates to:
  /// **'Add the stock item'**
  String get addArticleButton;

  /// Web catalogue (stock or tasks): Modifier l'article.
  ///
  /// In en, this message translates to:
  /// **'Edit the stock item'**
  String get editArticle;

  /// Web catalogue (stock or tasks): Supprimer l'article.
  ///
  /// In en, this message translates to:
  /// **'Delete the stock item'**
  String get deleteArticle;

  /// Web catalogue (stock or tasks): L'article, ses fournisseurs et ses mouvements disparaissent des écrans.
  ///
  /// In en, this message translates to:
  /// **'The stock item, its suppliers and its movements disappear from the screens.'**
  String get deleteArticleBody;

  /// Web catalogue (stock or tasks): Stock bas.
  ///
  /// In en, this message translates to:
  /// **'Low stock'**
  String get articleLowStock;

  /// Web catalogue (stock or tasks): Seuil.
  ///
  /// In en, this message translates to:
  /// **'Threshold'**
  String get articleThreshold;

  /// Web catalogue (stock or tasks): Le stock est signalé quand il descend à cette quantité ou en dessous.
  ///
  /// In en, this message translates to:
  /// **'The stock is flagged when it falls to this quantity or below.'**
  String get articleThresholdHelp;

  /// Web catalogue (stock or tasks): Prix unitaire.
  ///
  /// In en, this message translates to:
  /// **'Unit price'**
  String get articleUnitPrice;

  /// Web catalogue (stock or tasks): Ce que coûte une unité, pour prévoir le coût des tâches qui l'utilisent. The app names the currency of the home.
  ///
  /// In en, this message translates to:
  /// **'What one unit costs, in {currency}, to plan the cost of the tasks that use it.'**
  String articleUnitPriceHelp(String currency);

  /// Web catalogue (stock or tasks): Référence fabricant.
  ///
  /// In en, this message translates to:
  /// **'Manufacturer reference'**
  String get articleReference;

  /// Web catalogue (stock or tasks): Dimensions.
  ///
  /// In en, this message translates to:
  /// **'Dimensions'**
  String get articleDimensions;

  /// Web catalogue (stock or tasks): Emplacement de rangement.
  ///
  /// In en, this message translates to:
  /// **'Storage location'**
  String get articleStorage;

  /// Web catalogue (stock or tasks): Par exemple : garage, deuxième étagère.
  ///
  /// In en, this message translates to:
  /// **'For example: garage, second shelf.'**
  String get articleStorageHelp;

  /// Web catalogue (stock or tasks): unité.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get articleUnit;

  /// Web catalogue (stock or tasks): quelle unité.
  ///
  /// In en, this message translates to:
  /// **'Which unit'**
  String get articleUnitOther;

  /// Web catalogue (stock or tasks): Seulement avec l'unité Autre. Exemple : sac.
  ///
  /// In en, this message translates to:
  /// **'Only with the unit Other. Example: bag.'**
  String get articleUnitOtherHelp;

  /// Web catalogue (stock or tasks): Éléments compatibles.
  ///
  /// In en, this message translates to:
  /// **'Compatible items'**
  String get articleCompatible;

  /// Web catalogue (stock or tasks): L'équipement concerné, par exemple la chaudière pour laquelle un filtre est fait.
  ///
  /// In en, this message translates to:
  /// **'The equipment this fits, such as the boiler a filter is made for.'**
  String get articleCompatibleHelp;

  /// Web catalogue (stock or tasks): Aucun élément compatible choisi.
  ///
  /// In en, this message translates to:
  /// **'No compatible item chosen.'**
  String get articleNoCompatible;

  /// Web catalogue (stock or tasks): Où il sert, en plus des pièces de l'équipement auquel il convient.
  ///
  /// In en, this message translates to:
  /// **'Where it is used, besides the rooms of the equipment it fits.'**
  String get articleRoomsHelp;

  /// Web catalogue (stock or tasks): Demandé par des tâches.
  ///
  /// In en, this message translates to:
  /// **'Needed by tasks'**
  String get articleTasks;

  /// The empty choice of the unit list (a dash on the web).
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get unitNone;

  /// Web catalogue (stock or tasks): Pièce.
  ///
  /// In en, this message translates to:
  /// **'Piece'**
  String get unitPieceChoice;

  /// Web catalogue (stock or tasks): Litre.
  ///
  /// In en, this message translates to:
  /// **'Litre'**
  String get unitLitreChoice;

  /// Web catalogue (stock or tasks): Mètre.
  ///
  /// In en, this message translates to:
  /// **'Metre'**
  String get unitMetreChoice;

  /// Web catalogue (stock or tasks): Kilogramme.
  ///
  /// In en, this message translates to:
  /// **'Kilogram'**
  String get unitKilogramChoice;

  /// Web catalogue (stock or tasks): Rouleau.
  ///
  /// In en, this message translates to:
  /// **'Roll'**
  String get unitRollChoice;

  /// Web catalogue (stock or tasks): Boîte.
  ///
  /// In en, this message translates to:
  /// **'Box'**
  String get unitBoxChoice;

  /// Web catalogue (stock or tasks): Autre.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get unitOtherChoice;

  /// Unit after a quantity. Web catalogue (stock or tasks): pièce / pièces.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{piece} other{pieces}}'**
  String unitPiece(int count);

  /// Unit after a quantity. Web catalogue (stock or tasks): litre / litres.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{litre} other{litres}}'**
  String unitLitre(int count);

  /// Unit after a quantity. Web catalogue (stock or tasks): mètre / mètres.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{metre} other{metres}}'**
  String unitMetre(int count);

  /// Unit after a quantity. Web catalogue (stock or tasks): kilogramme / kilogrammes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{kilogram} other{kilograms}}'**
  String unitKilogram(int count);

  /// Unit after a quantity. Web catalogue (stock or tasks): rouleau / rouleaux.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{roll} other{rolls}}'**
  String unitRoll(int count);

  /// Unit after a quantity. Web catalogue (stock or tasks): boîte / boîtes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{box} other{boxes}}'**
  String unitBox(int count);

  /// Web catalogue (stock or tasks): Enregistrer un mouvement.
  ///
  /// In en, this message translates to:
  /// **'Record a movement'**
  String get recordMovement;

  /// Web catalogue (stock or tasks): Quantité.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get movementQuantity;

  /// Web catalogue (stock or tasks): Date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get movementDate;

  /// Web catalogue (stock or tasks): Note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get movementNote;

  /// Web catalogue (stock or tasks): Ajouter au stock.
  ///
  /// In en, this message translates to:
  /// **'Add to stock'**
  String get movementEntryAction;

  /// Web catalogue (stock or tasks): Sortir du stock.
  ///
  /// In en, this message translates to:
  /// **'Take from stock'**
  String get movementExitAction;

  /// Web catalogue (stock or tasks): Fixer le compte.
  ///
  /// In en, this message translates to:
  /// **'Set the count'**
  String get movementInventoryAction;

  /// Web catalogue (stock or tasks): « Fixer le compte » indique ce que vous avez compté sur l'étagère ; le stock est corrigé en conséquence.
  ///
  /// In en, this message translates to:
  /// **'Set the count states what you counted on the shelf; the stock is corrected to it.'**
  String get movementHelp;

  /// Web catalogue (stock or tasks): Mouvement enregistré.
  ///
  /// In en, this message translates to:
  /// **'Movement recorded.'**
  String get movementRecorded;

  /// Web catalogue (stock or tasks): Mouvements.
  ///
  /// In en, this message translates to:
  /// **'Movements'**
  String get movements;

  /// Web catalogue (stock or tasks): Aucun mouvement pour l'instant.
  ///
  /// In en, this message translates to:
  /// **'No movement yet.'**
  String get movementsEmpty;

  /// Web catalogue (stock or tasks): Entrée.
  ///
  /// In en, this message translates to:
  /// **'Entry'**
  String get movementEntry;

  /// Web catalogue (stock or tasks): Sortie.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get movementExit;

  /// Web catalogue (stock or tasks): Inventaire.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get movementInventory;

  /// Web catalogue (stock or tasks): compté : %(count)s.
  ///
  /// In en, this message translates to:
  /// **'counted {count}'**
  String movementCounted(String count);

  /// Web catalogue (stock or tasks): Fournisseurs.
  ///
  /// In en, this message translates to:
  /// **'Suppliers'**
  String get suppliers;

  /// Web catalogue (stock or tasks): Aucun fournisseur pour l'instant.
  ///
  /// In en, this message translates to:
  /// **'No supplier yet.'**
  String get suppliersEmpty;

  /// Web catalogue (stock or tasks): Ajouter un fournisseur.
  ///
  /// In en, this message translates to:
  /// **'Add a supplier'**
  String get addSupplier;

  /// Web catalogue (stock or tasks): Ajouter le fournisseur.
  ///
  /// In en, this message translates to:
  /// **'Add the supplier'**
  String get addSupplierButton;

  /// Web catalogue (stock or tasks): Modifier le fournisseur.
  ///
  /// In en, this message translates to:
  /// **'Edit the supplier'**
  String get editSupplier;

  /// Label of the edit button of a supplier, with its name (the web adds it as hidden text).
  ///
  /// In en, this message translates to:
  /// **'Edit the supplier {name}'**
  String editSupplierOf(String name);

  /// Web catalogue (stock or tasks): Supprimer le fournisseur.
  ///
  /// In en, this message translates to:
  /// **'Delete the supplier'**
  String get deleteSupplier;

  /// Web catalogue (stock or tasks): Le fournisseur disparaît de l'article.
  ///
  /// In en, this message translates to:
  /// **'The supplier disappears from the stock item.'**
  String get deleteSupplierBody;

  /// Web catalogue (stock or tasks): Référence fournisseur.
  ///
  /// In en, this message translates to:
  /// **'Supplier reference'**
  String get supplierReference;

  /// Web catalogue (stock or tasks): Dernier prix payé.
  ///
  /// In en, this message translates to:
  /// **'Last price paid'**
  String get supplierLastPrice;

  /// Web catalogue (stock or tasks): Lien d'achat.
  ///
  /// In en, this message translates to:
  /// **'Purchase link'**
  String get supplierUrl;

  /// Web catalogue (stock or tasks): Le prix est en %(currency)s, la devise du logement. Le lien est seulement enregistré : HouseCairn ne l'ouvre jamais.
  ///
  /// In en, this message translates to:
  /// **'The price is in {currency}, the currency of the home. The link is only stored: Housecairn never opens it.'**
  String supplierHelp(String currency);

  /// Web catalogue (stock or tasks): Fournitures.
  ///
  /// In en, this message translates to:
  /// **'Materials'**
  String get materials;

  /// Web catalogue (stock or tasks): Aucun article demandé.
  ///
  /// In en, this message translates to:
  /// **'No stock item needed.'**
  String get materialsEmpty;

  /// Web catalogue (stock or tasks): Marquer la tâche faite prend ces quantités dans le stock ; annuler les remet.
  ///
  /// In en, this message translates to:
  /// **'Marking the task done takes these quantities from the stock; undoing puts them back.'**
  String get materialsHelp;

  /// Web catalogue (stock or tasks): demande %(needed)s · %(stocked)s en stock.
  ///
  /// In en, this message translates to:
  /// **'needs {needed} · {stocked} in stock'**
  String materialNeeds(String needed, String stocked);

  /// Web catalogue (stock or tasks): Stock insuffisant.
  ///
  /// In en, this message translates to:
  /// **'Not enough in stock'**
  String get materialShort;

  /// Web catalogue (stock or tasks): Article.
  ///
  /// In en, this message translates to:
  /// **'Stock item'**
  String get materialArticle;

  /// Web catalogue (stock or tasks): Ajouter l'article (task materials).
  ///
  /// In en, this message translates to:
  /// **'Add the stock item'**
  String get addMaterial;

  /// Label of the button that removes an article from a task.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String removeMaterial(String name);

  /// Shown on a task when the home has no stock item to choose.
  ///
  /// In en, this message translates to:
  /// **'The stock of this home has no item yet: add one in Rooms, Stock.'**
  String get materialsNoArticle;

  /// Web catalogue (stock or tasks): Stock insuffisant, le stock est à zéro : %(list)s.
  ///
  /// In en, this message translates to:
  /// **'Not enough in stock, the stock is at zero: {list}.'**
  String stockShortAfterDone(String list);

  /// Visible text of the button that removes an article from a task; its accessible label names the article (removeMaterial).
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// Title of the first-start screen, above the three ways to use the app.
  ///
  /// In en, this message translates to:
  /// **'How do you want to use Housecairn?'**
  String get waysTitle;

  /// Button of the first-start screen: starts with the selected way.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get waysContinue;

  /// Heading of the group of More that shows the way the app is used, and the two others.
  ///
  /// In en, this message translates to:
  /// **'How you use Housecairn'**
  String get waysGroup;

  /// First way to use the app: everything stays on the phone.
  ///
  /// In en, this message translates to:
  /// **'Alone on this phone'**
  String get wayAloneTitle;

  /// Explains the first way (alone on this phone).
  ///
  /// In en, this message translates to:
  /// **'Your homes stay on this phone. Nothing leaves the phone, except a product\'s barcode to open product databases when you allow it. You can turn on sharing later.'**
  String get wayAloneText;

  /// Second way to use the app: sync through the end-to-end encrypted relay.
  ///
  /// In en, this message translates to:
  /// **'Family sync'**
  String get wayFamilyTitle;

  /// Explains the second way (family sync through the relay). The relay cannot read the data.
  ///
  /// In en, this message translates to:
  /// **'Share your homes with the phones of your family. Everything is encrypted on your phones before it leaves them: our server cannot read it. The hosted relay is paid by a subscription; a relay you run yourself is free.'**
  String get wayFamilyText;

  /// Third way to use the app: the person's own Housecairn server, web application or Home Assistant add-on.
  ///
  /// In en, this message translates to:
  /// **'My Housecairn server'**
  String get wayServerTitle;

  /// Explains the third way (my Housecairn server). Must say that the server stores and can read the homes, that all the homes of the phone are kept on it, and that a one-time purchase unlocks the way. Never a price.
  ///
  /// In en, this message translates to:
  /// **'Use the homes of your own Housecairn, the web application or the Home Assistant add-on. Your server stores your homes and can read them, like its web pages do. Everything of this phone is kept on the server; a one-time purchase unlocks it.'**
  String get wayServerText;

  /// Label of a way to use the app that is not available yet.
  ///
  /// In en, this message translates to:
  /// **'Coming later'**
  String get wayComingLater;

  /// Label of the way to use the app that this phone is in.
  ///
  /// In en, this message translates to:
  /// **'In use'**
  String get wayInUse;

  /// Web catalogue (projects, budget or reports): Indiquez un montant, par exemple 1250,50.
  ///
  /// In en, this message translates to:
  /// **'Give an amount of money, such as 1250.50.'**
  String get errMoneyInvalid;

  /// Web catalogue (core forms): Saisissez un nombre avec un point comme séparateur décimal, par exemple 12.5.
  ///
  /// In en, this message translates to:
  /// **'Enter a number with a point as the decimal mark, for example 12.5.'**
  String get errDecimalMark;

  /// Web catalogue (projects, budget or reports): Choisissez la ligne de budget sur laquelle le devis est engagé.
  ///
  /// In en, this message translates to:
  /// **'Choose the budget line the quote is committed on.'**
  String get errQuoteNeedsLine;

  /// Web catalogue (projects, budget or reports): Cette ligne de budget n'est pas dans ce projet.
  ///
  /// In en, this message translates to:
  /// **'This budget line is not in this project.'**
  String get errNotInProject;

  /// Web catalogue (projects, budget or reports): La validité ne peut pas finir avant la date du devis.
  ///
  /// In en, this message translates to:
  /// **'The validity cannot end before the date of the quote.'**
  String get errValidityBeforeDate;

  /// Web catalogue (projects, budget or reports): %(max)d fichiers au plus pour un devis.
  ///
  /// In en, this message translates to:
  /// **'At most 5 files for a quote.'**
  String get errTooManyFiles;

  /// Refusal: a file of a quote that is neither a PDF nor a photo.
  ///
  /// In en, this message translates to:
  /// **'Choose a PDF or a photo.'**
  String get errFileType;

  /// Web catalogue (projects, budget or reports): Cette tâche est déjà dans un projet.
  ///
  /// In en, this message translates to:
  /// **'This task is already in a project.'**
  String get errTaskInProject;

  /// Web catalogue (projects, budget or reports): Choisissez un seul lieu.
  ///
  /// In en, this message translates to:
  /// **'Choose one place.'**
  String get errOnePlace;

  /// Web catalogue (projects, budget or reports): Seul un signalement ouvert peut être transformé en tâche.
  ///
  /// In en, this message translates to:
  /// **'Only an open report can be made into a task.'**
  String get errReportNotOpen;

  /// Web catalogue (projects, budget or reports): Seul un signalement classé peut être rouvert.
  ///
  /// In en, this message translates to:
  /// **'Only a closed report can be reopened.'**
  String get errReportNotClosed;

  /// Web catalogue (projects, budget or reports): En cours. Status of a project.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get projectInProgress;

  /// Web catalogue (projects, budget or reports): Planned (status of a project).
  ///
  /// In en, this message translates to:
  /// **'Planned'**
  String get projectPlanned;

  /// Web catalogue (projects, budget or reports): Finished (status of a project).
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get projectFinished;

  /// Web catalogue (projects, budget or reports): Abandonné.
  ///
  /// In en, this message translates to:
  /// **'Abandoned'**
  String get projectAbandoned;

  /// Web catalogue (projects, budget or reports): Idée.
  ///
  /// In en, this message translates to:
  /// **'Idea'**
  String get projectIdea;

  /// Tab of Projects (in progress and planned). Web catalogue (projects, budget or reports): En cours.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get projectsInProgress;

  /// Tab of Projects. Web catalogue (projects, budget or reports): Idées.
  ///
  /// In en, this message translates to:
  /// **'Ideas'**
  String get projectsIdeas;

  /// Tab of Projects (finished and abandoned). Web catalogue (projects, budget or reports): Terminés.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get projectsFinished;

  /// Web catalogue (projects, budget or reports): Fournitures.
  ///
  /// In en, this message translates to:
  /// **'Materials'**
  String get natureMaterial;

  /// Web catalogue (projects, budget or reports): Main-d'œuvre.
  ///
  /// In en, this message translates to:
  /// **'Labour'**
  String get natureLabour;

  /// Web catalogue (projects, budget or reports): Location.
  ///
  /// In en, this message translates to:
  /// **'Rental'**
  String get natureRental;

  /// Web catalogue (projects, budget or reports): Autre.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get natureOther;

  /// Web catalogue (projects, budget or reports): Demandé.
  ///
  /// In en, this message translates to:
  /// **'Requested'**
  String get quoteRequested;

  /// Web catalogue (projects, budget or reports): Reçu.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get quoteReceived;

  /// Web catalogue (projects, budget or reports): Accepté.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get quoteAccepted;

  /// Web catalogue (projects, budget or reports): Refusé.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get quoteRejected;

  /// Web catalogue (projects, budget or reports): Budget dépassé de %(amount)s.
  ///
  /// In en, this message translates to:
  /// **'Over budget by {amount}'**
  String overBudgetBy(String amount);

  /// Web catalogue (projects, budget or reports): %(amount)s restants.
  ///
  /// In en, this message translates to:
  /// **'{amount} left'**
  String amountLeft(String amount);

  /// Web catalogue (projects, budget or reports): Budget respecté.
  ///
  /// In en, this message translates to:
  /// **'On budget'**
  String get onBudget;

  /// Web catalogue (projects, budget or reports): Prévu (context amount).
  ///
  /// In en, this message translates to:
  /// **'Planned'**
  String get amountPlanned;

  /// Web catalogue (projects, budget or reports): Engagé.
  ///
  /// In en, this message translates to:
  /// **'Committed'**
  String get amountCommitted;

  /// Web catalogue (projects, budget or reports): Payé.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get amountPaid;

  /// Amount of a budget line of a project: the planned amount less the more of committed and paid. Web catalogue: Écart.
  ///
  /// In en, this message translates to:
  /// **'Gap'**
  String get amountGap;

  /// Web catalogue (projects, budget or reports): Consommé.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get amountUsed;

  /// The gauge of a row: engaged against planned. Web: %(percent)s %% used.
  ///
  /// In en, this message translates to:
  /// **'{percent} % used'**
  String percentUsed(int percent);

  /// Web catalogue (projects, budget or reports): Reste à payer.
  ///
  /// In en, this message translates to:
  /// **'Still to pay'**
  String get stillToPay;

  /// Web catalogue (projects, budget or reports): Année.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get budgetYear;

  /// Web catalogue (projects, budget or reports): Enveloppe budgétaire %(year)s.
  ///
  /// In en, this message translates to:
  /// **'Budget envelope {year}'**
  String envelopeOfYear(int year);

  /// Web catalogue (projects, budget or reports): Aucune enveloppe fixée pour cette année.
  ///
  /// In en, this message translates to:
  /// **'No envelope set for this year.'**
  String get envelopeNone;

  /// Web catalogue (projects, budget or reports): Enveloppe.
  ///
  /// In en, this message translates to:
  /// **'Envelope'**
  String get envelope;

  /// Web catalogue (projects, budget or reports): Prévu pour les projets en cours.
  ///
  /// In en, this message translates to:
  /// **'Planned for the projects going on'**
  String get envelopePlannedActive;

  /// Web catalogue (projects, budget or reports): Payé jusqu'ici.
  ///
  /// In en, this message translates to:
  /// **'Paid so far'**
  String get envelopePaidSoFar;

  /// Web catalogue (projects, budget or reports): Reste dans l'enveloppe.
  ///
  /// In en, this message translates to:
  /// **'Left in the envelope'**
  String get envelopeLeft;

  /// Web catalogue (projects, budget or reports): %(amount)s (au-delà de l'enveloppe).
  ///
  /// In en, this message translates to:
  /// **'{amount} (over the envelope)'**
  String overTheEnvelope(String amount);

  /// Web catalogue (projects, budget or reports): Fixer l'enveloppe.
  ///
  /// In en, this message translates to:
  /// **'Set the envelope'**
  String get envelopeSet;

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'No project yet. A project is a piece of work with an end, such as redoing the bathroom.'**
  String get projectsEmpty;

  /// Web catalogue (projects, budget or reports): Aucun projet dans cet onglet.
  ///
  /// In en, this message translates to:
  /// **'No project in this tab.'**
  String get projectsNoneInTab;

  /// Web catalogue (projects, budget or reports): Prévu : %(planned)s.
  ///
  /// In en, this message translates to:
  /// **'Planned {amount}'**
  String plannedAmount(String amount);

  /// Web catalogue (projects, budget or reports): Pas encore de budget.
  ///
  /// In en, this message translates to:
  /// **'No budget yet'**
  String get noBudgetYet;

  /// Web catalogue (projects, budget or reports): Priorité haute.
  ///
  /// In en, this message translates to:
  /// **'High priority'**
  String get highPriority;

  /// Web catalogue (projects, budget or reports): Priorité basse.
  ///
  /// In en, this message translates to:
  /// **'Low priority'**
  String get lowPriority;

  /// Web catalogue (projects, budget or reports): Ajouter un projet.
  ///
  /// In en, this message translates to:
  /// **'Add a project'**
  String get addProject;

  /// Field of a project (`goal`).
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get projectGoal;

  /// Web catalogue (projects, budget or reports): Pièces concernées.
  ///
  /// In en, this message translates to:
  /// **'Rooms concerned'**
  String get roomsConcerned;

  /// Web catalogue (projects, budget or reports): Modifier le projet.
  ///
  /// In en, this message translates to:
  /// **'Edit the project'**
  String get editProject;

  /// Web catalogue (projects, budget or reports): Supprimer le projet.
  ///
  /// In en, this message translates to:
  /// **'Delete the project'**
  String get deleteProject;

  /// Body of the confirmation of deleting a project (`delete_project`).
  ///
  /// In en, this message translates to:
  /// **'The project, its budget lines, quotes, links and files disappear from the screens; its tasks stay.'**
  String get deleteProjectBody;

  /// Web catalogue (projects, budget or reports): Budget.
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get budgetHeading;

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'No budget line yet. Add one to say what you plan to spend.'**
  String get linesEmpty;

  /// Web catalogue (projects, budget or reports): Total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'Committed is the sum of the accepted quotes. The gap is the planned amount less the more of committed and paid.'**
  String get committedExplained;

  /// Web catalogue (projects, budget or reports): Ajouter une ligne de budget.
  ///
  /// In en, this message translates to:
  /// **'Add a budget line'**
  String get addLine;

  /// Web catalogue (projects, budget or reports): Modifier la ligne de budget.
  ///
  /// In en, this message translates to:
  /// **'Edit the budget line'**
  String get editLine;

  /// Web catalogue (projects, budget or reports): Supprimer la ligne de budget.
  ///
  /// In en, this message translates to:
  /// **'Delete the budget line'**
  String get deleteLine;

  /// Body of the confirmation of deleting a budget line (`delete_line`).
  ///
  /// In en, this message translates to:
  /// **'Its accepted quotes go back to Received, committed on nothing.'**
  String get deleteLineBody;

  /// Web catalogue (projects, budget or reports): Libellé.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get lineLabel;

  /// Web catalogue (projects, budget or reports): Nature.
  ///
  /// In en, this message translates to:
  /// **'Nature'**
  String get nature;

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'What has been paid so far. The committed amount comes from accepted quotes.'**
  String get linePaidHelp;

  /// Web catalogue (projects, budget or reports): Les montants sont en %(currency)s.
  ///
  /// In en, this message translates to:
  /// **'Amounts are in {currency}.'**
  String amountsAreIn(String currency);

  /// Web catalogue (projects, budget or reports): Le montant est en %(currency)s.
  ///
  /// In en, this message translates to:
  /// **'The amount is in {currency}.'**
  String amountIsIn(String currency);

  /// Web catalogue (projects, budget or reports): Devis.
  ///
  /// In en, this message translates to:
  /// **'Quotes'**
  String get quotes;

  /// Web catalogue (projects, budget or reports): Aucun devis pour l'instant.
  ///
  /// In en, this message translates to:
  /// **'No quote yet.'**
  String get quotesEmpty;

  /// Web catalogue (projects, budget or reports): Aucun intervenant.
  ///
  /// In en, this message translates to:
  /// **'No contractor'**
  String get noContractor;

  /// Web catalogue (projects, budget or reports): Engagé sur.
  ///
  /// In en, this message translates to:
  /// **'Committed on {line}'**
  String committedOn(String line);

  /// Web catalogue (projects, budget or reports): Engagé sur.
  ///
  /// In en, this message translates to:
  /// **'Committed on'**
  String get committedOnLabel;

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'The budget line an accepted quote is committed on.'**
  String get committedOnHelp;

  /// Number of files of a quote.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 file} other{{count} files}}'**
  String filesCount(int count);

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'Add a budget line to accept a quote: its amount is committed on it.'**
  String get addLineToAccept;

  /// Web catalogue (projects, budget or reports): Ajouter un devis.
  ///
  /// In en, this message translates to:
  /// **'Add a quote'**
  String get addQuote;

  /// Web catalogue (projects, budget or reports): Modifier le devis.
  ///
  /// In en, this message translates to:
  /// **'Edit the quote'**
  String get editQuote;

  /// Web catalogue (projects, budget or reports): Supprimer le devis.
  ///
  /// In en, this message translates to:
  /// **'Delete the quote'**
  String get deleteQuote;

  /// Body of the confirmation of deleting a quote.
  ///
  /// In en, this message translates to:
  /// **'The quote and its files disappear from the screens.'**
  String get deleteQuoteBody;

  /// Web catalogue (projects, budget or reports): Montant.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount;

  /// Web catalogue (projects, budget or reports): Date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get quoteDate;

  /// Web catalogue (projects, budget or reports): Valable jusqu'au.
  ///
  /// In en, this message translates to:
  /// **'Valid until'**
  String get validUntil;

  /// Web catalogue (projects, budget or reports): Note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// Web catalogue (projects, budget or reports): Fichiers du devis.
  ///
  /// In en, this message translates to:
  /// **'Files of the quote'**
  String get quoteFiles;

  /// Empty list of the files of a quote.
  ///
  /// In en, this message translates to:
  /// **'No file yet: attach the PDF of the quote.'**
  String get quoteFilesEmpty;

  /// Button that opens the Files app (iOS) or the document picker (Android).
  ///
  /// In en, this message translates to:
  /// **'Attach a PDF or a photo'**
  String get attachQuoteFile;

  /// Kind of a file of a project.
  ///
  /// In en, this message translates to:
  /// **'File of a quote'**
  String get quoteFile;

  /// Kind of a file of a project.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get photo;

  /// Heading of the files of a project.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get projectFiles;

  /// Web catalogue (projects, budget or reports): Tâches.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get tasksHeading;

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'No task in this project yet.'**
  String get projectTasksEmpty;

  /// A task of a project with no open occurrence.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get taskDoneLabel;

  /// Web catalogue (projects, budget or reports): Ajouter une tâche au projet.
  ///
  /// In en, this message translates to:
  /// **'Add a task to the project'**
  String get addProjectTask;

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'Put an existing task in the project'**
  String get attachTask;

  /// Web catalogue (projects, budget or reports): Inspiration.
  ///
  /// In en, this message translates to:
  /// **'Inspiration'**
  String get inspiration;

  /// Web catalogue (projects, budget or reports): Aucun lien pour l'instant.
  ///
  /// In en, this message translates to:
  /// **'No link yet.'**
  String get linksEmpty;

  /// Adapted from the web ("this instance does not read the pages"): no network in the app.
  ///
  /// In en, this message translates to:
  /// **'The link is kept as you typed it: the app does not read the pages. It opens in the browser of the phone.'**
  String get linkNotRead;

  /// Web catalogue (projects, budget or reports): Ajouter le lien.
  ///
  /// In en, this message translates to:
  /// **'Add the link'**
  String get addLinkButton;

  /// Web catalogue (projects, budget or reports): Address of the page.
  ///
  /// In en, this message translates to:
  /// **'Address of the page'**
  String get linkPageAddress;

  /// Web catalogue (projects, budget or reports): Titre.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get linkTitle;

  /// Tooltip of the button that deletes a link.
  ///
  /// In en, this message translates to:
  /// **'Delete {title}'**
  String deleteLinkOf(String title);

  /// Web catalogue (projects, budget or reports): Statut.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// Web catalogue (projects, budget or reports): Priorité.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get priority;

  /// Web catalogue (projects, budget or reports): Haute.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get priorityHigh;

  /// Web catalogue (projects, budget or reports): Normale.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get priorityNormal;

  /// Web catalogue (projects, budget or reports): Basse.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get priorityLow;

  /// Web catalogue (projects, budget or reports): Enveloppe annuelle.
  ///
  /// In en, this message translates to:
  /// **'Annual envelope'**
  String get annualEnvelope;

  /// Web catalogue (projects, budget or reports): (first sentence).
  ///
  /// In en, this message translates to:
  /// **'What you want to spend on work this year, in the currency of the home. Empty: no envelope.'**
  String get envelopeHelp;

  /// Web catalogue (projects, budget or reports): Synthèse.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get budgetSummary;

  /// Web catalogue (projects, budget or reports): Pièces (budget tab).
  ///
  /// In en, this message translates to:
  /// **'Rooms'**
  String get budgetRooms;

  /// Web catalogue (projects, budget or reports): Projets (budget tab).
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get budgetProjects;

  /// Web catalogue (projects, budget or reports): Entretien.
  ///
  /// In en, this message translates to:
  /// **'Upkeep'**
  String get budgetUpkeep;

  /// Title of the tab Rooms of Budget. Web catalogue (budget): Budget par pièce.
  ///
  /// In en, this message translates to:
  /// **'Budget by room'**
  String get budgetByRoom;

  /// Title of the tab Projects of Budget. Web catalogue (budget): Budget par projet.
  ///
  /// In en, this message translates to:
  /// **'Budget by project'**
  String get budgetByProject;

  /// Title of the tab Upkeep of Budget. Web catalogue (budget): Budget de l'entretien.
  ///
  /// In en, this message translates to:
  /// **'Budget of the upkeep'**
  String get budgetOfUpkeep;

  /// Web catalogue (projects, budget or reports): Enveloppe %(year)s.
  ///
  /// In en, this message translates to:
  /// **'Envelope {year}'**
  String envelopeYear(int year);

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'No envelope set for this year: the figures are those of the plans.'**
  String get envelopeNoneSummary;

  /// Web catalogue (projects, budget or reports): Dépensé.
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get spent;

  /// Web catalogue (projects, budget or reports): Reste.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get left;

  /// Web catalogue (projects, budget or reports): Dépassement de %(amount)s.
  ///
  /// In en, this message translates to:
  /// **'Over by {amount}'**
  String overBy(String amount);

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'Spent against the envelope or the plans'**
  String get spentAgainst;

  /// Web: %(percent)s %% spent.
  ///
  /// In en, this message translates to:
  /// **'{percent} % spent'**
  String percentSpent(int percent);

  /// Web: %(percent)s %% spent: over budget.
  ///
  /// In en, this message translates to:
  /// **'{percent} % spent: over budget'**
  String percentSpentOver(int percent);

  /// Web catalogue (projects, budget or reports): Détail de l'année.
  ///
  /// In en, this message translates to:
  /// **'Details of the year'**
  String get detailsOfYear;

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'Planned, projects and upkeep'**
  String get plannedAll;

  /// Web catalogue (projects, budget or reports): Reste à prévoir.
  ///
  /// In en, this message translates to:
  /// **'Left to plan'**
  String get leftToPlan;

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'{amount} (the plans exceed the envelope)'**
  String plansExceed(String amount);

  /// Web catalogue (projects, budget or reports): prévu %(planned)s, payé %(paid)s.
  ///
  /// In en, this message translates to:
  /// **'planned {planned}, paid {paid}'**
  String plannedPaid(String planned, String paid);

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'Spent is the more of committed and paid, line by line.'**
  String get spentExplained;

  /// Web catalogue (projects, budget or reports): Par nature, %(year)s.
  ///
  /// In en, this message translates to:
  /// **'By nature, {year}'**
  String byNature(int year);

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'The cost typed on a done task is shared between Materials and Labour as its estimate is; a task with no estimate has no such share, and its cost is counted under Other.'**
  String get natureExplained;

  /// Web catalogue (projects, budget or reports): Par année.
  ///
  /// In en, this message translates to:
  /// **'By year'**
  String get byYear;

  /// Web catalogue (projects, budget or reports): 12 derniers mois.
  ///
  /// In en, this message translates to:
  /// **'Last 12 months'**
  String get last12Months;

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'From {since} to {until}, the upkeep that was done. Payments on projects carry no date, so they are not in this figure.'**
  String rollingExplained(String since, String until);

  /// Web catalogue (projects, budget or reports): Où en est le budget.
  ///
  /// In en, this message translates to:
  /// **'Where it stands'**
  String get whereItStands;

  /// Web, plural.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 task was done without a cost: its estimate is counted, nothing is paid.} other{{count} tasks were done without a cost: their estimates are counted, nothing is paid.}}'**
  String missingCosts(int count);

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'No budget yet for this year. Give a project a budget line, or a task an estimate.'**
  String get roomsBudgetEmpty;

  /// Web catalogue (projects, budget or reports): Aucune pièce.
  ///
  /// In en, this message translates to:
  /// **'No room'**
  String get noRoom;

  /// Note at the top of the tab Rooms of Budget. Web catalogue (budget): (same).
  ///
  /// In en, this message translates to:
  /// **'Projects counted in {year}, shared evenly between their rooms, and the upkeep of {year}.'**
  String roomsExplained(int year);

  /// Note at the top of the tab Upkeep of Budget. Web catalogue (budget): (same).
  ///
  /// In en, this message translates to:
  /// **'The tasks that are in no project, with the occurrences of {year}: those done, the one open, and those the repetition will still bring before the end of the year. An open task with no date counts in the current year. A task of a project counts in its project.'**
  String upkeepExplained(int year);

  /// Web catalogue (projects, budget or reports): Aucun projet pour l'instant.
  ///
  /// In en, this message translates to:
  /// **'No project yet.'**
  String get projectsEmptyShort;

  /// Web catalogue (projects, budget or reports): Compté en.
  ///
  /// In en, this message translates to:
  /// **'Counted in {year}'**
  String countedIn(int year);

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'Planned by its tasks: {amount}'**
  String plannedByTasks(String amount);

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'Each project is counted in one year, the year it starts. An abandoned project plans nothing any more: what was paid on it shows as spent without a plan.'**
  String get projectsCountedExplained;

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'Planned is the budget lines of the project, and what its tasks plan beyond the lines of the same nature, materials or labour: an estimate a line already holds is not counted twice.'**
  String get projectsPlannedExplained;

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'No task has an estimate or a cost yet. Give a task a labour or material budget.'**
  String get upkeepEmpty;

  /// Web catalogue (projects, budget or reports): Estimation par fois.
  ///
  /// In en, this message translates to:
  /// **'Estimate each time'**
  String get estimateEachTime;

  /// Under the estimate of a task of the upkeep whose materials come from the stock (web ADR 0081). Web catalogue (projects, budget or reports): matériel depuis le stock : %(amount)s.
  ///
  /// In en, this message translates to:
  /// **'materials from the stock'**
  String get materialsFromStock;

  /// Web catalogue (projects, budget or reports): Coût par an.
  ///
  /// In en, this message translates to:
  /// **'Cost a year'**
  String get costAYear;

  /// Web catalogue (projects, budget or reports): Payé au total.
  ///
  /// In en, this message translates to:
  /// **'Paid in all'**
  String get paidInAll;

  /// Stock items of a task without a unit price (web budget/tasks.html).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 stock item has no unit price: it counts for nothing.} other{{count} stock items have no unit price: they count for nothing.}}'**
  String unpricedMaterials(int count);

  /// Note of the budget of the upkeep (web budget/tasks.html).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 task has no estimate nor cost and is not listed.} other{{count} tasks have no estimate nor cost and are not listed.}}'**
  String unlistedTasks(int count);

  /// Web catalogue (projects, budget or reports): (same).
  ///
  /// In en, this message translates to:
  /// **'The cost a year follows the repetition: a task every 3 years costs a third of its estimate a year. A task that does not repeat on the calendar has none.'**
  String get costAYearExplained;

  /// Web catalogue (projects, budget or reports): Ouvert.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get reportOpen;

  /// Web catalogue (projects, budget or reports): Transformé en tâche.
  ///
  /// In en, this message translates to:
  /// **'Made into a task'**
  String get reportMadeTask;

  /// Web catalogue (projects, budget or reports): Résolu.
  ///
  /// In en, this message translates to:
  /// **'Resolved'**
  String get reportResolved;

  /// Web catalogue (projects, budget or reports): Classé sans suite.
  ///
  /// In en, this message translates to:
  /// **'Closed without action'**
  String get reportNoAction;

  /// The open reports on Today (web reports/_today.html).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 problem reported} other{{count} problems reported}}'**
  String problemsReported(int count);

  /// Web catalogue (projects, budget or reports): Voir les signalements.
  ///
  /// In en, this message translates to:
  /// **'See the reports'**
  String get seeReports;

  /// Web catalogue (projects, budget or reports): Signaler un problème.
  ///
  /// In en, this message translates to:
  /// **'Report a problem'**
  String get reportProblem;

  /// Web catalogue (projects, budget or reports): Signalements.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get reports;

  /// Web catalogue (projects, budget or reports): Ouverts.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get reportsOpen;

  /// Web catalogue (projects, budget or reports): Classés.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get reportsClosed;

  /// Filter of the reports (all of them).
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get reportsAll;

  /// Web catalogue (projects, budget or reports): Rien à traiter.
  ///
  /// In en, this message translates to:
  /// **'Nothing to deal with.'**
  String get reportsEmpty;

  /// Web catalogue (projects, budget or reports): Où.
  ///
  /// In en, this message translates to:
  /// **'Where?'**
  String get reportWhere;

  /// Label of the place on the page of a report (reports/report_detail.html). Web catalogue: Où.
  ///
  /// In en, this message translates to:
  /// **'Where'**
  String get reportWhereFact;

  /// Web catalogue (projects, budget or reports): Signalé le.
  ///
  /// In en, this message translates to:
  /// **'Reported on'**
  String get reportedOn;

  /// Web catalogue (projects, budget or reports): Classé le.
  ///
  /// In en, this message translates to:
  /// **'Closed on'**
  String get closedOn;

  /// Web catalogue (projects, budget or reports): Tâche.
  ///
  /// In en, this message translates to:
  /// **'Task'**
  String get reportTask;

  /// Label of the photo of a report, for screen readers.
  ///
  /// In en, this message translates to:
  /// **'Photo of the problem'**
  String get reportPhoto;

  /// Heading of the reports a task was made from, on the page of a task. Web catalogue (tasks, task page): Problème signalé.
  ///
  /// In en, this message translates to:
  /// **'Reported problem'**
  String get taskReportedProblem;

  /// Line over the title of a report on the page of a task. The web adds the reporter, which the app does not hold. Web catalogue (tasks): Signalé le %(day)s par %(person)s.
  ///
  /// In en, this message translates to:
  /// **'Reported on {day}'**
  String taskReportedOn(String day);

  /// Spoken label of the photo of a report. Web catalogue (tasks and reports): Photo du problème : %(title)s.
  ///
  /// In en, this message translates to:
  /// **'Photo of the problem: {title}'**
  String reportPhotoOf(String title);

  /// Pill of a row of a list of tasks that were made from a report with a photo. Web catalogue (tasks, context reported problem): Photo.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get reportPhotoPill;

  /// Web catalogue (projects, budget or reports): En faire une tâche.
  ///
  /// In en, this message translates to:
  /// **'Make it a task'**
  String get makeItATask;

  /// Web catalogue (projects, budget or reports): Marquer comme résolu.
  ///
  /// In en, this message translates to:
  /// **'Mark as resolved'**
  String get markResolved;

  /// Web catalogue (projects, budget or reports): Classer sans suite.
  ///
  /// In en, this message translates to:
  /// **'Close without action'**
  String get closeWithoutAction;

  /// Web catalogue (projects, budget or reports): Rouvrir.
  ///
  /// In en, this message translates to:
  /// **'Reopen'**
  String get reopen;

  /// Action of the form of a report, the web's label (reports/report_form.html).
  ///
  /// In en, this message translates to:
  /// **'Send the report'**
  String get sendReport;

  /// Web catalogue (projects, budget or reports): ce qui ne va pas.
  ///
  /// In en, this message translates to:
  /// **'What is wrong?'**
  String get whatIsWrong;

  /// Web catalogue (projects, budget or reports): Dites ce qui ne va pas.
  ///
  /// In en, this message translates to:
  /// **'Say what is wrong.'**
  String get errSayWhatIsWrong;

  /// Button of the report form once a photo is chosen.
  ///
  /// In en, this message translates to:
  /// **'Photo added: choose another'**
  String get photoChosen;

  /// Web catalogue (projects, budget or reports): Budget matériel.
  ///
  /// In en, this message translates to:
  /// **'Material budget'**
  String get materialBudget;

  /// Web catalogue (projects, budget or reports): Budget main d'œuvre.
  ///
  /// In en, this message translates to:
  /// **'Labour budget'**
  String get labourBudget;

  /// Help of the budgets of a task.
  ///
  /// In en, this message translates to:
  /// **'What one time of the task is planned to cost, in {currency}. Empty: no estimate.'**
  String taskBudgetHelp(String currency);

  /// Web catalogue (projects, budget or reports): Coût réel.
  ///
  /// In en, this message translates to:
  /// **'Actual cost'**
  String get realCostTitle;

  /// The cost of a done occurrence, in the history of a task.
  ///
  /// In en, this message translates to:
  /// **'Actual cost: {amount}'**
  String realCost(String amount);

  /// A done occurrence without a cost, in the history of a task.
  ///
  /// In en, this message translates to:
  /// **'No cost typed: tap to give it'**
  String get costNotTyped;

  /// Web catalogue (budget/_occurrence_cost.html): the value of the stock a done occurrence used.
  ///
  /// In en, this message translates to:
  /// **'Stock used: {amount}'**
  String stockUsed(String amount);

  /// Web catalogue (budget/_occurrence_cost.html), under Stock used.
  ///
  /// In en, this message translates to:
  /// **'The stock taken, at the unit prices of when it was taken, is in the real cost already.'**
  String get stockUsedHelp;

  /// Web catalogue (budget/_occurrence_cost.html): draws without a unit price.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} stock item had no unit price when it was taken: it counts for nothing.} other{{count} stock items had no unit price when they were taken: they count for nothing.}}'**
  String stockUnpriced(int count);

  /// Web catalogue (budget/_occurrence_cost.html): the labour planned kept when the task was marked done.
  ///
  /// In en, this message translates to:
  /// **'Labour planned: {amount}'**
  String labourPlanned(String amount);

  /// Web catalogue (budget/_occurrence_cost.html): the material budget kept when the task was marked done.
  ///
  /// In en, this message translates to:
  /// **'Materials planned: {amount}'**
  String materialsPlanned(String amount);

  /// Web catalogue (budget/_occurrence_cost.html), under the planned amounts, without stock.
  ///
  /// In en, this message translates to:
  /// **'With no amount typed, the planned amounts count as paid, as the task planned them when it was marked done. An amount typed replaces them.'**
  String get plannedCountsHelp;

  /// Web catalogue (budget/_occurrence_cost.html), under the planned amounts, with stock used.
  ///
  /// In en, this message translates to:
  /// **'With no amount typed, the planned amounts count as paid, as the task planned them when it was marked done. An amount typed replaces them; the stock used stays counted.'**
  String get plannedCountsHelpStock;

  /// Web catalogue (tasks/forms/occurrence.py): the amount field when the occurrence used stock.
  ///
  /// In en, this message translates to:
  /// **'Other costs (labour, purchases outside the stock)'**
  String get otherCostsTitle;

  /// Web catalogue (tasks/forms/occurrence.py): help of the amount, with stock used and a plan.
  ///
  /// In en, this message translates to:
  /// **'Leave it empty to count the planned amounts shown above; an amount typed replaces them and is added to the stock used. Do not type the stock again.'**
  String get otherCostsHelpPlanned;

  /// Web catalogue (tasks/forms/occurrence.py): help of the amount, with stock used and no plan.
  ///
  /// In en, this message translates to:
  /// **'Added to the stock used, shown above: do not type the stock again.'**
  String get otherCostsHelp;

  /// Web catalogue (tasks/forms/occurrence.py): help of the amount, with a plan and no stock used.
  ///
  /// In en, this message translates to:
  /// **'Leave it empty to count the planned amounts shown above; an amount typed, 0 included, replaces them.'**
  String get costHelpPlanned;

  /// Under the real cost of a task marked done on the phone that the server has not answered yet.
  ///
  /// In en, this message translates to:
  /// **'Estimated on this phone until the next sync: the server keeps the prices and the plan of when the task was marked done.'**
  String get realCostEstimated;

  /// Web catalogue (projects, budget or reports): paint left in stock.
  ///
  /// In en, this message translates to:
  /// **'Paint left in stock'**
  String get paintArticle;

  /// No stock article for the paint of a room.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get paintArticleNone;

  /// Tab of Today beside Today: the list of every task of the home. Web catalogue: Toutes.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get tasksTabAll;

  /// Title of the list of every task of the home. Web catalogue: Tâches.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get tasksTitle;

  /// Choice of the list of tasks: the open ones. Web catalogue: À faire.
  ///
  /// In en, this message translates to:
  /// **'To do'**
  String get tasksToDo;

  /// Choice of the list of tasks: the history of what was done. Web catalogue: Faites.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get tasksDoneFilter;

  /// Choice of the room filter: no filter. Web catalogue: Toutes les pièces.
  ///
  /// In en, this message translates to:
  /// **'All rooms'**
  String get tasksAllRooms;

  /// Empty list of tasks. Web catalogue: Rien à faire. Ajoutez une tâche pour commencer.
  ///
  /// In en, this message translates to:
  /// **'Nothing to do. Add a task to start.'**
  String get tasksNone;

  /// Line under the list: tasks hidden until their date gets closer. Web catalogue: tâche masquée jusqu'à ce que sa date approche.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} task is hidden until its date gets closer.} other{{count} tasks are hidden until their date gets closer.}}'**
  String tasksHidden(int count);

  /// Button that shows the hidden tasks. Web catalogue: Les afficher.
  ///
  /// In en, this message translates to:
  /// **'Show them'**
  String get tasksShowHidden;

  /// Button to the previous page of a list. Web catalogue: Précédent.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get pagePrevious;

  /// Button to the next page of a list. Web catalogue: Suivant.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get pageNext;

  /// Position in a paged list. Web catalogue: Page %(number)s sur %(total)s.
  ///
  /// In en, this message translates to:
  /// **'Page {number} of {total}'**
  String pageOf(int number, int total);

  /// Button of a sheet of filters, with how many criteria apply. Web catalogue: Filtres (2).
  ///
  /// In en, this message translates to:
  /// **'Filters ({count})'**
  String filtersCount(int count);

  /// Button of an empty list that a search or a filter emptied: shows everything again. Web catalogue: Effacer les filtres.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get filtersClearAll;

  /// What a screen reader says of the button that empties a search field.
  ///
  /// In en, this message translates to:
  /// **'Clear the search'**
  String get searchClear;

  /// What a screen reader says of the search field of the tasks and of the history.
  ///
  /// In en, this message translates to:
  /// **'Search by task, room or item'**
  String get tasksSearchLabel;

  /// Heading of the filters of the history. Web catalogue: Filtres.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get historyFilters;

  /// Label of the search field of the history. Web catalogue: Rechercher.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get historySearch;

  /// Choice of the item filter: no filter. Web catalogue: Tous les éléments.
  ///
  /// In en, this message translates to:
  /// **'All items'**
  String get historyAllItems;

  /// Choice of the contractor filter: no filter. Web catalogue: Tout le monde.
  ///
  /// In en, this message translates to:
  /// **'Everyone'**
  String get historyEveryone;

  /// Label of the filter on done or skipped. Web catalogue: Résultat.
  ///
  /// In en, this message translates to:
  /// **'Outcome'**
  String get historyOutcome;

  /// Choice of the outcome filter: no filter. Web catalogue: Faites ou ignorées.
  ///
  /// In en, this message translates to:
  /// **'Done or skipped'**
  String get historyDoneOrSkipped;

  /// Choice of the outcome filter: what was done. Web catalogue: Faites.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get historyOutcomeDone;

  /// Choice of the outcome filter: what was skipped. Web catalogue: Ignorée.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get historyOutcomeSkipped;

  /// Label of the first day of the history filter. Web catalogue: Du.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get historyFrom;

  /// Label of the last day of the history filter. Web catalogue: Au.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get historyTo;

  /// Button that removes the filters of the history. Web catalogue: Effacer.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get historyClear;

  /// Empty history under a filter. Web catalogue: Rien ne correspond.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches.'**
  String get historyNothingMatches;

  /// Empty history. Web catalogue: Rien de fait pour l'instant.
  ///
  /// In en, this message translates to:
  /// **'Nothing done yet.'**
  String get historyNothingDone;

  /// Number of entries of the history. Web catalogue: entrée.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} entry} other{{count} entries}}'**
  String historyEntries(int count);

  /// What the selection of the history really cost, over the entries where a cost was typed. Web catalogue: coût réel.
  ///
  /// In en, this message translates to:
  /// **'real cost: {total}, entered on {count, plural, one{{count} entry} other{{count} entries}}'**
  String historyCost(String total, int count);

  /// Group of Today: tasks of a season that is on, further than a week or without a date. Web catalogue: De saison.
  ///
  /// In en, this message translates to:
  /// **'In season'**
  String get seasonSection;

  /// Button that deletes a task. Web catalogue: Supprimer la tâche.
  ///
  /// In en, this message translates to:
  /// **'Delete the task'**
  String get taskDelete;

  /// Title of the confirmation before a task is deleted. Web catalogue: Supprimer %(name)s ?
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String taskDeleteTitle(String name);

  /// Body of the confirmation before a task is deleted. Web catalogue: La tâche, son historique et ses fichiers disparaissent des écrans.
  ///
  /// In en, this message translates to:
  /// **'The task, its history and its files disappear from the screens.'**
  String get taskDeleteBody;

  /// Label of the duration of a task. Web catalogue: Durée estimée.
  ///
  /// In en, this message translates to:
  /// **'Estimated duration'**
  String get taskDuration;

  /// Label of the unit of the duration of a task. Web catalogue: Unité.
  ///
  /// In en, this message translates to:
  /// **'Unit of the duration'**
  String get taskDurationUnit;

  /// Unit of a duration. Web catalogue: minutes.
  ///
  /// In en, this message translates to:
  /// **'minutes'**
  String get unitMinutes;

  /// Unit of a duration. Web catalogue: heures.
  ///
  /// In en, this message translates to:
  /// **'hours'**
  String get unitHours;

  /// Label of the days a task stays hidden before its date. Web catalogue: masquer jusqu'à ce nombre de jours avant.
  ///
  /// In en, this message translates to:
  /// **'Hide until this many days before'**
  String get taskHideDays;

  /// Help of the days a task stays hidden. Web catalogue: 0 affiche la tâche dès qu'elle existe.
  ///
  /// In en, this message translates to:
  /// **'0 shows the task as soon as it exists.'**
  String get taskHideDaysHelp;

  /// Error of the days a task stays hidden.
  ///
  /// In en, this message translates to:
  /// **'Give a number of days from 0 to 365.'**
  String get errHideDays;

  /// Error of the duration of a task.
  ///
  /// In en, this message translates to:
  /// **'Give a duration of at least 1 and at most one year.'**
  String get errDuration;

  /// Label of the procedure of a task, in Markdown. Web catalogue: Comment faire.
  ///
  /// In en, this message translates to:
  /// **'How to do it'**
  String get taskProcedure;

  /// Last choice of the rooms of a task form: a new room. Web catalogue: Ajouter une pièce….
  ///
  /// In en, this message translates to:
  /// **'Add a room…'**
  String get taskAddRoom;

  /// Heading of the fields of a room added with a task. Web catalogue: Nouvelle pièce.
  ///
  /// In en, this message translates to:
  /// **'New room'**
  String get taskNewRoom;

  /// Label of the name of a room added with a task. Web catalogue: Nom de la nouvelle pièce.
  ///
  /// In en, this message translates to:
  /// **'Name of the new room'**
  String get taskNewRoomName;

  /// Label of the kind of a room added with a task. Web catalogue: Type de pièce.
  ///
  /// In en, this message translates to:
  /// **'Type of room'**
  String get taskNewRoomKind;

  /// Last choice of the items of a task form: a new item. Web catalogue: Ajouter un élément….
  ///
  /// In en, this message translates to:
  /// **'Add an item…'**
  String get taskAddItem;

  /// Heading of the fields of an item added with a task. Web catalogue: Nouvel élément.
  ///
  /// In en, this message translates to:
  /// **'New item'**
  String get taskNewItem;

  /// Label of the name of an item added with a task. Web catalogue: Nom du nouvel élément.
  ///
  /// In en, this message translates to:
  /// **'Name of the new item'**
  String get taskNewItemName;

  /// Last choice of the contractors of a task form: a new contractor. Web catalogue: Ajouter un intervenant….
  ///
  /// In en, this message translates to:
  /// **'Add a contractor…'**
  String get taskAddContractor;

  /// Heading of the fields of a contractor added with a task. Web catalogue: Nouvel intervenant.
  ///
  /// In en, this message translates to:
  /// **'New contractor'**
  String get taskNewContractor;

  /// Label of the name of a contractor added with a task. Web catalogue: Nom du nouvel intervenant.
  ///
  /// In en, this message translates to:
  /// **'Name of the new contractor'**
  String get taskNewContractorName;

  /// Message of a refusal: Add a contractor… chosen with no name. Web catalogue: Indiquez le nom du nouvel intervenant.
  ///
  /// In en, this message translates to:
  /// **'Give the name of the new contractor.'**
  String get errNewContractorName;

  /// Message of a refusal: the new contractor has the name of a contractor of the home, whatever its case. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'{name} is already a contractor of this home: choose it in the list.'**
  String errNewContractorTaken(String name);

  /// Pill of a task whose date was moved. Web catalogue: Reportée.
  ///
  /// In en, this message translates to:
  /// **'Postponed'**
  String get taskPostponedPill;

  /// Pill of a task of high priority. Web catalogue: Priorité haute.
  ///
  /// In en, this message translates to:
  /// **'High priority'**
  String get taskHighPriority;

  /// Pill of a task of low priority. Web catalogue: Priorité basse.
  ///
  /// In en, this message translates to:
  /// **'Low priority'**
  String get taskLowPriority;

  /// Heading of the repetition and the dates of a task. Web catalogue: Quand.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get taskWhen;

  /// Heading of the photos of the item of a task. Web catalogue: Photos de l'élément.
  ///
  /// In en, this message translates to:
  /// **'Photos of the item'**
  String get taskPhotosOfItem;

  /// Heading of the photos of the room of a task. Web catalogue: Photos de la pièce.
  ///
  /// In en, this message translates to:
  /// **'Photos of the room'**
  String get taskPhotosOfRoom;

  /// Link to the item, which holds all its photos. Web catalogue: Toutes les photos de l'élément.
  ///
  /// In en, this message translates to:
  /// **'All photos of the item'**
  String get taskAllPhotosOfItem;

  /// Link to the room, which holds all its photos. Web catalogue: Toutes les photos de la pièce.
  ///
  /// In en, this message translates to:
  /// **'All photos of the room'**
  String get taskAllPhotosOfRoom;

  /// Title of the screen that completes a done occurrence. Web catalogue: Détails de ce qui a été fait.
  ///
  /// In en, this message translates to:
  /// **'Details of what was done'**
  String get occurrenceTitle;

  /// Label of the day a task was done. Web catalogue: fait le.
  ///
  /// In en, this message translates to:
  /// **'Done on'**
  String get occurrenceDoneOn;

  /// Button of a done line of the history of a task, to complete it. Web catalogue: Détails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get occurrenceDetails;

  /// Button of the page of a task that opens its form, and title of that form. Web catalogue: Modifier la tâche.
  ///
  /// In en, this message translates to:
  /// **'Edit the task'**
  String get taskEditTask;

  /// Title of the form that creates a task. Web catalogue: Ajouter une tâche.
  ///
  /// In en, this message translates to:
  /// **'Add a task'**
  String get taskAddTitle;

  /// Label of the due date on the page of a task. Web catalogue: Échéance.
  ///
  /// In en, this message translates to:
  /// **'Due on'**
  String get taskDueOn;

  /// Label of the first date of a postponed task. Web catalogue: Reportée depuis le.
  ///
  /// In en, this message translates to:
  /// **'Postponed from'**
  String get taskPostponedFrom;

  /// Label of how long before its date a task stays hidden. Web catalogue: Masquée jusqu'à.
  ///
  /// In en, this message translates to:
  /// **'Hidden until'**
  String get taskHiddenUntil;

  /// Value of Hidden until. Web catalogue: %(counter)s jour avant la date.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{{n} day before the date} other{{n} days before the date}}'**
  String taskHiddenDays(int n);

  /// Label of the next dates of a task. Web catalogue: Ensuite.
  ///
  /// In en, this message translates to:
  /// **'Then'**
  String get taskThen;

  /// Heading of the duration, budgets, contractor and notes of a task. Web catalogue: Détails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get taskDetails;

  /// Heading of the cost of a task. Web catalogue: Coût.
  ///
  /// In en, this message translates to:
  /// **'Cost'**
  String get taskCost;

  /// Pill above what a task is planned to cost, apart from what was paid (web ADR 0081). Web catalogue, context amount: Prévu.
  ///
  /// In en, this message translates to:
  /// **'Planned'**
  String get taskCostPlanned;

  /// Pill above what the times done of a task really cost (web ADR 0081). Web catalogue: Réel.
  ///
  /// In en, this message translates to:
  /// **'Real'**
  String get taskCostReal;

  /// The materials of one time of a task, calculated from its priced stock items (web ADR 0081). Web catalogue: Matériel, depuis le stock.
  ///
  /// In en, this message translates to:
  /// **'Materials, from the stock'**
  String get taskMaterialsFromStock;

  /// Under the planned cost of a task whose materials come from the stock. Web catalogue: Le matériel est calculé à partir des articles de la tâche : quantité fois prix unitaire.
  ///
  /// In en, this message translates to:
  /// **'The materials are calculated from the stock items of the task: quantity times unit price.'**
  String get taskMaterialsFromStockHelp;

  /// In the task form, in place of the material budget field when the task has a priced stock item (web ADR 0081). Web catalogue: %(amount)s à chaque fois, calculé à partir des articles de la tâche.
  ///
  /// In en, this message translates to:
  /// **'{amount} each time, calculated from the stock items of the task.'**
  String taskMaterialFromStockField(String amount);

  /// What the times done of a task cost. Web catalogue: Payé jusqu'ici.
  ///
  /// In en, this message translates to:
  /// **'Paid so far'**
  String get taskPaidSoFar;

  /// Section of the task form: priority and contractor. Web catalogue: Qui.
  ///
  /// In en, this message translates to:
  /// **'Who'**
  String get taskWho;

  /// Section of the task form: duration and budgets. Web catalogue: Durée et budget.
  ///
  /// In en, this message translates to:
  /// **'Time and budget'**
  String get taskTimeAndBudget;

  /// Repetition of a task on fixed dates. Web catalogue: Tous les jours.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{Every day} other{Every {n} days}}'**
  String repeatEveryDay(int n);

  /// Repetition of a task on fixed dates. Web catalogue: Toutes les semaines.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{Every week} other{Every {n} weeks}}'**
  String repeatEveryWeek(int n);

  /// Repetition of a task on fixed dates. Web catalogue: Tous les mois.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{Every month} other{Every {n} months}}'**
  String repeatEveryMonth(int n);

  /// Repetition of a task on fixed dates. Web catalogue: Tous les ans.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{Every year} other{Every {n} years}}'**
  String repeatEveryYear(int n);

  /// Repetition counted from the day the task is done. Web catalogue: Un jour après la dernière fois.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{A day after the last time} other{{n} days after the last time}}'**
  String repeatDaysAfter(int n);

  /// Repetition counted from the day the task is done. Web catalogue: Une semaine après la dernière fois.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{A week after the last time} other{{n} weeks after the last time}}'**
  String repeatWeeksAfter(int n);

  /// Repetition counted from the day the task is done. Web catalogue: Un mois après la dernière fois.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{A month after the last time} other{{n} months after the last time}}'**
  String repeatMonthsAfter(int n);

  /// Repetition counted from the day the task is done. Web catalogue: Un an après la dernière fois.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{A year after the last time} other{{n} years after the last time}}'**
  String repeatYearsAfter(int n);

  /// Months of the season of a task, after its repetition. Web catalogue: de %(start)s à %(end)s.
  ///
  /// In en, this message translates to:
  /// **'from {start} to {end}'**
  String repeatMonths(String start, String end);

  /// An estimated duration under an hour. Web catalogue: %(n)d min.
  ///
  /// In en, this message translates to:
  /// **'{n} min'**
  String durationMin(int n);

  /// An estimated duration in whole hours. Web catalogue: 1 h.
  ///
  /// In en, this message translates to:
  /// **'{hours} h'**
  String durationHours(int hours);

  /// An estimated duration in hours and minutes, the minutes on two digits. Web catalogue: 1 h 30.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes}'**
  String durationHoursMinutes(int hours, String minutes);

  /// Part of an estimated duration. Web catalogue: %(n)d jour.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{{n} day} other{{n} days}}'**
  String durationDays(int n);

  /// Part of an estimated duration. Web catalogue: %(n)d semaine.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{{n} week} other{{n} weeks}}'**
  String durationWeeks(int n);

  /// Part of an estimated duration. Web catalogue: %(n)d mois.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{{n} month} other{{n} months}}'**
  String durationMonths(int n);

  /// Part of an estimated duration. Web catalogue: %(n)d an.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{{n} year} other{{n} years}}'**
  String durationYears(int n);

  /// Button that ends the form of a new task. Web catalogue: Ajouter la tâche.
  ///
  /// In en, this message translates to:
  /// **'Add the task'**
  String get taskAddSubmit;

  /// Web catalogue (stock): Millilitre (mL).
  ///
  /// In en, this message translates to:
  /// **'Millilitre (mL)'**
  String get unitMillilitreChoice;

  /// Unit after a quantity, the same in the singular and the plural. Web catalogue (stock): mL.
  ///
  /// In en, this message translates to:
  /// **'mL'**
  String get unitMillilitre;

  /// Error of the item form: the duration of the warranty is out of range (MAX_WARRANTY_DURATION of the web).
  ///
  /// In en, this message translates to:
  /// **'A warranty lasts from 1 to 99 months or years.'**
  String get errWarrantyDuration;

  /// Tab of Rooms: every item of the home. Web catalogue (context tab): Équipements.
  ///
  /// In en, this message translates to:
  /// **'Equipment'**
  String get equipmentTab;

  /// Search field of the list of every item. Web catalogue: Rechercher par nom, marque, modèle ou numéro de série.
  ///
  /// In en, this message translates to:
  /// **'Search by name, brand, model or serial number'**
  String get itemsSearch;

  /// First choice of the room filter of the list of every item. Web catalogue: Toutes les pièces.
  ///
  /// In en, this message translates to:
  /// **'Every room'**
  String get itemsEveryRoom;

  /// Line of an item in the list of every item: its next task. Web catalogue: Prochaine :.
  ///
  /// In en, this message translates to:
  /// **'Next: {title}'**
  String itemsNext(String title);

  /// Line of an item without an open task. Web catalogue: Aucune tâche à venir.
  ///
  /// In en, this message translates to:
  /// **'No task to come'**
  String get itemsNoTask;

  /// Pill of an item under warranty, in the list of every item. Web catalogue: garantie jusqu'au.
  ///
  /// In en, this message translates to:
  /// **'warranty until {date}'**
  String itemsWarrantyUntil(String date);

  /// Pill of an item whose warranty ended, in the list of every item. Web catalogue: garantie terminée le.
  ///
  /// In en, this message translates to:
  /// **'warranty ended {date}'**
  String itemsWarrantyEnded(String date);

  /// Empty list of every item. Web catalogue: Aucun élément pour l'instant.
  ///
  /// In en, this message translates to:
  /// **'No item yet. Add one from the page of a room.'**
  String get itemsAllEmpty;

  /// Empty list of every item while the Add an item button is under it. Web catalogue: Aucun élément pour l'instant.
  ///
  /// In en, this message translates to:
  /// **'No item yet.'**
  String get itemsEmptyShort;

  /// The filters of the list of every item leave nothing. Web catalogue: Aucun élément ne correspond.
  ///
  /// In en, this message translates to:
  /// **'No item matches.'**
  String get itemsNoMatch;

  /// Line and section of an item. Web catalogue: Garantie constructeur.
  ///
  /// In en, this message translates to:
  /// **'Manufacturer\'s warranty'**
  String get itemManufacturerWarranty;

  /// Field of an item. Web catalogue: Acheté le.
  ///
  /// In en, this message translates to:
  /// **'Purchased on'**
  String get itemPurchasedOn;

  /// Field of an item. Web catalogue: garantie : durée.
  ///
  /// In en, this message translates to:
  /// **'Warranty: duration'**
  String get warrantyDuration;

  /// Field of an item: months or years. Web catalogue: garantie : en.
  ///
  /// In en, this message translates to:
  /// **'Warranty: in'**
  String get warrantyDurationUnit;

  /// Field of an item. Web catalogue: garantie : donnée par.
  ///
  /// In en, this message translates to:
  /// **'Warranty: given by'**
  String get warrantyProvider;

  /// Field of an item. Web catalogue: garantie : nom du fabricant ou du magasin.
  ///
  /// In en, this message translates to:
  /// **'Warranty: name of the manufacturer or shop'**
  String get warrantyProviderName;

  /// Field of an item. Web catalogue: garantie : départ le.
  ///
  /// In en, this message translates to:
  /// **'Warranty: starts on'**
  String get warrantyStartsOn;

  /// Unit of a warranty. Web catalogue (rooms): mois.
  ///
  /// In en, this message translates to:
  /// **'months'**
  String get warrantyMonthsChoice;

  /// Unit of a warranty. Web catalogue (rooms): ans.
  ///
  /// In en, this message translates to:
  /// **'years'**
  String get warrantyYearsChoice;

  /// Who gives a warranty. Web catalogue: Le fabricant.
  ///
  /// In en, this message translates to:
  /// **'The manufacturer'**
  String get warrantyByManufacturer;

  /// Who gives a warranty. Web catalogue: Le magasin.
  ///
  /// In en, this message translates to:
  /// **'The shop'**
  String get warrantyByShop;

  /// Duration of a warranty. Web catalogue: %(counter)s mois.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{count} month} other{{count} months}}'**
  String warrantyMonths(int count);

  /// Duration of a warranty. Web catalogue: %(counter)s an / ans.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{count} year} other{{count} years}}'**
  String warrantyYears(int count);

  /// Start of a warranty, after its duration. Web catalogue: depuis le.
  ///
  /// In en, this message translates to:
  /// **'from {date}'**
  String warrantyFrom(String date);

  /// Help of the item form. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'The warranty of the manufacturer or of the shop, in months or years.'**
  String get warrantyDurationHelp;

  /// Help of the item form. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'Example: Acme, or the shop where you bought it.'**
  String get warrantyProviderNameHelp;

  /// Help of the item form. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'Empty: from the purchase date.'**
  String get warrantyStartsOnHelp;

  /// Help of the item form. Web catalogue.
  ///
  /// In en, this message translates to:
  /// **'Worked out from the start and the duration. Type it only when you do not know them.'**
  String get warrantyEndsOnHelp;

  /// Discreet status of a sheet saved as it is changed, said by the screen reader. Web catalogue (core): Enregistré.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// Help text of the screen where the person types the address of their Housecairn server.
  ///
  /// In en, this message translates to:
  /// **'Type the address of your Housecairn: the web application, or the port of the Home Assistant add-on. You then sign in on your server\'s own page, in the browser.'**
  String get serverAddressHelp;

  /// Label of the field of the server's address.
  ///
  /// In en, this message translates to:
  /// **'Address of the server'**
  String get serverAddressLabel;

  /// Error: the typed text is not an address (no host, a user name, a query).
  ///
  /// In en, this message translates to:
  /// **'This is not the address of a server. Type it as https://housecairn.example.com.'**
  String get serverAddressInvalid;

  /// Error: http:// was typed with a name or a public address (docs/protocol.md section 2.10).
  ///
  /// In en, this message translates to:
  /// **'Use https://. Plain http:// works only with the IP address of a server on your own network, never with a name, not even one ending in .local.'**
  String get serverHttpNeedsLocalIp;

  /// Warning shown before connecting by plain http:// to a local IP address.
  ///
  /// In en, this message translates to:
  /// **'This connection is not encrypted: anyone on this network can read what the phone sends, and the access to your server. Use it only on your own network.'**
  String get serverHttpWarning;

  /// Button after the warning: connect by plain http:// all the same.
  ///
  /// In en, this message translates to:
  /// **'Continue without encryption'**
  String get serverHttpContinue;

  /// Button: opens the sign-in page of the server in the browser.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get serverSignIn;

  /// Shown while the browser is open for the sign-in.
  ///
  /// In en, this message translates to:
  /// **'Sign in on your server\'s page in the browser, then come back here.'**
  String get serverSigningIn;

  /// Title of the confirmation screen, before anything is sent or received.
  ///
  /// In en, this message translates to:
  /// **'Connect to this server'**
  String get serverConfirmTitle;

  /// The sentence of ADR 0010 shown before connecting to a server. Must keep every point.
  ///
  /// In en, this message translates to:
  /// **'This server will see everything in these homes: tasks, rooms, notes, amounts and photos. So can the people who run it, the people who are members of these homes on it, and its backups. Continue only with a server you trust.'**
  String get serverSeesEverything;

  /// Heading of the list of the homes the access chosen in the browser covers.
  ///
  /// In en, this message translates to:
  /// **'Homes of this access'**
  String get serverHomesHeading;

  /// Shown when the sign-in gave an access to no home.
  ///
  /// In en, this message translates to:
  /// **'This access covers no home. Choose at least one on your server\'s page.'**
  String get serverNoHomes;

  /// Pill of a home where the signed-in account is a read-only member.
  ///
  /// In en, this message translates to:
  /// **'Read only'**
  String get serverReadOnly;

  /// Pill next to a server reached by plain http://.
  ///
  /// In en, this message translates to:
  /// **'Not encrypted'**
  String get serverNotEncrypted;

  /// Button of the confirmation: the way is turned on and the homes of the server come to the phone.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get serverConnect;

  /// Button of the confirmation: the access is forgotten, nothing was sent.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get serverCancel;

  /// Error: the server has no sync API. {version} is the first version with it.
  ///
  /// In en, this message translates to:
  /// **'This server is too old for the app. Update it to Housecairn {version} or later.'**
  String serverTooOld(String version);

  /// Error: the instance turned the mobile app off.
  ///
  /// In en, this message translates to:
  /// **'This server does not allow the mobile app. Its administrator can turn it on in the instance settings.'**
  String get serverMobileAppOff;

  /// Error: the person pressed Cancel on the consent page.
  ///
  /// In en, this message translates to:
  /// **'The sign-in was cancelled on the server\'s page.'**
  String get serverSignInCancelled;

  /// Error: the answer of the browser did not match, or the server refused the code.
  ///
  /// In en, this message translates to:
  /// **'The sign-in did not finish. Try again.'**
  String get serverSignInFailed;

  /// Error: the server answered insecure_transport.
  ///
  /// In en, this message translates to:
  /// **'The server refuses this connection without encryption. Use its https:// address.'**
  String get serverInsecureRefused;

  /// Error: the access was revoked on the server or expired.
  ///
  /// In en, this message translates to:
  /// **'This phone was disconnected from the server. Sign in again to go on syncing; your homes stay on this phone.'**
  String get serverDisconnected;

  /// Error: the server answered sync_version.
  ///
  /// In en, this message translates to:
  /// **'The server asks for a newer version of the app before this phone can send changes.'**
  String get serverUpdateApp;

  /// Error: the TLS certificate was refused by the system; there is no way to skip it.
  ///
  /// In en, this message translates to:
  /// **'The certificate of this server is not valid. The app does not connect to it.'**
  String get serverCertificate;

  /// Error: a redirect, or an address of another host.
  ///
  /// In en, this message translates to:
  /// **'The server sent the app to another address. The app talks only to the address you typed.'**
  String get serverOtherHost;

  /// Error: no connection.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached. Check the address and the network.'**
  String get serverUnreachable;

  /// Name the phone gives itself on the server's consent page.
  ///
  /// In en, this message translates to:
  /// **'Housecairn mobile app'**
  String get serverDeviceName;

  /// Error: the signed-in account is a read-only member of this home of the server (lot 4b).
  ///
  /// In en, this message translates to:
  /// **'You are a read-only member of this home on your server: nothing can be changed in it from this phone.'**
  String get errReadOnlyHome;

  /// Error: archiving a home of a server is for its owners (web ADR 0077).
  ///
  /// In en, this message translates to:
  /// **'Only an owner of this home on your server can archive it or bring it back.'**
  String get errOwnersOnly;

  /// Error: a home of a server cannot be deleted from the phone.
  ///
  /// In en, this message translates to:
  /// **'A home of your server is deleted on the server\'s web page, by an owner. It then goes from this phone too.'**
  String get errDeleteOnServer;

  /// Error: one example home of the guide per phone (web ADR 0084); the web's message.
  ///
  /// In en, this message translates to:
  /// **'You already have an example home. Delete it to make another.'**
  String get errExampleExists;

  /// Shown when the person picks My Housecairn server while the phone has homes of its own (docs/plan.md, lot 4c).
  ///
  /// In en, this message translates to:
  /// **'Keeping this phone\'s homes on a Housecairn server comes with a later version of the app. Nothing on this phone has changed.'**
  String get wayMoveToServerLater;

  /// Title of the confirmation before the phone leaves the third way for Alone on this phone.
  ///
  /// In en, this message translates to:
  /// **'Stop syncing with the server?'**
  String get wayLeaveServerTitle;

  /// Body of the confirmation before leaving the server (docs/adr/0010, My server to alone).
  ///
  /// In en, this message translates to:
  /// **'This phone keeps a copy of its homes as they were at the last sync. They will no longer sync, and the access of this phone is revoked on the server.'**
  String get wayLeaveServerText;

  /// Line of the confirmation before leaving the server: how many changes wait to be sent.
  ///
  /// In en, this message translates to:
  /// **'Changes not yet sent: {count}. They are sent first.'**
  String wayLeaveServerUnsent(int count);

  /// Button: leave the server, keep the homes on this phone.
  ///
  /// In en, this message translates to:
  /// **'Stop syncing'**
  String get wayLeaveServerConfirm;

  /// Second confirmation when the server does not answer: the unsent changes are named after it.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached, so these changes cannot be sent. If you stop now, they stay on this phone only:'**
  String get wayLeaveServerUnreachable;

  /// Button: leave the server without sending the changes listed.
  ///
  /// In en, this message translates to:
  /// **'Stop and keep them on this phone only'**
  String get wayLeaveServerDrop;

  /// Line after the names of the unsent changes, for those without a name.
  ///
  /// In en, this message translates to:
  /// **'Other changes: {count}'**
  String wayLeaveServerOther(int count);

  /// Title of the read-only row of More that shows the address of the server in use (third way, ADR 0010).
  ///
  /// In en, this message translates to:
  /// **'Connected to'**
  String get settingsServerAddress;

  /// Row and button: revoke the access of this phone, delete it from the phone and go back to using the app alone, keeping the homes.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get settingsServerDisconnect;

  /// Line under Disconnect.
  ///
  /// In en, this message translates to:
  /// **'Revoke the access of this phone. Your homes stay on it.'**
  String get settingsServerDisconnectText;

  /// Title of the confirmation of Disconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect from this server?'**
  String get settingsServerDisconnectTitle;

  /// Row shown when the server revoked or expired the access: signs in again to the same server, in the browser.
  ///
  /// In en, this message translates to:
  /// **'Sign in again'**
  String get settingsServerSignInAgain;

  /// On the confirmation after signing in again: the homes of the phone that the new access does not cover.
  ///
  /// In en, this message translates to:
  /// **'These homes are not in the access you chose and will leave this phone at the next sync: {names}'**
  String settingsServerReconnectDropped(String names);

  /// Title of the screen and row of More that show the sync with the server (lot 4b).
  ///
  /// In en, this message translates to:
  /// **'Sync with the server'**
  String get syncTitle;

  /// Text of the sync screen: when the phone syncs (ADR 0010).
  ///
  /// In en, this message translates to:
  /// **'The changes of this phone go to the server a moment after you make them; the server\'s come when the app opens or comes back.'**
  String get syncText;

  /// Button: one round of sync with the server at once.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// State of the sync while a round runs.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get syncRunning;

  /// State of the sync: when it last went through.
  ///
  /// In en, this message translates to:
  /// **'Last sync: {time}'**
  String syncLast(String time);

  /// State of the sync before the first round went through.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet.'**
  String get syncNever;

  /// State of the sync when the server did not answer, or was too busy (429, 5xx).
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached for now. Your changes stay on this phone and go with the next sync.'**
  String get syncUnreachable;

  /// State of the sync after another failure.
  ///
  /// In en, this message translates to:
  /// **'The last sync did not finish. It is tried again by itself.'**
  String get syncFailed;

  /// Heading of the changes the server refused for good (decision A of lot 4b).
  ///
  /// In en, this message translates to:
  /// **'Changes the server refused'**
  String get syncRefusedTitle;

  /// Line of the sync banner: how many changes the server refused.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change refused by the server} other{{count} changes refused by the server}}'**
  String syncRefusedCount(int count);

  /// Text above the refused changes.
  ///
  /// In en, this message translates to:
  /// **'The server did not take these changes; they are still on this phone. Send one again once its cause is fixed, or stop sending it: the phone then takes back the value the server has.'**
  String get syncRefusedHelp;

  /// Button of a refused change: put it back to be sent.
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get syncSendAgain;

  /// Button of a refused change: drop it; the phone takes back the value the server has.
  ///
  /// In en, this message translates to:
  /// **'Stop sending'**
  String get syncStopSending;

  /// Title of a refused change whose row has no name or title in it.
  ///
  /// In en, this message translates to:
  /// **'A change without a name'**
  String get syncRefusedUnnamed;

  /// Reason of a refused change: forbidden.
  ///
  /// In en, this message translates to:
  /// **'Your role in this home on the server does not allow this change.'**
  String get syncRefusedForbidden;

  /// Reason of a refused change: invalid_reference or wrong_home.
  ///
  /// In en, this message translates to:
  /// **'It names something that is not in this home on the server.'**
  String get syncRefusedReference;

  /// Reason of a refused change: clock_ahead.
  ///
  /// In en, this message translates to:
  /// **'The date of this phone is ahead: check it in the phone\'s settings, then send again.'**
  String get syncRefusedClock;

  /// Reason of a refused change: id_taken.
  ///
  /// In en, this message translates to:
  /// **'The server already has another row with the same id.'**
  String get syncRefusedIdTaken;

  /// Reason of a refused change: malformed (400: the server refused a value of the change, and wrote nothing).
  ///
  /// In en, this message translates to:
  /// **'The server could not read this change. It stays on this phone: an update of the app that fixes it sends it again by itself.'**
  String get syncRefusedMalformed;

  /// Line of a refused change: what kind of thing it is about (an equipment, a room...), its name being the title of the line.
  ///
  /// In en, this message translates to:
  /// **'Concerns: {thing}'**
  String syncRefusedConcerns(String thing);

  /// Line of a refused change: the message of the server, as it gives it (it may be in another language).
  ///
  /// In en, this message translates to:
  /// **'The server\'s answer: {detail}'**
  String syncRefusedAnswer(String detail);

  /// Reason of a refused change: too_large.
  ///
  /// In en, this message translates to:
  /// **'This change is too large for the server.'**
  String get syncRefusedTooLarge;

  /// Reason of a refused change: wrong_device.
  ///
  /// In en, this message translates to:
  /// **'The server knows this phone under another id. Sign in again on this phone.'**
  String get syncRefusedDevice;

  /// Reason of a refused change: sso_required (the home requires a single sign-on provider the connection was not made with).
  ///
  /// In en, this message translates to:
  /// **'This home asks for a sign-in with its own sign-in service. Sign in again on this phone with that service, then send it again.'**
  String get syncRefusedSignIn;

  /// Reason of a refused change: push_conflict, still refused after one more try under the next number.
  ///
  /// In en, this message translates to:
  /// **'The server already took other changes under the number of this send. Send it again.'**
  String get syncRefusedConflict;

  /// Reason of a refused change with another code, given as the server says it.
  ///
  /// In en, this message translates to:
  /// **'The server refused this change (code {code}).'**
  String syncRefusedOther(String code);

  /// Heading of the notices of the sync (undo taken back, row dropped).
  ///
  /// In en, this message translates to:
  /// **'Since the last syncs'**
  String get syncNoticesTitle;

  /// Line of the sync banner: how many notices wait to be read.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 thing to read about the sync} other{{count} things to read about the sync}}'**
  String syncNoticesCount(int count);

  /// Notice: an undo of this phone was reverted (ADR 0003).
  ///
  /// In en, this message translates to:
  /// **'An undo was taken back: the next time of this task was changed on another device meanwhile.'**
  String get syncNoticeUndoReverted;

  /// Notice: a row seen by the server and gone from its snapshot was deleted here (protocol 2.10, rule 2).
  ///
  /// In en, this message translates to:
  /// **'Something deleted on the server was removed from this phone.'**
  String get syncNoticeDropped;

  /// Notice: after starting again from the server's snapshot, reports this member no longer sees (or was not given) were removed from this phone (protocol 2.10, rule 2).
  ///
  /// In en, this message translates to:
  /// **'What you can see in this home changed. This phone was updated.'**
  String get syncNoticeViewChanged;

  /// Button: the notices of the sync were read.
  ///
  /// In en, this message translates to:
  /// **'Mark as read'**
  String get syncNoticesRead;

  /// Row of Settings on a server: the photos and files of this phone the server does not have yet.
  ///
  /// In en, this message translates to:
  /// **'Photos and files to send'**
  String get settingsFilesTitle;

  /// Line of the row: how many files wait to go to the server (to send or sent again).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing is waiting to be sent.} =1{1 photo or file is waiting to be sent.} other{{count} photos or files are waiting to be sent.}}'**
  String settingsFilesCount(int count);

  /// Button of the row: send the photos and files that wait, with no further wait, and fetch the ones other devices made.
  ///
  /// In en, this message translates to:
  /// **'Send now'**
  String get settingsFilesSendNow;

  /// Reason the server refused a file: too_large.
  ///
  /// In en, this message translates to:
  /// **'A file is larger than the server takes. It stays on this phone.'**
  String get filesRefusedTooLarge;

  /// Reason the server refused a file: quota_exceeded.
  ///
  /// In en, this message translates to:
  /// **'The server has no room left for more files. Free some space on it, then send again.'**
  String get filesRefusedQuota;

  /// Reason the server refused a file: unsupported_type.
  ///
  /// In en, this message translates to:
  /// **'The server does not take this kind of file. It stays on this phone.'**
  String get filesRefusedType;

  /// Reason the server refused a file: malformed (the digest is not the one of the bytes).
  ///
  /// In en, this message translates to:
  /// **'A file did not match what this phone sent, so the server did not keep it. It stays on this phone.'**
  String get filesRefusedMalformed;

  /// Reason the server refused a file: forbidden.
  ///
  /// In en, this message translates to:
  /// **'Your role in this home on the server does not allow sending files.'**
  String get filesRefusedForbidden;

  /// Reason the server refused a file: file_conflict.
  ///
  /// In en, this message translates to:
  /// **'The server already holds another file under the same name.'**
  String get filesRefusedConflict;

  /// Reason when the files refused have different causes.
  ///
  /// In en, this message translates to:
  /// **'The server did not take some files.'**
  String get filesRefusedSeveral;

  /// Reason the server refused a file, any other code.
  ///
  /// In en, this message translates to:
  /// **'The server did not take a file (code {code}).'**
  String filesRefusedOther(String code);

  /// Help under the Type of the room form. Web catalogue (rooms): same text.
  ///
  /// In en, this message translates to:
  /// **'Sets the icon and the filters of the room and, later, the task templates offered for it. Choose Other if none fits.'**
  String get roomKindHelp;

  /// Help under the Name of the room form. Web catalogue (rooms): same text.
  ///
  /// In en, this message translates to:
  /// **'Fills in by itself from the type; change it to name the room.'**
  String get roomNameHelp;

  /// Help under the Room of the item form. Web catalogue (rooms): same text.
  ///
  /// In en, this message translates to:
  /// **'Where the item is. Choose another room to move it.'**
  String get itemRoomHelp;

  /// Help under the currency of the home form. Web catalogue (homes): same text.
  ///
  /// In en, this message translates to:
  /// **'ISO 4217 code of the currency used for this home\'s budget.'**
  String get homeCurrencyHelp;

  /// Help under the hemisphere of the home form. Web catalogue (homes): same text.
  ///
  /// In en, this message translates to:
  /// **'Where the home is, for the seasons: spring in the north starts in March, in the south in September.'**
  String get homeHemisphereHelp;

  /// Title of the form of an existing home. Web catalogue (homes): Modifier le logement.
  ///
  /// In en, this message translates to:
  /// **'Edit the home'**
  String get editHome;

  /// Folded section of the project form. Web catalogue (projects): Pièces, durée et saison.
  ///
  /// In en, this message translates to:
  /// **'Rooms, duration and season'**
  String get projectSectionRooms;

  /// Season of the project form. Web catalogue (projects): Saison souhaitée.
  ///
  /// In en, this message translates to:
  /// **'Preferred season'**
  String get projectSeason;

  /// No season for a project. Web catalogue (projects): Toute l'année.
  ///
  /// In en, this message translates to:
  /// **'Any time'**
  String get projectSeasonAnyTime;

  /// Help under the season of the project form. Web catalogue (projects): same text.
  ///
  /// In en, this message translates to:
  /// **'The season follows the hemisphere of the home ({hemisphere}): change it in the settings of the home.'**
  String projectSeasonHemisphereHelp(String hemisphere);

  /// Help of the Materials section of the task form. Web catalogue (tasks): same text.
  ///
  /// In en, this message translates to:
  /// **'Stock items the task needs, with the quantity. Marking the task done takes these quantities from the stock.'**
  String get materialsFormHelp;

  /// Button of the Materials section of the task form that adds a line. Web catalogue (tasks): same text.
  ///
  /// In en, this message translates to:
  /// **'Add a line'**
  String get addMaterialLine;

  /// Label of the button that removes a line of the Materials section of the task form. Web catalogue (tasks): same text.
  ///
  /// In en, this message translates to:
  /// **'Remove this line'**
  String get removeMaterialLine;

  /// Notice of the Materials section when the limit is reached. Web catalogue (tasks): same text.
  ///
  /// In en, this message translates to:
  /// **'A task lists at most {max} stock items.'**
  String materialsLimit(int max);

  /// Help under the Photo of the report form. Web catalogue (reports): same text; the app names its own limit.
  ///
  /// In en, this message translates to:
  /// **'A photo is optional: a JPEG, PNG or WebP image, {max} at most. Its location and other metadata are removed.'**
  String reportPhotoHelpSize(String max);

  /// A file size in megabytes, as the web writes it (filesizeformat).
  ///
  /// In en, this message translates to:
  /// **'{count} MB'**
  String sizeMegabytes(int count);

  /// Heading of the photos and files attached to a task, on its page. Web catalogue (tasks): Photos and files.
  ///
  /// In en, this message translates to:
  /// **'Photos and files'**
  String get attachmentsHeading;

  /// Button under the photos and files of a task. Web catalogue (tasks): Add photos or files.
  ///
  /// In en, this message translates to:
  /// **'Add photos or files'**
  String get addAttachments;

  /// A task with no photo nor file, in an archived home. Web catalogue (tasks): No file yet.
  ///
  /// In en, this message translates to:
  /// **'No file yet.'**
  String get attachmentsEmpty;

  /// Choice of the sheet that adds to a task: a file of the Files app or of the document picker.
  ///
  /// In en, this message translates to:
  /// **'Choose a file (PDF or photo)'**
  String get attachmentPickFile;

  /// Spoken label of a photo attached to a task. Web catalogue (tasks): Photo: %(name)s.
  ///
  /// In en, this message translates to:
  /// **'Photo: {name}'**
  String attachmentPhotoLabel(String name);

  /// Deletes a photo or a file of a task, and title of its confirmation. Web catalogue (tasks): Delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get attachmentDelete;

  /// Body of the confirmation of deleting a photo or a file of a task.
  ///
  /// In en, this message translates to:
  /// **'{name} disappears from the task.'**
  String attachmentDeleteBody(String name);

  /// Message after a photo or a file of a task was deleted.
  ///
  /// In en, this message translates to:
  /// **'File deleted.'**
  String get attachmentDeleted;

  /// Refusal. Web catalogue (tasks): At most %(max)d attachments for a task.
  ///
  /// In en, this message translates to:
  /// **'At most 30 attachments for a task.'**
  String get errTooManyAttachments;

  /// A file whose bytes have not come from the server yet; it comes with the next sync.
  ///
  /// In en, this message translates to:
  /// **'File not on this phone'**
  String get fileNotHere;

  /// Opens a file of a task in another app of the phone (the share sheet).
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get fileOpen;

  /// Message when the system could not give a file to another app.
  ///
  /// In en, this message translates to:
  /// **'No app of this phone opens this file.'**
  String get fileOpenFailed;

  /// A file size in bytes, as the web writes it (filesizeformat).
  ///
  /// In en, this message translates to:
  /// **'{count} bytes'**
  String fileSizeBytes(int count);

  /// A file size in kilobytes, one decimal, as the web writes it (filesizeformat).
  ///
  /// In en, this message translates to:
  /// **'{count} KB'**
  String fileSizeKb(String count);

  /// A file size in megabytes, one decimal, as the web writes it (filesizeformat).
  ///
  /// In en, this message translates to:
  /// **'{count} MB'**
  String fileSizeMb(String count);

  /// Spoken label of the photo of the label of a stock item. Web catalogue (stock): Label of %(name)s.
  ///
  /// In en, this message translates to:
  /// **'Label of {name}'**
  String articleLabelPhoto(String name);

  /// Entry of More, Help, and title of the interactive guide: five scenarios done on an example home (web ADR 0084). Glossary term guide.
  ///
  /// In en, this message translates to:
  /// **'Guide'**
  String get guide;

  /// Subtitle of the entry Guide of More. Web catalogue (core): (same).
  ///
  /// In en, this message translates to:
  /// **'Five scenarios to try on an example home'**
  String get moreGuideText;

  /// Sentence under the title of the guide. Web catalogue (guide): (same).
  ///
  /// In en, this message translates to:
  /// **'Five short scenarios, done for real on an example home with fictional values. You delete the example home in one press when you are done.'**
  String get guideLead;

  /// A scenario of the guide with its number, as the web writes it ("1. Create a home"). The title comes from design/guide.json.
  ///
  /// In en, this message translates to:
  /// **'{number}. {title}'**
  String guideNumbered(int number, String title);

  /// A step of a scenario of the guide with its number, as the web writes it ("2.1 Add a room"). The title comes from design/guide.json.
  ///
  /// In en, this message translates to:
  /// **'{scenario}.{step} {title}'**
  String guideStepNumbered(int scenario, String step, String title);

  /// How far a scenario of the guide is: steps ticked of the steps it counts (an optional one does not). Web catalogue (guide): %(done)s sur %(total)s.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String guideProgress(int done, int total);

  /// Pill of a scenario of the guide whose steps are all ticked. Web catalogue (guide), context guide scenario: Fait.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get guideScenarioDone;

  /// Pill of a step of the guide that is ticked (une étape). Web catalogue (guide), context guide step: Faite.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get guideStepDone;

  /// Pill of a step of the guide that does not count in the progress (une étape). Web catalogue (guide): Facultative.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get guideOptional;

  /// Button of a step of the guide: opens its form with the values of the example in it; nothing is saved yet. Web catalogue (guide): (same).
  ///
  /// In en, this message translates to:
  /// **'Fill in for me'**
  String get guideFill;

  /// Button of a step of the guide: opens its screen, or its form empty, in the example home. Web catalogue (guide), context guide step: Ouvrir.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get guideOpen;

  /// Button of a step of the guide that leaves no trace in the data: ticks it by hand. Web catalogue (guide): (same).
  ///
  /// In en, this message translates to:
  /// **'Mark as done'**
  String get guideMarkDone;

  /// Under a step of the guide when there is no example home yet. Web catalogue (guide): (same).
  ///
  /// In en, this message translates to:
  /// **'Add the example home first, in the first scenario.'**
  String get guideNeedsHome;

  /// Card of a scenario of the guide when a step of an earlier one is not ticked. Web catalogue (guide): (same).
  ///
  /// In en, this message translates to:
  /// **'The earlier scenarios are not all done. The guide can add what they make to the example home, so that you can start here.'**
  String get guideCatchUpText;

  /// Card of a scenario of the guide when there is no example home yet. Web catalogue (guide): (same).
  ///
  /// In en, this message translates to:
  /// **'There is no example home yet. The guide can make it, with what the earlier scenarios add, so that you can start here.'**
  String get guideCatchUpNoHome;

  /// Button of the card of catching up: makes the example home if needed and adds the rows of the earlier scenarios it lacks. Web catalogue (guide): (same).
  ///
  /// In en, this message translates to:
  /// **'Add what the earlier scenarios make'**
  String get guideCatchUp;

  /// Message once the guide added what the earlier scenarios make. Web catalogue (guide): (same).
  ///
  /// In en, this message translates to:
  /// **'The earlier scenarios are done in the example home.'**
  String get guideCaughtUp;

  /// Link of the banner of the example home, and last button of the last scenario. Web catalogue (guide): (same).
  ///
  /// In en, this message translates to:
  /// **'Back to the guide'**
  String get guideBack;

  /// The disposable home of the guide: heading of its card on the guide, and its banner. Glossary term example-home.
  ///
  /// In en, this message translates to:
  /// **'Example home'**
  String get exampleHome;

  /// Banner of every screen of the example home. Web catalogue (guide): the same, with "on this instance" for "on this phone" (the example home never leaves the phone).
  ///
  /// In en, this message translates to:
  /// **'Fictional values, to try Housecairn for real. It stays on this phone.'**
  String get exampleBannerText;

  /// Button of the guide and of the banner of the example home: one press, one confirmation, no name to type. Web catalogue (guide): (same).
  ///
  /// In en, this message translates to:
  /// **'Delete the example home'**
  String get exampleDelete;

  /// Title of the confirmation of Delete the example home. Web catalogue (guide): (same).
  ///
  /// In en, this message translates to:
  /// **'Delete the example home?'**
  String get exampleDeleteTitle;

  /// Text of the confirmation of Delete the example home. Web catalogue (guide): (same).
  ///
  /// In en, this message translates to:
  /// **'Everything in it goes, for good. Your other homes do not change.'**
  String get exampleDeleteBody;

  /// Message once the example home is deleted. Web catalogue (guide): (same).
  ///
  /// In en, this message translates to:
  /// **'The example home was deleted.'**
  String get exampleDeleted;

  /// Pill next to the name of the example home in the list of homes. Web catalogue (homes), context home: Exemple.
  ///
  /// In en, this message translates to:
  /// **'Example'**
  String get exampleMark;

  /// Under the title of the form of a new home opened from the guide. Web catalogue (homes): (same).
  ///
  /// In en, this message translates to:
  /// **'This is the example home of the guide: its values are fictional, and you delete it in one press when you are done.'**
  String get exampleNewHomeNotice;

  /// Card of an empty Today. Web catalogue (tasks): (same).
  ///
  /// In en, this message translates to:
  /// **'Not sure where to start? Try Housecairn on an example home, in five short scenarios.'**
  String get todayGuideText;

  /// Button of the card Guide of an empty Today. Web catalogue (tasks): (same).
  ///
  /// In en, this message translates to:
  /// **'Open the guide'**
  String get todayGuideOpen;

  /// Button to the previous scenario of the guide, under its steps, as the web writes it. The title comes from design/guide.json.
  ///
  /// In en, this message translates to:
  /// **'‹ {title}'**
  String guidePrevious(String title);

  /// Button to the next scenario of the guide, under its steps, as the web writes it. The title comes from design/guide.json.
  ///
  /// In en, this message translates to:
  /// **'{title} ›'**
  String guideNext(String title);

  /// Web catalogue (labels): QR labels.
  ///
  /// In en, this message translates to:
  /// **'QR labels'**
  String get qrLabels;

  /// Web catalogue (labels): QR label.
  ///
  /// In en, this message translates to:
  /// **'QR label'**
  String get qrLabel;

  /// Subtitle of QR labels in More. Web catalogue (core, More): Stickers that open a room, an item or an article.
  ///
  /// In en, this message translates to:
  /// **'Stickers that open a room, an item or an article'**
  String get moreLabelsText;

  /// Title of the scanner of QR labels, and its button on QR labels.
  ///
  /// In en, this message translates to:
  /// **'Scan a label'**
  String get scanLabel;

  /// Web catalogue (labels): Make a QR label.
  ///
  /// In en, this message translates to:
  /// **'Make a QR label'**
  String get makeQrLabel;

  /// Web catalogue (labels): QR label of %(name)s.
  ///
  /// In en, this message translates to:
  /// **'QR label of {name}'**
  String labelOf(String name);

  /// Spoken label of the drawn QR code. Web catalogue (labels): QR code of %(name)s.
  ///
  /// In en, this message translates to:
  /// **'QR code of {name}'**
  String labelQrOf(String name);

  /// Under the QR code of a label made on the phone (docs/adr/0014-qr-labels.md); the web says it holds an address.
  ///
  /// In en, this message translates to:
  /// **'The QR code holds this code and nothing else, no address:'**
  String get labelHolds;

  /// Web catalogue (labels): Open the page.
  ///
  /// In en, this message translates to:
  /// **'Open the page'**
  String get labelOpenPage;

  /// Web catalogue (labels): Print.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get labelPrint;

  /// Web catalogue (labels): Layout.
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get labelLayout;

  /// Web catalogue (labels): A4 sheet, 3 by 8 labels (63.5 by 33.9 mm).
  ///
  /// In en, this message translates to:
  /// **'A4 sheet, 3 by 8 labels (63.5 by 33.9 mm)'**
  String get labelLayoutA4;

  /// Web catalogue (labels): 62 mm roll, one label per page (label printer).
  ///
  /// In en, this message translates to:
  /// **'62 mm roll, one label per page (label printer)'**
  String get labelLayoutRoll;

  /// Web catalogue (labels): Print this label.
  ///
  /// In en, this message translates to:
  /// **'Print this label'**
  String get labelPrintThis;

  /// Web catalogue (labels): If the sticker is lost or shared.
  ///
  /// In en, this message translates to:
  /// **'If the sticker is lost or shared'**
  String get labelLostTitle;

  /// Web catalogue (labels): A new label has a new code; the old sticker stops opening anything.
  ///
  /// In en, this message translates to:
  /// **'A new label has a new code; the old sticker stops opening anything.'**
  String get labelLostText;

  /// Web catalogue (labels): Make a new label.
  ///
  /// In en, this message translates to:
  /// **'Make a new label'**
  String get labelRegenerate;

  /// Web catalogue (labels): Revoke the label.
  ///
  /// In en, this message translates to:
  /// **'Revoke the label'**
  String get labelRevoke;

  /// Title of the confirmation before a label is revoked.
  ///
  /// In en, this message translates to:
  /// **'Revoke the label?'**
  String get labelRevokeTitle;

  /// Text of the confirmation before a label is revoked.
  ///
  /// In en, this message translates to:
  /// **'The sticker will no longer open anything. A revoked label cannot be brought back.'**
  String get labelRevokeBody;

  /// Web catalogue (labels): QR label revoked: the sticker no longer opens anything.
  ///
  /// In en, this message translates to:
  /// **'QR label revoked: the sticker no longer opens anything.'**
  String get labelRevoked;

  /// Web catalogue (labels): The old sticker no longer opens anything. Print the new label.
  ///
  /// In en, this message translates to:
  /// **'The old sticker no longer opens anything. Print the new label.'**
  String get labelRegenerated;

  /// Introduction of QR labels; the web's, with this phone as the reader.
  ///
  /// In en, this message translates to:
  /// **'Tick what to label, choose a layout and print the sheet. Scanning a sticker with this phone opens the page of the object.'**
  String get labelsIntro;

  /// Web catalogue (labels): No label yet.
  ///
  /// In en, this message translates to:
  /// **'No label yet'**
  String get labelNoneYet;

  /// Web catalogue (labels): No label.
  ///
  /// In en, this message translates to:
  /// **'No label'**
  String get labelNone;

  /// Web catalogue (labels): Up to %(max)s labels at a time.
  ///
  /// In en, this message translates to:
  /// **'Up to {max} labels at a time.'**
  String labelsMax(int max);

  /// Web catalogue (labels): A label is made for each object ticked that has none.
  ///
  /// In en, this message translates to:
  /// **'A label is made for each object ticked that has none.'**
  String get labelsMadeForTicked;

  /// Web catalogue (labels): You can print the labels that exist; members who can edit make new ones.
  ///
  /// In en, this message translates to:
  /// **'You can print the labels that exist; members who can edit make new ones.'**
  String get labelsReadOnly;

  /// Web catalogue (labels): Print the labels.
  ///
  /// In en, this message translates to:
  /// **'Print the labels'**
  String get labelsPrint;

  /// Web catalogue (labels): Nothing to label yet: add rooms, items or stock items first.
  ///
  /// In en, this message translates to:
  /// **'Nothing to label yet: add rooms, items or stock items first.'**
  String get labelsEmpty;

  /// Web catalogue (labels): Choose the objects from the list.
  ///
  /// In en, this message translates to:
  /// **'Choose the objects from the list.'**
  String get labelsChoose;

  /// Group of the rooms in QR labels.
  ///
  /// In en, this message translates to:
  /// **'Rooms'**
  String get labelSectionRooms;

  /// Group of the items in QR labels.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get labelSectionItems;

  /// Group of the stock items in QR labels.
  ///
  /// In en, this message translates to:
  /// **'Stock items'**
  String get labelSectionArticles;

  /// Web catalogue (labels): Room.
  ///
  /// In en, this message translates to:
  /// **'Room'**
  String get labelKindRoom;

  /// Web catalogue (labels): Item.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get labelKindItem;

  /// Web catalogue (labels): Stock item.
  ///
  /// In en, this message translates to:
  /// **'Stock item'**
  String get labelKindArticle;

  /// Under the view of the camera, in the scanner of labels.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at the QR code of a label.'**
  String get scanHint;

  /// Spoken label of the view of the camera in the scanner.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get scanCamera;

  /// The person refused the camera to the scanner.
  ///
  /// In en, this message translates to:
  /// **'Housecairn needs the camera to read a code. Allow it in the settings of the phone, then try again.'**
  String get scanDenied;

  /// No camera for the scanner.
  ///
  /// In en, this message translates to:
  /// **'This phone has no camera to read a code.'**
  String get scanUnavailable;

  /// A scanned QR code that holds no label code.
  ///
  /// In en, this message translates to:
  /// **'This QR code is not a Housecairn label.'**
  String get scanNotLabel;

  /// A scanned label code that no label of this phone has (docs/adr/0014-qr-labels.md).
  ///
  /// In en, this message translates to:
  /// **'This label is not known on this phone. It was made on another phone or on the web, or its home is not on this phone.'**
  String get scanUnknown;

  /// A scanned label that was revoked.
  ///
  /// In en, this message translates to:
  /// **'This label was revoked: it no longer opens anything.'**
  String get scanRevoked;

  /// A scanned label whose room, item or stock item was deleted.
  ///
  /// In en, this message translates to:
  /// **'What this label opened was deleted.'**
  String get scanGone;

  /// Web catalogue (labels): Choose between 1 and %(max)d labels.
  ///
  /// In en, this message translates to:
  /// **'Choose between 1 and 200 labels.'**
  String get errTooManyLabels;

  /// Button of the list of projects and title of the comparison. Web catalogue (projects): Comparer les projets.
  ///
  /// In en, this message translates to:
  /// **'Compare projects'**
  String get compareProjects;

  /// Primary button of the list in its mode of comparison. Web catalogue (projects): Comparer les projets cochés.
  ///
  /// In en, this message translates to:
  /// **'Compare the ticked projects'**
  String get compareTicked;

  /// Comparison with fewer than two projects. Web catalogue (projects): Cochez au moins deux projets dans la liste pour les comparer.
  ///
  /// In en, this message translates to:
  /// **'Tick at least two projects in the list to compare them.'**
  String get compareTickTwo;

  /// Spoken name of the table of the comparison (its caption on the web). Web catalogue (projects): Les projets côte à côte.
  ///
  /// In en, this message translates to:
  /// **'The projects side by side'**
  String get compareCaption;

  /// Head of the column of the titles in the comparison. Web catalogue (projects): Projet.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get compareProject;

  /// Head of a column of the comparison. Web catalogue (projects): Coût prévu.
  ///
  /// In en, this message translates to:
  /// **'Planned cost'**
  String get comparePlannedCost;

  /// Head of a column of the comparison. Web catalogue (projects): Durée.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get compareDuration;

  /// Action of the bar of iOS that starts a selection of rows (web design/patterns.md, Platform adaptations, row 12); not a web string. iOS says Sélectionner.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get selectRows;

  /// Label of the barcode field of an item and a stock item. Web catalogue (barcodes): barcode (EAN), code-barres (EAN).
  ///
  /// In en, this message translates to:
  /// **'Barcode (EAN)'**
  String get barcodeField;

  /// Help under the barcode field. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'The 8 to 14 digits under the bars. Scan it, or type it.'**
  String get barcodeHelp;

  /// Button next to the barcode field that opens the camera. Web catalogue (barcodes): Scan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get barcodeScan;

  /// Spoken label of the Scan button. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'Scan the barcode with the camera'**
  String get barcodeScanLabel;

  /// Title of the scanner opened from the barcode field.
  ///
  /// In en, this message translates to:
  /// **'Scan a barcode'**
  String get barcodeScanTitle;

  /// Under the view of the camera, for a barcode. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'Hold the barcode in front of the camera.'**
  String get barcodeScanHint;

  /// No camera for the barcode scanner. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'No camera could be used. Type the digits under the bars.'**
  String get barcodeNoCamera;

  /// While a scanned code is looked up. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'Looking this code up…'**
  String get barcodeLooking;

  /// The server's lookup did not end in time. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'The lookup is taking long. Scan the code again in a moment.'**
  String get barcodeTakingLong;

  /// Above what a lookup found. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'Found in {source}. Check before you use it: only the empty fields are filled, nothing is saved until you save the form.'**
  String barcodeFound(String source);

  /// Name of the category a lookup found (it goes in the notes). Web catalogue (barcodes): Category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get barcodeCategory;

  /// Spoken label of the photo a lookup found. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'Photo of the product'**
  String get barcodePhoto;

  /// Box under the photo a lookup found. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'Keep this photo, if the sheet has none'**
  String get barcodeKeepPhoto;

  /// Fills the empty fields with what a lookup found. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'Use these values'**
  String get barcodeUse;

  /// Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'This code is in none of the open databases. Fill the sheet by hand.'**
  String get barcodeNotFound;

  /// Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'The open databases could not be read. Try again later, or fill the sheet by hand.'**
  String get barcodeFailed;

  /// A scanned code with a wrong check digit. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'This code is not a valid barcode: check its digits.'**
  String get barcodeInvalid;

  /// The server's rate limit. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'Too many codes looked up in a short time. Try again in a minute.'**
  String get barcodeLimited;

  /// A lookup that got no answer (offline). Not a web string.
  ///
  /// In en, this message translates to:
  /// **'No connection: the code is kept with the sheet. Fill it by hand, or scan again later.'**
  String get barcodeOffline;

  /// The person refused the lookup, alone. Not a web string.
  ///
  /// In en, this message translates to:
  /// **'The code is kept with the sheet. Looking it up in the open databases is off on this phone (Settings, in More).'**
  String get barcodeOffAlone;

  /// The server's lookup is off. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'The code is kept with the sheet. Looking it up in the open databases is off on this server.'**
  String get barcodeOffServer;

  /// The server refused the app on its lookup (web v0.5.1). Not a web string.
  ///
  /// In en, this message translates to:
  /// **'The code is kept with the sheet. This server does not look codes up for the app yet.'**
  String get barcodeServerUnavailable;

  /// Credit of a photo from an open database. Web catalogue (barcodes): Photo by %(author)s.
  ///
  /// In en, this message translates to:
  /// **'Photo by {author}'**
  String photoBy(String author);

  /// Title of the question asked at the first scan, when the phone is alone. Not a web string.
  ///
  /// In en, this message translates to:
  /// **'Look up barcodes'**
  String get barcodeConsentTitle;

  /// First paragraph of the question of the first scan. Not a web string.
  ///
  /// In en, this message translates to:
  /// **'The phone can ask open databases what a scanned code is, to fill the name, the brand and a photo for you.'**
  String get barcodeConsentIntro;

  /// Heading of the question of the first scan. Not a web string.
  ///
  /// In en, this message translates to:
  /// **'What leaves the phone'**
  String get barcodeConsentWhatTitle;

  /// What the lookup sends. Not a web string.
  ///
  /// In en, this message translates to:
  /// **'The code you scan, and nothing else: no name, no home, no account. Only when you scan.'**
  String get barcodeConsentWhat;

  /// Heading of the question of the first scan. Not a web string.
  ///
  /// In en, this message translates to:
  /// **'To whom'**
  String get barcodeConsentWhoTitle;

  /// Who receives the code. Not a web string.
  ///
  /// In en, this message translates to:
  /// **'Open Products Facts, then Open Food Facts, two open databases of the Open Food Facts project. Like any website, they see the address of your connection.'**
  String get barcodeConsentWho;

  /// Heading of the question of the first scan. Not a web string.
  ///
  /// In en, this message translates to:
  /// **'Licences'**
  String get barcodeConsentLicenceTitle;

  /// Licences of the data and photos. Web About page names the same licences.
  ///
  /// In en, this message translates to:
  /// **'Their data is under the ODbL and their photos under CC BY-SA 3.0: a photo kept shows its author and its source under it.'**
  String get barcodeConsentLicence;

  /// Last line of the question of the first scan. Not a web string.
  ///
  /// In en, this message translates to:
  /// **'You can change this at any time in Settings, in More. Without it, a scan only fills the code.'**
  String get barcodeConsentChange;

  /// Button of the question of the first scan. Not a web string.
  ///
  /// In en, this message translates to:
  /// **'Allow the lookup'**
  String get barcodeConsentAllow;

  /// Button of the question of the first scan. Not a web string.
  ///
  /// In en, this message translates to:
  /// **'Keep only the code'**
  String get barcodeConsentRefuse;

  /// Switch in Settings when the phone is alone. Web catalogue (barcodes): Online lookup of barcodes.
  ///
  /// In en, this message translates to:
  /// **'Online lookup of barcodes'**
  String get barcodeLookupSetting;

  /// Text of the switch in Settings. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'Ask Open Products Facts, then Open Food Facts, what a scanned code is. Only the code is sent, nothing else. Off: a code is only kept.'**
  String get barcodeLookupSettingText;

  /// Error of the barcode field. Web catalogue (barcodes), same.
  ///
  /// In en, this message translates to:
  /// **'Not a valid barcode: type the 8, 12, 13 or 14 digits under the bars (EAN-8, UPC-A, EAN-13 or GTIN-14).'**
  String get errEanInvalid;

  /// Last choice of the stock items of a materials line: a new stock item. Web catalogue (tasks): Ajouter un article….
  ///
  /// In en, this message translates to:
  /// **'Add a stock item…'**
  String get materialAddArticle;

  /// Heading of the fields of a stock item added with a task. Web catalogue (tasks): Nouvel article.
  ///
  /// In en, this message translates to:
  /// **'New stock item'**
  String get materialNewArticle;

  /// Label of the name of a stock item added with a task. Web catalogue (tasks): Nom du nouvel article.
  ///
  /// In en, this message translates to:
  /// **'Name of the new stock item'**
  String get materialNewArticleName;

  /// Help of the fields of a stock item added with a task. Web catalogue (tasks): same text.
  ///
  /// In en, this message translates to:
  /// **'Only used with Add a stock item… in the list above. The item joins the stock of the home when you save the task; complete it on its sheet.'**
  String get materialNewArticleHelp;

  /// Error of an empty name of a stock item added with a task. Web catalogue (tasks): same text.
  ///
  /// In en, this message translates to:
  /// **'Give the name of the new stock item.'**
  String get errNewArticleName;

  /// Error of a stock item added with a task whose name is in the stock. Web catalogue (tasks): same text.
  ///
  /// In en, this message translates to:
  /// **'{name} is already in the stock of this home: choose it in the list.'**
  String errNewArticleInStock(String name);

  /// Error of a stock item added twice by the lines of a task. Web catalogue (tasks): same text.
  ///
  /// In en, this message translates to:
  /// **'{name} is already added by another line: a stock item is listed once.'**
  String errNewArticleTwice(String name);

  /// Empty Stock section of a room page. Web catalogue (rooms): same text.
  ///
  /// In en, this message translates to:
  /// **'No stock item for this room yet.'**
  String get roomStockEmpty;

  /// Heading of the section of an item page that lists the stock items fitting it. Web catalogue (rooms, item page, after v0.5.1): same text.
  ///
  /// In en, this message translates to:
  /// **'Materials'**
  String get itemMaterials;

  /// Empty Materials section of an item page: no stock item fits it. Web catalogue (rooms, item page, after v0.5.1): same text.
  ///
  /// In en, this message translates to:
  /// **'No stock item linked to this yet.'**
  String get itemStockEmpty;

  /// Unit price of a stock item in the Materials section of an item page, after its quantity.
  ///
  /// In en, this message translates to:
  /// **'{price} each'**
  String itemStockUnitPrice(String price);

  /// Button of the Materials section of an item page: choose stock items of the home that fit the item. Web catalogue (rooms, item page, after v0.5.1): Link a stock item, a page there, a sheet here.
  ///
  /// In en, this message translates to:
  /// **'Link a stock item…'**
  String get itemStockLink;

  /// Button of the Materials section of an item page: the stock item form, the item ticked in its Compatible items. Web catalogue (tasks): Nouvel article.
  ///
  /// In en, this message translates to:
  /// **'New stock item…'**
  String get itemStockNew;

  /// Under the title of the stock item form opened by New stock item… on an item page: the item the new stock item fits, whatever is ticked. Web catalogue (stock): Il sera lié à %(name)s.
  ///
  /// In en, this message translates to:
  /// **'It will be linked to {name}.'**
  String articleWillLink(String name);

  /// Title of the sheet opened by Link a stock item… on an item page.
  ///
  /// In en, this message translates to:
  /// **'Link stock items'**
  String get itemStockLinkTitle;

  /// Text at the top of the sheet Link stock items.
  ///
  /// In en, this message translates to:
  /// **'The stock items of this home that do not fit this item yet. Those you tick fit it, as in their Compatible items.'**
  String get itemStockLinkIntro;

  /// Action of the bar of the sheet Link stock items: the ticked stock items fit the item.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get itemStockLinkAction;

  /// Sheet Link stock items when no stock item is left to link.
  ///
  /// In en, this message translates to:
  /// **'Every stock item of this home already fits this item.'**
  String get itemStockLinkNone;

  /// Message of Link with nothing ticked in the sheet Link stock items.
  ///
  /// In en, this message translates to:
  /// **'Tick at least one stock item.'**
  String get itemStockNoneTicked;

  /// Title of the screen that invites a new phone into the family.
  ///
  /// In en, this message translates to:
  /// **'Invite a phone'**
  String get familyInviteTitle;

  /// Help of the invite screen, above the QR code.
  ///
  /// In en, this message translates to:
  /// **'On the other phone, open Housecairn, choose Join a family and scan this code. It works for 15 minutes.'**
  String get familyInviteHelp;

  /// What a screen reader says of the QR code of the invitation.
  ///
  /// In en, this message translates to:
  /// **'QR code of the invitation'**
  String get familyInviteQrLabel;

  /// Button of the invite screen, once the other phone scanned the code.
  ///
  /// In en, this message translates to:
  /// **'The other phone scanned it'**
  String get familyInviteCheck;

  /// Invite screen, when no phone has scanned the code yet.
  ///
  /// In en, this message translates to:
  /// **'No phone has scanned it yet. Try again in a moment.'**
  String get familyInviteNoPhoneYet;

  /// Invite screen, before the code is typed.
  ///
  /// In en, this message translates to:
  /// **'Type the six-digit code the other phone shows. If it shows no code, or another one, add nothing.'**
  String get familyInviteTypeCode;

  /// Label of the field of the six-digit code.
  ///
  /// In en, this message translates to:
  /// **'Six-digit code'**
  String get familyCodeLabel;

  /// Button that adds the phone whose code was typed.
  ///
  /// In en, this message translates to:
  /// **'Add this phone'**
  String get familyInviteAdmit;

  /// Invite screen, once the phone is added.
  ///
  /// In en, this message translates to:
  /// **'The phone is added. It gets the homes of the family at its next sync.'**
  String get familyInviteAdded;

  /// Title of the screen of a phone that joins a family.
  ///
  /// In en, this message translates to:
  /// **'Join a family'**
  String get familyJoinTitle;

  /// Help of the join screen.
  ///
  /// In en, this message translates to:
  /// **'On a phone of the family, choose Invite a phone, then scan the code it shows.'**
  String get familyJoinHelp;

  /// Button that opens the camera to scan the invitation.
  ///
  /// In en, this message translates to:
  /// **'Scan the code'**
  String get familyJoinScan;

  /// Label of the field where the text of the invitation is pasted.
  ///
  /// In en, this message translates to:
  /// **'Or paste the invitation'**
  String get familyJoinPasteLabel;

  /// Button of the join screen after the invitation is pasted.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get familyJoinContinue;

  /// Join screen, above the six-digit code.
  ///
  /// In en, this message translates to:
  /// **'Type this code on the phone that invited you.'**
  String get familyJoinShowCode;

  /// Button of the join screen once the code is typed on the other phone.
  ///
  /// In en, this message translates to:
  /// **'I typed it, open the family'**
  String get familyJoinDone;

  /// Title of the list of the phones of the family.
  ///
  /// In en, this message translates to:
  /// **'Phones of the family'**
  String get familyDevicesTitle;

  /// Row of the list of phones for the phone in hand.
  ///
  /// In en, this message translates to:
  /// **'This phone'**
  String get familyThisPhone;

  /// Row of the list of phones whose member is not known.
  ///
  /// In en, this message translates to:
  /// **'Phone {number}'**
  String familyPhoneNumber(int number);

  /// Pill of a phone that may invite and remove phones.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get familyAdmin;

  /// Button and tooltip that removes a phone from the family.
  ///
  /// In en, this message translates to:
  /// **'Remove this phone'**
  String get familyRemove;

  /// Confirmation before a phone is removed.
  ///
  /// In en, this message translates to:
  /// **'This phone will read nothing new of the family. What it already holds stays on it. Remove it?'**
  String get familyRemoveConfirm;

  /// Cancel button of the family screens.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get familyCancel;

  /// Error when the six-digit code typed is wrong.
  ///
  /// In en, this message translates to:
  /// **'This is not the code the other phone shows. Nothing was added.'**
  String get familyWrongCode;

  /// Error when the relay knows no family for the invitation or the recovery code.
  ///
  /// In en, this message translates to:
  /// **'No family was found for this code.'**
  String get familyNotFound;

  /// Error when the relay refuses a step of the family.
  ///
  /// In en, this message translates to:
  /// **'The relay refused it. Try again later.'**
  String get familyRelayRefused;

  /// Error when an invitation or the family log cannot be read, or the phone is not added yet.
  ///
  /// In en, this message translates to:
  /// **'This is not a valid invitation, or this phone is not added yet.'**
  String get familyDamaged;

  /// Error of a family step for any other reason.
  ///
  /// In en, this message translates to:
  /// **'That did not work. Try again.'**
  String get familyFailed;

  /// Title of the screen that shows the recovery code once.
  ///
  /// In en, this message translates to:
  /// **'Recovery code'**
  String get recoveryCodeTitle;

  /// Help of the screen that shows the recovery code.
  ///
  /// In en, this message translates to:
  /// **'Write this code down and keep it safe, away from your phones. With it alone, a new phone gets the family back. It will not be shown again.'**
  String get recoveryCodeHelp;

  /// Button that closes the recovery code screen.
  ///
  /// In en, this message translates to:
  /// **'I wrote it down'**
  String get recoveryCodeWritten;

  /// Title of the screen where the recovery code is typed.
  ///
  /// In en, this message translates to:
  /// **'Recover the family'**
  String get recoverTitle;

  /// Help of the screen where the recovery code is typed.
  ///
  /// In en, this message translates to:
  /// **'Type the recovery code you wrote down. This phone becomes an admin of the family.'**
  String get recoverHelp;

  /// Label of the field of the recovery code.
  ///
  /// In en, this message translates to:
  /// **'Recovery code'**
  String get recoveryCodeLabel;

  /// Button that recovers the family from the code.
  ///
  /// In en, this message translates to:
  /// **'Recover'**
  String get recoverContinue;

  /// Error when the recovery code typed is not valid.
  ///
  /// In en, this message translates to:
  /// **'This code is not valid. Check each character.'**
  String get recoveryCodeInvalid;

  /// Warning under the recovery code, which can still be copied.
  ///
  /// In en, this message translates to:
  /// **'Do not keep it in your photos or in the clipboard: a screenshot or a copy can be read by other apps or end up in a cloud backup.'**
  String get recoveryCodeWarning;

  /// Title of the screen where the person picks their member of the family on this phone.
  ///
  /// In en, this message translates to:
  /// **'Who are you?'**
  String get whoAreYouTitle;

  /// Help of the screen Who are you.
  ///
  /// In en, this message translates to:
  /// **'Choose your name. What you mark done on this phone shows it.'**
  String get whoAreYouHelp;

  /// Label of the field of a new member of the family.
  ///
  /// In en, this message translates to:
  /// **'Or add yourself, first name'**
  String get whoAreYouNewLabel;

  /// Button that adds a member of the family and chooses it for this phone.
  ///
  /// In en, this message translates to:
  /// **'Add me'**
  String get whoAreYouAdd;

  /// Error when the first name of a new member is empty.
  ///
  /// In en, this message translates to:
  /// **'Type a first name.'**
  String get whoAreYouNameRequired;

  /// Error when the first name of a new member is too long.
  ///
  /// In en, this message translates to:
  /// **'This name is too long.'**
  String get whoAreYouNameTooLong;

  /// Title of the screen of the encrypted export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get backupExportTitle;

  /// Help of the export screen.
  ///
  /// In en, this message translates to:
  /// **'The file holds every home of this phone, with its photos and files, encrypted with a passphrase. Without the passphrase nobody can open it, not even you.'**
  String get backupExportHelp;

  /// Label of the passphrase field of the export and of the import.
  ///
  /// In en, this message translates to:
  /// **'Passphrase'**
  String get backupPassphraseLabel;

  /// Label of the field where the passphrase of the export is typed a second time.
  ///
  /// In en, this message translates to:
  /// **'Passphrase again'**
  String get backupPassphraseAgainLabel;

  /// Button that makes the encrypted file and opens the share sheet.
  ///
  /// In en, this message translates to:
  /// **'Export and share'**
  String get backupExportGo;

  /// Shown while the file is encrypted or opened.
  ///
  /// In en, this message translates to:
  /// **'Working, this takes a few seconds.'**
  String get backupWorking;

  /// Shown once the export file was handed to the share sheet.
  ///
  /// In en, this message translates to:
  /// **'The file is made. Keep it somewhere other than this phone.'**
  String get backupExportDone;

  /// Error when the passphrase is empty.
  ///
  /// In en, this message translates to:
  /// **'Type a passphrase.'**
  String get backupPassphraseRequired;

  /// Error when the passphrase typed twice differs.
  ///
  /// In en, this message translates to:
  /// **'The two passphrases differ.'**
  String get backupPassphrasesDiffer;

  /// Error of the export for any reason.
  ///
  /// In en, this message translates to:
  /// **'The export did not work. Nothing was shared.'**
  String get backupExportFailed;

  /// Title of the screen of the import.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get backupImportTitle;

  /// Help of the import screen.
  ///
  /// In en, this message translates to:
  /// **'Choose an export file of Housecairn, then type its passphrase.'**
  String get backupImportHelp;

  /// Button that opens the file picker.
  ///
  /// In en, this message translates to:
  /// **'Choose the file'**
  String get backupImportPick;

  /// Button that opens the file picker once a file is chosen.
  ///
  /// In en, this message translates to:
  /// **'Choose another file'**
  String get backupImportPickAnother;

  /// Button that opens the file with the passphrase.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get backupImportOpen;

  /// Help once the file is open.
  ///
  /// In en, this message translates to:
  /// **'Restore every home of the file, or add one of them as a copy next to the homes of this phone.'**
  String get backupImportChoose;

  /// Button that restores every home of the file.
  ///
  /// In en, this message translates to:
  /// **'Restore everything'**
  String get backupImportRestore;

  /// Button of a home of the file that adds it as a copy.
  ///
  /// In en, this message translates to:
  /// **'Add as a copy'**
  String get backupImportCopy;

  /// Pill of an archived home of the file.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get backupArchived;

  /// Shown once the import wrote its rows.
  ///
  /// In en, this message translates to:
  /// **'The import is done.'**
  String get backupImportDone;

  /// Error when the passphrase of the import is wrong.
  ///
  /// In en, this message translates to:
  /// **'This passphrase does not open the file.'**
  String get backupWrongPassphrase;

  /// Error when the file was made by a newer version of the app.
  ///
  /// In en, this message translates to:
  /// **'This file comes from a newer version of Housecairn. Update the app, then import it.'**
  String get backupTooNew;

  /// Error when a restore finds homes of the file on this phone.
  ///
  /// In en, this message translates to:
  /// **'This phone already holds homes of this file. Nothing was written; add a home as a copy instead.'**
  String get backupHomesAlreadyHere;

  /// Error when the file cannot be read.
  ///
  /// In en, this message translates to:
  /// **'This file is damaged or is not an export of Housecairn.'**
  String get backupDamaged;

  /// Error of the import for any other reason.
  ///
  /// In en, this message translates to:
  /// **'The import did not work. Nothing was written.'**
  String get backupImportFailed;

  /// Heading of the member a task is assigned to.
  ///
  /// In en, this message translates to:
  /// **'Assigned to'**
  String get taskAssignedTo;

  /// A task assigned to no member.
  ///
  /// In en, this message translates to:
  /// **'Nobody'**
  String get taskAssignedNobody;

  /// Help of the screen where the address of a relay is typed.
  ///
  /// In en, this message translates to:
  /// **'Type the address of a Housecairn relay. Everything is encrypted on your phones before it leaves them: the relay cannot read your homes.'**
  String get relayAddressHelp;

  /// Label of the address of a relay.
  ///
  /// In en, this message translates to:
  /// **'Address of the relay'**
  String get relayAddressLabel;

  /// Button that checks the address of a relay.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get relayContinue;

  /// Button while the address of a relay is checked.
  ///
  /// In en, this message translates to:
  /// **'Checking the address…'**
  String get relayChecking;

  /// Error when the address typed is not a relay this app speaks to.
  ///
  /// In en, this message translates to:
  /// **'This address does not answer as a Housecairn relay. Check it and try again.'**
  String get relayNotARelay;

  /// Error when the address of a relay is not https.
  ///
  /// In en, this message translates to:
  /// **'The address of a relay starts with https://.'**
  String get relayNeedsHttps;

  /// Row that starts a family space with this phone as its first phone.
  ///
  /// In en, this message translates to:
  /// **'Start a family space'**
  String get familyStartTitle;

  /// Text of the row that starts a family space.
  ///
  /// In en, this message translates to:
  /// **'This phone becomes the first of the family. You write down a recovery code.'**
  String get familyStartText;

  /// Text of the row that joins a family.
  ///
  /// In en, this message translates to:
  /// **'Scan the invitation another phone of the family shows.'**
  String get familyJoinRowText;

  /// Text of the row that recovers a family.
  ///
  /// In en, this message translates to:
  /// **'On a new phone, with the recovery code you wrote down.'**
  String get familyRecoverRowText;

  /// Title of the row of the sync with the family.
  ///
  /// In en, this message translates to:
  /// **'Sync with the family'**
  String get familySyncTitle;

  /// State of the sync when this phone was removed from the family.
  ///
  /// In en, this message translates to:
  /// **'This phone is no longer in the family. Your homes stay on it as they were.'**
  String get familySyncRemoved;

  /// State of the sync when the relay refused data for its quota.
  ///
  /// In en, this message translates to:
  /// **'The family space is full. New changes and photos stay on this phone until there is room.'**
  String get familySyncQuotaFull;

  /// State of the sync when the relay did not answer.
  ///
  /// In en, this message translates to:
  /// **'The relay cannot be reached for now. Your changes stay on this phone and go with the next sync.'**
  String get familySyncUnreachable;

  /// State of the sync when the relay asked to wait (429).
  ///
  /// In en, this message translates to:
  /// **'The relay asked to wait a little. The sync resumes at the next opening of the app, or when you tap “Sync now”.'**
  String get familySyncPaused;

  /// What the relay sees, under its address in Settings.
  ///
  /// In en, this message translates to:
  /// **'Everything is encrypted on the phones of the family: the relay cannot read it.'**
  String get familyRelayCannotRead;

  /// Text of the row that invites a phone.
  ///
  /// In en, this message translates to:
  /// **'Add the phone of someone in your home.'**
  String get familyInviteRowText;

  /// Message when moving between family sync and a server directly.
  ///
  /// In en, this message translates to:
  /// **'A phone is used in one way at a time. Go back to “Alone on this phone” first.'**
  String get familyLeaveOtherWayFirst;

  /// Changes of this phone not sent to the relay yet.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change waits to be sent.} other{{count} changes wait to be sent.}}'**
  String familySyncWaiting(int count);

  /// Error of a step of the family (start, join, recover) when the relay did not answer.
  ///
  /// In en, this message translates to:
  /// **'The relay cannot be reached. Check the connection and try again.'**
  String get familyRelayUnreachable;

  /// Row and dialog title that takes this phone out of the family, back to Alone on this phone.
  ///
  /// In en, this message translates to:
  /// **'Leave the family'**
  String get familyLeaveTitle;

  /// Text of the row that leaves the family.
  ///
  /// In en, this message translates to:
  /// **'Go back to “Alone on this phone”. Your data stays here.'**
  String get familyLeaveRowText;

  /// First line of the confirmation to leave the family.
  ///
  /// In en, this message translates to:
  /// **'This phone keeps everything it holds, and no longer sends or receives anything from the family.'**
  String get familyLeaveText;

  /// Second line of the confirmation to leave the family.
  ///
  /// In en, this message translates to:
  /// **'The keys of the family are deleted from this phone. To come back, join again with an invitation or the recovery code.'**
  String get familyLeaveKeys;

  /// Button that confirms leaving the family.
  ///
  /// In en, this message translates to:
  /// **'Leave the family'**
  String get familyLeaveConfirm;

  /// Text of the Settings row that offers Who are you, while this phone has no member.
  ///
  /// In en, this message translates to:
  /// **'Choose which member of the family you are on this phone.'**
  String get familyWhoRowText;

  /// Title of the Settings row that says what wakes this phone when another phone of the family syncs.
  ///
  /// In en, this message translates to:
  /// **'Wake-ups'**
  String get pushWakeTitle;

  /// Wake-ups row: the UnifiedPush distributor the person chose wakes the phone.
  ///
  /// In en, this message translates to:
  /// **'Woken through UnifiedPush, by {distributor}, as soon as another phone of the family syncs. Tap to choose another distributor.'**
  String pushWakeUnifiedPush(String distributor);

  /// Wake-ups row: Google's push service wakes the phone.
  ///
  /// In en, this message translates to:
  /// **'Woken through Firebase Cloud Messaging, from Google, as soon as another phone of the family syncs.'**
  String get pushWakeFcm;

  /// Wake-ups row on an iPhone.
  ///
  /// In en, this message translates to:
  /// **'Woken by Apple\'s push service as soon as another phone of the family syncs.'**
  String get pushWakeApns;

  /// Wake-ups row when no push service wakes the phone.
  ///
  /// In en, this message translates to:
  /// **'Nothing wakes this phone at once: no UnifiedPush distributor is installed, or the relay does not wake this phone. It still syncs in the background, about every 15 minutes when the system allows it, and at each opening.'**
  String get pushWakeNone;

  /// Title of the list of the UnifiedPush distributors installed on the phone.
  ///
  /// In en, this message translates to:
  /// **'Choose the distributor'**
  String get pushChooseDistributor;

  /// Title of the screen of the subscription to Family sync, and of its row in Settings.
  ///
  /// In en, this message translates to:
  /// **'Family sync subscription'**
  String get subscriptionTitle;

  /// Row of Settings: the space of the family has no subscription yet, on a relay that asks for one.
  ///
  /// In en, this message translates to:
  /// **'Not subscribed yet.'**
  String get subscriptionRowNone;

  /// Row of Settings: the space is paid.
  ///
  /// In en, this message translates to:
  /// **'Subscribed. Family sync is on.'**
  String get subscriptionRowActive;

  /// Row of Settings: the space is not paid, nothing is sent.
  ///
  /// In en, this message translates to:
  /// **'Read only: your changes wait on this phone.'**
  String get subscriptionRowReadOnly;

  /// State of the subscription: paid, until a date.
  ///
  /// In en, this message translates to:
  /// **'Subscribed. Family sync is on until {date}.'**
  String subscriptionStateActive(String date);

  /// State of the subscription: paid, the relay gave no end date.
  ///
  /// In en, this message translates to:
  /// **'Subscribed. Family sync is on.'**
  String get subscriptionStateActiveNoDate;

  /// State of the subscription: grace period after a failed payment.
  ///
  /// In en, this message translates to:
  /// **'The store could not take the payment. Family sync goes on for a few days: update the payment method in the store.'**
  String get subscriptionStateGrace;

  /// State of the subscription: ended.
  ///
  /// In en, this message translates to:
  /// **'The subscription ended. Family sync is read only.'**
  String get subscriptionStateExpired;

  /// State of the subscription: refunded by the store.
  ///
  /// In en, this message translates to:
  /// **'The subscription was refunded. Family sync is read only.'**
  String get subscriptionStateRefunded;

  /// State of the subscription: a space that was never paid for, on a relay that asks for payment.
  ///
  /// In en, this message translates to:
  /// **'This family space is not subscribed to Family sync yet. It is read only.'**
  String get subscriptionStateNone;

  /// Banner above the navigation bar: the space is not paid, never was.
  ///
  /// In en, this message translates to:
  /// **'Read only: this family space is not subscribed yet. Your changes stay on this phone and go once it is.'**
  String get subscriptionBannerNone;

  /// Banner above the navigation bar: the subscription ended or was refunded.
  ///
  /// In en, this message translates to:
  /// **'Read only: the Family sync subscription ended. Your changes stay on this phone and go once it is renewed.'**
  String get subscriptionBannerEnded;

  /// Warning, in the banner and on the screen of the subscription, of the day the relay deletes the space; says that the phones keep their data.
  ///
  /// In en, this message translates to:
  /// **'The relay deletes the family space in {days, plural, =0{less than a day} =1{1 day} other{{days} days}}. The data on your phones is never deleted.'**
  String subscriptionDeleteIn(int days);

  /// Reassurance on the screen of the subscription.
  ///
  /// In en, this message translates to:
  /// **'The data on your phones is never deleted, whatever happens to the subscription.'**
  String get subscriptionLocalDataKept;

  /// Introduction of the screen of the subscription.
  ///
  /// In en, this message translates to:
  /// **'Family sync keeps the phones of your family up to date through the Housecairn relay. Everything is encrypted on your phones before it leaves them: the relay cannot read it. A relay you run yourself needs no subscription.'**
  String get subscriptionIntro;

  /// Screen of the subscription on a relay that asks for none.
  ///
  /// In en, this message translates to:
  /// **'This relay asks for no subscription.'**
  String get subscriptionNotAsked;

  /// Screen of the subscription in the build without Google Play (F-Droid style).
  ///
  /// In en, this message translates to:
  /// **'This build of the app has no store to buy from. Family sync here works with a relay you run yourself, or with a Housecairn server.'**
  String get subscriptionNoStore;

  /// Screen of the subscription when the store does not answer.
  ///
  /// In en, this message translates to:
  /// **'The store is not available on this phone right now.'**
  String get subscriptionStoreUnavailable;

  /// Screen of the subscription when the store lists no product.
  ///
  /// In en, this message translates to:
  /// **'The store offers no subscription right now.'**
  String get subscriptionNoOffers;

  /// Screen of the subscription while the offers load.
  ///
  /// In en, this message translates to:
  /// **'Reading the offers of the store…'**
  String get subscriptionLoading;

  /// One offer: the price the store gives and the length of a period.
  ///
  /// In en, this message translates to:
  /// **'{price} per {period}'**
  String subscriptionPer(String price, String period);

  /// One offer: the free trial the store gives this person, with its length.
  ///
  /// In en, this message translates to:
  /// **'Includes a free trial of {length}.'**
  String subscriptionTrial(String length);

  /// A day, or several, after "per": "per day", "per 3 days".
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{day} other{{count} days}}'**
  String periodUnitDay(int count);

  /// A week, or several, after "per".
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{week} other{{count} weeks}}'**
  String periodUnitWeek(int count);

  /// A month, or several, after "per".
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{month} other{{count} months}}'**
  String periodUnitMonth(int count);

  /// A year, or several, after "per".
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{year} other{{count} years}}'**
  String periodUnitYear(int count);

  /// A length of days.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String periodLengthDay(int count);

  /// A length of weeks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 week} other{{count} weeks}}'**
  String periodLengthWeek(int count);

  /// A length of months.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 month} other{{count} months}}'**
  String periodLengthMonth(int count);

  /// A length of years.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 year} other{{count} years}}'**
  String periodLengthYear(int count);

  /// Button: buy this offer in the store.
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get subscriptionBuy;

  /// Spoken label of the subscribe button of an offer.
  ///
  /// In en, this message translates to:
  /// **'Subscribe, {offer}'**
  String subscriptionBuyLabel(String offer);

  /// Button: ask the store for the purchases of this account again.
  ///
  /// In en, this message translates to:
  /// **'Restore purchases'**
  String get subscriptionRestore;

  /// Help under the restore button.
  ///
  /// In en, this message translates to:
  /// **'Already subscribed with this store account, on another phone or after a reinstall? Restore the purchase: it is attached to this family space again.'**
  String get subscriptionRestoreHelp;

  /// Button: opens the page of the store where the subscription is managed or cancelled.
  ///
  /// In en, this message translates to:
  /// **'Manage the subscription in the store'**
  String get subscriptionManage;

  /// Under the offers, before the purchase: that the subscription renews automatically, and how it stops. Asked by App Review Guideline 3.1.2.
  ///
  /// In en, this message translates to:
  /// **'The store takes the payment. The subscription renews automatically at the end of each period unless you cancel it in the store before then; the period already paid runs to its end.'**
  String get subscriptionRenewal;

  /// Result of a purchase the relay accepted.
  ///
  /// In en, this message translates to:
  /// **'Thank you. Family sync is on for this family space.'**
  String get subscriptionMessageSubscribed;

  /// Result of a purchase the store holds (approval, slow payment).
  ///
  /// In en, this message translates to:
  /// **'The store is still confirming the purchase. Family sync turns on once it does.'**
  String get subscriptionMessagePending;

  /// Result of a purchase the person cancelled.
  ///
  /// In en, this message translates to:
  /// **'Purchase cancelled.'**
  String get subscriptionMessageCanceled;

  /// Result of a restore that found nothing.
  ///
  /// In en, this message translates to:
  /// **'No purchase to restore on this store account.'**
  String get subscriptionMessageNothingToRestore;

  /// Result when the relay answers 409: the purchase belongs to another space.
  ///
  /// In en, this message translates to:
  /// **'This purchase is already attached to another family space, so it cannot pay for this one. Nothing is broken: this space stays as it was.'**
  String get subscriptionMessageConflict;

  /// Result when the relay answers 400: the proof of purchase is not valid.
  ///
  /// In en, this message translates to:
  /// **'The relay did not accept this purchase. Try again later, or contact the person who runs the relay.'**
  String get subscriptionMessageRejected;

  /// Result when the relay did not answer: the purchase waits.
  ///
  /// In en, this message translates to:
  /// **'The relay cannot be reached. The store keeps the purchase, and it is sent again when the app opens.'**
  String get subscriptionMessageOffline;

  /// Result of a purchase that failed at the store.
  ///
  /// In en, this message translates to:
  /// **'The purchase did not go through.'**
  String get subscriptionMessageFailed;

  /// Result when the phone is in no family space yet.
  ///
  /// In en, this message translates to:
  /// **'Start or join a family first: the subscription pays for the space of your family.'**
  String get subscriptionMessageNeedsFamily;

  /// Title of the notification of the end of a subscription.
  ///
  /// In en, this message translates to:
  /// **'Family sync'**
  String get subscriptionNoticeTitle;

  /// Notification seven days before the deletion of the space.
  ///
  /// In en, this message translates to:
  /// **'The relay deletes your family space in 7 days unless the subscription is renewed. The data on your phones stays.'**
  String get subscriptionNoticeSevenDays;

  /// Notification one day before the deletion of the space.
  ///
  /// In en, this message translates to:
  /// **'The relay deletes your family space tomorrow unless the subscription is renewed. The data on your phones stays.'**
  String get subscriptionNoticeOneDay;

  /// State of the sync when the relay refuses what the phone sends for lack of a subscription (402).
  ///
  /// In en, this message translates to:
  /// **'Read only: the family space is not subscribed. Your changes wait on this phone.'**
  String get familySyncReadOnly;

  /// Under the recovery code: the person types two groups of it, to show it was written down.
  ///
  /// In en, this message translates to:
  /// **'To continue, type groups {first} and {second} of the code, as you wrote them down.'**
  String recoveryCodeCheckHelp(int first, int second);

  /// Label of the field where one group of the recovery code is typed.
  ///
  /// In en, this message translates to:
  /// **'Group {number}'**
  String recoveryCodeGroupLabel(int number);

  /// Error when the groups typed do not match the recovery code.
  ///
  /// In en, this message translates to:
  /// **'These groups do not match the code. Check what you wrote down.'**
  String get recoveryCodeCheckWrong;

  /// Warning on the recovery code screen: what losing everything means.
  ///
  /// In en, this message translates to:
  /// **'If you lose every phone and this code, nobody can read the data of the family again.'**
  String get recoveryCodeLost;

  /// Row of Settings that makes a new recovery code.
  ///
  /// In en, this message translates to:
  /// **'Make a new code and show it. The old one stops working.'**
  String get recoveryCodeRowText;

  /// Title of the dialog that asks before a new recovery code is made.
  ///
  /// In en, this message translates to:
  /// **'Make a new recovery code?'**
  String get recoveryCodeNewTitle;

  /// Body of the dialog that asks before a new recovery code is made.
  ///
  /// In en, this message translates to:
  /// **'The current code stops working and the keys of the family change. The new code is shown once: write it down before you leave the screen.'**
  String get recoveryCodeNewText;

  /// Button of the dialog that makes a new recovery code.
  ///
  /// In en, this message translates to:
  /// **'Make a new code'**
  String get recoveryCodeNewAction;

  /// Message when a phone that is not an admin asks for a new recovery code.
  ///
  /// In en, this message translates to:
  /// **'Only an admin phone can make a new recovery code.'**
  String get recoveryCodeAdminOnly;

  /// The reason the system shows when it asks for the fingerprint, the face or the code of the phone before a new recovery code.
  ///
  /// In en, this message translates to:
  /// **'Confirm it is you to make a new recovery code'**
  String get recoveryCodeReason;

  /// Message when the system check before a new recovery code failed.
  ///
  /// In en, this message translates to:
  /// **'The phone did not confirm it is you.'**
  String get recoveryCodeNotConfirmed;

  /// Title of the screen that says what the relay can and cannot know, and of the rows that open it.
  ///
  /// In en, this message translates to:
  /// **'What the relay sees'**
  String get relaySeesTitle;

  /// Text of the row that opens the screen of what the relay sees.
  ///
  /// In en, this message translates to:
  /// **'What the relay can and cannot know about your family.'**
  String get relaySeesRowText;

  /// Introduction of the screen of what the relay sees.
  ///
  /// In en, this message translates to:
  /// **'The relay is the server that passes your family’s changes from phone to phone. Your content is encrypted on your phones before it leaves them, and the relay never has the keys.'**
  String get relaySeesIntro;

  /// Heading of what the relay cannot read.
  ///
  /// In en, this message translates to:
  /// **'It cannot read'**
  String get relaySeesCannotHeading;

  /// What the relay cannot read: the content, and the homes.
  ///
  /// In en, this message translates to:
  /// **'Your homes: how many there are and their names, the rooms, items, tasks, notes, budget, contractors and photos.'**
  String get relaySeesCannotContent;

  /// What the relay cannot read: the names of the members.
  ///
  /// In en, this message translates to:
  /// **'The names of the people of your family.'**
  String get relaySeesCannotNames;

  /// What the relay cannot do: forge a change or add a phone.
  ///
  /// In en, this message translates to:
  /// **'It cannot change your data or add a phone to your family: each change is signed by a phone and every phone checks it.'**
  String get relaySeesCannotForge;

  /// Heading of what the relay sees.
  ///
  /// In en, this message translates to:
  /// **'It does see'**
  String get relaySeesSeesHeading;

  /// What the relay sees: the space, the number of phones, the membership changes.
  ///
  /// In en, this message translates to:
  /// **'That your family space exists, how many phones it has, and when a phone is added or removed.'**
  String get relaySeesSeesSpace;

  /// What the relay sees: times and sizes.
  ///
  /// In en, this message translates to:
  /// **'When each phone sends or fetches something, and how big it is (sizes are rounded up). From this it can tell how active your household is, and roughly how many photos it holds.'**
  String get relaySeesSeesRhythm;

  /// What the relay sees: the IP address and the push token.
  ///
  /// In en, this message translates to:
  /// **'The internet address of each phone, and the token used to wake it up.'**
  String get relaySeesSeesAddress;

  /// What the relay sees: the deletion of a home.
  ///
  /// In en, this message translates to:
  /// **'That a home was deleted, and when, but not how many homes remain.'**
  String get relaySeesSeesDeleted;

  /// What the relay sees: the subscription of the hosted relay.
  ///
  /// In en, this message translates to:
  /// **'On the Housecairn relay: whether your family has a subscription, through which store, and until when. Apple or Google knows your account bought it; they never receive your family’s identifier.'**
  String get relaySeesSeesSubscription;

  /// Heading of what a relay can still do.
  ///
  /// In en, this message translates to:
  /// **'It can still'**
  String get relaySeesCanHeading;

  /// What a relay can still do.
  ///
  /// In en, this message translates to:
  /// **'Stop answering, delete the family space, or hold back changes so that two phones differ for a while.'**
  String get relaySeesCanHarm;

  /// Closing line of the screen of what the relay sees: a relay run by the person.
  ///
  /// In en, this message translates to:
  /// **'If you run the relay yourself, all of this is known to whoever runs it, and no subscription is asked.'**
  String get relaySeesSelfHosted;

  /// Title of the screen of the app lock, and of its row in More.
  ///
  /// In en, this message translates to:
  /// **'App lock'**
  String get appLockTitle;

  /// Text of the row of More that opens the app lock.
  ///
  /// In en, this message translates to:
  /// **'Ask for your fingerprint, your face or the code of the phone to open the app.'**
  String get appLockRowText;

  /// Label of the switch of the app lock.
  ///
  /// In en, this message translates to:
  /// **'Lock the app'**
  String get appLockSwitch;

  /// What the app lock does, on its screen.
  ///
  /// In en, this message translates to:
  /// **'When it is on, Housecairn asks the phone to check you when you come back to the app after the delay below, and hides its content in the list of recent apps. The app has no code of its own: it is the fingerprint, the face or the code of your phone.'**
  String get appLockExplain;

  /// Why the switch of the app lock is greyed: the phone has no biometric and no code.
  ///
  /// In en, this message translates to:
  /// **'This phone has no fingerprint, face or code to check. Set one in the settings of the phone to turn the lock on.'**
  String get appLockUnavailable;

  /// Heading of the choice of the delay of the app lock.
  ///
  /// In en, this message translates to:
  /// **'Ask again after'**
  String get appLockDelayHeading;

  /// Delay of the app lock: every time the app comes back.
  ///
  /// In en, this message translates to:
  /// **'Right away'**
  String get appLockDelayImmediately;

  /// Delay of the app lock: one minute away.
  ///
  /// In en, this message translates to:
  /// **'1 minute'**
  String get appLockDelayOneMinute;

  /// Delay of the app lock: five minutes away.
  ///
  /// In en, this message translates to:
  /// **'5 minutes'**
  String get appLockDelayFiveMinutes;

  /// Explains the delay of the app lock.
  ///
  /// In en, this message translates to:
  /// **'How long the app may be away before it asks again.'**
  String get appLockDelayText;

  /// The reason the system shows when it checks the person to turn the app lock on.
  ///
  /// In en, this message translates to:
  /// **'Turn on the lock of Housecairn'**
  String get appLockOnReason;

  /// The reason the system shows when it checks the person to turn the app lock off.
  ///
  /// In en, this message translates to:
  /// **'Turn off the lock of Housecairn'**
  String get appLockOffReason;

  /// The reason the system shows when it checks the person to open the locked app.
  ///
  /// In en, this message translates to:
  /// **'Unlock Housecairn'**
  String get appLockUnlockReason;

  /// Title of the lock screen.
  ///
  /// In en, this message translates to:
  /// **'Housecairn is locked'**
  String get appLockLocked;

  /// Button of the lock screen.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get appLockUnlock;

  /// Message under the lock screen after a refused check.
  ///
  /// In en, this message translates to:
  /// **'The phone did not confirm it is you. Try again.'**
  String get appLockRefused;

  /// Message when turning the lock on failed the system check.
  ///
  /// In en, this message translates to:
  /// **'The lock stays off: the phone did not confirm it is you.'**
  String get appLockNotTurnedOn;

  /// Message when turning the lock off failed the system check.
  ///
  /// In en, this message translates to:
  /// **'The lock stays on: the phone did not confirm it is you.'**
  String get appLockNotTurnedOff;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
