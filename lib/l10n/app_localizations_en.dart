// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'HouseCairn';

  @override
  String get navToday => 'To do';

  @override
  String get navRooms => 'Home';

  @override
  String get navProjects => 'Projects';

  @override
  String get navBudget => 'Budget';

  @override
  String get navMore => 'More';

  @override
  String get navAdd => 'Add';

  @override
  String navStockToBuy(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count to buy',
      one: '$count to buy',
    );
    return '$_temp0';
  }

  @override
  String get roomsTab => 'Rooms';

  @override
  String get addSheetClose => 'Close';

  @override
  String get addEntryTask => 'A task';

  @override
  String get addEntryTaskText => 'To do once or on a schedule';

  @override
  String get addEntryReport => 'A problem to report';

  @override
  String get addEntryReportText => 'Something is broken or leaking';

  @override
  String get addEntryItem => 'A piece of equipment';

  @override
  String get addEntryItemText => 'Boiler, ventilation, washing machine…';

  @override
  String get addEntryProject => 'A project';

  @override
  String get addEntryProjectText => 'Several tasks and a budget';

  @override
  String get addEntryArticle => 'Something to restock';

  @override
  String get addEntryArticleText => 'Filter, batteries, bulbs… for the home';

  @override
  String get homeAlsoHere => 'Also in this home';

  @override
  String get homeEquipmentText =>
      'Appliances and surfaces, with their warranty and tasks';

  @override
  String get homeBudgetText => 'Planned, committed and paid';

  @override
  String homeOverdue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks overdue',
      one: '$count task overdue',
    );
    return '$_temp0';
  }

  @override
  String tileOverdue(int count) {
    return '$count overdue';
  }

  @override
  String get tileSoon => 'Soon';

  @override
  String get tileUpToDate => 'Up to date';

  @override
  String tileNext(String title, String day) {
    return 'Next: $title, $day';
  }

  @override
  String get roomTodoHere => 'To do here';

  @override
  String get roomProjects => 'Projects';

  @override
  String get taskPartOfProject => 'Part of the project';

  @override
  String get firstHomeTitle => 'What is your home called?';

  @override
  String get firstHomeField => 'Name of the home';

  @override
  String get moreHelpGroup => 'Help';

  @override
  String get about => 'About';

  @override
  String get aboutAttribution => 'Housecairn, by Robvred';

  @override
  String aboutVersion(String version, String build) {
    return 'Version $version ($build)';
  }

  @override
  String get aboutLicence => 'Free software under the AGPL-3.0 licence.';

  @override
  String get aboutSourceLink => 'Source code and security reports on GitHub.';

  @override
  String get aboutAi => 'Developed with an AI agent, under human review.';

  @override
  String get aboutLicences => 'Open source licences';

  @override
  String get legalPrivacy => 'Privacy policy';

  @override
  String get legalTerms => 'Terms of use';

  @override
  String get aboutLinks => 'Links';

  @override
  String get linkWebsite => 'Website';

  @override
  String get linkDocs => 'Documentation';

  @override
  String get linkAppCode => 'Application code';

  @override
  String get linkAddon => 'Home Assistant app';

  @override
  String get linkIntegration => 'Home Assistant integration';

  @override
  String get linkMobile => 'Mobile application';

  @override
  String get aboutBeta => 'iPhone beta (TestFlight)';

  @override
  String get aboutBetaOpen => 'Open the link';

  @override
  String get aboutBetaCopy => 'Copy the link';

  @override
  String get aboutBetaCopied => 'Link copied';

  @override
  String get aboutBetaCannotOpen => 'Nothing on this phone can open this link.';

  @override
  String get moreHomeGroup => 'Home';

  @override
  String get moreMeGroup => 'Me';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsOn => 'On';

  @override
  String get notificationsOff => 'Off';

  @override
  String get homes => 'My homes';

  @override
  String get brandName => 'HouseCairn';

  @override
  String get helpTooltip => 'Help for this page';

  @override
  String infoButton(Object subject) {
    return '$subject: more information';
  }

  @override
  String get infoClose => 'Close';

  @override
  String get homeSelectorTooltip => 'Choose a home';

  @override
  String get allHomes => 'All homes';

  @override
  String get todayOverdue => 'Overdue';

  @override
  String get todayToday => 'Today';

  @override
  String get todayComingUp => 'Coming up';

  @override
  String get todayNoDate => 'No date';

  @override
  String get todayEmpty => 'Nothing to do for now.';

  @override
  String dueOn(String date) {
    return 'Due $date';
  }

  @override
  String postponedTo(String date) {
    return 'Postponed to $date';
  }

  @override
  String postponedMessage(String date, String title) {
    return 'Postponed to $date: $title';
  }

  @override
  String get actionDone => 'Done';

  @override
  String get actionMore => 'More actions';

  @override
  String get actionSkip => 'Skip this time';

  @override
  String get actionPostpone => 'Postpone';

  @override
  String doneMessage(String title) {
    return 'Done: $title';
  }

  @override
  String skippedMessage(String title) {
    return 'Skipped this time: $title';
  }

  @override
  String get undo => 'Undo';

  @override
  String get newTask => 'New task';

  @override
  String get addTask => 'Add a task';

  @override
  String get task => 'Task';

  @override
  String get taskTitle => 'Title';

  @override
  String get taskDueDate => 'Due date';

  @override
  String get taskChooseDate => 'Choose a date';

  @override
  String get taskClearDate => 'Remove the date';

  @override
  String get repeat => 'Repeat';

  @override
  String get repeatOnce => 'Once';

  @override
  String get repeatFixed => 'Fixed date';

  @override
  String get repeatAfterLast => 'After the last time';

  @override
  String get repeatEvery => 'Every';

  @override
  String get unitDays => 'days';

  @override
  String get unitWeeks => 'weeks';

  @override
  String get unitMonths => 'months';

  @override
  String get unitYears => 'years';

  @override
  String get season => 'Season';

  @override
  String get seasonWholeYear => 'Whole year';

  @override
  String get seasonSpring => 'Spring';

  @override
  String get seasonSummer => 'Summer';

  @override
  String get seasonAutumn => 'Autumn';

  @override
  String get seasonWinter => 'Winter';

  @override
  String get seasonCustom => 'Custom months';

  @override
  String get taskNotes => 'Notes';

  @override
  String get taskNextDates => 'Next dates';

  @override
  String get taskHistory => 'History';

  @override
  String historyDone(String date) {
    return 'Done on $date';
  }

  @override
  String get historySkipped => 'Skipped';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get pickerDone => 'Done';

  @override
  String get homesArchived => 'Archived';

  @override
  String get newHome => 'New home';

  @override
  String get addHome => 'Add a home';

  @override
  String get homeName => 'Name';

  @override
  String get homeCurrency => 'Currency';

  @override
  String get homeHemisphere => 'Hemisphere';

  @override
  String get hemisphereNorth => 'Northern';

  @override
  String get hemisphereSouth => 'Southern';

  @override
  String get homeArchive => 'Archive this home';

  @override
  String get homeUnarchive => 'Restore this home';

  @override
  String get homeArchivedNotice =>
      'This home is archived: restore it to change it.';

  @override
  String get homeDelete => 'Delete this home';

  @override
  String homeDeleteTitle(String home) {
    return 'Delete $home?';
  }

  @override
  String get homeDeleteBody =>
      'Every task, room, item and photo of this home is deleted from this phone, for good. Type the name of the home to confirm.';

  @override
  String get homeDeleteConfirm => 'Delete for good';

  @override
  String get firstHomeName => 'My home';

  @override
  String get errTitleRequired => 'Give it a name or a title.';

  @override
  String get errTooLong => 'This text is too long: shorten it.';

  @override
  String get errIntervalOutOfRange =>
      'Choose an interval of at least 1, and at most 50 years.';

  @override
  String get errSeasonMonths =>
      'Give the first and the last month of the season.';

  @override
  String get errFixedNeedsDate =>
      'A task that repeats on a fixed date needs a date.';

  @override
  String get errDateOutOfRange => 'Choose a date within 100 years of today.';

  @override
  String get errFutureDate => 'The date cannot be in the future.';

  @override
  String get errPastDate => 'Choose a date that is not in the past.';

  @override
  String get errAlreadyClosed =>
      'Already done or skipped this time: refresh the list.';

  @override
  String get errNotClosed =>
      'Only a task marked done or skipped can be undone.';

  @override
  String get errNextChanged =>
      'The task changed since: this can no longer be undone.';

  @override
  String get errHomeArchived =>
      'This home is archived: restore it to change it.';

  @override
  String get errLastActiveHome =>
      'Keep at least one active home: add another one first.';

  @override
  String get errNameMismatch => 'Type the exact name of the home.';

  @override
  String get errCurrencyInvalid => 'Use a 3-letter currency code, such as EUR.';

  @override
  String get errNotFound => 'This was deleted meanwhile. Go back to the list.';

  @override
  String get dueToday => 'Today';

  @override
  String get dayLate => '1 day late';

  @override
  String daysLate(int count) {
    return '$count days late';
  }

  @override
  String get roomKindLiving => 'Living room';

  @override
  String get roomKindKitchen => 'Kitchen';

  @override
  String get roomKindBathroom => 'Bathroom';

  @override
  String get roomKindBedroom => 'Bedroom';

  @override
  String get roomKindHallway => 'Hallway';

  @override
  String get roomKindOffice => 'Office';

  @override
  String get roomKindUtility => 'Utility room';

  @override
  String get roomKindGarage => 'Garage';

  @override
  String get roomKindCellar => 'Cellar';

  @override
  String get roomKindAttic => 'Attic';

  @override
  String get roomKindOutdoor => 'Outdoor';

  @override
  String get roomKindOther => 'Other';

  @override
  String get itemKindEquipment => 'Equipment';

  @override
  String get itemKindSurface => 'Surface';

  @override
  String get tradePlumber => 'Plumber';

  @override
  String get tradeElectrician => 'Electrician';

  @override
  String get tradeHeatingEngineer => 'Heating engineer';

  @override
  String get tradeRoofer => 'Roofer';

  @override
  String get tradeCarpenter => 'Carpenter';

  @override
  String get tradePainter => 'Painter';

  @override
  String get tradeMason => 'Mason';

  @override
  String get tradeGardener => 'Gardener';

  @override
  String get tradeLocksmith => 'Locksmith';

  @override
  String get tradeChimneySweep => 'Chimney sweep';

  @override
  String get tradeOther => 'Other';

  @override
  String get photoCategoryGeneral => 'General';

  @override
  String get photoCategoryBehindWalls => 'Behind the walls';

  @override
  String get photoCategoryBefore => 'Before the work';

  @override
  String get photoCategoryAfter => 'After the work';

  @override
  String get photoCategoryOther => 'Other';

  @override
  String get fieldName => 'Name';

  @override
  String get fieldType => 'Type';

  @override
  String get fieldNotes => 'Notes';

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get tasks => 'Tasks';

  @override
  String get tasksEmpty => 'No task yet.';

  @override
  String get addRoom => 'Add a room';

  @override
  String get newRoom => 'New room';

  @override
  String get room => 'Room';

  @override
  String get roomsEmpty => 'No room yet.';

  @override
  String roomSummary(String kind, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '$count item',
    );
    return '$kind · $_temp0';
  }

  @override
  String get editRoom => 'Edit the room';

  @override
  String get deleteRoom => 'Delete the room';

  @override
  String get deleteRoomBody =>
      'The room, its items and their photos are deleted from this phone. Its tasks are kept, with no room.';

  @override
  String get roomMemory => 'Room memory';

  @override
  String get roomMemoryEmpty =>
      'Nothing noted yet: paint, floor and wall coverings, and what runs behind the walls.';

  @override
  String get editMemory => 'Edit the memory';

  @override
  String get paintColour => 'Paint colour';

  @override
  String get paintBrand => 'Paint brand';

  @override
  String get paintReference => 'Paint reference';

  @override
  String get paintBatch => 'Paint batch';

  @override
  String get floorCovering => 'Floor covering';

  @override
  String get wallCovering => 'Wall covering';

  @override
  String get memoryNotes => 'Memory notes';

  @override
  String get items => 'Items';

  @override
  String get addItem => 'Add an item';

  @override
  String get itemsEmpty => 'No item in this room yet.';

  @override
  String get newItem => 'New item';

  @override
  String get item => 'Item';

  @override
  String get editItem => 'Edit the item';

  @override
  String get deleteItem => 'Delete the item';

  @override
  String get deleteItemBody =>
      'The item and its photos are deleted from this phone. Its tasks are kept, with no item.';

  @override
  String get itemBrand => 'Brand';

  @override
  String get itemModel => 'Model';

  @override
  String get itemBrandModel => 'Brand, model';

  @override
  String get itemSerial => 'Serial number';

  @override
  String get itemInstalledOn => 'Installed on';

  @override
  String get itemWarrantyEndsOn => 'Warranty ends on';

  @override
  String get itemWarranty => 'Warranty';

  @override
  String warrantyEnded(String date) {
    return 'ended on $date';
  }

  @override
  String warrantyUntil(String date) {
    return 'until $date';
  }

  @override
  String get maintenanceContract => 'Maintenance contract';

  @override
  String get contractProvider => 'Contractor';

  @override
  String get contractNone => 'None';

  @override
  String get contractNumber => 'Number';

  @override
  String get contractLink => 'Link';

  @override
  String get links => 'Links';

  @override
  String get linkLabel => 'Label';

  @override
  String get linkAddress => 'Address';

  @override
  String get addLink => 'Add a link';

  @override
  String get removeLink => 'Remove the link';

  @override
  String get photos => 'Photos';

  @override
  String get addPhoto => 'Add a photo';

  @override
  String get photoTake => 'Take a photo';

  @override
  String get photoPick => 'Choose from the gallery';

  @override
  String get photosEmpty => 'No photo yet.';

  @override
  String photoLabel(String category) {
    return 'Photo, $category';
  }

  @override
  String get photoCategoryField => 'Category';

  @override
  String get photoCaption => 'Caption';

  @override
  String get photoDelete => 'Delete the photo';

  @override
  String get photoDeleted => 'Photo deleted.';

  @override
  String get photoNotHere => 'Photo not on this phone';

  @override
  String get photoDenied =>
      'HouseCairn cannot use the camera or the photos. Allow it in your phone’s settings.';

  @override
  String get photoNoCamera =>
      'This phone has no camera to use. You can pick a photo from the gallery instead.';

  @override
  String get contractors => 'Contractors';

  @override
  String get contractorsEmpty => 'No contractor yet.';

  @override
  String get addContractor => 'Add a contractor';

  @override
  String get newContractor => 'New contractor';

  @override
  String get contractor => 'Contractor';

  @override
  String get contractorTrade => 'Trade';

  @override
  String get contractorTradeOther => 'Which trade';

  @override
  String get contractorPhone => 'Phone';

  @override
  String get contractorEmail => 'Email address';

  @override
  String get contractorAddress => 'Address';

  @override
  String get contractorNote => 'Note';

  @override
  String get contractorCall => 'Call';

  @override
  String get contractorWrite => 'Send an email';

  @override
  String get contractorNoTasks => 'No task is linked to this contractor.';

  @override
  String get contractorCannotOpen => 'Nothing on this phone can open this.';

  @override
  String get deleteContractor => 'Delete the contractor';

  @override
  String get deleteContractorBody =>
      'The contractor is deleted from this phone. Their tasks and items stay, with no contractor.';

  @override
  String get addFromTemplate => 'Add common tasks';

  @override
  String get templatesIntro =>
      'Tick the tasks to add. You can edit them later.';

  @override
  String get templatesRoom => 'Room (optional)';

  @override
  String get templatesNoRoom => 'No room';

  @override
  String get templatesDue => 'First due date (optional)';

  @override
  String get templatesAdd => 'Add the tasks';

  @override
  String get templatesNoneTicked => 'Tick at least one task.';

  @override
  String templatesAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks added.',
      one: '1 task added.',
    );
    return '$_temp0';
  }

  @override
  String templateRegion(String region) {
    return 'rule of $region';
  }

  @override
  String templateEveryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: 'day',
    );
    return 'every $_temp0';
  }

  @override
  String templateEveryWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks',
      one: 'week',
    );
    return 'every $_temp0';
  }

  @override
  String templateEveryMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months',
      one: 'month',
    );
    return 'every $_temp0';
  }

  @override
  String templateEveryYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years',
      one: 'year',
    );
    return 'every $_temp0';
  }

  @override
  String get templateSourceLink => 'source';

  @override
  String templateMaterial(String list) {
    return 'What you need: $list.';
  }

  @override
  String templateSource(String title, String url) {
    return 'How often, per: $title, $url';
  }

  @override
  String get reminders => 'Reminders';

  @override
  String get remindersExplain =>
      'At 8:00 the day before a task is due, until it’s done.';

  @override
  String get remindersDenied =>
      'Notifications are not allowed. You can allow them in the settings of your phone.';

  @override
  String reminderTitleHome(String home, String task) {
    return '$home: $task';
  }

  @override
  String reminderSummaryTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more tasks to do',
      one: '1 more task to do',
    );
    return '$_temp0';
  }

  @override
  String reminderSummaryLineHome(String home, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks',
      one: '1 task',
    );
    return '$home: $_temp0';
  }

  @override
  String reminderSummaryLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks',
      one: '1 task',
    );
    return '$_temp0';
  }

  @override
  String get remindersChannel => 'Reminders';

  @override
  String get errPhoneInvalid => 'Digits, spaces and + ( ) - . / only.';

  @override
  String get errEmailInvalid => 'Enter a valid email address.';

  @override
  String get errUrlInvalid =>
      'Enter a web address that starts with http:// or https://.';

  @override
  String get errTooManyLinks => '10 links at most: remove one first.';

  @override
  String get errTradeOther => 'Say which trade.';

  @override
  String get errChoiceInvalid => 'Choose a value from the list.';

  @override
  String get errNotInHome =>
      'This belongs to another home: choose one from this home.';

  @override
  String get errTooManyPhotos => '30 photos at most here: delete one first.';

  @override
  String get errPhotoUnreadable =>
      'This file is not a photo the app can read. Choose a JPEG, PNG or WebP photo.';

  @override
  String get errPhotoTooLarge =>
      'This photo is over 20 MB: choose a smaller one.';

  @override
  String get errQuantityInvalid => 'Give a number, with at most two decimals.';

  @override
  String get errQuantityNotPositive => 'The quantity must be more than zero.';

  @override
  String errStockShort(String available) {
    return 'Only $available in stock: lower the quantity.';
  }

  @override
  String get errUnitOther => 'Say which unit.';

  @override
  String get errMaterialListed =>
      'This stock item is already listed on the task.';

  @override
  String get errTooManyMaterials => 'A task lists at most 50 stock items.';

  @override
  String get stock => 'Stock';

  @override
  String get stockSearch => 'Search by name, reference or supplier';

  @override
  String get stockTabAll => 'All';

  @override
  String get stockEmpty => 'No stock item yet.';

  @override
  String get stockNoMatch => 'No stock item matches.';

  @override
  String get addArticle => 'Add a stock item';

  @override
  String get addArticleButton => 'Add the stock item';

  @override
  String get editArticle => 'Edit the stock item';

  @override
  String get deleteArticle => 'Delete the stock item';

  @override
  String get deleteArticleBody =>
      'The stock item, its suppliers and its movements are deleted.';

  @override
  String get articleLowStock => 'To buy';

  @override
  String get articleThreshold => 'Threshold';

  @override
  String get articleThresholdHelp =>
      'The stock is flagged when it falls to this quantity or below.';

  @override
  String get articleUnitPrice => 'Unit price';

  @override
  String articleUnitPriceHelp(String currency) {
    return 'In $currency. Used to estimate task costs.';
  }

  @override
  String get articleReference => 'Manufacturer reference';

  @override
  String get articleDimensions => 'Dimensions';

  @override
  String get articleStorage => 'Storage location';

  @override
  String get articleStorageHelp => 'For example: garage, second shelf.';

  @override
  String get articleUnit => 'Unit';

  @override
  String get articleUnitOther => 'Which unit';

  @override
  String get articleUnitOtherHelp => 'Only with the unit Other. Example: bag.';

  @override
  String get articleCompatible => 'Compatible items';

  @override
  String get articleCompatibleHelp => 'The equipment it fits, e.g. the boiler.';

  @override
  String get articleNoCompatible => 'No compatible item chosen.';

  @override
  String get articleTasks => 'Needed by tasks';

  @override
  String get unitNone => 'None';

  @override
  String get unitPieceChoice => 'Each';

  @override
  String get unitLitreChoice => 'Litre';

  @override
  String get unitMetreChoice => 'Metre';

  @override
  String get unitKilogramChoice => 'Kilogram';

  @override
  String get unitRollChoice => 'Roll';

  @override
  String get unitBoxChoice => 'Box';

  @override
  String get unitOtherChoice => 'Other';

  @override
  String unitPiece(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'units',
      one: 'unit',
    );
    return '$_temp0';
  }

  @override
  String unitLitre(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'litres',
      one: 'litre',
    );
    return '$_temp0';
  }

  @override
  String unitMetre(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'metres',
      one: 'metre',
    );
    return '$_temp0';
  }

  @override
  String unitKilogram(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'kilograms',
      one: 'kilogram',
    );
    return '$_temp0';
  }

  @override
  String unitRoll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'rolls',
      one: 'roll',
    );
    return '$_temp0';
  }

  @override
  String unitBox(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'boxes',
      one: 'box',
    );
    return '$_temp0';
  }

  @override
  String get recordMovement => 'Record a movement';

  @override
  String get movementQuantity => 'Quantity';

  @override
  String get movementDate => 'Date';

  @override
  String get movementNote => 'Note';

  @override
  String get movementEntryAction => 'Add to stock';

  @override
  String get movementExitAction => 'Take from stock';

  @override
  String get movementInventoryAction => 'Set the count';

  @override
  String get movementHelp =>
      'Set the count: the stock becomes what you counted.';

  @override
  String get movementRecorded => 'Movement recorded.';

  @override
  String get movements => 'Movements';

  @override
  String get movementsEmpty => 'No movement yet.';

  @override
  String get movementEntry => 'Entry';

  @override
  String get movementExit => 'Exit';

  @override
  String get movementInventory => 'Inventory';

  @override
  String movementCounted(String count) {
    return 'counted $count';
  }

  @override
  String get suppliers => 'Suppliers';

  @override
  String get suppliersEmpty => 'No supplier yet.';

  @override
  String get addSupplier => 'Add a supplier';

  @override
  String get addSupplierButton => 'Add the supplier';

  @override
  String get editSupplier => 'Edit the supplier';

  @override
  String editSupplierOf(String name) {
    return 'Edit the supplier $name';
  }

  @override
  String get deleteSupplier => 'Delete the supplier';

  @override
  String get deleteSupplierBody =>
      'The supplier disappears from the stock item.';

  @override
  String get supplierReference => 'Supplier reference';

  @override
  String get supplierLastPrice => 'Last price paid';

  @override
  String get supplierUrl => 'Purchase link';

  @override
  String supplierHelp(String currency) {
    return 'Price in $currency.';
  }

  @override
  String get materials => 'What you need';

  @override
  String get materialsEmpty => 'No stock item needed.';

  @override
  String get materialsHelp => 'Taken from stock when done, put back on undo.';

  @override
  String materialNeeds(String needed, String stocked) {
    return 'needs $needed · $stocked in stock';
  }

  @override
  String get materialShort => 'Not enough in stock';

  @override
  String get materialArticle => 'Stock item';

  @override
  String get addMaterial => 'Add the stock item';

  @override
  String removeMaterial(String name) {
    return 'Remove $name';
  }

  @override
  String get materialsNoArticle =>
      'This home has no stock item yet: add one in Rooms, Stock.';

  @override
  String stockShortAfterDone(String list) {
    return 'Not enough in stock: $list now at zero.';
  }

  @override
  String get remove => 'Remove';

  @override
  String get waysTitle => 'How do you want to use HouseCairn?';

  @override
  String get waysContinue => 'Continue';

  @override
  String get waysGroup => 'Sync';

  @override
  String get wayAloneTitle => 'On this phone only';

  @override
  String get wayAloneText => 'Everything stays on this phone.';

  @override
  String get wayAloneInfo =>
      'Nothing leaves the phone, except a product’s barcode when you allow the lookup. You can start sharing later.';

  @override
  String get wayFamilyTitle => 'Household sync';

  @override
  String get wayFamilyText =>
      'Share with your household’s phones. End-to-end encrypted, by subscription.';

  @override
  String get wayFamilyInfo =>
      'Everything is encrypted on your phones before it leaves them. The relay that passes it from phone to phone cannot read it.';

  @override
  String get wayServerTitle => 'My HouseCairn server';

  @override
  String get wayServerText => 'Connect your own HouseCairn server.';

  @override
  String get wayServerInfo =>
      'Your server keeps your homes and can read them, as its web pages do. When you connect, you choose to send this phone\'s homes to it or keep the server\'s.';

  @override
  String get wayInUse => 'In use';

  @override
  String get errMoneyInvalid => 'Give an amount of money, such as 1250.50.';

  @override
  String get errDecimalMark =>
      'Enter a number with a point as the decimal mark, for example 12.5.';

  @override
  String get errQuoteNeedsLine =>
      'Choose the budget line the quote is committed on.';

  @override
  String get errNotInProject =>
      'This budget line is in another project: choose one from this project.';

  @override
  String get errValidityBeforeDate =>
      'The validity cannot end before the date of the quote.';

  @override
  String get errTooManyFiles => 'At most 5 files for a quote.';

  @override
  String get errFileType => 'Choose a PDF or a photo.';

  @override
  String get errTaskInProject => 'This task is already in a project.';

  @override
  String get errOnePlace => 'Choose one place.';

  @override
  String get errReportNotOpen =>
      'Only an open problem can be made into a task.';

  @override
  String get errReportNotClosed => 'Only a closed problem can be reopened.';

  @override
  String get projectInProgress => 'In progress';

  @override
  String get projectPlanned => 'Planned';

  @override
  String get projectFinished => 'Finished';

  @override
  String get projectAbandoned => 'Abandoned';

  @override
  String get projectIdea => 'Idea';

  @override
  String get projectsInProgress => 'In progress';

  @override
  String get projectsIdeas => 'Ideas';

  @override
  String get projectsFinished => 'Finished';

  @override
  String get natureMaterial => 'Materials';

  @override
  String get natureLabour => 'Labour';

  @override
  String get natureRental => 'Rental';

  @override
  String get natureOther => 'Other';

  @override
  String get quoteRequested => 'Requested';

  @override
  String get quoteReceived => 'Received';

  @override
  String get quoteAccepted => 'Accepted';

  @override
  String get quoteRejected => 'Rejected';

  @override
  String overBudgetBy(String amount) {
    return 'Over budget by $amount';
  }

  @override
  String amountLeft(String amount) {
    return '$amount left';
  }

  @override
  String get onBudget => 'On budget';

  @override
  String get amountPlanned => 'Planned';

  @override
  String get amountCommitted => 'Committed';

  @override
  String get amountPaid => 'Paid';

  @override
  String get amountGap => 'Left';

  @override
  String get amountUsed => 'Committed';

  @override
  String percentUsed(int percent) {
    return '$percent % committed';
  }

  @override
  String percentPaid(int percent) {
    return '$percent % paid';
  }

  @override
  String get stillToPay => 'Still to pay';

  @override
  String get budgetYear => 'Year';

  @override
  String envelopeOfYear(int year) {
    return 'Yearly budget $year';
  }

  @override
  String get envelopeNone => 'No yearly budget set.';

  @override
  String get envelope => 'Yearly budget';

  @override
  String get envelopePlannedActive => 'Planned for the projects going on';

  @override
  String get envelopePaidSoFar => 'Paid so far';

  @override
  String get envelopeLeft => 'Left this year';

  @override
  String overTheEnvelope(String amount) {
    return '$amount (over the yearly budget)';
  }

  @override
  String get envelopeSet => 'Set the yearly budget';

  @override
  String get projectsEmpty => 'No project yet.';

  @override
  String get projectsNoneInTab => 'No project in this tab.';

  @override
  String plannedAmount(String amount) {
    return 'Planned $amount';
  }

  @override
  String get noBudgetYet => 'No budget yet';

  @override
  String get tasksDoneInProject => 'Tasks done in this project';

  @override
  String get seeTheCosts => 'See the costs';

  @override
  String get highPriority => 'High priority';

  @override
  String get lowPriority => 'Low priority';

  @override
  String get addProject => 'Add a project';

  @override
  String get projectGoal => 'Goal';

  @override
  String get roomsConcerned => 'Rooms concerned';

  @override
  String get editProject => 'Edit the project';

  @override
  String get deleteProject => 'Delete the project';

  @override
  String get deleteProjectBody =>
      'The project, its budget lines, quotes, links and files are deleted. Its tasks stay.';

  @override
  String get budgetHeading => 'Budget';

  @override
  String get linesEmpty => 'No budget line yet.';

  @override
  String get total => 'Total';

  @override
  String get committedInfo =>
      'Committed is the sum of accepted quotes. Left is planned minus the higher of committed and paid.';

  @override
  String get addLine => 'Add a budget line';

  @override
  String get editLine => 'Edit the budget line';

  @override
  String get deleteLine => 'Delete the budget line';

  @override
  String get deleteLineBody => 'Its accepted quotes go back to Received.';

  @override
  String get lineLabel => 'Label';

  @override
  String get nature => 'Nature';

  @override
  String get linePaidHelp =>
      'What has been paid so far. The committed amount comes from accepted quotes.';

  @override
  String amountsAreIn(String currency) {
    return 'Amounts are in $currency.';
  }

  @override
  String amountIsIn(String currency) {
    return 'The amount is in $currency.';
  }

  @override
  String get quotes => 'Quotes';

  @override
  String get quotesEmpty => 'No quote yet.';

  @override
  String get noContractor => 'No contractor';

  @override
  String committedOn(String line) {
    return 'Committed on $line';
  }

  @override
  String get committedOnLabel => 'Committed on';

  @override
  String get committedOnHelp =>
      'The budget line an accepted quote is committed on.';

  @override
  String filesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String get addLineToAccept =>
      'Add a budget line to accept a quote: its amount is committed on it.';

  @override
  String get addQuote => 'Add a quote';

  @override
  String get editQuote => 'Edit the quote';

  @override
  String get deleteQuote => 'Delete the quote';

  @override
  String get deleteQuoteBody => 'The quote and its files are deleted.';

  @override
  String get amount => 'Amount';

  @override
  String get quoteDate => 'Date';

  @override
  String get validUntil => 'Valid until';

  @override
  String get note => 'Note';

  @override
  String get quoteFiles => 'Files of the quote';

  @override
  String get quoteFilesEmpty => 'No file yet: attach the PDF of the quote.';

  @override
  String get attachQuoteFile => 'Attach a PDF or a photo';

  @override
  String get quoteFile => 'File of a quote';

  @override
  String get photo => 'Photo';

  @override
  String get projectFiles => 'Files';

  @override
  String get tasksHeading => 'Tasks';

  @override
  String get projectTasksEmpty => 'No task in this project yet.';

  @override
  String get taskDoneLabel => 'Done';

  @override
  String get addProjectTask => 'Add a task to the project';

  @override
  String get attachTask => 'Put an existing task in the project';

  @override
  String get inspiration => 'Inspiration';

  @override
  String get linksEmpty => 'No link yet.';

  @override
  String get addLinkButton => 'Add the link';

  @override
  String get linkPageAddress => 'Address of the page';

  @override
  String get linkTitle => 'Title';

  @override
  String deleteLinkOf(String title) {
    return 'Delete $title';
  }

  @override
  String get status => 'Status';

  @override
  String get priority => 'Priority';

  @override
  String get priorityHigh => 'High';

  @override
  String get priorityNormal => 'Normal';

  @override
  String get priorityLow => 'Low';

  @override
  String get annualEnvelope => 'Yearly budget';

  @override
  String get envelopeHelp => 'What you plan to spend on work this year.';

  @override
  String get budgetSummary => 'Summary';

  @override
  String get budgetRooms => 'Rooms';

  @override
  String get budgetProjects => 'Projects';

  @override
  String get budgetUpkeep => 'Upkeep';

  @override
  String get budgetByRoom => 'Budget by room';

  @override
  String get budgetByProject => 'Budget by project';

  @override
  String get budgetOfUpkeep => 'Budget of the upkeep';

  @override
  String envelopeYear(int year) {
    return 'Budget $year';
  }

  @override
  String get envelopeNoneSummary => 'No yearly budget.';

  @override
  String envelopeInYear(int year, String upkeep, String projects, String paid) {
    return 'In $year: $upkeep of upkeep planned, $projects committed or paid on projects, $paid paid.';
  }

  @override
  String get spent => 'Paid or committed';

  @override
  String get left => 'Left';

  @override
  String overBy(String amount) {
    return 'Over by $amount';
  }

  @override
  String get spentAgainst => 'Against the yearly budget or the plans';

  @override
  String percentSpent(int percent) {
    return '$percent % paid or committed';
  }

  @override
  String percentSpentOver(int percent) {
    return '$percent %: over budget';
  }

  @override
  String get detailsOfYear => 'Details of the year';

  @override
  String get plannedAll => 'Planned, projects and upkeep';

  @override
  String get leftToPlan => 'Left to plan';

  @override
  String plansExceed(String amount) {
    return '$amount (the plans exceed the yearly budget)';
  }

  @override
  String plannedPaid(String planned, String paid) {
    return 'planned $planned, paid $paid';
  }

  @override
  String get spentInfo =>
      'Paid or committed: the higher of the two, budget line by budget line.';

  @override
  String byNature(int year) {
    return 'By nature, $year';
  }

  @override
  String get natureInfo =>
      'The cost of a done task is shared between Materials and Labour as its estimate is. With no estimate, it counts under Other.';

  @override
  String get byYear => 'By year';

  @override
  String get last12Months => 'Last 12 months';

  @override
  String rollingExplained(String since, String until) {
    return 'Upkeep done from $since to $until.';
  }

  @override
  String get rollingInfo =>
      'Payments on projects have no date, so they are not in this figure.';

  @override
  String get howCounted => 'How it is counted';

  @override
  String get whereItStands => 'Where it stands';

  @override
  String missingCosts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks done without a cost: estimates used.',
      one: '1 task done without a cost: estimate used.',
    );
    return '$_temp0';
  }

  @override
  String get roomsBudgetEmpty => 'Give a task an estimate to start.';

  @override
  String get noRoom => 'No room';

  @override
  String roomsInfo(int year) {
    return 'Projects counted in $year, shared evenly between their rooms, and the upkeep of $year.';
  }

  @override
  String upkeepInfo(int year) {
    return 'Tasks outside projects, for $year: times done, the open one, and those due before the year ends. An open task with no date counts this year. The gauge shows how much of planned is paid.';
  }

  @override
  String get projectsEmptyShort => 'No project yet.';

  @override
  String countedIn(int year) {
    return 'Counted in $year';
  }

  @override
  String plannedByTasks(String amount) {
    return 'Planned by its tasks: $amount';
  }

  @override
  String get projectsInfo =>
      'Each project counts in the year it starts. Planned is its budget lines, plus what its tasks plan beyond them. An abandoned project plans nothing; what was paid stays paid.';

  @override
  String get upkeepEmpty => 'Give a task an estimate to start.';

  @override
  String get estimateEachTime => 'Estimate each time';

  @override
  String get materialsFromStock => 'materials from the stock';

  @override
  String get costAYear => 'Cost a year';

  @override
  String get paidInAll => 'Paid in all';

  @override
  String unpricedMaterials(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stock items have no price.',
      one: '1 stock item has no price.',
    );
    return '$_temp0';
  }

  @override
  String unlistedTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks without an estimate are not shown.',
      one: '1 task without an estimate is not shown.',
    );
    return '$_temp0';
  }

  @override
  String get costAYearInfo =>
      'It follows the repetition: a task every 3 years costs a third of its estimate a year. A task that does not repeat has none.';

  @override
  String get reportOpen => 'Open';

  @override
  String get reportMadeTask => 'Made into a task';

  @override
  String get reportResolved => 'Resolved';

  @override
  String get reportNoAction => 'Closed without action';

  @override
  String problemsReported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count problems reported',
      one: '1 problem reported',
    );
    return '$_temp0';
  }

  @override
  String get seeReports => 'See the problems';

  @override
  String get reportProblem => 'Report a problem';

  @override
  String get reports => 'Problems';

  @override
  String get reportsOpen => 'Open';

  @override
  String get reportsClosed => 'Closed';

  @override
  String get reportsAll => 'All';

  @override
  String get reportsEmpty => 'Nothing to deal with.';

  @override
  String get reportWhere => 'Where?';

  @override
  String get reportWhereFact => 'Where';

  @override
  String get reportedOn => 'Reported on';

  @override
  String get closedOn => 'Closed on';

  @override
  String get reportTask => 'Task';

  @override
  String get reportPhoto => 'Photo of the problem';

  @override
  String get taskReportedProblem => 'Reported problem';

  @override
  String taskReportedOn(String day) {
    return 'Reported on $day';
  }

  @override
  String reportPhotoOf(String title) {
    return 'Photo of the problem: $title';
  }

  @override
  String get reportPhotoPill => 'Photo';

  @override
  String get makeItATask => 'Make it a task';

  @override
  String get markResolved => 'Mark as resolved';

  @override
  String get closeWithoutAction => 'Close without action';

  @override
  String get reopen => 'Reopen';

  @override
  String get sendReport => 'Report the problem';

  @override
  String get whatIsWrong => 'What is wrong?';

  @override
  String get errSayWhatIsWrong => 'Say what is wrong.';

  @override
  String get photoChosen => 'Photo added: choose another';

  @override
  String get materialBudget => 'Materials budget';

  @override
  String get labourBudget => 'Labour budget';

  @override
  String taskBudgetHelp(String currency) {
    return 'Cost each time, in $currency.';
  }

  @override
  String get realCostTitle => 'Actual cost';

  @override
  String realCost(String amount) {
    return 'Actual cost: $amount';
  }

  @override
  String get costNotTyped => 'No cost typed: tap to give it';

  @override
  String stockUsed(String amount) {
    return 'Stock used: $amount';
  }

  @override
  String stockUnpriced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stock items had no price.',
      one: '$count stock item had no price.',
    );
    return '$_temp0';
  }

  @override
  String labourPlanned(String amount) {
    return 'Labour planned: $amount';
  }

  @override
  String materialsPlanned(String amount) {
    return 'Materials planned: $amount';
  }

  @override
  String get otherCostsTitle => 'Other costs';

  @override
  String get otherCostsHelpPlanned =>
      'Leave empty to use the planned amount. Stock is already counted.';

  @override
  String get otherCostsHelp => 'Stock is already counted.';

  @override
  String get costHelpPlanned => 'Leave empty to use the planned amount.';

  @override
  String get realCostEstimated => 'Estimate until the next sync.';

  @override
  String get paintArticle => 'Paint left in stock';

  @override
  String get paintArticleNone => 'None';

  @override
  String get tasksTabAll => 'All';

  @override
  String get tasksTitle => 'Tasks';

  @override
  String get tasksToDo => 'To do';

  @override
  String get tasksDoneFilter => 'Done';

  @override
  String get tasksAllRooms => 'All rooms';

  @override
  String get tasksNone => 'Nothing to do. Add a task to start.';

  @override
  String tasksHidden(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks hidden until their date nears.',
      one: '$count task hidden until its date nears.',
    );
    return '$_temp0';
  }

  @override
  String get tasksShowHidden => 'Show them';

  @override
  String get pagePrevious => 'Previous';

  @override
  String get pageNext => 'Next';

  @override
  String pageOf(int number, int total) {
    return 'Page $number of $total';
  }

  @override
  String filtersCount(int count) {
    return 'Filters ($count)';
  }

  @override
  String get filtersClearAll => 'Clear filters';

  @override
  String get searchClear => 'Clear the search';

  @override
  String get tasksSearchLabel => 'Search by task, room or item';

  @override
  String get historyFilters => 'Filters';

  @override
  String get historySearch => 'Search';

  @override
  String get historyAllItems => 'All items';

  @override
  String get historyEveryone => 'Everyone';

  @override
  String get historyOutcome => 'Outcome';

  @override
  String get historyDoneOrSkipped => 'Done or skipped';

  @override
  String get historyOutcomeDone => 'Done';

  @override
  String get historyOutcomeSkipped => 'Skipped';

  @override
  String get historyFrom => 'From';

  @override
  String get historyTo => 'To';

  @override
  String get historyClear => 'Clear';

  @override
  String get historyNothingMatches => 'Nothing matches.';

  @override
  String get historyNothingDone => 'Nothing done yet.';

  @override
  String historyEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '$count entry',
    );
    return '$_temp0';
  }

  @override
  String historyCost(String total, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '$count entry',
    );
    return 'real cost: $total, entered on $_temp0';
  }

  @override
  String get seasonSection => 'In season';

  @override
  String get taskDelete => 'Delete the task';

  @override
  String taskDeleteTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get taskDeleteBody =>
      'The task, its history and its files are deleted.';

  @override
  String get taskDuration => 'Estimated duration';

  @override
  String get taskDurationUnit => 'Unit of the duration';

  @override
  String get unitMinutes => 'minutes';

  @override
  String get unitHours => 'hours';

  @override
  String get taskHideDays => 'Show it this many days before';

  @override
  String get taskHideDaysHelp => '0 shows the task as soon as it exists.';

  @override
  String get errHideDays => 'Give a number of days from 0 to 365.';

  @override
  String get errDuration => 'Give a duration from 1 minute to 1 year.';

  @override
  String get taskProcedure => 'How to do it';

  @override
  String get taskAddRoom => 'Add a room…';

  @override
  String get taskNewRoom => 'New room';

  @override
  String get taskNewRoomName => 'Name of the new room';

  @override
  String get taskNewRoomKind => 'Type of room';

  @override
  String get taskAddItem => 'Add an item…';

  @override
  String get taskNewItem => 'New item';

  @override
  String get taskNewItemName => 'Name of the new item';

  @override
  String get taskAddContractor => 'Add a contractor…';

  @override
  String get taskNewContractor => 'New contractor';

  @override
  String get taskNewContractorName => 'Name of the new contractor';

  @override
  String get errNewContractorName => 'Give the name of the new contractor.';

  @override
  String errNewContractorTaken(String name) {
    return '$name is already a contractor of this home: choose it in the list.';
  }

  @override
  String get taskPostponedPill => 'Postponed';

  @override
  String get taskHighPriority => 'High priority';

  @override
  String get taskLowPriority => 'Low priority';

  @override
  String get taskWhen => 'When';

  @override
  String get taskPhotosOfItem => 'Photos of the item';

  @override
  String get taskPhotosOfRoom => 'Photos of the room';

  @override
  String get taskAllPhotosOfItem => 'All photos of the item';

  @override
  String get taskAllPhotosOfRoom => 'All photos of the room';

  @override
  String get occurrenceTitle => 'Done';

  @override
  String get occurrenceDoneOn => 'Done on';

  @override
  String get occurrenceDetails => 'Details';

  @override
  String get taskEditTask => 'Edit the task';

  @override
  String get taskAddTitle => 'Add a task';

  @override
  String get taskDueOn => 'Due on';

  @override
  String get taskPostponedFrom => 'Postponed from';

  @override
  String get taskHiddenUntil => 'Hidden until';

  @override
  String taskHiddenDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days before the date',
      one: '$n day before the date',
    );
    return '$_temp0';
  }

  @override
  String get taskThen => 'Then';

  @override
  String get taskDetails => 'Details';

  @override
  String get taskCost => 'Cost';

  @override
  String get taskCostPlanned => 'Planned';

  @override
  String get taskCostReal => 'Real';

  @override
  String get taskMaterialsFromStock => 'Materials, from stock';

  @override
  String get taskMaterialsFromStockHelp =>
      'Materials = quantity × unit price of the task\'s stock items.';

  @override
  String taskMaterialFromStockField(String amount) {
    return '$amount each time, calculated from the stock items of the task.';
  }

  @override
  String get taskPaidSoFar => 'Paid so far';

  @override
  String get taskWho => 'Who';

  @override
  String get taskTimeAndBudget => 'Time and budget';

  @override
  String repeatEveryDay(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Every $n days',
      one: 'Every day',
    );
    return '$_temp0';
  }

  @override
  String repeatEveryWeek(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Every $n weeks',
      one: 'Every week',
    );
    return '$_temp0';
  }

  @override
  String repeatEveryMonth(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Every $n months',
      one: 'Every month',
    );
    return '$_temp0';
  }

  @override
  String repeatEveryYear(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Every $n years',
      one: 'Every year',
    );
    return '$_temp0';
  }

  @override
  String repeatDaysAfter(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days after the last time',
      one: 'A day after the last time',
    );
    return '$_temp0';
  }

  @override
  String repeatWeeksAfter(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n weeks after the last time',
      one: 'A week after the last time',
    );
    return '$_temp0';
  }

  @override
  String repeatMonthsAfter(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n months after the last time',
      one: 'A month after the last time',
    );
    return '$_temp0';
  }

  @override
  String repeatYearsAfter(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n years after the last time',
      one: 'A year after the last time',
    );
    return '$_temp0';
  }

  @override
  String repeatMonths(String start, String end) {
    return 'from $start to $end';
  }

  @override
  String durationMin(int n) {
    return '$n min';
  }

  @override
  String durationHours(int hours) {
    return '$hours h';
  }

  @override
  String durationHoursMinutes(int hours, String minutes) {
    return '$hours h $minutes';
  }

  @override
  String durationDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days',
      one: '$n day',
    );
    return '$_temp0';
  }

  @override
  String durationWeeks(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n weeks',
      one: '$n week',
    );
    return '$_temp0';
  }

  @override
  String durationMonths(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n months',
      one: '$n month',
    );
    return '$_temp0';
  }

  @override
  String durationYears(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n years',
      one: '$n year',
    );
    return '$_temp0';
  }

  @override
  String get taskAddSubmit => 'Add the task';

  @override
  String get unitMillilitreChoice => 'Millilitre (mL)';

  @override
  String get unitMillilitre => 'mL';

  @override
  String get errWarrantyDuration =>
      'A warranty lasts from 1 to 99 months or years.';

  @override
  String get equipmentTab => 'Equipment';

  @override
  String get itemsSearch => 'Search by name, brand, model or serial number';

  @override
  String get itemsEveryRoom => 'Every room';

  @override
  String itemsNext(String title) {
    return 'Next: $title';
  }

  @override
  String get itemsNoTask => 'No task to come';

  @override
  String itemsWarrantyUntil(String date) {
    return 'warranty until $date';
  }

  @override
  String itemsWarrantyEnded(String date) {
    return 'warranty ended $date';
  }

  @override
  String get itemsAllEmpty => 'No item yet.';

  @override
  String get itemsEmptyShort => 'No item yet.';

  @override
  String get itemsNoMatch => 'No item matches.';

  @override
  String get itemManufacturerWarranty => 'Manufacturer\'s warranty';

  @override
  String get itemPurchasedOn => 'Purchased on';

  @override
  String get warrantyDuration => 'Warranty: duration';

  @override
  String get warrantyDurationUnit => 'Warranty: in';

  @override
  String get warrantyProvider => 'Warranty: given by';

  @override
  String get warrantyProviderName =>
      'Warranty: name of the manufacturer or shop';

  @override
  String get warrantyStartsOn => 'Warranty: starts on';

  @override
  String get warrantyMonthsChoice => 'months';

  @override
  String get warrantyYearsChoice => 'years';

  @override
  String get warrantyByManufacturer => 'The manufacturer';

  @override
  String get warrantyByShop => 'The shop';

  @override
  String warrantyMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months',
      one: '$count month',
    );
    return '$_temp0';
  }

  @override
  String warrantyYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years',
      one: '$count year',
    );
    return '$_temp0';
  }

  @override
  String warrantyFrom(String date) {
    return 'from $date';
  }

  @override
  String get warrantyProviderNameHelp =>
      'Example: Acme, or the shop where you bought it.';

  @override
  String get warrantyStartsOnHelp =>
      'Leave empty to start on the purchase date.';

  @override
  String get warrantyEndsOnHelp => 'Calculated from start and duration.';

  @override
  String get saved => 'Saved';

  @override
  String get serverAddressHelp =>
      'Your HouseCairn address (web app or Home Assistant app). You sign in in the browser.';

  @override
  String get serverAddressLabel => 'Address of the server';

  @override
  String get serverAddressInvalid =>
      'This is not the address of a server. Type it as https://housecairn.example.com.';

  @override
  String get serverHttpNeedsLocalIp =>
      'Use https://. http:// only works with a local IP address.';

  @override
  String get serverHttpWarning =>
      'Not encrypted: anyone on this network can read it. Use only on your own network.';

  @override
  String get serverHttpContinue => 'Continue without encryption';

  @override
  String get serverSignIn => 'Sign in';

  @override
  String get serverSigningIn =>
      'Sign in on your server\'s page in the browser, then come back here.';

  @override
  String get serverConfirmTitle => 'Connect to this server';

  @override
  String get serverSeesEverything =>
      'This server, its admins and its backups see everything in these homes. Continue only if you trust it.';

  @override
  String get serverHomesHeading => 'Homes shared with this phone';

  @override
  String get serverNoHomes =>
      'You shared no home with this phone. Choose at least one on your server\'s page.';

  @override
  String get serverReadOnly => 'View only';

  @override
  String get viewOnlyBanner =>
      'View only: you can see this home, not change it.';

  @override
  String get serverNotEncrypted => 'Not encrypted';

  @override
  String get serverConnect => 'Connect';

  @override
  String get serverCancel => 'Cancel';

  @override
  String serverTooOld(String version) {
    return 'This server is too old for the app. Update it to HouseCairn $version or later.';
  }

  @override
  String get serverMobileAppOff =>
      'This server does not allow the mobile app. Ask its administrator to turn it on.';

  @override
  String get serverSignInCancelled =>
      'Sign-in cancelled on the server\'s page. Sign in again to connect.';

  @override
  String get serverSignInFailed => 'The sign-in did not finish. Try again.';

  @override
  String get serverInsecureRefused =>
      'The server refuses this connection without encryption. Use its https:// address.';

  @override
  String get serverDisconnected =>
      'This phone was disconnected from the server. Sign in again; your homes stay on this phone.';

  @override
  String get serverUpdateApp =>
      'The server needs a newer version of the app. Update it to send your changes.';

  @override
  String get serverCertificate =>
      'This server\'s certificate is not valid, so the app won\'t connect. Ask its administrator to fix it.';

  @override
  String get serverOtherHost =>
      'The server sent the app to another address. Type that address instead.';

  @override
  String get serverUnreachable =>
      'The server cannot be reached. Check the address and the network.';

  @override
  String get serverDeviceName => 'HouseCairn mobile app';

  @override
  String get serverPhoneHomesHeading => 'Homes on this phone';

  @override
  String get serverBothSides =>
      'Both have homes. Keep this phone\'s: they are added to the server. Keep the server\'s: this phone\'s are removed.';

  @override
  String get serverSendHomes => 'Send my homes';

  @override
  String get serverKeepPhone => 'Keep this phone\'s homes';

  @override
  String get serverKeepServer => 'Keep the server\'s homes';

  @override
  String get serverExportFirst =>
      'This phone\'s homes will be removed. Export them first?';

  @override
  String get serverExportNow => 'Export';

  @override
  String get serverExportSkip => 'Continue';

  @override
  String get serverRemoveTitle => 'Remove this phone\'s homes';

  @override
  String serverRemoveText(String word, String homes) {
    return 'Type “$word” to remove $homes from this phone.';
  }

  @override
  String get serverRemoveWord => 'remove';

  @override
  String get serverRemoveLabel => 'Word to type';

  @override
  String get serverRemoveConfirm => 'Remove and connect';

  @override
  String get serverCannotCreateHomes =>
      'This server does not let this phone add homes. Sign in again and allow it.';

  @override
  String get serverHomesRefused =>
      'The server did not take this phone\'s homes. Nothing has changed.';

  @override
  String get errReadOnlyHome =>
      'You can view this home but not change it. Ask a manager of the home.';

  @override
  String get errOwnersOnly =>
      'Only a manager can archive or restore this home.';

  @override
  String get errDeleteOnServer => 'Delete it on your server’s web page.';

  @override
  String get errExampleExists =>
      'You already have an example home. Delete it to make another.';

  @override
  String get wayLeaveServerTitle => 'Stop syncing with the server?';

  @override
  String get wayLeaveServerText =>
      'This phone keeps a copy, stops syncing and is signed out.';

  @override
  String wayLeaveServerUnsent(int count) {
    return 'Changes not yet sent: $count. They are sent first.';
  }

  @override
  String get wayLeaveServerConfirm => 'Stop syncing';

  @override
  String get wayLeaveServerUnreachable =>
      'The server cannot be reached. If you stop now, these changes stay on this phone only:';

  @override
  String get wayLeaveServerDrop => 'Stop and keep them on this phone only';

  @override
  String wayLeaveServerOther(int count) {
    return 'Other changes: $count';
  }

  @override
  String get settingsServerAddress => 'Connected to';

  @override
  String get settingsServerDisconnect => 'Disconnect';

  @override
  String get settingsServerDisconnectText =>
      'Sign this phone out. Your homes stay on it.';

  @override
  String get settingsServerDisconnectTitle => 'Disconnect from this server?';

  @override
  String get settingsServerSignInAgain => 'Sign in again';

  @override
  String settingsServerReconnectDropped(String names) {
    return 'These homes are no longer shared with this phone and leave it at the next sync: $names';
  }

  @override
  String get syncTitle => 'Sync with the server';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncRunning => 'Syncing…';

  @override
  String syncLast(String time) {
    return 'Last sync: $time';
  }

  @override
  String get syncNever => 'Not synced yet.';

  @override
  String get syncUnreachable =>
      'The server cannot be reached. Your changes stay on this phone until the next sync.';

  @override
  String get syncFailed => 'Last sync failed. Retrying automatically.';

  @override
  String get syncRefusedTitle => 'Changes the server refused';

  @override
  String syncRefusedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes refused by the server',
      one: '1 change refused by the server',
    );
    return '$_temp0';
  }

  @override
  String get syncRefusedHelp =>
      'Not accepted by the server. Fix the cause and tap “Send again”, or tap “Stop sending” to keep the server’s version.';

  @override
  String get syncSendAgain => 'Send again';

  @override
  String get syncStopSending => 'Stop sending';

  @override
  String get syncRefusedUnnamed => 'A change without a name';

  @override
  String get syncRefusedForbidden =>
      'Your role in this home does not allow this change.';

  @override
  String get syncRefusedReference =>
      'It names something missing from this home on the server. Tap “Stop sending”.';

  @override
  String get syncRefusedClock =>
      'The date of this phone is ahead: check it in the phone\'s settings, then send again.';

  @override
  String get syncRefusedIdTaken =>
      'This change clashes with one on the server. Tap “Stop sending” to keep the server\'s version.';

  @override
  String get syncRefusedMalformed =>
      'The server could not read this change. It is sent again after an app update.';

  @override
  String syncRefusedConcerns(String thing) {
    return 'Concerns: $thing';
  }

  @override
  String syncRefusedAnswer(String detail) {
    return 'The server\'s answer: $detail';
  }

  @override
  String get syncRefusedTooLarge =>
      'This change is too large for the server. Shorten it, then send again.';

  @override
  String get syncRefusedDevice =>
      'The server does not recognise this phone. Sign in again.';

  @override
  String get syncRefusedSignIn =>
      'This home needs its own sign-in. Sign in again with it, then resend.';

  @override
  String get syncRefusedConflict =>
      'This send crossed another one. Send it again.';

  @override
  String syncRefusedOther(String code) {
    return 'The server refused this change (code $code). Tap “Stop sending” or ask its administrator.';
  }

  @override
  String get syncHomesTitle => 'Homes not on the server yet';

  @override
  String syncHomesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count homes not on the server yet',
      one: '1 home not on the server yet',
    );
    return '$_temp0';
  }

  @override
  String get syncHomesHelp =>
      'Their changes wait on this phone and go once the server has the home.';

  @override
  String get syncHomeNoRight =>
      'This sign-in can\'t add homes. Disconnect, then sign in again and keep this phone\'s homes.';

  @override
  String syncHomeRefused(String code) {
    return 'The server refused to create it (code $code).';
  }

  @override
  String get syncNoticesTitle => 'Since the last syncs';

  @override
  String syncNoticesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sync messages',
      one: '1 sync message',
    );
    return '$_temp0';
  }

  @override
  String get syncNoticeUndoReverted =>
      'An undo was not kept: the task changed on another device.';

  @override
  String get syncNoticeDropped =>
      'Something deleted on the server was removed from this phone.';

  @override
  String get syncNoticeViewChanged =>
      'What you can see in this home changed. This phone was updated.';

  @override
  String get syncNoticesRead => 'Mark as read';

  @override
  String get settingsFilesTitle => 'Photos and files to send';

  @override
  String settingsFilesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count waiting.',
      zero: 'Nothing to send.',
    );
    return '$_temp0';
  }

  @override
  String get settingsFilesSendNow => 'Send now';

  @override
  String get filesRefusedTooLarge =>
      'A file is larger than the server accepts. It stays on this phone; send a smaller one.';

  @override
  String get filesRefusedQuota =>
      'The server has no room left for more files. Free some space on it, then send again.';

  @override
  String get filesRefusedType =>
      'The server does not take this kind of file. It stays on this phone.';

  @override
  String get filesRefusedMalformed =>
      'A file arrived damaged on the server. It stays on this phone.';

  @override
  String get filesRefusedForbidden =>
      'Your role in this home does not allow sending files.';

  @override
  String get filesRefusedConflict =>
      'The server already has another file with this name. Ask its administrator.';

  @override
  String get filesRefusedSeveral => 'The server did not take some files.';

  @override
  String filesRefusedOther(String code) {
    return 'The server did not take a file (code $code).';
  }

  @override
  String get homeHemisphereHelp => 'For the seasons.';

  @override
  String get editHome => 'Edit the home';

  @override
  String get projectSectionRooms => 'Rooms, duration and season';

  @override
  String get projectSeason => 'Preferred season';

  @override
  String get projectSeasonAnyTime => 'Any time';

  @override
  String projectSeasonHemisphereHelp(String hemisphere) {
    return 'Follows the home’s hemisphere ($hemisphere).';
  }

  @override
  String get materialsFormHelp => 'Taken from stock when the task is done.';

  @override
  String get addMaterialLine => 'Add a line';

  @override
  String get removeMaterialLine => 'Remove this line';

  @override
  String materialsLimit(int max) {
    return 'A task lists at most $max stock items.';
  }

  @override
  String reportPhotoHelpSize(String max) {
    return 'Optional. JPEG, PNG or WebP, $max max. Location is removed.';
  }

  @override
  String sizeMegabytes(int count) {
    return '$count MB';
  }

  @override
  String get attachmentsHeading => 'Photos and files';

  @override
  String get addAttachments => 'Add photos or files';

  @override
  String get attachmentsEmpty => 'No file yet.';

  @override
  String get attachmentPickFile => 'Choose a file (PDF or photo)';

  @override
  String attachmentPhotoLabel(String name) {
    return 'Photo: $name';
  }

  @override
  String get attachmentDelete => 'Delete';

  @override
  String attachmentDeleteBody(String name) {
    return '$name disappears from the task.';
  }

  @override
  String get attachmentDeleted => 'File deleted.';

  @override
  String get errTooManyAttachments => 'At most 30 attachments for a task.';

  @override
  String get fileNotHere => 'File not on this phone';

  @override
  String get fileOpen => 'Open';

  @override
  String get fileOpenFailed => 'No app of this phone opens this file.';

  @override
  String fileSizeBytes(int count) {
    return '$count bytes';
  }

  @override
  String fileSizeKb(String count) {
    return '$count KB';
  }

  @override
  String fileSizeMb(String count) {
    return '$count MB';
  }

  @override
  String articleLabelPhoto(String name) {
    return 'Label of $name';
  }

  @override
  String get guide => 'Guide';

  @override
  String get guideLead =>
      'Five short scenarios on an example home, deleted in one tap.';

  @override
  String guideNumbered(int number, String title) {
    return '$number. $title';
  }

  @override
  String guideStepNumbered(int scenario, String step, String title) {
    return '$scenario.$step $title';
  }

  @override
  String guideProgress(int done, int total) {
    return '$done of $total';
  }

  @override
  String get guideScenarioDone => 'Done';

  @override
  String get guideStepDone => 'Done';

  @override
  String get guideOptional => 'Optional';

  @override
  String get guideFill => 'Fill in for me';

  @override
  String get guideOpen => 'Open';

  @override
  String get guideMarkDone => 'Mark as done';

  @override
  String get guideNeedsHome =>
      'Add the example home first, in the first scenario.';

  @override
  String get guideCatchUpText =>
      'Earlier scenarios are not all done. The guide can add their results to the example home, so you can start here.';

  @override
  String get guideCatchUpNoHome =>
      'There is no example home yet. The guide can make it, with what the earlier scenarios add, so that you can start here.';

  @override
  String get guideCatchUp => 'Add what the earlier scenarios make';

  @override
  String get guideCaughtUp =>
      'The earlier scenarios are done in the example home.';

  @override
  String get guideBack => 'Back to the guide';

  @override
  String get exampleHome => 'Example home';

  @override
  String get exampleBannerText => 'Fictional values.';

  @override
  String get exampleDelete => 'Delete the example home';

  @override
  String get exampleDeleteTitle => 'Delete the example home?';

  @override
  String get exampleDeleteBody =>
      'Everything in it goes, for good. Your other homes do not change.';

  @override
  String get exampleDeleted => 'The example home was deleted.';

  @override
  String get exampleMark => 'Example';

  @override
  String get exampleNewHomeNotice => 'Example home: fictional values.';

  @override
  String get todayGuideText => 'New here? Try the guide on an example home.';

  @override
  String get todayGuideOpen => 'Open the guide';

  @override
  String guidePrevious(String title) {
    return '‹ $title';
  }

  @override
  String guideNext(String title) {
    return '$title ›';
  }

  @override
  String get qrLabels => 'QR labels';

  @override
  String get qrLabel => 'QR label';

  @override
  String get scanLabel => 'Scan a label';

  @override
  String get makeQrLabel => 'Make a QR label';

  @override
  String labelOf(String name) {
    return 'QR label of $name';
  }

  @override
  String labelQrOf(String name) {
    return 'QR code of $name';
  }

  @override
  String get labelOpenPage => 'Open the page';

  @override
  String get labelPrint => 'Print';

  @override
  String get labelLayout => 'Layout';

  @override
  String get labelLayoutA4 => 'A4 sheet, 3 by 8 labels (63.5 by 33.9 mm)';

  @override
  String get labelLayoutRoll =>
      '62 mm roll, one label per page (label printer)';

  @override
  String get labelPrintThis => 'Print this label';

  @override
  String get labelLostTitle => 'If the sticker is lost or shared';

  @override
  String get labelLostText =>
      'A new label has a new code; the old sticker stops opening anything.';

  @override
  String get labelRegenerate => 'Make a new label';

  @override
  String get labelRevoke => 'Revoke the label';

  @override
  String get labelRevokeTitle => 'Revoke the label?';

  @override
  String get labelRevokeBody =>
      'The sticker will no longer open anything. A revoked label cannot be brought back.';

  @override
  String get labelRevoked =>
      'QR label revoked: the sticker no longer opens anything.';

  @override
  String get labelRegenerated =>
      'The old sticker no longer opens anything. Print the new label.';

  @override
  String get labelsIntro => 'Tick, choose a layout, print.';

  @override
  String get labelNoneYet => 'No label yet';

  @override
  String get labelNone => 'No label';

  @override
  String labelsMax(int max) {
    return 'Up to $max labels at a time.';
  }

  @override
  String get labelsReadOnly =>
      'You can print existing labels; a manager or member makes new ones.';

  @override
  String get labelsPrint => 'Print the labels';

  @override
  String get labelsEmpty =>
      'Nothing to label yet: add rooms, items or stock items first.';

  @override
  String get labelsChoose => 'Choose the objects from the list.';

  @override
  String get labelSectionRooms => 'Rooms';

  @override
  String get labelSectionItems => 'Items';

  @override
  String get labelSectionArticles => 'Stock items';

  @override
  String get labelKindRoom => 'Room';

  @override
  String get labelKindItem => 'Item';

  @override
  String get labelKindArticle => 'Stock item';

  @override
  String get scanHint => 'Point the camera at the QR code of a label.';

  @override
  String get scanCamera => 'Camera';

  @override
  String get scanDenied =>
      'HouseCairn cannot use the camera. Allow it in your phone’s settings, then try again.';

  @override
  String get scanUnavailable => 'This phone has no camera to read a code.';

  @override
  String get scanNotLabel => 'This QR code is not a HouseCairn label.';

  @override
  String get scanUnknown =>
      'Unknown label: made elsewhere, or its home isn’t on this phone.';

  @override
  String get scanRevoked =>
      'This label was revoked: it no longer opens anything.';

  @override
  String get scanGone => 'What this label opened was deleted.';

  @override
  String get errTooManyLabels => 'Choose between 1 and 200 labels.';

  @override
  String get compareProjects => 'Compare projects';

  @override
  String get compareTicked => 'Compare the ticked projects';

  @override
  String get compareTickTwo =>
      'Tick at least two projects in the list to compare them.';

  @override
  String get compareCaption => 'The projects side by side';

  @override
  String get compareProject => 'Project';

  @override
  String get comparePlannedCost => 'Planned cost';

  @override
  String get compareDuration => 'Duration';

  @override
  String get selectRows => 'Select';

  @override
  String get barcodeField => 'Barcode (EAN)';

  @override
  String get barcodeHelp => 'The 8 to 14 digits under the bars.';

  @override
  String get barcodeScan => 'Scan';

  @override
  String get barcodeScanLabel => 'Scan the barcode with the camera';

  @override
  String get barcodeScanTitle => 'Scan a barcode';

  @override
  String get barcodeScanHint => 'Hold the barcode in front of the camera.';

  @override
  String get barcodeNoCamera =>
      'No camera could be used. Type the digits under the bars.';

  @override
  String get barcodeLooking => 'Looking this code up…';

  @override
  String get barcodeTakingLong =>
      'The lookup is taking long. Scan the code again in a moment.';

  @override
  String barcodeFound(String source) {
    return 'Found in $source. Only empty fields are filled: check, then save.';
  }

  @override
  String get barcodeCategory => 'Category';

  @override
  String get barcodePhoto => 'Photo of the product';

  @override
  String get barcodeKeepPhoto => 'Keep this photo, if the sheet has none';

  @override
  String get barcodeUse => 'Use these values';

  @override
  String get barcodeNotFound =>
      'This code is in none of the open databases. Fill the sheet by hand.';

  @override
  String get barcodeFailed =>
      'The search did not work. Try again later, or fill the sheet by hand.';

  @override
  String get barcodeInvalid =>
      'This code is not a valid barcode: check its digits.';

  @override
  String get barcodeLimited =>
      'Too many codes looked up in a short time. Try again in a minute.';

  @override
  String get barcodeOffline => 'Offline: code kept. Scan again later.';

  @override
  String get barcodeOffAlone => 'Code kept. Online lookup is off (More).';

  @override
  String get barcodeOffServer => 'Code kept. Lookup is off on this server.';

  @override
  String get barcodeServerUnavailable =>
      'Code kept. This server can\'t look codes up: update it.';

  @override
  String photoBy(String author) {
    return 'Photo by $author';
  }

  @override
  String get barcodeConsentTitle => 'Look up barcodes';

  @override
  String get barcodeConsentIntro =>
      'Fill in the name, brand and photo from open databases?';

  @override
  String get barcodeConsentWhatTitle => 'What leaves the phone';

  @override
  String get barcodeConsentWhat => 'Only the scanned code, when you scan.';

  @override
  String get barcodeConsentWhoTitle => 'To whom';

  @override
  String get barcodeConsentWho =>
      'Open Products Facts and Open Food Facts. Like any website, they see your IP address.';

  @override
  String get barcodeConsentLicenceTitle => 'Licences';

  @override
  String get barcodeConsentLicence =>
      'Photos under CC BY-SA, credited under each photo.';

  @override
  String get barcodeConsentChange => 'Change it anytime in More.';

  @override
  String get barcodeConsentAllow => 'Allow the lookup';

  @override
  String get barcodeConsentRefuse => 'Keep only the code';

  @override
  String get barcodeLookupSetting => 'Online lookup of barcodes';

  @override
  String get barcodeLookupSettingText =>
      'Fill in products from open databases. Only the code is sent.';

  @override
  String get errEanInvalid => 'Not a valid barcode: check the 8 to 14 digits.';

  @override
  String get materialAddArticle => 'Add a stock item…';

  @override
  String get materialNewArticle => 'New stock item';

  @override
  String get materialNewArticleName => 'Name of the new stock item';

  @override
  String get errNewArticleName => 'Give the name of the new stock item.';

  @override
  String errNewArticleInStock(String name) {
    return '$name is already in the stock of this home: choose it in the list.';
  }

  @override
  String errNewArticleTwice(String name) {
    return '$name is already added by another line: a stock item is listed once.';
  }

  @override
  String get roomStockEmpty => 'No stock item for this room yet.';

  @override
  String get itemMaterials => 'Stock items';

  @override
  String get itemStockEmpty => 'No stock item linked to this yet.';

  @override
  String itemStockUnitPrice(String price) {
    return '$price each';
  }

  @override
  String get itemStockLink => 'Link a stock item…';

  @override
  String get itemStockNew => 'New stock item…';

  @override
  String articleWillLink(String name) {
    return 'It will be linked to $name.';
  }

  @override
  String get itemStockLinkTitle => 'Link stock items';

  @override
  String get itemStockLinkIntro => 'Tick the stock items that fit this item.';

  @override
  String get itemStockLinkAction => 'Link';

  @override
  String get itemStockLinkNone =>
      'Every stock item of this home already fits this item.';

  @override
  String get itemStockNoneTicked => 'Tick at least one stock item.';

  @override
  String get familyInviteTitle => 'Invite a phone';

  @override
  String get familyInviteHelp =>
      'On the other phone, tap Join a household, then scan. Valid 15 minutes.';

  @override
  String get familyInviteQrLabel => 'QR code of the invitation';

  @override
  String get familyInviteCheck => 'The other phone scanned it';

  @override
  String get familyInviteNoPhoneYet =>
      'No phone has scanned it yet. Try again in a moment.';

  @override
  String get familyInviteTypeCode =>
      'Type the 6-digit code shown on the other phone. No code shown? Don\'t add this phone.';

  @override
  String get familyCodeLabel => 'Six-digit code';

  @override
  String get familyInviteAdmit => 'Add this phone';

  @override
  String get familyInviteAdded =>
      'Phone added. It gets your homes at its next sync.';

  @override
  String get familyJoinTitle => 'Join a household';

  @override
  String get familyJoinHelp =>
      'On a phone of the household, choose Invite a phone, then scan the code it shows.';

  @override
  String get familyJoinScan => 'Scan the code';

  @override
  String get familyJoinPasteLabel => 'Or paste the invitation';

  @override
  String get familyJoinContinue => 'Continue';

  @override
  String get familyJoinShowCode =>
      'Type this code on the phone that invited you.';

  @override
  String get familyJoinDone => 'I typed it, open the household';

  @override
  String get familyDevicesTitle => 'Phones of the household';

  @override
  String get familyThisPhone => 'This phone';

  @override
  String familyPhoneNumber(int number) {
    return 'Phone $number';
  }

  @override
  String get familyAdmin => 'Admin';

  @override
  String get familyRemove => 'Remove this phone';

  @override
  String get familyRemoveConfirm =>
      'This phone will read nothing new of the household. What it already holds stays on it. Remove it?';

  @override
  String get familyCancel => 'Cancel';

  @override
  String get familyWrongCode =>
      'This is not the code the other phone shows. Nothing was added.';

  @override
  String get familyNotFound => 'No household was found for this code.';

  @override
  String get familyRelayRefused => 'The relay refused it. Try again later.';

  @override
  String get familyDamaged =>
      'This invitation is not valid, or this phone is not added yet. Ask for a new invitation.';

  @override
  String get familyFailed => 'That did not work. Try again.';

  @override
  String get recoveryCodeTitle => 'Recovery code';

  @override
  String get recoveryCodeHelp =>
      'Write this code down and keep it away from your phones. It won’t be shown again.';

  @override
  String get recoveryCodeWritten => 'I wrote it down';

  @override
  String get recoverTitle => 'Recover the household';

  @override
  String get recoverHelp =>
      'Type the recovery code you wrote down. This phone becomes an admin of the household.';

  @override
  String get recoveryCodeLabel => 'Recovery code';

  @override
  String get recoverContinue => 'Recover';

  @override
  String get recoveryCodeInvalid =>
      'This code is not valid. Check each character.';

  @override
  String get recoveryCodeWarning => 'Not in your photos or clipboard.';

  @override
  String get recoveryCodeInfo =>
      'With this code alone, a new phone gets the household back. A screenshot or a copy can be read by other apps or end up in an online backup. Keep it on paper or in a password manager.';

  @override
  String get whoAreYouTitle => 'Who are you?';

  @override
  String get whoAreYouHelp => 'Your name shows on what you mark done.';

  @override
  String get whoAreYouNewLabel => 'Or add yourself, first name';

  @override
  String get whoAreYouAdd => 'Add me';

  @override
  String get whoAreYouNameRequired => 'Type a first name.';

  @override
  String get whoAreYouNameTooLong => 'This name is too long.';

  @override
  String get backupExportTitle => 'Export';

  @override
  String get backupExportHelp =>
      'All homes, photos and files, encrypted. Without the passphrase, nobody can open it.';

  @override
  String get backupPassphraseLabel => 'Passphrase';

  @override
  String get backupPassphraseAgainLabel => 'Passphrase again';

  @override
  String get backupExportGo => 'Export and share';

  @override
  String get backupWorking => 'Working, this takes a few seconds.';

  @override
  String get backupExportDone =>
      'The file is made. Keep it somewhere other than this phone.';

  @override
  String get backupPassphraseRequired => 'Type a passphrase.';

  @override
  String get backupPassphrasesDiffer => 'The two passphrases differ.';

  @override
  String get backupExportFailed =>
      'The export did not work. Nothing was shared.';

  @override
  String get backupImportTitle => 'Import';

  @override
  String get backupImportHelp =>
      'Choose an export file of HouseCairn, then type its passphrase.';

  @override
  String get backupImportPick => 'Choose the file';

  @override
  String get backupImportPickAnother => 'Choose another file';

  @override
  String get backupImportOpen => 'Open';

  @override
  String get backupImportChoose =>
      'Restore everything, or add one home as a copy.';

  @override
  String get backupImportRestore => 'Restore everything';

  @override
  String get backupImportCopy => 'Add as a copy';

  @override
  String get backupArchived => 'Archived';

  @override
  String get backupImportDone => 'The import is done.';

  @override
  String get backupWrongPassphrase => 'This passphrase does not open the file.';

  @override
  String get backupTooNew =>
      'This file comes from a newer version of HouseCairn. Update the app, then import it.';

  @override
  String get backupHomesAlreadyHere =>
      'This phone already holds homes of this file. Nothing was written; add a home as a copy instead.';

  @override
  String get backupDamaged =>
      'This file is damaged or is not an export of HouseCairn.';

  @override
  String get backupImportFailed =>
      'The import did not work. Nothing was written.';

  @override
  String get backupExportRow => 'Export an encrypted copy';

  @override
  String get backupExportInfo =>
      'One file with every home of this phone, its photos and files, locked by a passphrase you choose. Without the passphrase nobody can open it, not even you. Keep the file somewhere other than this phone.';

  @override
  String get backupImportRow => 'Import a copy';

  @override
  String get backupImportInfo =>
      'Restore everything puts back the homes of a file on a phone that does not hold them. Add as a copy adds one home of the file next to yours. Nothing on this phone is replaced.';

  @override
  String get backupImportInfoFamily =>
      'In a household, a home of the file is added as a copy, next to yours, and every phone of the household receives it. Nothing on this phone is replaced.';

  @override
  String get backupImportChooseCopy => 'Add one home of the file as a copy.';

  @override
  String get backupRestoreConfirmTitle => 'Restore every home of this file?';

  @override
  String get backupRestoreConfirmText =>
      'They are added to this phone. Nothing on it is replaced.';

  @override
  String backupCopyConfirmTitle(String name) {
    return 'Add $name as a copy?';
  }

  @override
  String get backupCopyConfirmText =>
      'A new home is added next to yours. Nothing on this phone is replaced.';

  @override
  String get taskAssignedTo => 'Assigned to';

  @override
  String get taskAssignedNobody => 'Nobody';

  @override
  String get familyStartTitle => 'Start a household space';

  @override
  String get familyStartText => 'You’ll write down a recovery code.';

  @override
  String get familyJoinRowText =>
      'Scan the invitation another phone of the household shows.';

  @override
  String get familyRecoverRowText => 'With your recovery code.';

  @override
  String get familySyncTitle => 'Sync with the household';

  @override
  String get familySyncRemoved =>
      'This phone left the household. Your homes stay here.';

  @override
  String get familySyncQuotaFull =>
      'Household space full. Changes wait on this phone.';

  @override
  String get familySyncUnreachable =>
      'Relay unreachable. Changes will be sent later.';

  @override
  String get familySyncPaused =>
      'Sync paused for a moment. Tap “Sync now” or reopen the app.';

  @override
  String get familyLeaveOtherWayFirst =>
      'Switch back to “On this phone only” first.';

  @override
  String familySyncWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes wait to be sent.',
      one: '1 change waits to be sent.',
    );
    return '$_temp0';
  }

  @override
  String get familyRelayUnreachable =>
      'The relay cannot be reached. Check the connection and try again.';

  @override
  String get familyRelayConnecting => 'Connecting to the relay…';

  @override
  String get familyRelayNotAnswering =>
      'The relay is not answering as expected. Try again later.';

  @override
  String get familyRelayNotInBuild =>
      'Household sync is not available in this version of the app.';

  @override
  String get familyLeaveTitle => 'Leave the household';

  @override
  String get familyLeaveText => 'This phone keeps its data but stops syncing.';

  @override
  String get familyLeaveKeys =>
      'To come back: an invitation or the recovery code.';

  @override
  String get familyLeaveConfirm => 'Leave the household';

  @override
  String get pushWakeTitle => 'Instant sync';

  @override
  String get pushWakeInfo =>
      'When another phone of the household syncs, this one is woken at once, through Apple, Google or a UnifiedPush distributor. Without one, it syncs about every 15 minutes and when opened. With several distributors installed, tap the row to choose one.';

  @override
  String pushWakeUnifiedPush(String distributor) {
    return 'On, via $distributor.';
  }

  @override
  String get pushWakeFcm => 'On, via Google.';

  @override
  String get pushWakeApns => 'On, via Apple.';

  @override
  String get pushWakeNone =>
      'Off: syncs about every 15 minutes and when opened.';

  @override
  String get pushChooseDistributor => 'Choose the distributor';

  @override
  String get subscriptionTitle => 'Subscription';

  @override
  String get subscriptionRowNone => 'Not subscribed yet.';

  @override
  String get subscriptionRowActive => 'Subscribed. Household sync is on.';

  @override
  String get subscriptionRowReadOnly =>
      'Read only: your changes wait on this phone.';

  @override
  String subscriptionStateActive(String date) {
    return 'Subscribed. Household sync is on until $date.';
  }

  @override
  String get subscriptionStateActiveNoDate =>
      'Subscribed. Household sync is on.';

  @override
  String get subscriptionStateGrace =>
      'Payment failed. Update your payment method in the App Store or Google Play.';

  @override
  String get subscriptionStateExpired => 'Subscription ended: read only.';

  @override
  String get subscriptionStateRefunded => 'Subscription refunded: read only.';

  @override
  String get subscriptionStateNone => 'Not subscribed: read only.';

  @override
  String get subscriptionBannerNone =>
      'Read only: not subscribed. Your changes wait on this phone.';

  @override
  String get subscriptionBannerEnded =>
      'Read only: subscription ended. Your changes wait on this phone.';

  @override
  String subscriptionDeleteIn(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
      zero: 'less than a day',
    );
    return 'Household space deleted in $_temp0. Your phones keep their data.';
  }

  @override
  String get subscriptionLocalDataKept =>
      'Data on your phones is never deleted.';

  @override
  String get subscriptionIntro =>
      'Household sync keeps your household\'s phones up to date, end-to-end encrypted.';

  @override
  String get subscriptionNotAsked => 'No subscription is needed here.';

  @override
  String get subscriptionNoStore =>
      'No in-app purchase in this version. To sync, use a HouseCairn server.';

  @override
  String get subscriptionStoreUnavailable =>
      'The store is not available on this phone right now.';

  @override
  String get subscriptionNoOffers =>
      'The store offers no subscription right now.';

  @override
  String get subscriptionLoading => 'Reading the offers of the store…';

  @override
  String get subscriptionRetry => 'Try again';

  @override
  String get subscriptionContinue => 'Continue';

  @override
  String get subscriptionContinueHelp =>
      'Joining a household that already subscribes? Continue.';

  @override
  String subscriptionPer(String price, String period) {
    return '$price per $period';
  }

  @override
  String subscriptionTrial(String length) {
    return 'Includes a free trial of $length.';
  }

  @override
  String periodUnitDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: 'day',
    );
    return '$_temp0';
  }

  @override
  String periodUnitWeek(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks',
      one: 'week',
    );
    return '$_temp0';
  }

  @override
  String periodUnitMonth(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months',
      one: 'month',
    );
    return '$_temp0';
  }

  @override
  String periodUnitYear(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years',
      one: 'year',
    );
    return '$_temp0';
  }

  @override
  String periodLengthDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String periodLengthWeek(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks',
      one: '1 week',
    );
    return '$_temp0';
  }

  @override
  String periodLengthMonth(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months',
      one: '1 month',
    );
    return '$_temp0';
  }

  @override
  String periodLengthYear(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years',
      one: '1 year',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionBuy => 'Subscribe';

  @override
  String subscriptionBuyLabel(String offer) {
    return 'Subscribe, $offer';
  }

  @override
  String get subscriptionRestore => 'Restore purchases';

  @override
  String get subscriptionRestoreHelp => 'Already subscribed on another phone?';

  @override
  String get subscriptionManage => 'Manage the subscription in the store';

  @override
  String get subscriptionRenewal =>
      'Paid through the store. Renews automatically each period unless you cancel it in the store before the period ends.';

  @override
  String get subscriptionMessageSubscribed =>
      'Thank you. Household sync is on for this household space.';

  @override
  String get subscriptionMessagePending =>
      'The store is still confirming the purchase. Household sync turns on once it does.';

  @override
  String get subscriptionMessageCanceled => 'Purchase cancelled.';

  @override
  String get subscriptionMessageNothingToRestore =>
      'No purchase to restore on this store account.';

  @override
  String get subscriptionMessageConflict =>
      'This purchase could not be activated. Tap Restore, or contact us.';

  @override
  String get subscriptionMessageRejected =>
      'This purchase could not be activated. Tap Restore, or contact us.';

  @override
  String get subscriptionMessageOffline =>
      'Thank you! Your subscription will be active within a few minutes.';

  @override
  String get subscriptionContact => 'Contact us';

  @override
  String get subscriptionMessageFailed => 'The purchase did not go through.';

  @override
  String get subscriptionMessageNeedsFamily =>
      'Purchase received. It will pay for your household space once you start or join it.';

  @override
  String get subscriptionNoticeTitle => 'Household sync';

  @override
  String get subscriptionNoticeSevenDays =>
      'Household space deleted in 7 days unless renewed. Your phones keep their data.';

  @override
  String get subscriptionNoticeOneDay =>
      'Household space deleted tomorrow unless renewed. Your phones keep their data.';

  @override
  String get familySyncReadOnly =>
      'Read only: not subscribed. Your changes wait on this phone.';

  @override
  String recoveryCodeCheckHelp(int first, int second) {
    return 'Type groups $first and $second to confirm.';
  }

  @override
  String recoveryCodeGroupLabel(int number) {
    return 'Group $number';
  }

  @override
  String get recoveryCodeCheckWrong =>
      'These groups do not match the code. Check what you wrote down.';

  @override
  String get recoveryCodeLost =>
      'If you lose this code and every phone, your household\'s data is lost.';

  @override
  String get recoveryCodeNewTitle => 'Make a new recovery code?';

  @override
  String get recoveryCodeNewText =>
      'The current code stops working. The new one is shown once: write it down.';

  @override
  String get recoveryCodeNewAction => 'Make a new code';

  @override
  String get recoveryCodeAdminOnly =>
      'Only an admin phone can make a new recovery code.';

  @override
  String get recoveryCodeReason =>
      'Confirm it is you to make a new recovery code';

  @override
  String get recoveryCodeNotConfirmed => 'The phone did not confirm it is you.';

  @override
  String get relaySeesTitle => 'What the relay sees';

  @override
  String get relaySeesIntro =>
      'Your content is encrypted on your phones. The relay never has the keys.';

  @override
  String get relaySeesCannotHeading => 'It cannot read';

  @override
  String get relaySeesCannotContent =>
      'Your homes: how many there are and their names, the rooms, items, tasks, notes, budget, contractors and photos.';

  @override
  String get relaySeesCannotNames =>
      'The names of the members of your household.';

  @override
  String get relaySeesCannotForge =>
      'It cannot change your data or add a phone: every change is signed and checked.';

  @override
  String get relaySeesSeesHeading => 'It does see';

  @override
  String get relaySeesSeesSpace =>
      'That your household space exists, how many phones it has, and when a phone is added or removed.';

  @override
  String get relaySeesSeesRhythm =>
      'When each phone syncs and how much (rounded sizes): roughly how active you are.';

  @override
  String get relaySeesSeesAddress =>
      'The internet address of each phone, and the token used to wake it up.';

  @override
  String get relaySeesSeesDeleted =>
      'That a home was deleted, and when, but not how many homes remain.';

  @override
  String get relaySeesSeesSubscription =>
      'Whether you subscribe, through which store, until when. The store never gets your household’s ID.';

  @override
  String get relaySeesCanHeading => 'It can still';

  @override
  String get relaySeesCanHarm =>
      'Stop answering, delete the household space, or hold back changes so that two phones differ for a while.';

  @override
  String get relaySeesOwnServer =>
      'To keep all of this at home, use your own HouseCairn server instead of the relay.';

  @override
  String get appLockTitle => 'App lock';

  @override
  String get appLockSwitch => 'Lock the app';

  @override
  String get appLockOn => 'On';

  @override
  String get appLockOff => 'Off';

  @override
  String get appLockExplain =>
      'Unlock with your fingerprint, face or phone code.';

  @override
  String get appLockInfo =>
      'After the delay you choose, the app asks for your fingerprint, face or phone code. It also hides its content in the list of recent apps. The app has no code of its own.';

  @override
  String get appLockUnavailable =>
      'Set a fingerprint, face or code on your phone first.';

  @override
  String get appLockDelayHeading => 'Ask again after';

  @override
  String get appLockDelayImmediately => 'Right away';

  @override
  String get appLockDelayOneMinute => '1 minute';

  @override
  String get appLockDelayFiveMinutes => '5 minutes';

  @override
  String get appLockOnReason => 'Turn on the lock of HouseCairn';

  @override
  String get appLockOffReason => 'Turn off the lock of HouseCairn';

  @override
  String get appLockUnlockReason => 'Unlock HouseCairn';

  @override
  String get appLockLocked => 'HouseCairn is locked';

  @override
  String get appLockUnlock => 'Unlock';

  @override
  String get appLockRefused =>
      'The phone did not confirm it is you. Try again.';

  @override
  String get appLockNotTurnedOn =>
      'The lock stays off: the phone did not confirm it is you.';

  @override
  String get appLockNotTurnedOff =>
      'The lock stays on: the phone did not confirm it is you.';

  @override
  String get secretShow => 'Show';

  @override
  String get secretHide => 'Hide';

  @override
  String secretShowField(String field) {
    return 'Show $field';
  }

  @override
  String secretHideField(String field) {
    return 'Hide $field';
  }

  @override
  String get secretStateHidden => 'Hidden';

  @override
  String get secretStateShown => 'Shown';

  @override
  String homeSummary(int rooms, int late) {
    String _temp0 = intl.Intl.pluralLogic(
      rooms,
      locale: localeName,
      other: '$rooms rooms',
      one: '$rooms room',
    );
    String _temp1 = intl.Intl.pluralLogic(
      late,
      locale: localeName,
      other: '$late overdue',
      zero: 'nothing overdue',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get navCosts => 'Costs';

  @override
  String get tileNothingPlanned => 'Nothing planned';

  @override
  String summaryOverdue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things overdue',
      one: '$count thing overdue',
    );
    return '$_temp0';
  }

  @override
  String get summaryUpToDate => 'Everything is up to date';

  @override
  String summaryWeek(int count) {
    return '$count to do this week';
  }

  @override
  String get stateOfHome => 'State of the home';

  @override
  String get todayThisWeek => 'This week';

  @override
  String get todayLater => 'Later';

  @override
  String toBuyLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items to buy',
      one: '$count item to buy',
    );
    return '$_temp0';
  }

  @override
  String toBuyBefore(int count, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items to buy, one of them for “$title”',
      one: '1 item to buy for “$title”',
    );
    return '$_temp0';
  }

  @override
  String get stockIntro =>
      'What the home keeps for its upkeep: filters, batteries, bulbs, products.';

  @override
  String get toBuyTitle => 'To buy';

  @override
  String get stockAllTitle => 'All stock';

  @override
  String get toBuyBought => 'Bought';

  @override
  String toBuyBoughtLabel(String name) {
    return '$name bought';
  }

  @override
  String get toBuyAdded => 'Added to stock.';

  @override
  String toBuyGet(String quantity) {
    return 'get $quantity';
  }

  @override
  String toBuyInStock(String amount) {
    return '$amount in stock';
  }

  @override
  String get toBuyRunningLow => 'Running low';

  @override
  String toBuyFor(String title, String day) {
    return 'For “$title”, $day';
  }

  @override
  String get addTaskHere => 'Add a task here';

  @override
  String get toBuyForRoom => 'To buy for this room';

  @override
  String get toBuyHowMany => 'How many did you buy?';

  @override
  String get toBuyPutInStock => 'Put back in stock';

  @override
  String get toBuySub =>
      'What is missing, and what the tasks of the next 30 days ask for.';

  @override
  String get toBuyShare => 'Share the list';

  @override
  String get toBuyShareHint =>
      'Plain text, to send in a message. The household already sees the list in the app.';

  @override
  String toBuyShareHead(String home) {
    return 'To buy for the home ($home)';
  }

  @override
  String get toBuyShareSend => 'Share';

  @override
  String get stockTabLow => 'Running low';

  @override
  String get taskRowLongPressHint => 'Postpone or skip';

  @override
  String get moreDetails => 'More details';

  @override
  String get moreActions => 'More actions';

  @override
  String partOfProjectTitle(String title) {
    return 'Part of the project: $title';
  }

  @override
  String projectTasksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks',
      one: '$count task',
    );
    return '$_temp0';
  }

  @override
  String get noTaskYet => 'No task for this yet.';

  @override
  String get welcomeKicker => 'Welcome';

  @override
  String get promiseTitle => 'Your home\'s upkeep, remembered for you.';

  @override
  String get promiseWhat => 'What to do, room by room, at the right time';

  @override
  String get promiseOneTap => 'Done in one tap, the next time plans itself';

  @override
  String get promiseBuy => 'What to buy before you run out';

  @override
  String get createMyHome => 'Create my home';

  @override
  String get seeExampleHome => 'See an example home';
}
