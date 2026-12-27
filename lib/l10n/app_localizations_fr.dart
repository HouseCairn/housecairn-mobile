// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'HouseCairn';

  @override
  String get navToday => 'À faire';

  @override
  String get navRooms => 'Maison';

  @override
  String get navProjects => 'Projets';

  @override
  String get navBudget => 'Budget';

  @override
  String get navMore => 'Plus';

  @override
  String get navAdd => 'Ajouter';

  @override
  String navStockToBuy(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count à racheter',
      one: '$count à racheter',
    );
    return '$_temp0';
  }

  @override
  String get roomsTab => 'Pièces';

  @override
  String get addSheetClose => 'Fermer';

  @override
  String get addEntryTask => 'Une tâche';

  @override
  String get addEntryTaskText => 'À faire une fois ou régulièrement';

  @override
  String get addEntryReport => 'Un problème à signaler';

  @override
  String get addEntryReportText => 'Quelque chose est cassé ou fuit';

  @override
  String get addEntryItem => 'Un équipement';

  @override
  String get addEntryItemText => 'Chaudière, VMC, lave-linge…';

  @override
  String get addEntryProject => 'Un projet';

  @override
  String get addEntryProjectText => 'Plusieurs tâches et un budget';

  @override
  String get addEntryArticle => 'Un article à racheter';

  @override
  String get addEntryArticleText =>
      'Filtres, piles, ampoules… pour le logement';

  @override
  String get homeAlsoHere => 'Dans ce logement aussi';

  @override
  String get homeEquipmentText =>
      'Appareils et revêtements, avec leur garantie et leurs tâches';

  @override
  String get homeBudgetText => 'Prévu, engagé et payé';

  @override
  String homeOverdue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tâches en retard',
      one: '$count tâche en retard',
    );
    return '$_temp0';
  }

  @override
  String tileOverdue(int count) {
    return '$count en retard';
  }

  @override
  String get tileSoon => 'Bientôt';

  @override
  String get tileUpToDate => 'À jour';

  @override
  String tileNext(String title, String day) {
    return 'Prochaine : $title, $day';
  }

  @override
  String get roomTodoHere => 'À faire ici';

  @override
  String get roomProjects => 'Projets';

  @override
  String get taskPartOfProject => 'Fait partie du projet';

  @override
  String get firstHomeTitle => 'Comment s’appelle votre logement ?';

  @override
  String get firstHomeField => 'Nom du logement';

  @override
  String get moreHelpGroup => 'Aide';

  @override
  String get about => 'À propos';

  @override
  String get aboutAttribution => 'Housecairn, by Robvred';

  @override
  String aboutVersion(String version, String build) {
    return 'Version $version ($build)';
  }

  @override
  String get aboutLicence => 'Logiciel libre sous licence AGPL-3.0.';

  @override
  String get aboutSourceLink =>
      'Code source et signalements de sécurité sur GitHub.';

  @override
  String get aboutAi => 'Développé avec un agent IA, sous revue humaine.';

  @override
  String get aboutLicences => 'Licences open source';

  @override
  String get legalPrivacy => 'Politique de confidentialité';

  @override
  String get legalTerms => 'Conditions d’utilisation';

  @override
  String get aboutLinks => 'Liens';

  @override
  String get linkWebsite => 'Site web';

  @override
  String get linkDocs => 'Documentation';

  @override
  String get linkAppCode => 'Code de l\'application';

  @override
  String get linkAddon => 'Module Home Assistant';

  @override
  String get linkIntegration => 'Intégration Home Assistant';

  @override
  String get linkMobile => 'Application mobile';

  @override
  String get aboutBeta => 'Bêta iPhone (TestFlight)';

  @override
  String get aboutBetaOpen => 'Ouvrir le lien';

  @override
  String get aboutBetaCopy => 'Copier le lien';

  @override
  String get aboutBetaCopied => 'Lien copié';

  @override
  String get aboutBetaCannotOpen =>
      'Rien sur ce téléphone ne peut ouvrir ce lien.';

  @override
  String get moreHomeGroup => 'Logement';

  @override
  String get moreMeGroup => 'Moi';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsOn => 'Activées';

  @override
  String get notificationsOff => 'Désactivées';

  @override
  String get homes => 'Mes logements';

  @override
  String get brandName => 'HouseCairn';

  @override
  String get helpTooltip => 'Aide sur cette page';

  @override
  String infoButton(Object subject) {
    return '$subject : en savoir plus';
  }

  @override
  String get infoClose => 'Fermer';

  @override
  String get homeSelectorTooltip => 'Choisir un logement';

  @override
  String get allHomes => 'Tous les logements';

  @override
  String get todayOverdue => 'En retard';

  @override
  String get todayToday => 'Aujourd\'hui';

  @override
  String get todayComingUp => 'À venir';

  @override
  String get todayNoDate => 'Sans date';

  @override
  String get todayEmpty => 'Rien à faire pour l\'instant.';

  @override
  String dueOn(String date) {
    return 'Pour le $date';
  }

  @override
  String postponedTo(String date) {
    return 'Reportée au $date';
  }

  @override
  String postponedMessage(String date, String title) {
    return 'Reportée au $date : $title';
  }

  @override
  String get actionDone => 'Fait';

  @override
  String get actionMore => 'Autres actions';

  @override
  String get actionSkip => 'Passer cette fois';

  @override
  String get actionPostpone => 'Reporter';

  @override
  String doneMessage(String title) {
    return 'Fait : $title';
  }

  @override
  String skippedMessage(String title) {
    return 'Passée cette fois : $title';
  }

  @override
  String get undo => 'Annuler';

  @override
  String get newTask => 'Nouvelle tâche';

  @override
  String get addTask => 'Ajouter une tâche';

  @override
  String get task => 'Tâche';

  @override
  String get taskTitle => 'Titre';

  @override
  String get taskDueDate => 'Échéance';

  @override
  String get taskChooseDate => 'Choisir une date';

  @override
  String get taskClearDate => 'Retirer la date';

  @override
  String get repeat => 'Répéter';

  @override
  String get repeatOnce => 'Une fois';

  @override
  String get repeatFixed => 'Date fixe';

  @override
  String get repeatAfterLast => 'Après la dernière fois';

  @override
  String get repeatEvery => 'Tous les';

  @override
  String get unitDays => 'jours';

  @override
  String get unitWeeks => 'semaines';

  @override
  String get unitMonths => 'mois';

  @override
  String get unitYears => 'ans';

  @override
  String get season => 'Saison';

  @override
  String get seasonWholeYear => 'Toute l\'année';

  @override
  String get seasonSpring => 'Printemps';

  @override
  String get seasonSummer => 'Été';

  @override
  String get seasonAutumn => 'Automne';

  @override
  String get seasonWinter => 'Hiver';

  @override
  String get seasonCustom => 'Mois personnalisés';

  @override
  String get taskNotes => 'Notes';

  @override
  String get taskNextDates => 'Prochaines dates';

  @override
  String get taskHistory => 'Historique';

  @override
  String historyDone(String date) {
    return 'Faite le $date';
  }

  @override
  String get historySkipped => 'Passée';

  @override
  String get save => 'Enregistrer';

  @override
  String get cancel => 'Annuler';

  @override
  String get pickerDone => 'OK';

  @override
  String get homesArchived => 'Archivés';

  @override
  String get newHome => 'Nouveau logement';

  @override
  String get addHome => 'Ajouter un logement';

  @override
  String get homeName => 'Nom';

  @override
  String get homeCurrency => 'Devise';

  @override
  String get homeHemisphere => 'Hémisphère';

  @override
  String get hemisphereNorth => 'Nord';

  @override
  String get hemisphereSouth => 'Sud';

  @override
  String get homeArchive => 'Archiver ce logement';

  @override
  String get homeUnarchive => 'Réactiver ce logement';

  @override
  String get homeArchivedNotice =>
      'Ce logement est archivé : réactivez-le pour le modifier.';

  @override
  String get homeDelete => 'Supprimer ce logement';

  @override
  String homeDeleteTitle(String home) {
    return 'Supprimer $home ?';
  }

  @override
  String get homeDeleteBody =>
      'Toutes les tâches, pièces, équipements et photos de ce logement sont supprimés de ce téléphone, définitivement. Tapez le nom du logement pour confirmer.';

  @override
  String get homeDeleteConfirm => 'Supprimer définitivement';

  @override
  String get firstHomeName => 'Mon logement';

  @override
  String get errTitleRequired => 'Donnez-lui un nom ou un titre.';

  @override
  String get errTooLong => 'Ce texte est trop long : raccourcissez-le.';

  @override
  String get errIntervalOutOfRange =>
      'Choisissez un intervalle d’au moins 1, et de 50 ans au plus.';

  @override
  String get errSeasonMonths =>
      'Indiquez le premier et le dernier mois de la saison.';

  @override
  String get errFixedNeedsDate =>
      'Une tâche qui se répète à date fixe a besoin d\'une date.';

  @override
  String get errDateOutOfRange =>
      'Choisissez une date à moins de 100 ans d\'aujourd\'hui.';

  @override
  String get errFutureDate => 'La date ne peut pas être dans le futur.';

  @override
  String get errPastDate => 'Choisissez une date qui n\'est pas passée.';

  @override
  String get errAlreadyClosed =>
      'Déjà faite ou passée cette fois : actualisez la liste.';

  @override
  String get errNotClosed =>
      'Seule une tâche faite ou passée peut être annulée.';

  @override
  String get errNextChanged =>
      'La tâche a changé depuis : impossible d’annuler.';

  @override
  String get errHomeArchived =>
      'Ce logement est archivé : réactivez-le pour le modifier.';

  @override
  String get errLastActiveHome =>
      'Gardez au moins un logement actif : ajoutez-en un autre d’abord.';

  @override
  String get errNameMismatch => 'Tapez le nom exact du logement.';

  @override
  String get errCurrencyInvalid => 'Utilisez un code à 3 lettres, comme EUR.';

  @override
  String get errNotFound =>
      'Cela a été supprimé entre-temps. Revenez à la liste.';

  @override
  String get dueToday => 'Aujourd\'hui';

  @override
  String get dayLate => '1 jour de retard';

  @override
  String daysLate(int count) {
    return '$count jours de retard';
  }

  @override
  String get roomKindLiving => 'Salon';

  @override
  String get roomKindKitchen => 'Cuisine';

  @override
  String get roomKindBathroom => 'Salle de bain';

  @override
  String get roomKindBedroom => 'Chambre';

  @override
  String get roomKindHallway => 'Couloir';

  @override
  String get roomKindOffice => 'Bureau';

  @override
  String get roomKindUtility => 'Local technique';

  @override
  String get roomKindGarage => 'Garage';

  @override
  String get roomKindCellar => 'Cave';

  @override
  String get roomKindAttic => 'Grenier';

  @override
  String get roomKindOutdoor => 'Extérieur';

  @override
  String get roomKindOther => 'Autre';

  @override
  String get itemKindEquipment => 'Appareil';

  @override
  String get itemKindSurface => 'Revêtement';

  @override
  String get tradePlumber => 'Plombier';

  @override
  String get tradeElectrician => 'Électricien';

  @override
  String get tradeHeatingEngineer => 'Chauffagiste';

  @override
  String get tradeRoofer => 'Couvreur';

  @override
  String get tradeCarpenter => 'Menuisier';

  @override
  String get tradePainter => 'Peintre';

  @override
  String get tradeMason => 'Maçon';

  @override
  String get tradeGardener => 'Jardinier';

  @override
  String get tradeLocksmith => 'Serrurier';

  @override
  String get tradeChimneySweep => 'Ramoneur';

  @override
  String get tradeOther => 'Autre';

  @override
  String get photoCategoryGeneral => 'Général';

  @override
  String get photoCategoryBehindWalls => 'Derrière les murs';

  @override
  String get photoCategoryBefore => 'Avant les travaux';

  @override
  String get photoCategoryAfter => 'Après les travaux';

  @override
  String get photoCategoryOther => 'Autre';

  @override
  String get fieldName => 'Nom';

  @override
  String get fieldType => 'Type';

  @override
  String get fieldNotes => 'Notes';

  @override
  String get edit => 'Modifier';

  @override
  String get delete => 'Supprimer';

  @override
  String get tasks => 'Tâches';

  @override
  String get tasksEmpty => 'Pas encore de tâche.';

  @override
  String get addRoom => 'Ajouter une pièce';

  @override
  String get newRoom => 'Nouvelle pièce';

  @override
  String get room => 'Pièce';

  @override
  String get roomsEmpty => 'Pas encore de pièce.';

  @override
  String roomSummary(String kind, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count équipements',
      one: '$count équipement',
    );
    return '$kind · $_temp0';
  }

  @override
  String get editRoom => 'Modifier la pièce';

  @override
  String get deleteRoom => 'Supprimer la pièce';

  @override
  String get deleteRoomBody =>
      'La pièce, ses équipements et leurs photos sont supprimés de ce téléphone. Ses tâches restent, sans pièce.';

  @override
  String get roomMemory => 'Mémoire de la pièce';

  @override
  String get roomMemoryEmpty =>
      'Rien de noté : peinture, revêtements de sol et de mur, ce qui passe derrière les murs.';

  @override
  String get editMemory => 'Modifier la mémoire';

  @override
  String get paintColour => 'Couleur de la peinture';

  @override
  String get paintBrand => 'Marque de la peinture';

  @override
  String get paintReference => 'Référence de la peinture';

  @override
  String get paintBatch => 'Lot de la peinture';

  @override
  String get floorCovering => 'Revêtement de sol';

  @override
  String get wallCovering => 'Revêtement de mur';

  @override
  String get memoryNotes => 'Notes de mémoire';

  @override
  String get items => 'Équipements';

  @override
  String get addItem => 'Ajouter un équipement';

  @override
  String get itemsEmpty => 'Pas encore d’équipement dans cette pièce.';

  @override
  String get newItem => 'Nouvel équipement';

  @override
  String get item => 'Équipement';

  @override
  String get editItem => 'Modifier l’équipement';

  @override
  String get deleteItem => 'Supprimer l’équipement';

  @override
  String get deleteItemBody =>
      'L’équipement et ses photos sont supprimés de ce téléphone. Ses tâches restent, sans équipement.';

  @override
  String get itemBrand => 'Marque';

  @override
  String get itemModel => 'Modèle';

  @override
  String get itemBrandModel => 'Marque, modèle';

  @override
  String get itemSerial => 'Numéro de série';

  @override
  String get itemInstalledOn => 'Posé le';

  @override
  String get itemWarrantyEndsOn => 'Fin de garantie';

  @override
  String get itemWarranty => 'Garantie';

  @override
  String warrantyEnded(String date) {
    return 'terminée le $date';
  }

  @override
  String warrantyUntil(String date) {
    return 'jusqu\'au $date';
  }

  @override
  String get maintenanceContract => 'Contrat d\'entretien';

  @override
  String get contractProvider => 'Intervenant';

  @override
  String get contractNone => 'Aucun';

  @override
  String get contractNumber => 'Numéro';

  @override
  String get contractLink => 'Lien';

  @override
  String get links => 'Liens';

  @override
  String get linkLabel => 'Étiquette';

  @override
  String get linkAddress => 'Adresse';

  @override
  String get addLink => 'Ajouter un lien';

  @override
  String get removeLink => 'Retirer le lien';

  @override
  String get photos => 'Photos';

  @override
  String get addPhoto => 'Ajouter une photo';

  @override
  String get photoTake => 'Prendre une photo';

  @override
  String get photoPick => 'Choisir dans la galerie';

  @override
  String get photosEmpty => 'Pas encore de photo.';

  @override
  String photoLabel(String category) {
    return 'Photo, $category';
  }

  @override
  String get photoCategoryField => 'Catégorie';

  @override
  String get photoCaption => 'Légende';

  @override
  String get photoDelete => 'Supprimer la photo';

  @override
  String get photoDeleted => 'Photo supprimée.';

  @override
  String get photoNotHere => 'Photo absente de ce téléphone';

  @override
  String get photoDenied =>
      'HouseCairn n’a pas accès à l’appareil photo ni aux photos. Autorisez-le dans les réglages.';

  @override
  String get photoNoCamera =>
      'Ce téléphone n\'a pas d\'appareil photo utilisable. Vous pouvez choisir une photo dans la galerie.';

  @override
  String get contractors => 'Intervenants';

  @override
  String get contractorsEmpty => 'Pas encore d’intervenant.';

  @override
  String get addContractor => 'Ajouter un intervenant';

  @override
  String get newContractor => 'Nouvel intervenant';

  @override
  String get contractor => 'Intervenant';

  @override
  String get contractorTrade => 'Métier';

  @override
  String get contractorTradeOther => 'Quel métier';

  @override
  String get contractorPhone => 'Téléphone';

  @override
  String get contractorEmail => 'Adresse e-mail';

  @override
  String get contractorAddress => 'Adresse';

  @override
  String get contractorNote => 'Note';

  @override
  String get contractorCall => 'Appeler';

  @override
  String get contractorWrite => 'Envoyer un e-mail';

  @override
  String get contractorNoTasks => 'Aucune tâche n\'est liée à cet intervenant.';

  @override
  String get contractorCannotOpen =>
      'Rien sur ce téléphone ne peut ouvrir cela.';

  @override
  String get deleteContractor => 'Supprimer l\'intervenant';

  @override
  String get deleteContractorBody =>
      'L’intervenant est supprimé de ce téléphone. Ses tâches et équipements restent, sans intervenant.';

  @override
  String get addFromTemplate => 'Ajouter des tâches courantes';

  @override
  String get templatesIntro =>
      'Cochez les tâches à ajouter. Vous pourrez les modifier.';

  @override
  String get templatesRoom => 'Pièce (facultatif)';

  @override
  String get templatesNoRoom => 'Aucune pièce';

  @override
  String get templatesDue => 'Première échéance (facultatif)';

  @override
  String get templatesAdd => 'Ajouter les tâches';

  @override
  String get templatesNoneTicked => 'Cochez au moins une tâche.';

  @override
  String templatesAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tâches ajoutées.',
      one: '1 tâche ajoutée.',
    );
    return '$_temp0';
  }

  @override
  String templateRegion(String region) {
    return 'règle de $region';
  }

  @override
  String templateEveryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'tous les $count jours',
      one: 'tous les jours',
    );
    return '$_temp0';
  }

  @override
  String templateEveryWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'toutes les $count semaines',
      one: 'toutes les semaines',
    );
    return '$_temp0';
  }

  @override
  String templateEveryMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'tous les $count mois',
      one: 'tous les mois',
    );
    return '$_temp0';
  }

  @override
  String templateEveryYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'tous les $count ans',
      one: 'tous les ans',
    );
    return '$_temp0';
  }

  @override
  String get templateSourceLink => 'source';

  @override
  String templateMaterial(String list) {
    return 'Il faut : $list.';
  }

  @override
  String templateSource(String title, String url) {
    return 'Fréquence d’après : $title, $url';
  }

  @override
  String get reminders => 'Rappels';

  @override
  String get remindersExplain =>
      'À 8 h la veille de l’échéance, jusqu’à ce que ce soit fait.';

  @override
  String get remindersDenied =>
      'Les notifications ne sont pas autorisées. Vous pouvez les autoriser dans les réglages du téléphone.';

  @override
  String reminderTitleHome(String home, String task) {
    return '$home : $task';
  }

  @override
  String reminderSummaryTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count autres tâches à faire',
      one: '1 autre tâche à faire',
    );
    return '$_temp0';
  }

  @override
  String reminderSummaryLineHome(String home, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tâches',
      one: '1 tâche',
    );
    return '$home : $_temp0';
  }

  @override
  String reminderSummaryLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tâches',
      one: '1 tâche',
    );
    return '$_temp0';
  }

  @override
  String get remindersChannel => 'Rappels';

  @override
  String get errPhoneInvalid => 'Chiffres, espaces et + ( ) - . / seulement.';

  @override
  String get errEmailInvalid => 'Saisissez une adresse e-mail valide.';

  @override
  String get errUrlInvalid =>
      'Saisissez une adresse web qui commence par http:// ou https://.';

  @override
  String get errTooManyLinks => '10 liens au plus : retirez-en un d’abord.';

  @override
  String get errTradeOther => 'Dites de quel métier il s\'agit.';

  @override
  String get errChoiceInvalid => 'Choisissez une valeur dans la liste.';

  @override
  String get errNotInHome =>
      'Cela appartient à un autre logement : choisissez-en un de ce logement.';

  @override
  String get errTooManyPhotos =>
      '30 photos au plus ici : supprimez-en une d’abord.';

  @override
  String get errPhotoUnreadable =>
      'Ce fichier n’est pas une photo lisible. Choisissez une photo JPEG, PNG ou WebP.';

  @override
  String get errPhotoTooLarge =>
      'Cette photo dépasse 20 Mo : choisissez-en une plus petite.';

  @override
  String get errQuantityInvalid =>
      'Donnez un nombre, avec deux décimales au plus.';

  @override
  String get errQuantityNotPositive =>
      'La quantité doit être supérieure à zéro.';

  @override
  String errStockShort(String available) {
    return 'Seulement $available en stock : baissez la quantité.';
  }

  @override
  String get errUnitOther => 'Dites de quelle unité il s\'agit.';

  @override
  String get errMaterialListed => 'Cet article figure déjà sur la tâche.';

  @override
  String get errTooManyMaterials => 'Une tâche liste 50 articles au plus.';

  @override
  String get stock => 'Stock';

  @override
  String get stockSearch => 'Rechercher par nom, référence ou fournisseur';

  @override
  String get stockTabAll => 'Tous';

  @override
  String get stockEmpty => 'Pas encore d’article.';

  @override
  String get stockNoMatch => 'Aucun article ne correspond.';

  @override
  String get addArticle => 'Ajouter un article';

  @override
  String get addArticleButton => 'Ajouter l\'article';

  @override
  String get editArticle => 'Modifier l\'article';

  @override
  String get deleteArticle => 'Supprimer l\'article';

  @override
  String get deleteArticleBody =>
      'L’article, ses fournisseurs et ses mouvements sont supprimés.';

  @override
  String get articleLowStock => 'À racheter';

  @override
  String get articleThreshold => 'Seuil';

  @override
  String get articleThresholdHelp =>
      'Le stock est signalé quand il descend à cette quantité ou en dessous.';

  @override
  String get articleUnitPrice => 'Prix unitaire';

  @override
  String articleUnitPriceHelp(String currency) {
    return 'En $currency. Sert à estimer le coût des tâches.';
  }

  @override
  String get articleReference => 'Référence fabricant';

  @override
  String get articleDimensions => 'Dimensions';

  @override
  String get articleStorage => 'Emplacement de rangement';

  @override
  String get articleStorageHelp => 'Par exemple : garage, deuxième étagère.';

  @override
  String get articleUnit => 'Unité';

  @override
  String get articleUnitOther => 'Quelle unité';

  @override
  String get articleUnitOtherHelp =>
      'Seulement avec l\'unité Autre. Exemple : sac.';

  @override
  String get articleCompatible => 'Équipements compatibles';

  @override
  String get articleCompatibleHelp =>
      'L’équipement concerné, ex. la chaudière.';

  @override
  String get articleNoCompatible => 'Aucun équipement compatible choisi.';

  @override
  String get articleTasks => 'Demandé par des tâches';

  @override
  String get unitNone => 'Aucune';

  @override
  String get unitPieceChoice => 'Unité';

  @override
  String get unitLitreChoice => 'Litre';

  @override
  String get unitMetreChoice => 'Mètre';

  @override
  String get unitKilogramChoice => 'Kilogramme';

  @override
  String get unitRollChoice => 'Rouleau';

  @override
  String get unitBoxChoice => 'Boîte';

  @override
  String get unitOtherChoice => 'Autre';

  @override
  String unitPiece(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'unités',
      one: 'unité',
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
      other: 'mètres',
      one: 'mètre',
    );
    return '$_temp0';
  }

  @override
  String unitKilogram(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'kilogrammes',
      one: 'kilogramme',
    );
    return '$_temp0';
  }

  @override
  String unitRoll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'rouleaux',
      one: 'rouleau',
    );
    return '$_temp0';
  }

  @override
  String unitBox(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'boîtes',
      one: 'boîte',
    );
    return '$_temp0';
  }

  @override
  String get recordMovement => 'Enregistrer un mouvement';

  @override
  String get movementQuantity => 'Quantité';

  @override
  String get movementDate => 'Date';

  @override
  String get movementNote => 'Note';

  @override
  String get movementEntryAction => 'Ajouter au stock';

  @override
  String get movementExitAction => 'Sortir du stock';

  @override
  String get movementInventoryAction => 'Fixer le compte';

  @override
  String get movementHelp =>
      'Fixer le compte : le stock devient ce que vous avez compté.';

  @override
  String get movementRecorded => 'Mouvement enregistré.';

  @override
  String get movements => 'Mouvements';

  @override
  String get movementsEmpty => 'Pas encore de mouvement.';

  @override
  String get movementEntry => 'Entrée';

  @override
  String get movementExit => 'Sortie';

  @override
  String get movementInventory => 'Inventaire';

  @override
  String movementCounted(String count) {
    return 'compté : $count';
  }

  @override
  String get suppliers => 'Fournisseurs';

  @override
  String get suppliersEmpty => 'Pas encore de fournisseur.';

  @override
  String get addSupplier => 'Ajouter un fournisseur';

  @override
  String get addSupplierButton => 'Ajouter le fournisseur';

  @override
  String get editSupplier => 'Modifier le fournisseur';

  @override
  String editSupplierOf(String name) {
    return 'Modifier le fournisseur $name';
  }

  @override
  String get deleteSupplier => 'Supprimer le fournisseur';

  @override
  String get deleteSupplierBody => 'Le fournisseur disparaît de l\'article.';

  @override
  String get supplierReference => 'Référence fournisseur';

  @override
  String get supplierLastPrice => 'Dernier prix payé';

  @override
  String get supplierUrl => 'Lien d\'achat';

  @override
  String supplierHelp(String currency) {
    return 'Prix en $currency.';
  }

  @override
  String get materials => 'Il faut';

  @override
  String get materialsEmpty => 'Aucun article demandé.';

  @override
  String get materialsHelp =>
      'Pris dans le stock une fois fait, remis si annulé.';

  @override
  String materialNeeds(String needed, String stocked) {
    return 'demande $needed · $stocked en stock';
  }

  @override
  String get materialShort => 'Stock insuffisant';

  @override
  String get materialArticle => 'Article';

  @override
  String get addMaterial => 'Ajouter l\'article';

  @override
  String removeMaterial(String name) {
    return 'Retirer $name';
  }

  @override
  String get materialsNoArticle =>
      'Ce logement n’a encore aucun article : ajoutez-en un dans Pièces, Stock.';

  @override
  String stockShortAfterDone(String list) {
    return 'Stock insuffisant : $list à zéro.';
  }

  @override
  String get remove => 'Retirer';

  @override
  String get waysTitle => 'Comment voulez-vous utiliser HouseCairn ?';

  @override
  String get waysContinue => 'Continuer';

  @override
  String get waysGroup => 'Synchronisation';

  @override
  String get wayAloneTitle => 'Sur ce téléphone seulement';

  @override
  String get wayAloneText => 'Tout reste sur ce téléphone.';

  @override
  String get wayAloneInfo =>
      'Rien ne quitte le téléphone, sauf le code-barres d’un produit si vous autorisez la recherche. Vous pourrez partager plus tard.';

  @override
  String get wayFamilyTitle => 'Synchronisation du foyer';

  @override
  String get wayFamilyText =>
      'Partagez avec les téléphones du foyer. Chiffré de bout en bout, sur abonnement.';

  @override
  String get wayFamilyInfo =>
      'Tout est chiffré sur vos téléphones avant d’en sortir. Le relais qui le fait passer d’un téléphone à l’autre ne peut pas le lire.';

  @override
  String get wayServerTitle => 'Mon serveur HouseCairn';

  @override
  String get wayServerText => 'Reliez votre propre serveur HouseCairn.';

  @override
  String get wayServerInfo =>
      'Votre serveur garde vos logements et peut les lire, comme ses pages web. À la connexion, vous choisissez d\'y envoyer les logements du téléphone ou de garder ceux du serveur.';

  @override
  String get wayInUse => 'Utilisé';

  @override
  String get errMoneyInvalid => 'Indiquez un montant, par exemple 1250,50.';

  @override
  String get errDecimalMark =>
      'Saisissez un nombre avec une virgule décimale, par exemple 12,5.';

  @override
  String get errQuoteNeedsLine =>
      'Choisissez le poste sur lequel le devis est engagé.';

  @override
  String get errNotInProject =>
      'Ce poste est dans un autre projet : choisissez-en un de ce projet.';

  @override
  String get errValidityBeforeDate =>
      'La validité ne peut pas finir avant la date du devis.';

  @override
  String get errTooManyFiles => '5 fichiers au plus pour un devis.';

  @override
  String get errFileType => 'Choisissez un PDF ou une photo.';

  @override
  String get errTaskInProject => 'Cette tâche est déjà dans un projet.';

  @override
  String get errOnePlace => 'Choisissez un seul lieu.';

  @override
  String get errReportNotOpen =>
      'Seul un problème ouvert peut devenir une tâche.';

  @override
  String get errReportNotClosed => 'Seul un problème classé peut être rouvert.';

  @override
  String get projectInProgress => 'En cours';

  @override
  String get projectPlanned => 'Prévu';

  @override
  String get projectFinished => 'Terminé';

  @override
  String get projectAbandoned => 'Abandonné';

  @override
  String get projectIdea => 'Idée';

  @override
  String get projectsInProgress => 'En cours';

  @override
  String get projectsIdeas => 'Idées';

  @override
  String get projectsFinished => 'Terminés';

  @override
  String get natureMaterial => 'Fournitures';

  @override
  String get natureLabour => 'Main-d\'œuvre';

  @override
  String get natureRental => 'Location';

  @override
  String get natureOther => 'Autre';

  @override
  String get quoteRequested => 'Demandé';

  @override
  String get quoteReceived => 'Reçu';

  @override
  String get quoteAccepted => 'Accepté';

  @override
  String get quoteRejected => 'Refusé';

  @override
  String overBudgetBy(String amount) {
    return 'Budget dépassé de $amount';
  }

  @override
  String amountLeft(String amount) {
    return '$amount restants';
  }

  @override
  String get onBudget => 'Budget respecté';

  @override
  String get amountPlanned => 'Prévu';

  @override
  String get amountCommitted => 'Engagé';

  @override
  String get amountPaid => 'Payé';

  @override
  String get amountGap => 'Reste';

  @override
  String get amountUsed => 'Engagé';

  @override
  String percentUsed(int percent) {
    return '$percent % engagé';
  }

  @override
  String percentPaid(int percent) {
    return '$percent % payé';
  }

  @override
  String get stillToPay => 'Reste à payer';

  @override
  String get budgetYear => 'Année';

  @override
  String envelopeOfYear(int year) {
    return 'Budget de l’année $year';
  }

  @override
  String get envelopeNone => 'Aucun budget fixé pour cette année.';

  @override
  String get envelope => 'Budget de l’année';

  @override
  String get envelopePlannedActive => 'Prévu pour les projets en cours';

  @override
  String get envelopePaidSoFar => 'Payé jusqu\'ici';

  @override
  String get envelopeLeft => 'Reste sur l’année';

  @override
  String overTheEnvelope(String amount) {
    return '$amount (au-delà du budget de l’année)';
  }

  @override
  String get envelopeSet => 'Fixer le budget de l’année';

  @override
  String get projectsEmpty => 'Pas encore de projet.';

  @override
  String get projectsNoneInTab => 'Aucun projet dans cet onglet.';

  @override
  String plannedAmount(String amount) {
    return 'Prévu : $amount';
  }

  @override
  String get noBudgetYet => 'Pas encore de budget';

  @override
  String get tasksDoneInProject => 'Tâches faites dans ce projet';

  @override
  String get seeTheCosts => 'Voir les coûts';

  @override
  String get highPriority => 'Priorité haute';

  @override
  String get lowPriority => 'Priorité basse';

  @override
  String get addProject => 'Ajouter un projet';

  @override
  String get projectGoal => 'Objectif';

  @override
  String get roomsConcerned => 'Pièces concernées';

  @override
  String get editProject => 'Modifier le projet';

  @override
  String get deleteProject => 'Supprimer le projet';

  @override
  String get deleteProjectBody =>
      'Le projet, ses postes, devis, liens et fichiers sont supprimés. Ses tâches restent.';

  @override
  String get budgetHeading => 'Budget';

  @override
  String get linesEmpty => 'Pas encore de poste.';

  @override
  String get total => 'Total';

  @override
  String get committedInfo =>
      'Engagé : la somme des devis acceptés. Reste : le prévu moins le plus élevé de l’engagé et du payé.';

  @override
  String get addLine => 'Ajouter un poste';

  @override
  String get editLine => 'Modifier le poste';

  @override
  String get deleteLine => 'Supprimer le poste';

  @override
  String get deleteLineBody => 'Ses devis acceptés repassent à Reçu.';

  @override
  String get lineLabel => 'Libellé';

  @override
  String get nature => 'Nature';

  @override
  String get linePaidHelp =>
      'Ce qui a été payé jusqu\'ici. Le montant engagé vient des devis acceptés.';

  @override
  String amountsAreIn(String currency) {
    return 'Les montants sont en $currency.';
  }

  @override
  String amountIsIn(String currency) {
    return 'Le montant est en $currency.';
  }

  @override
  String get quotes => 'Devis';

  @override
  String get quotesEmpty => 'Pas encore de devis.';

  @override
  String get noContractor => 'Aucun intervenant';

  @override
  String committedOn(String line) {
    return 'Engagé sur $line';
  }

  @override
  String get committedOnLabel => 'Engagé sur';

  @override
  String get committedOnHelp =>
      'Le poste sur lequel un devis accepté est engagé.';

  @override
  String filesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fichiers',
      one: '1 fichier',
    );
    return '$_temp0';
  }

  @override
  String get addLineToAccept =>
      'Ajoutez un poste pour accepter un devis : son montant y est engagé.';

  @override
  String get addQuote => 'Ajouter un devis';

  @override
  String get editQuote => 'Modifier le devis';

  @override
  String get deleteQuote => 'Supprimer le devis';

  @override
  String get deleteQuoteBody => 'Le devis et ses fichiers sont supprimés.';

  @override
  String get amount => 'Montant';

  @override
  String get quoteDate => 'Date';

  @override
  String get validUntil => 'Valable jusqu\'au';

  @override
  String get note => 'Note';

  @override
  String get quoteFiles => 'Fichiers du devis';

  @override
  String get quoteFilesEmpty =>
      'Pas encore de fichier : joignez le PDF du devis.';

  @override
  String get attachQuoteFile => 'Joindre un PDF ou une photo';

  @override
  String get quoteFile => 'Fichier d\'un devis';

  @override
  String get photo => 'Photo';

  @override
  String get projectFiles => 'Fichiers';

  @override
  String get tasksHeading => 'Tâches';

  @override
  String get projectTasksEmpty => 'Pas encore de tâche dans ce projet.';

  @override
  String get taskDoneLabel => 'Fait';

  @override
  String get addProjectTask => 'Ajouter une tâche au projet';

  @override
  String get attachTask => 'Mettre une tâche existante dans le projet';

  @override
  String get inspiration => 'Inspiration';

  @override
  String get linksEmpty => 'Pas encore de lien.';

  @override
  String get addLinkButton => 'Ajouter le lien';

  @override
  String get linkPageAddress => 'Adresse de la page';

  @override
  String get linkTitle => 'Titre';

  @override
  String deleteLinkOf(String title) {
    return 'Supprimer $title';
  }

  @override
  String get status => 'Statut';

  @override
  String get priority => 'Priorité';

  @override
  String get priorityHigh => 'Haute';

  @override
  String get priorityNormal => 'Normale';

  @override
  String get priorityLow => 'Basse';

  @override
  String get annualEnvelope => 'Budget de l’année';

  @override
  String get envelopeHelp =>
      'Ce que vous prévoyez de dépenser en travaux cette année.';

  @override
  String get budgetSummary => 'Synthèse';

  @override
  String get budgetRooms => 'Pièces';

  @override
  String get budgetProjects => 'Projets';

  @override
  String get budgetUpkeep => 'Entretien';

  @override
  String get budgetByRoom => 'Budget par pièce';

  @override
  String get budgetByProject => 'Budget par projet';

  @override
  String get budgetOfUpkeep => 'Budget de l\'entretien';

  @override
  String envelopeYear(int year) {
    return 'Budget $year';
  }

  @override
  String get envelopeNoneSummary => 'Pas de budget cette année.';

  @override
  String envelopeInYear(int year, String upkeep, String projects, String paid) {
    return 'En $year : $upkeep d’entretien prévu, $projects engagés ou payés sur les projets, $paid payés.';
  }

  @override
  String get spent => 'Payé ou engagé';

  @override
  String get left => 'Reste';

  @override
  String overBy(String amount) {
    return 'Dépassement de $amount';
  }

  @override
  String get spentAgainst => 'Par rapport au budget de l’année ou au prévu';

  @override
  String percentSpent(int percent) {
    return '$percent % payé ou engagé';
  }

  @override
  String percentSpentOver(int percent) {
    return '$percent % : budget dépassé';
  }

  @override
  String get detailsOfYear => 'Détail de l\'année';

  @override
  String get plannedAll => 'Prévu, projets et entretien';

  @override
  String get leftToPlan => 'Reste à prévoir';

  @override
  String plansExceed(String amount) {
    return '$amount (le prévu dépasse le budget de l’année)';
  }

  @override
  String plannedPaid(String planned, String paid) {
    return 'prévu $planned, payé $paid';
  }

  @override
  String get spentInfo =>
      'Payé ou engagé : le plus élevé des deux, poste par poste.';

  @override
  String byNature(int year) {
    return 'Par nature, $year';
  }

  @override
  String get natureInfo =>
      'Le coût d’une tâche faite se répartit entre Fournitures et Main-d’œuvre comme son estimation. Sans estimation, il compte dans Autre.';

  @override
  String get byYear => 'Par année';

  @override
  String get last12Months => '12 derniers mois';

  @override
  String rollingExplained(String since, String until) {
    return 'Entretien fait du $since au $until.';
  }

  @override
  String get rollingInfo =>
      'Les paiements des projets n’ont pas de date : ils ne sont pas dans ce chiffre.';

  @override
  String get howCounted => 'Comment c’est compté';

  @override
  String get whereItStands => 'Où en est le budget';

  @override
  String missingCosts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tâches faites sans coût : estimations utilisées.',
      one: '1 tâche faite sans coût : estimation utilisée.',
    );
    return '$_temp0';
  }

  @override
  String get roomsBudgetEmpty =>
      'Donnez une estimation à une tâche pour commencer.';

  @override
  String get noRoom => 'Aucune pièce';

  @override
  String roomsInfo(int year) {
    return 'Projets comptés en $year, répartis également entre leurs pièces, et entretien de $year.';
  }

  @override
  String upkeepInfo(int year) {
    return 'Les tâches hors projet, pour $year : les fois faites, celle en cours et celles à venir d’ici la fin de l’année. Une tâche ouverte sans date compte cette année. La jauge montre la part du prévu déjà payée.';
  }

  @override
  String get projectsEmptyShort => 'Pas encore de projet.';

  @override
  String countedIn(int year) {
    return 'Compté en $year';
  }

  @override
  String plannedByTasks(String amount) {
    return 'Prévu par ses tâches : $amount';
  }

  @override
  String get projectsInfo =>
      'Chaque projet compte l’année où il commence. Le prévu : ses postes, plus ce que ses tâches prévoient au-delà. Un projet abandonné ne prévoit plus rien ; ce qui a été payé reste payé.';

  @override
  String get upkeepEmpty => 'Donnez une estimation à une tâche pour commencer.';

  @override
  String get estimateEachTime => 'Estimation à chaque fois';

  @override
  String get materialsFromStock => 'fournitures du stock';

  @override
  String get costAYear => 'Coût par an';

  @override
  String get paidInAll => 'Payé au total';

  @override
  String unpricedMaterials(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count articles sans prix.',
      one: '1 article sans prix.',
    );
    return '$_temp0';
  }

  @override
  String unlistedTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tâches sans estimation ne sont pas affichées.',
      one: '1 tâche sans estimation n’est pas affichée.',
    );
    return '$_temp0';
  }

  @override
  String get costAYearInfo =>
      'Il suit la répétition : une tâche tous les 3 ans coûte un tiers de son estimation par an. Une tâche qui ne se répète pas n’en a pas.';

  @override
  String get reportOpen => 'Ouvert';

  @override
  String get reportMadeTask => 'Transformé en tâche';

  @override
  String get reportResolved => 'Résolu';

  @override
  String get reportNoAction => 'Classé sans suite';

  @override
  String problemsReported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count problèmes signalés',
      one: '1 problème signalé',
    );
    return '$_temp0';
  }

  @override
  String get seeReports => 'Voir les problèmes';

  @override
  String get reportProblem => 'Signaler un problème';

  @override
  String get reports => 'Problèmes signalés';

  @override
  String get reportsOpen => 'Ouverts';

  @override
  String get reportsClosed => 'Classés';

  @override
  String get reportsAll => 'Tous';

  @override
  String get reportsEmpty => 'Rien à traiter.';

  @override
  String get reportWhere => 'Où ?';

  @override
  String get reportWhereFact => 'Où';

  @override
  String get reportedOn => 'Signalé le';

  @override
  String get closedOn => 'Classé le';

  @override
  String get reportTask => 'Tâche';

  @override
  String get reportPhoto => 'Photo du problème';

  @override
  String get taskReportedProblem => 'Problème signalé';

  @override
  String taskReportedOn(String day) {
    return 'Signalé le $day';
  }

  @override
  String reportPhotoOf(String title) {
    return 'Photo du problème : $title';
  }

  @override
  String get reportPhotoPill => 'Photo';

  @override
  String get makeItATask => 'En faire une tâche';

  @override
  String get markResolved => 'Marquer comme résolu';

  @override
  String get closeWithoutAction => 'Classer sans suite';

  @override
  String get reopen => 'Rouvrir';

  @override
  String get sendReport => 'Signaler le problème';

  @override
  String get whatIsWrong => 'Qu\'est-ce qui ne va pas ?';

  @override
  String get errSayWhatIsWrong => 'Dites ce qui ne va pas.';

  @override
  String get photoChosen => 'Photo ajoutée : en choisir une autre';

  @override
  String get materialBudget => 'Budget fournitures';

  @override
  String get labourBudget => 'Budget main-d’œuvre';

  @override
  String taskBudgetHelp(String currency) {
    return 'Coût à chaque fois, en $currency.';
  }

  @override
  String get realCostTitle => 'Coût réel';

  @override
  String realCost(String amount) {
    return 'Coût réel : $amount';
  }

  @override
  String get costNotTyped => 'Aucun coût saisi : touchez pour l\'indiquer';

  @override
  String stockUsed(String amount) {
    return 'Stock utilisé : $amount';
  }

  @override
  String stockUnpriced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count articles sans prix.',
      one: '$count article sans prix.',
    );
    return '$_temp0';
  }

  @override
  String labourPlanned(String amount) {
    return 'Main-d\'œuvre prévue : $amount';
  }

  @override
  String materialsPlanned(String amount) {
    return 'Fournitures prévues : $amount';
  }

  @override
  String get otherCostsTitle => 'Autres coûts';

  @override
  String get otherCostsHelpPlanned =>
      'Laissez vide pour reprendre le prévu. Le stock est déjà compté.';

  @override
  String get otherCostsHelp => 'Le stock est déjà compté.';

  @override
  String get costHelpPlanned => 'Laissez vide pour reprendre le prévu.';

  @override
  String get realCostEstimated =>
      'Estimation jusqu’à la prochaine synchronisation.';

  @override
  String get paintArticle => 'Peinture restante en stock';

  @override
  String get paintArticleNone => 'Aucune';

  @override
  String get tasksTabAll => 'Toutes';

  @override
  String get tasksTitle => 'Tâches';

  @override
  String get tasksToDo => 'À faire';

  @override
  String get tasksDoneFilter => 'Faites';

  @override
  String get tasksAllRooms => 'Toutes les pièces';

  @override
  String get tasksNone => 'Rien à faire. Ajoutez une tâche pour commencer.';

  @override
  String tasksHidden(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tâches masquées jusqu’à l’approche de leur date.',
      one: '$count tâche masquée jusqu’à l’approche de sa date.',
    );
    return '$_temp0';
  }

  @override
  String get tasksShowHidden => 'Les afficher';

  @override
  String get pagePrevious => 'Précédent';

  @override
  String get pageNext => 'Suivant';

  @override
  String pageOf(int number, int total) {
    return 'Page $number sur $total';
  }

  @override
  String filtersCount(int count) {
    return 'Filtres ($count)';
  }

  @override
  String get filtersClearAll => 'Effacer les filtres';

  @override
  String get searchClear => 'Effacer la recherche';

  @override
  String get tasksSearchLabel => 'Rechercher par tâche, pièce ou équipement';

  @override
  String get historyFilters => 'Filtres';

  @override
  String get historySearch => 'Rechercher';

  @override
  String get historyAllItems => 'Tous les équipements';

  @override
  String get historyEveryone => 'Tout le monde';

  @override
  String get historyOutcome => 'Résultat';

  @override
  String get historyDoneOrSkipped => 'Faites ou passées';

  @override
  String get historyOutcomeDone => 'Faites';

  @override
  String get historyOutcomeSkipped => 'Passées';

  @override
  String get historyFrom => 'Du';

  @override
  String get historyTo => 'Au';

  @override
  String get historyClear => 'Effacer';

  @override
  String get historyNothingMatches => 'Rien ne correspond.';

  @override
  String get historyNothingDone => 'Rien de fait pour l\'instant.';

  @override
  String historyEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entrées',
      one: '$count entrée',
    );
    return '$_temp0';
  }

  @override
  String historyCost(String total, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entrées',
      one: '$count entrée',
    );
    return 'coût réel : $total, saisi sur $_temp0';
  }

  @override
  String get seasonSection => 'De saison';

  @override
  String get taskDelete => 'Supprimer la tâche';

  @override
  String taskDeleteTitle(String name) {
    return 'Supprimer $name ?';
  }

  @override
  String get taskDeleteBody =>
      'La tâche, son historique et ses fichiers sont supprimés.';

  @override
  String get taskDuration => 'Durée estimée';

  @override
  String get taskDurationUnit => 'Unité de la durée';

  @override
  String get unitMinutes => 'minutes';

  @override
  String get unitHours => 'heures';

  @override
  String get taskHideDays => 'L’afficher ce nombre de jours avant';

  @override
  String get taskHideDaysHelp => '0 affiche la tâche dès qu\'elle existe.';

  @override
  String get errHideDays => 'Indiquez un nombre de jours de 0 à 365.';

  @override
  String get errDuration => 'Indiquez une durée de 1 minute à 1 an.';

  @override
  String get taskProcedure => 'Comment faire';

  @override
  String get taskAddRoom => 'Ajouter une pièce…';

  @override
  String get taskNewRoom => 'Nouvelle pièce';

  @override
  String get taskNewRoomName => 'Nom de la nouvelle pièce';

  @override
  String get taskNewRoomKind => 'Type de pièce';

  @override
  String get taskAddItem => 'Ajouter un équipement…';

  @override
  String get taskNewItem => 'Nouvel équipement';

  @override
  String get taskNewItemName => 'Nom du nouvel équipement';

  @override
  String get taskAddContractor => 'Ajouter un intervenant…';

  @override
  String get taskNewContractor => 'Nouvel intervenant';

  @override
  String get taskNewContractorName => 'Nom du nouvel intervenant';

  @override
  String get errNewContractorName => 'Indiquez le nom du nouvel intervenant.';

  @override
  String errNewContractorTaken(String name) {
    return '$name est déjà un intervenant de ce logement : choisissez-le dans la liste.';
  }

  @override
  String get taskPostponedPill => 'Reportée';

  @override
  String get taskHighPriority => 'Priorité haute';

  @override
  String get taskLowPriority => 'Priorité basse';

  @override
  String get taskWhen => 'Quand';

  @override
  String get taskPhotosOfItem => 'Photos de l’équipement';

  @override
  String get taskPhotosOfRoom => 'Photos de la pièce';

  @override
  String get taskAllPhotosOfItem => 'Toutes les photos de l’équipement';

  @override
  String get taskAllPhotosOfRoom => 'Toutes les photos de la pièce';

  @override
  String get occurrenceTitle => 'Fait';

  @override
  String get occurrenceDoneOn => 'Fait le';

  @override
  String get occurrenceDetails => 'Détails';

  @override
  String get taskEditTask => 'Modifier la tâche';

  @override
  String get taskAddTitle => 'Ajouter une tâche';

  @override
  String get taskDueOn => 'Échéance';

  @override
  String get taskPostponedFrom => 'Reportée depuis le';

  @override
  String get taskHiddenUntil => 'Masquée jusqu\'à';

  @override
  String taskHiddenDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n jours avant la date',
      one: '$n jour avant la date',
    );
    return '$_temp0';
  }

  @override
  String get taskThen => 'Ensuite';

  @override
  String get taskDetails => 'Détails';

  @override
  String get taskCost => 'Coût';

  @override
  String get taskCostPlanned => 'Prévu';

  @override
  String get taskCostReal => 'Réel';

  @override
  String get taskMaterialsFromStock => 'Fournitures, du stock';

  @override
  String get taskMaterialsFromStockHelp =>
      'Fournitures = quantité × prix unitaire des articles de la tâche.';

  @override
  String taskMaterialFromStockField(String amount) {
    return '$amount à chaque fois, calculé à partir des articles de la tâche.';
  }

  @override
  String get taskPaidSoFar => 'Payé jusqu\'ici';

  @override
  String get taskWho => 'Qui';

  @override
  String get taskTimeAndBudget => 'Durée et budget';

  @override
  String repeatEveryDay(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Tous les $n jours',
      one: 'Tous les jours',
    );
    return '$_temp0';
  }

  @override
  String repeatEveryWeek(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Toutes les $n semaines',
      one: 'Toutes les semaines',
    );
    return '$_temp0';
  }

  @override
  String repeatEveryMonth(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Tous les $n mois',
      one: 'Tous les mois',
    );
    return '$_temp0';
  }

  @override
  String repeatEveryYear(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Tous les $n ans',
      one: 'Tous les ans',
    );
    return '$_temp0';
  }

  @override
  String repeatDaysAfter(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n jours après la dernière fois',
      one: 'Un jour après la dernière fois',
    );
    return '$_temp0';
  }

  @override
  String repeatWeeksAfter(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n semaines après la dernière fois',
      one: 'Une semaine après la dernière fois',
    );
    return '$_temp0';
  }

  @override
  String repeatMonthsAfter(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n mois après la dernière fois',
      one: 'Un mois après la dernière fois',
    );
    return '$_temp0';
  }

  @override
  String repeatYearsAfter(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ans après la dernière fois',
      one: 'Un an après la dernière fois',
    );
    return '$_temp0';
  }

  @override
  String repeatMonths(String start, String end) {
    return 'de $start à $end';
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
      other: '$n jours',
      one: '$n jour',
    );
    return '$_temp0';
  }

  @override
  String durationWeeks(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n semaines',
      one: '$n semaine',
    );
    return '$_temp0';
  }

  @override
  String durationMonths(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n mois',
      one: '$n mois',
    );
    return '$_temp0';
  }

  @override
  String durationYears(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ans',
      one: '$n an',
    );
    return '$_temp0';
  }

  @override
  String get taskAddSubmit => 'Ajouter la tâche';

  @override
  String get unitMillilitreChoice => 'Millilitre (mL)';

  @override
  String get unitMillilitre => 'mL';

  @override
  String get errWarrantyDuration => 'Une garantie dure de 1 à 99 mois ou ans.';

  @override
  String get equipmentTab => 'Équipements';

  @override
  String get itemsSearch =>
      'Rechercher par nom, marque, modèle ou numéro de série';

  @override
  String get itemsEveryRoom => 'Toutes les pièces';

  @override
  String itemsNext(String title) {
    return 'Prochaine : $title';
  }

  @override
  String get itemsNoTask => 'Aucune tâche à venir';

  @override
  String itemsWarrantyUntil(String date) {
    return 'garantie jusqu\'au $date';
  }

  @override
  String itemsWarrantyEnded(String date) {
    return 'garantie terminée le $date';
  }

  @override
  String get itemsAllEmpty => 'Pas encore d’équipement.';

  @override
  String get itemsEmptyShort => 'Pas encore d’équipement.';

  @override
  String get itemsNoMatch => 'Aucun équipement ne correspond.';

  @override
  String get itemManufacturerWarranty => 'Garantie constructeur';

  @override
  String get itemPurchasedOn => 'Acheté le';

  @override
  String get warrantyDuration => 'Garantie : durée';

  @override
  String get warrantyDurationUnit => 'Garantie : en';

  @override
  String get warrantyProvider => 'Garantie : donnée par';

  @override
  String get warrantyProviderName =>
      'Garantie : nom du fabricant ou du magasin';

  @override
  String get warrantyStartsOn => 'Garantie : début le';

  @override
  String get warrantyMonthsChoice => 'mois';

  @override
  String get warrantyYearsChoice => 'ans';

  @override
  String get warrantyByManufacturer => 'Le fabricant';

  @override
  String get warrantyByShop => 'Le magasin';

  @override
  String warrantyMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mois',
      one: '$count mois',
    );
    return '$_temp0';
  }

  @override
  String warrantyYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ans',
      one: '$count an',
    );
    return '$_temp0';
  }

  @override
  String warrantyFrom(String date) {
    return 'depuis le $date';
  }

  @override
  String get warrantyProviderNameHelp =>
      'Exemple : Acme, ou le magasin où vous l\'avez acheté.';

  @override
  String get warrantyStartsOnHelp =>
      'Laissez vide pour partir de la date d’achat.';

  @override
  String get warrantyEndsOnHelp => 'Calculée d’après le départ et la durée.';

  @override
  String get saved => 'Enregistré';

  @override
  String get serverAddressHelp =>
      'L’adresse de votre HouseCairn (web ou module Home Assistant). Connexion dans le navigateur.';

  @override
  String get serverAddressLabel => 'Adresse du serveur';

  @override
  String get serverAddressInvalid =>
      'Ce n\'est pas l\'adresse d\'un serveur. Saisissez-la sous la forme https://housecairn.example.com.';

  @override
  String get serverHttpNeedsLocalIp =>
      'Utilisez https://. http:// ne marche qu’avec une adresse IP locale.';

  @override
  String get serverHttpWarning =>
      'Non chiffré : tout le réseau peut le lire. Seulement sur votre propre réseau.';

  @override
  String get serverHttpContinue => 'Continuer sans chiffrement';

  @override
  String get serverSignIn => 'Se connecter';

  @override
  String get serverSigningIn =>
      'Connectez-vous sur la page de votre serveur dans le navigateur, puis revenez ici.';

  @override
  String get serverConfirmTitle => 'Se connecter à ce serveur';

  @override
  String get serverSeesEverything =>
      'Ce serveur, ses administrateurs et ses sauvegardes voient tout de ces logements. Continuez seulement si vous lui faites confiance.';

  @override
  String get serverHomesHeading => 'Logements partagés avec ce téléphone';

  @override
  String get serverNoHomes =>
      'Vous n’avez partagé aucun logement avec ce téléphone. Choisissez-en au moins un sur la page du serveur.';

  @override
  String get serverReadOnly => 'Consultation';

  @override
  String get viewOnlyBanner =>
      'Consultation : vous voyez ce logement sans pouvoir le modifier.';

  @override
  String get serverNotEncrypted => 'Non chiffré';

  @override
  String get serverConnect => 'Se connecter';

  @override
  String get serverCancel => 'Annuler';

  @override
  String serverTooOld(String version) {
    return 'Ce serveur est trop ancien pour l\'application. Mettez-le à jour vers HouseCairn $version ou plus récent.';
  }

  @override
  String get serverMobileAppOff =>
      'Ce serveur n’autorise pas l’application mobile. Demandez à son administrateur de l’activer.';

  @override
  String get serverSignInCancelled =>
      'Connexion annulée sur la page du serveur. Reconnectez-vous pour continuer.';

  @override
  String get serverSignInFailed => 'La connexion n\'a pas abouti. Réessayez.';

  @override
  String get serverInsecureRefused =>
      'Le serveur refuse cette connexion sans chiffrement. Utilisez son adresse en https://.';

  @override
  String get serverDisconnected =>
      'Ce téléphone a été déconnecté du serveur. Reconnectez-vous ; vos logements restent sur ce téléphone.';

  @override
  String get serverUpdateApp =>
      'Le serveur demande une version plus récente de l’application. Mettez-la à jour pour envoyer vos modifications.';

  @override
  String get serverCertificate =>
      'Le certificat de ce serveur n’est pas valide : l’application ne s’y connecte pas. Demandez à son administrateur de le corriger.';

  @override
  String get serverOtherHost =>
      'Le serveur renvoie vers une autre adresse. Saisissez plutôt celle-ci.';

  @override
  String get serverUnreachable =>
      'Le serveur est injoignable. Vérifiez l\'adresse et le réseau.';

  @override
  String get serverDeviceName => 'Application mobile HouseCairn';

  @override
  String get serverPhoneHomesHeading => 'Logements de ce téléphone';

  @override
  String get serverBothSides =>
      'Les deux ont des logements. Garder ceux du téléphone : ils rejoignent le serveur. Garder ceux du serveur : on retire ceux du téléphone.';

  @override
  String get serverSendHomes => 'Envoyer mes logements';

  @override
  String get serverKeepPhone => 'Garder ceux du téléphone';

  @override
  String get serverKeepServer => 'Garder ceux du serveur';

  @override
  String get serverExportFirst =>
      'Les logements de ce téléphone seront supprimés. Les exporter d’abord ?';

  @override
  String get serverExportNow => 'Exporter';

  @override
  String get serverExportSkip => 'Continuer';

  @override
  String get serverRemoveTitle => 'Supprimer les logements du téléphone';

  @override
  String serverRemoveText(String word, String homes) {
    return 'Tapez « $word » pour supprimer $homes de ce téléphone.';
  }

  @override
  String get serverRemoveWord => 'supprimer';

  @override
  String get serverRemoveLabel => 'Mot à taper';

  @override
  String get serverRemoveConfirm => 'Supprimer et connecter';

  @override
  String get serverCannotCreateHomes =>
      'Ce serveur n’autorise pas ce téléphone à ajouter des logements. Reconnectez-vous et autorisez-le.';

  @override
  String get serverHomesRefused =>
      'Le serveur n’a pas pris les logements du téléphone. Rien n’a changé.';

  @override
  String get errReadOnlyHome =>
      'Vous pouvez consulter ce logement, pas le modifier. Demandez à un gestionnaire.';

  @override
  String get errOwnersOnly =>
      'Seul un gestionnaire peut archiver ou réactiver ce logement.';

  @override
  String get errDeleteOnServer =>
      'Supprimez-le sur la page web de votre serveur.';

  @override
  String get errExampleExists =>
      'Vous avez déjà un logement d\'exemple. Supprimez-le pour en créer un autre.';

  @override
  String get wayLeaveServerTitle =>
      'Arrêter la synchronisation avec le serveur ?';

  @override
  String get wayLeaveServerText =>
      'Ce téléphone garde une copie, ne se synchronise plus et est déconnecté.';

  @override
  String wayLeaveServerUnsent(int count) {
    return 'Modifications pas encore envoyées : $count. Elles sont envoyées d\'abord.';
  }

  @override
  String get wayLeaveServerConfirm => 'Arrêter la synchronisation';

  @override
  String get wayLeaveServerUnreachable =>
      'Le serveur est injoignable. Si vous arrêtez maintenant, ces modifications restent seulement sur ce téléphone :';

  @override
  String get wayLeaveServerDrop =>
      'Arrêter et les garder sur ce téléphone seulement';

  @override
  String wayLeaveServerOther(int count) {
    return 'Autres modifications : $count';
  }

  @override
  String get settingsServerAddress => 'Connecté à';

  @override
  String get settingsServerDisconnect => 'Déconnecter';

  @override
  String get settingsServerDisconnectText =>
      'Déconnecte ce téléphone. Vos logements y restent.';

  @override
  String get settingsServerDisconnectTitle => 'Se déconnecter de ce serveur ?';

  @override
  String get settingsServerSignInAgain => 'Se reconnecter';

  @override
  String settingsServerReconnectDropped(String names) {
    return 'Ces logements ne sont plus partagés avec ce téléphone et le quitteront à la prochaine synchronisation : $names';
  }

  @override
  String get syncTitle => 'Synchronisation avec le serveur';

  @override
  String get syncNow => 'Synchroniser maintenant';

  @override
  String get syncRunning => 'Synchronisation en cours…';

  @override
  String syncLast(String time) {
    return 'Dernière synchronisation : $time';
  }

  @override
  String get syncNever => 'Pas encore synchronisé.';

  @override
  String get syncUnreachable =>
      'Le serveur est injoignable. Vos modifications restent sur ce téléphone jusqu’à la prochaine synchronisation.';

  @override
  String get syncFailed =>
      'Échec de la dernière synchronisation. Nouvel essai automatique.';

  @override
  String get syncRefusedTitle => 'Modifications refusées par le serveur';

  @override
  String syncRefusedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modifications refusées par le serveur',
      one: '1 modification refusée par le serveur',
    );
    return '$_temp0';
  }

  @override
  String get syncRefusedHelp =>
      'Refusées par le serveur. Corrigez la cause puis touchez « Renvoyer », ou touchez « Ne plus envoyer » pour garder la version du serveur.';

  @override
  String get syncSendAgain => 'Renvoyer';

  @override
  String get syncStopSending => 'Ne plus envoyer';

  @override
  String get syncRefusedUnnamed => 'Une modification sans nom';

  @override
  String get syncRefusedForbidden =>
      'Votre rôle dans ce logement ne permet pas cette modification.';

  @override
  String get syncRefusedReference =>
      'Elle désigne quelque chose d’absent de ce logement sur le serveur. Touchez « Ne plus envoyer ».';

  @override
  String get syncRefusedClock =>
      'La date de ce téléphone est en avance : vérifiez-la dans les réglages du téléphone, puis renvoyez.';

  @override
  String get syncRefusedIdTaken =>
      'Cette modification en contredit une du serveur. Touchez « Ne plus envoyer » pour garder la version du serveur.';

  @override
  String get syncRefusedMalformed =>
      'Le serveur n’a pas pu lire cette modification. Elle sera renvoyée après une mise à jour de l’application.';

  @override
  String syncRefusedConcerns(String thing) {
    return 'Concerne : $thing';
  }

  @override
  String syncRefusedAnswer(String detail) {
    return 'Réponse du serveur : $detail';
  }

  @override
  String get syncRefusedTooLarge =>
      'Cette modification est trop grande pour le serveur. Raccourcissez-la, puis renvoyez.';

  @override
  String get syncRefusedDevice =>
      'Le serveur ne reconnaît pas ce téléphone. Reconnectez-vous.';

  @override
  String get syncRefusedSignIn =>
      'Ce logement demande sa propre connexion. Reconnectez-vous avec elle, puis renvoyez.';

  @override
  String get syncRefusedConflict =>
      'Cet envoi en a croisé un autre. Renvoyez-le.';

  @override
  String syncRefusedOther(String code) {
    return 'Le serveur a refusé cette modification (code $code). Touchez « Ne plus envoyer » ou contactez l’administrateur.';
  }

  @override
  String get syncHomesTitle => 'Logements pas encore sur le serveur';

  @override
  String syncHomesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count logements pas encore sur le serveur',
      one: '1 logement pas encore sur le serveur',
    );
    return '$_temp0';
  }

  @override
  String get syncHomesHelp =>
      'Leurs modifications attendent sur ce téléphone et partiront dès que le serveur aura le logement.';

  @override
  String get syncHomeNoRight =>
      'Cette connexion ne peut pas ajouter de logement. Déconnectez-vous, puis reconnectez-vous en gardant ceux du téléphone.';

  @override
  String syncHomeRefused(String code) {
    return 'Le serveur a refusé de le créer (code $code).';
  }

  @override
  String get syncNoticesTitle => 'Depuis les dernières synchronisations';

  @override
  String syncNoticesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages de synchronisation',
      one: '1 message de synchronisation',
    );
    return '$_temp0';
  }

  @override
  String get syncNoticeUndoReverted =>
      'Annulation non retenue : la tâche a changé sur un autre appareil.';

  @override
  String get syncNoticeDropped =>
      'Un élément supprimé sur le serveur a été retiré de ce téléphone.';

  @override
  String get syncNoticeViewChanged =>
      'Ce que vous voyez dans ce logement a changé. Ce téléphone est à jour.';

  @override
  String get syncNoticesRead => 'Marquer comme lu';

  @override
  String get settingsFilesTitle => 'Photos et fichiers à envoyer';

  @override
  String settingsFilesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count en attente.',
      zero: 'Rien à envoyer.',
    );
    return '$_temp0';
  }

  @override
  String get settingsFilesSendNow => 'Envoyer maintenant';

  @override
  String get filesRefusedTooLarge =>
      'Un fichier dépasse la taille acceptée par le serveur. Il reste sur ce téléphone ; envoyez-en un plus petit.';

  @override
  String get filesRefusedQuota =>
      'Le serveur n\'a plus de place pour d\'autres fichiers. Libérez de l\'espace dessus, puis renvoyez.';

  @override
  String get filesRefusedType =>
      'Le serveur n\'accepte pas ce type de fichier. Il reste sur ce téléphone.';

  @override
  String get filesRefusedMalformed =>
      'Un fichier est arrivé abîmé sur le serveur. Il reste sur ce téléphone.';

  @override
  String get filesRefusedForbidden =>
      'Votre rôle dans ce logement ne permet pas d’envoyer des fichiers.';

  @override
  String get filesRefusedConflict =>
      'Le serveur a déjà un autre fichier de ce nom. Demandez à son administrateur.';

  @override
  String get filesRefusedSeveral =>
      'Le serveur n\'a pas pris certains fichiers.';

  @override
  String filesRefusedOther(String code) {
    return 'Le serveur n\'a pas pris un fichier (code $code).';
  }

  @override
  String get homeHemisphereHelp => 'Pour les saisons.';

  @override
  String get editHome => 'Modifier le logement';

  @override
  String get projectSectionRooms => 'Pièces, durée et saison';

  @override
  String get projectSeason => 'Saison souhaitée';

  @override
  String get projectSeasonAnyTime => 'Toute l\'année';

  @override
  String projectSeasonHemisphereHelp(String hemisphere) {
    return 'Suit l’hémisphère du logement ($hemisphere).';
  }

  @override
  String get materialsFormHelp =>
      'Pris dans le stock quand la tâche est faite.';

  @override
  String get addMaterialLine => 'Ajouter une ligne';

  @override
  String get removeMaterialLine => 'Retirer cette ligne';

  @override
  String materialsLimit(int max) {
    return 'Une tâche liste $max articles au plus.';
  }

  @override
  String reportPhotoHelpSize(String max) {
    return 'Facultative. JPEG, PNG ou WebP, $max max. La localisation est retirée.';
  }

  @override
  String sizeMegabytes(int count) {
    return '$count Mo';
  }

  @override
  String get attachmentsHeading => 'Photos et fichiers';

  @override
  String get addAttachments => 'Ajouter des photos ou des fichiers';

  @override
  String get attachmentsEmpty => 'Pas encore de fichier.';

  @override
  String get attachmentPickFile => 'Choisir un fichier (PDF ou photo)';

  @override
  String attachmentPhotoLabel(String name) {
    return 'Photo : $name';
  }

  @override
  String get attachmentDelete => 'Supprimer';

  @override
  String attachmentDeleteBody(String name) {
    return '$name disparaît de la tâche.';
  }

  @override
  String get attachmentDeleted => 'Fichier supprimé.';

  @override
  String get errTooManyAttachments =>
      '30 pièces jointes au plus pour une tâche.';

  @override
  String get fileNotHere => 'Fichier absent de ce téléphone';

  @override
  String get fileOpen => 'Ouvrir';

  @override
  String get fileOpenFailed =>
      'Aucune application de ce téléphone n’ouvre ce fichier.';

  @override
  String fileSizeBytes(int count) {
    return '$count octets';
  }

  @override
  String fileSizeKb(String count) {
    return '$count Ko';
  }

  @override
  String fileSizeMb(String count) {
    return '$count Mo';
  }

  @override
  String articleLabelPhoto(String name) {
    return 'Étiquette de $name';
  }

  @override
  String get guide => 'Guide';

  @override
  String get guideLead =>
      'Cinq courts scénarios sur un logement d’exemple, supprimé d’un geste.';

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
    return '$done sur $total';
  }

  @override
  String get guideScenarioDone => 'Fait';

  @override
  String get guideStepDone => 'Faite';

  @override
  String get guideOptional => 'Facultative';

  @override
  String get guideFill => 'Remplir pour moi';

  @override
  String get guideOpen => 'Ouvrir';

  @override
  String get guideMarkDone => 'Marquer comme faite';

  @override
  String get guideNeedsHome =>
      'Ajoutez d\'abord le logement d\'exemple, dans le premier scénario.';

  @override
  String get guideCatchUpText =>
      'Les scénarios précédents ne sont pas tous faits. Le guide peut en ajouter le résultat au logement d’exemple pour commencer ici.';

  @override
  String get guideCatchUpNoHome =>
      'Il n\'y a pas encore de logement d\'exemple. Le guide peut le créer, avec ce qu\'ajoutent les scénarios précédents, pour que vous commenciez ici.';

  @override
  String get guideCatchUp => 'Ajouter ce que créent les scénarios précédents';

  @override
  String get guideCaughtUp =>
      'Les scénarios précédents sont faits dans le logement d\'exemple.';

  @override
  String get guideBack => 'Retour au guide';

  @override
  String get exampleHome => 'Logement d\'exemple';

  @override
  String get exampleBannerText => 'Valeurs fictives.';

  @override
  String get exampleDelete => 'Supprimer le logement d\'exemple';

  @override
  String get exampleDeleteTitle => 'Supprimer le logement d\'exemple ?';

  @override
  String get exampleDeleteBody =>
      'Tout ce qu\'il contient disparaît, définitivement. Vos autres logements ne changent pas.';

  @override
  String get exampleDeleted => 'Le logement d\'exemple a été supprimé.';

  @override
  String get exampleMark => 'Exemple';

  @override
  String get exampleNewHomeNotice => 'Logement d’exemple : valeurs fictives.';

  @override
  String get todayGuideText =>
      'Première fois ? Essayez le guide sur un logement d’exemple.';

  @override
  String get todayGuideOpen => 'Ouvrir le guide';

  @override
  String guidePrevious(String title) {
    return '‹ $title';
  }

  @override
  String guideNext(String title) {
    return '$title ›';
  }

  @override
  String get qrLabels => 'Étiquettes QR';

  @override
  String get qrLabel => 'Étiquette QR';

  @override
  String get scanLabel => 'Scanner une étiquette';

  @override
  String get makeQrLabel => 'Créer une étiquette QR';

  @override
  String labelOf(String name) {
    return 'Étiquette QR de $name';
  }

  @override
  String labelQrOf(String name) {
    return 'Code QR de $name';
  }

  @override
  String get labelOpenPage => 'Ouvrir la page';

  @override
  String get labelPrint => 'Imprimer';

  @override
  String get labelLayout => 'Mise en page';

  @override
  String get labelLayoutA4 =>
      'Planche A4, 3 par 8 étiquettes (63,5 par 33,9 mm)';

  @override
  String get labelLayoutRoll =>
      'Rouleau de 62 mm, une étiquette par page (imprimante d\'étiquettes)';

  @override
  String get labelPrintThis => 'Imprimer cette étiquette';

  @override
  String get labelLostTitle => 'Si l\'autocollant est perdu ou partagé';

  @override
  String get labelLostText =>
      'Une nouvelle étiquette a un nouveau code ; l\'ancien autocollant n\'ouvre plus rien.';

  @override
  String get labelRegenerate => 'Créer une nouvelle étiquette';

  @override
  String get labelRevoke => 'Révoquer l\'étiquette';

  @override
  String get labelRevokeTitle => 'Révoquer l\'étiquette ?';

  @override
  String get labelRevokeBody =>
      'L\'autocollant n\'ouvrira plus rien. Une étiquette révoquée ne peut pas être rétablie.';

  @override
  String get labelRevoked =>
      'Étiquette QR révoquée : l\'autocollant n\'ouvre plus rien.';

  @override
  String get labelRegenerated =>
      'L\'ancien autocollant n\'ouvre plus rien. Imprimez la nouvelle étiquette.';

  @override
  String get labelsIntro => 'Cochez, choisissez une mise en page, imprimez.';

  @override
  String get labelNoneYet => 'Pas encore d\'étiquette';

  @override
  String get labelNone => 'Pas d\'étiquette';

  @override
  String labelsMax(int max) {
    return '$max étiquettes au plus à la fois.';
  }

  @override
  String get labelsReadOnly =>
      'Vous pouvez imprimer les étiquettes existantes ; un gestionnaire ou un membre en crée.';

  @override
  String get labelsPrint => 'Imprimer les étiquettes';

  @override
  String get labelsEmpty =>
      'Rien à étiqueter : ajoutez d’abord des pièces, des équipements ou des articles.';

  @override
  String get labelsChoose => 'Choisissez les objets dans la liste.';

  @override
  String get labelSectionRooms => 'Pièces';

  @override
  String get labelSectionItems => 'Équipements';

  @override
  String get labelSectionArticles => 'Articles';

  @override
  String get labelKindRoom => 'Pièce';

  @override
  String get labelKindItem => 'Équipement';

  @override
  String get labelKindArticle => 'Article';

  @override
  String get scanHint =>
      'Pointez l\'appareil photo vers le code QR d\'une étiquette.';

  @override
  String get scanCamera => 'Appareil photo';

  @override
  String get scanDenied =>
      'HouseCairn n’a pas accès à l’appareil photo. Autorisez-le dans les réglages, puis réessayez.';

  @override
  String get scanUnavailable =>
      'Ce téléphone n\'a pas d\'appareil photo pour lire un code.';

  @override
  String get scanNotLabel => 'Ce code QR n\'est pas une étiquette HouseCairn.';

  @override
  String get scanUnknown =>
      'Étiquette inconnue : créée ailleurs, ou son logement n’est pas sur ce téléphone.';

  @override
  String get scanRevoked =>
      'Cette étiquette a été révoquée : elle n\'ouvre plus rien.';

  @override
  String get scanGone => 'Ce que cette étiquette ouvrait a été supprimé.';

  @override
  String get errTooManyLabels => 'Choisissez entre 1 et 200 étiquettes.';

  @override
  String get compareProjects => 'Comparer les projets';

  @override
  String get compareTicked => 'Comparer les projets cochés';

  @override
  String get compareTickTwo =>
      'Cochez au moins deux projets dans la liste pour les comparer.';

  @override
  String get compareCaption => 'Les projets côte à côte';

  @override
  String get compareProject => 'Projet';

  @override
  String get comparePlannedCost => 'Coût prévu';

  @override
  String get compareDuration => 'Durée';

  @override
  String get selectRows => 'Sélectionner';

  @override
  String get barcodeField => 'Code-barres (EAN)';

  @override
  String get barcodeHelp => 'Les 8 à 14 chiffres sous les barres.';

  @override
  String get barcodeScan => 'Scanner';

  @override
  String get barcodeScanLabel => 'Scanner le code-barres avec l’appareil photo';

  @override
  String get barcodeScanTitle => 'Scanner un code-barres';

  @override
  String get barcodeScanHint => 'Tenez le code-barres devant l’appareil photo.';

  @override
  String get barcodeNoCamera =>
      'Aucun appareil photo n’est utilisable. Saisissez les chiffres sous les barres.';

  @override
  String get barcodeLooking => 'Recherche de ce code…';

  @override
  String get barcodeTakingLong =>
      'La recherche prend du temps. Scannez de nouveau le code dans un moment.';

  @override
  String barcodeFound(String source) {
    return 'Trouvé dans $source. Seuls les champs vides sont remplis : vérifiez, puis enregistrez.';
  }

  @override
  String get barcodeCategory => 'Catégorie';

  @override
  String get barcodePhoto => 'Photo du produit';

  @override
  String get barcodeKeepPhoto => 'Garder cette photo, si la fiche n\'en a pas';

  @override
  String get barcodeUse => 'Utiliser ces valeurs';

  @override
  String get barcodeNotFound =>
      'Ce code n\'est dans aucune des bases ouvertes. Remplissez la fiche à la main.';

  @override
  String get barcodeFailed =>
      'La recherche n’a pas abouti. Réessayez plus tard, ou remplissez la fiche à la main.';

  @override
  String get barcodeInvalid =>
      'Ce code n\'est pas un code-barres valide : vérifiez ses chiffres.';

  @override
  String get barcodeLimited =>
      'Trop de codes cherchés en peu de temps. Réessayez dans une minute.';

  @override
  String get barcodeOffline =>
      'Hors connexion : code gardé. Rescannez plus tard.';

  @override
  String get barcodeOffAlone =>
      'Code gardé. Recherche en ligne désactivée (Plus).';

  @override
  String get barcodeOffServer =>
      'Code gardé. Recherche désactivée sur ce serveur.';

  @override
  String get barcodeServerUnavailable =>
      'Code gardé. Ce serveur ne cherche pas les codes : mettez-le à jour.';

  @override
  String photoBy(String author) {
    return 'Photo de $author';
  }

  @override
  String get barcodeConsentTitle => 'Recherche des codes-barres';

  @override
  String get barcodeConsentIntro =>
      'Remplir le nom, la marque et la photo depuis des bases ouvertes ?';

  @override
  String get barcodeConsentWhatTitle => 'Ce qui quitte le téléphone';

  @override
  String get barcodeConsentWhat =>
      'Seulement le code scanné, au moment du scan.';

  @override
  String get barcodeConsentWhoTitle => 'À qui';

  @override
  String get barcodeConsentWho =>
      'Open Products Facts et Open Food Facts. Comme tout site, ils voient votre adresse IP.';

  @override
  String get barcodeConsentLicenceTitle => 'Licences';

  @override
  String get barcodeConsentLicence =>
      'Photos sous CC BY-SA, créditées sous chaque photo.';

  @override
  String get barcodeConsentChange => 'Modifiable à tout moment dans Plus.';

  @override
  String get barcodeConsentAllow => 'Autoriser la recherche';

  @override
  String get barcodeConsentRefuse => 'Garder seulement le code';

  @override
  String get barcodeLookupSetting => 'Recherche en ligne des codes-barres';

  @override
  String get barcodeLookupSettingText =>
      'Remplit les produits depuis des bases ouvertes. Seul le code est envoyé.';

  @override
  String get errEanInvalid =>
      'Code-barres non valide : vérifiez les 8 à 14 chiffres.';

  @override
  String get materialAddArticle => 'Ajouter un article…';

  @override
  String get materialNewArticle => 'Nouvel article';

  @override
  String get materialNewArticleName => 'Nom du nouvel article';

  @override
  String get errNewArticleName => 'Indiquez le nom du nouvel article.';

  @override
  String errNewArticleInStock(String name) {
    return '$name est déjà dans le stock de ce logement : choisissez-le dans la liste.';
  }

  @override
  String errNewArticleTwice(String name) {
    return '$name est déjà ajouté par une autre ligne : un article n\'est listé qu\'une fois.';
  }

  @override
  String get roomStockEmpty => 'Pas encore d’article pour cette pièce.';

  @override
  String get itemMaterials => 'Articles';

  @override
  String get itemStockEmpty => 'Pas encore d’article lié.';

  @override
  String itemStockUnitPrice(String price) {
    return '$price l\'unité';
  }

  @override
  String get itemStockLink => 'Lier un article…';

  @override
  String get itemStockNew => 'Nouvel article…';

  @override
  String articleWillLink(String name) {
    return 'Il sera lié à $name.';
  }

  @override
  String get itemStockLinkTitle => 'Lier des articles';

  @override
  String get itemStockLinkIntro =>
      'Cochez les articles qui conviennent à cet équipement.';

  @override
  String get itemStockLinkAction => 'Lier';

  @override
  String get itemStockLinkNone =>
      'Tous les articles du logement conviennent déjà à cet équipement.';

  @override
  String get itemStockNoneTicked => 'Cochez au moins un article.';

  @override
  String get familyInviteTitle => 'Inviter un téléphone';

  @override
  String get familyInviteHelp =>
      'Sur l’autre téléphone : Rejoindre un foyer, puis scanner. Valable 15 minutes.';

  @override
  String get familyInviteQrLabel => 'QR code de l\'invitation';

  @override
  String get familyInviteCheck => 'L\'autre téléphone l\'a scanné';

  @override
  String get familyInviteNoPhoneYet =>
      'Aucun téléphone ne l\'a encore scanné. Réessayez dans un instant.';

  @override
  String get familyInviteTypeCode =>
      'Saisissez le code à 6 chiffres affiché sur l’autre téléphone. Aucun code ? N’ajoutez pas ce téléphone.';

  @override
  String get familyCodeLabel => 'Code à six chiffres';

  @override
  String get familyInviteAdmit => 'Ajouter ce téléphone';

  @override
  String get familyInviteAdded =>
      'Téléphone ajouté. Il reçoit vos logements à sa prochaine synchronisation.';

  @override
  String get familyJoinTitle => 'Rejoindre un foyer';

  @override
  String get familyJoinHelp =>
      'Sur un téléphone du foyer, choisissez Inviter un téléphone, puis scannez le code affiché.';

  @override
  String get familyJoinScan => 'Scanner le code';

  @override
  String get familyJoinPasteLabel => 'Ou collez l\'invitation';

  @override
  String get familyJoinContinue => 'Continuer';

  @override
  String get familyJoinShowCode =>
      'Saisissez ce code sur le téléphone qui vous a invité.';

  @override
  String get familyJoinDone => 'Je l’ai saisi, ouvrir le foyer';

  @override
  String get familyDevicesTitle => 'Téléphones du foyer';

  @override
  String get familyThisPhone => 'Ce téléphone';

  @override
  String familyPhoneNumber(int number) {
    return 'Téléphone $number';
  }

  @override
  String get familyAdmin => 'Admin';

  @override
  String get familyRemove => 'Retirer ce téléphone';

  @override
  String get familyRemoveConfirm =>
      'Ce téléphone ne lira plus rien de nouveau du foyer. Ce qu’il contient déjà y reste. Le retirer ?';

  @override
  String get familyCancel => 'Annuler';

  @override
  String get familyWrongCode =>
      'Ce n\'est pas le code affiché par l\'autre téléphone. Rien n\'a été ajouté.';

  @override
  String get familyNotFound => 'Aucun foyer ne correspond à ce code.';

  @override
  String get familyRelayRefused => 'Le relais a refusé. Réessayez plus tard.';

  @override
  String get familyDamaged =>
      'Cette invitation n’est pas valide, ou ce téléphone n’est pas encore ajouté. Demandez une nouvelle invitation.';

  @override
  String get familyFailed => 'Cela n\'a pas fonctionné. Réessayez.';

  @override
  String get recoveryCodeTitle => 'Code de récupération';

  @override
  String get recoveryCodeHelp =>
      'Notez ce code et gardez-le loin de vos téléphones. Il ne sera plus affiché.';

  @override
  String get recoveryCodeWritten => 'Je l\'ai noté';

  @override
  String get recoverTitle => 'Récupérer le foyer';

  @override
  String get recoverHelp =>
      'Saisissez le code de récupération que vous avez noté. Ce téléphone devient admin du foyer.';

  @override
  String get recoveryCodeLabel => 'Code de récupération';

  @override
  String get recoverContinue => 'Récupérer';

  @override
  String get recoveryCodeInvalid =>
      'Ce code n\'est pas valide. Vérifiez chaque caractère.';

  @override
  String get recoveryCodeWarning =>
      'Ni dans vos photos, ni dans le presse-papiers.';

  @override
  String get recoveryCodeInfo =>
      'Avec ce seul code, un nouveau téléphone retrouve le foyer. Une capture ou une copie peut être lue par d’autres applications ou partir dans une sauvegarde en ligne. Gardez-le sur papier ou dans un gestionnaire de mots de passe.';

  @override
  String get whoAreYouTitle => 'Qui êtes-vous ?';

  @override
  String get whoAreYouHelp =>
      'Votre nom s’affiche sur ce que vous marquez fait.';

  @override
  String get whoAreYouNewLabel => 'Ou ajoutez-vous, prénom';

  @override
  String get whoAreYouAdd => 'M\'ajouter';

  @override
  String get whoAreYouNameRequired => 'Saisissez un prénom.';

  @override
  String get whoAreYouNameTooLong => 'Ce nom est trop long.';

  @override
  String get backupExportTitle => 'Exporter';

  @override
  String get backupExportHelp =>
      'Tous les logements, photos et fichiers, chiffrés. Sans la phrase de passe, impossible de l’ouvrir.';

  @override
  String get backupPassphraseLabel => 'Phrase de passe';

  @override
  String get backupPassphraseAgainLabel => 'Phrase de passe, à nouveau';

  @override
  String get backupExportGo => 'Exporter et partager';

  @override
  String get backupWorking => 'En cours, cela prend quelques secondes.';

  @override
  String get backupExportDone =>
      'Le fichier est prêt. Gardez-le ailleurs que sur ce téléphone.';

  @override
  String get backupPassphraseRequired => 'Saisissez une phrase de passe.';

  @override
  String get backupPassphrasesDiffer => 'Les deux phrases de passe diffèrent.';

  @override
  String get backupExportFailed =>
      'L\'export n\'a pas fonctionné. Rien n\'a été partagé.';

  @override
  String get backupImportTitle => 'Importer';

  @override
  String get backupImportHelp =>
      'Choisissez un fichier d\'export de HouseCairn, puis saisissez sa phrase de passe.';

  @override
  String get backupImportPick => 'Choisir le fichier';

  @override
  String get backupImportPickAnother => 'Choisir un autre fichier';

  @override
  String get backupImportOpen => 'Ouvrir';

  @override
  String get backupImportChoose =>
      'Tout restaurer, ou ajouter un logement comme copie.';

  @override
  String get backupImportRestore => 'Tout restaurer';

  @override
  String get backupImportCopy => 'Ajouter comme copie';

  @override
  String get backupArchived => 'Archivé';

  @override
  String get backupImportDone => 'L\'import est terminé.';

  @override
  String get backupWrongPassphrase =>
      'Cette phrase de passe n\'ouvre pas le fichier.';

  @override
  String get backupTooNew =>
      'Ce fichier vient d\'une version plus récente de HouseCairn. Mettez l\'application à jour, puis importez-le.';

  @override
  String get backupHomesAlreadyHere =>
      'Ce téléphone contient déjà des logements de ce fichier. Rien n\'a été écrit ; ajoutez plutôt un logement comme copie.';

  @override
  String get backupDamaged =>
      'Ce fichier est abîmé ou n\'est pas un export de HouseCairn.';

  @override
  String get backupImportFailed =>
      'L\'import n\'a pas fonctionné. Rien n\'a été écrit.';

  @override
  String get backupExportRow => 'Exporter une copie chiffrée';

  @override
  String get backupExportInfo =>
      'Un fichier avec tous les logements du téléphone, leurs photos et fichiers, verrouillé par une phrase de passe que vous choisissez. Sans elle, personne ne peut l’ouvrir, pas même vous. Gardez le fichier ailleurs que sur ce téléphone.';

  @override
  String get backupImportRow => 'Importer une copie';

  @override
  String get backupImportInfo =>
      'Tout restaurer remet les logements d’un fichier sur un téléphone qui ne les a pas. Ajouter comme copie ajoute un logement du fichier à côté des vôtres. Rien n’est remplacé sur ce téléphone.';

  @override
  String get backupImportInfoFamily =>
      'Dans un foyer, un logement du fichier s’ajoute comme copie, à côté des vôtres, et chaque téléphone du foyer le reçoit. Rien n’est remplacé sur ce téléphone.';

  @override
  String get backupImportChooseCopy =>
      'Ajoutez un logement du fichier comme copie.';

  @override
  String get backupRestoreConfirmTitle =>
      'Restaurer tous les logements de ce fichier ?';

  @override
  String get backupRestoreConfirmText =>
      'Ils s’ajoutent sur ce téléphone. Rien n’y est remplacé.';

  @override
  String backupCopyConfirmTitle(String name) {
    return 'Ajouter $name comme copie ?';
  }

  @override
  String get backupCopyConfirmText =>
      'Un nouveau logement s’ajoute à côté des vôtres. Rien n’est remplacé sur ce téléphone.';

  @override
  String get taskAssignedTo => 'Assignée à';

  @override
  String get taskAssignedNobody => 'Personne';

  @override
  String get familyStartTitle => 'Créer un espace du foyer';

  @override
  String get familyStartText => 'Vous noterez un code de récupération.';

  @override
  String get familyJoinRowText =>
      'Scannez l’invitation qu’affiche un autre téléphone du foyer.';

  @override
  String get familyRecoverRowText => 'Avec votre code de récupération.';

  @override
  String get familySyncTitle => 'Synchronisation avec le foyer';

  @override
  String get familySyncRemoved =>
      'Ce téléphone a quitté le foyer. Vos logements restent ici.';

  @override
  String get familySyncQuotaFull =>
      'Espace du foyer plein : modifications gardées sur ce téléphone.';

  @override
  String get familySyncUnreachable =>
      'Relais injoignable. Les modifications partiront plus tard.';

  @override
  String get familySyncPaused =>
      'Synchronisation en pause un instant. Touchez « Synchroniser maintenant » ou rouvrez l’application.';

  @override
  String get familyLeaveOtherWayFirst =>
      'Revenez d’abord à « Sur ce téléphone seulement ».';

  @override
  String familySyncWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modifications attendent d’être envoyées.',
      one: '1 modification attend d’être envoyée.',
    );
    return '$_temp0';
  }

  @override
  String get familyRelayUnreachable =>
      'Le relais est injoignable. Vérifiez la connexion et réessayez.';

  @override
  String get familyRelayConnecting => 'Connexion au relais…';

  @override
  String get familyRelayNotAnswering =>
      'Le relais ne répond pas comme prévu. Réessayez plus tard.';

  @override
  String get familyRelayNotInBuild =>
      'Synchronisation du foyer indisponible dans cette version.';

  @override
  String get familyLeaveTitle => 'Quitter le foyer';

  @override
  String get familyLeaveText =>
      'Ce téléphone garde ses données mais n’est plus synchronisé.';

  @override
  String get familyLeaveKeys =>
      'Pour revenir : une invitation ou le code de récupération.';

  @override
  String get familyLeaveConfirm => 'Quitter le foyer';

  @override
  String get pushWakeTitle => 'Synchronisation immédiate';

  @override
  String get pushWakeInfo =>
      'Quand un autre téléphone du foyer se synchronise, celui-ci est réveillé aussitôt, par Apple, Google ou un distributeur UnifiedPush. Sans eux, il se synchronise environ toutes les 15 minutes et à l’ouverture. Avec plusieurs distributeurs installés, touchez la ligne pour en choisir un.';

  @override
  String pushWakeUnifiedPush(String distributor) {
    return 'Activée, via $distributor.';
  }

  @override
  String get pushWakeFcm => 'Activée, via Google.';

  @override
  String get pushWakeApns => 'Activée, via Apple.';

  @override
  String get pushWakeNone =>
      'Désactivée : synchronisation environ toutes les 15 minutes et à l’ouverture.';

  @override
  String get pushChooseDistributor => 'Choisir le distributeur';

  @override
  String get subscriptionTitle => 'Abonnement';

  @override
  String get subscriptionRowNone => 'Pas encore abonné.';

  @override
  String get subscriptionRowActive =>
      'Abonné. La synchronisation du foyer est active.';

  @override
  String get subscriptionRowReadOnly =>
      'Lecture seule : vos modifications attendent sur ce téléphone.';

  @override
  String subscriptionStateActive(String date) {
    return 'Abonné. La synchronisation du foyer est active jusqu’au $date.';
  }

  @override
  String get subscriptionStateActiveNoDate =>
      'Abonné. La synchronisation du foyer est active.';

  @override
  String get subscriptionStateGrace =>
      'Paiement refusé : mettez à jour votre moyen de paiement dans l’App Store ou Google Play.';

  @override
  String get subscriptionStateExpired => 'Abonnement terminé : lecture seule.';

  @override
  String get subscriptionStateRefunded =>
      'Abonnement remboursé : lecture seule.';

  @override
  String get subscriptionStateNone => 'Non abonné : lecture seule.';

  @override
  String get subscriptionBannerNone =>
      'Lecture seule : non abonné. Vos modifications attendent sur ce téléphone.';

  @override
  String get subscriptionBannerEnded =>
      'Lecture seule : abonnement terminé. Vos modifications attendent sur ce téléphone.';

  @override
  String subscriptionDeleteIn(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days jours',
      one: '1 jour',
      zero: 'moins d’un jour',
    );
    return 'Espace du foyer supprimé dans $_temp0. Vos téléphones gardent leurs données.';
  }

  @override
  String get subscriptionLocalDataKept =>
      'Les données de vos téléphones ne sont jamais supprimées.';

  @override
  String get subscriptionIntro =>
      'La synchronisation du foyer garde ses téléphones à jour, chiffrée de bout en bout.';

  @override
  String get subscriptionNotAsked => 'Aucun abonnement n’est nécessaire ici.';

  @override
  String get subscriptionNoStore =>
      'Pas d’achat dans cette version. Pour synchroniser, utilisez un serveur HouseCairn.';

  @override
  String get subscriptionStoreUnavailable =>
      'La boutique d’applications n’est pas disponible sur ce téléphone pour le moment.';

  @override
  String get subscriptionNoOffers =>
      'La boutique d’applications ne propose aucun abonnement pour le moment.';

  @override
  String get subscriptionLoading =>
      'Lecture des offres de la boutique d’applications…';

  @override
  String get subscriptionRetry => 'Réessayer';

  @override
  String get subscriptionContinue => 'Continuer';

  @override
  String get subscriptionContinueHelp =>
      'Vous rejoignez un foyer déjà abonné ? Continuez.';

  @override
  String subscriptionPer(String price, String period) {
    return '$price par $period';
  }

  @override
  String subscriptionTrial(String length) {
    return 'Comprend un essai gratuit de $length.';
  }

  @override
  String periodUnitDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jours',
      one: 'jour',
    );
    return '$_temp0';
  }

  @override
  String periodUnitWeek(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count semaines',
      one: 'semaine',
    );
    return '$_temp0';
  }

  @override
  String periodUnitMonth(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mois',
      one: 'mois',
    );
    return '$_temp0';
  }

  @override
  String periodUnitYear(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ans',
      one: 'an',
    );
    return '$_temp0';
  }

  @override
  String periodLengthDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jours',
      one: '1 jour',
    );
    return '$_temp0';
  }

  @override
  String periodLengthWeek(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count semaines',
      one: '1 semaine',
    );
    return '$_temp0';
  }

  @override
  String periodLengthMonth(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mois',
      one: '1 mois',
    );
    return '$_temp0';
  }

  @override
  String periodLengthYear(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ans',
      one: '1 an',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionBuy => 'S’abonner';

  @override
  String subscriptionBuyLabel(String offer) {
    return 'S’abonner, $offer';
  }

  @override
  String get subscriptionRestore => 'Restaurer les achats';

  @override
  String get subscriptionRestoreHelp => 'Déjà abonné sur un autre téléphone ?';

  @override
  String get subscriptionManage =>
      'Gérer l’abonnement dans la boutique d’applications';

  @override
  String get subscriptionRenewal =>
      'Paiement par la boutique d’applications. Renouvellement automatique à chaque période, sauf résiliation dans la boutique d’applications avant sa fin.';

  @override
  String get subscriptionMessageSubscribed =>
      'Merci. La synchronisation du foyer est active pour cet espace du foyer.';

  @override
  String get subscriptionMessagePending =>
      'La boutique d’applications confirme encore l’achat. La synchronisation du foyer s’active dès qu’il l’a fait.';

  @override
  String get subscriptionMessageCanceled => 'Achat annulé.';

  @override
  String get subscriptionMessageNothingToRestore =>
      'Aucun achat à restaurer sur ce compte.';

  @override
  String get subscriptionMessageConflict =>
      'Cet achat n’a pas pu être activé. Touchez Restaurer, ou contactez-nous.';

  @override
  String get subscriptionMessageRejected =>
      'Cet achat n’a pas pu être activé. Touchez Restaurer, ou contactez-nous.';

  @override
  String get subscriptionMessageOffline =>
      'Merci ! Votre abonnement sera actif d’ici quelques minutes.';

  @override
  String get subscriptionContact => 'Nous contacter';

  @override
  String get subscriptionMessageFailed => 'L’achat n’a pas abouti.';

  @override
  String get subscriptionMessageNeedsFamily =>
      'Achat reçu. Il paiera votre espace du foyer dès que vous l’aurez créé ou rejoint.';

  @override
  String get subscriptionNoticeTitle => 'Synchronisation du foyer';

  @override
  String get subscriptionNoticeSevenDays =>
      'Espace du foyer supprimé dans 7 jours sans renouvellement. Vos téléphones gardent leurs données.';

  @override
  String get subscriptionNoticeOneDay =>
      'Espace du foyer supprimé demain sans renouvellement. Vos téléphones gardent leurs données.';

  @override
  String get familySyncReadOnly =>
      'Lecture seule : non abonné. Vos modifications attendent sur ce téléphone.';

  @override
  String recoveryCodeCheckHelp(int first, int second) {
    return 'Saisissez les groupes $first et $second pour confirmer.';
  }

  @override
  String recoveryCodeGroupLabel(int number) {
    return 'Groupe $number';
  }

  @override
  String get recoveryCodeCheckWrong =>
      'Ces groupes ne correspondent pas au code. Vérifiez ce que vous avez noté.';

  @override
  String get recoveryCodeLost =>
      'Si vous perdez ce code et tous vos téléphones, les données du foyer sont perdues.';

  @override
  String get recoveryCodeNewTitle => 'Créer un nouveau code de récupération ?';

  @override
  String get recoveryCodeNewText =>
      'Le code actuel cesse de fonctionner. Le nouveau s’affiche une fois : notez-le.';

  @override
  String get recoveryCodeNewAction => 'Créer un nouveau code';

  @override
  String get recoveryCodeAdminOnly =>
      'Seul un téléphone administrateur peut créer un nouveau code de récupération.';

  @override
  String get recoveryCodeReason =>
      'Confirmez que c’est bien vous pour créer un nouveau code de récupération';

  @override
  String get recoveryCodeNotConfirmed =>
      'Le téléphone n’a pas confirmé que c’est vous.';

  @override
  String get relaySeesTitle => 'Ce que voit le relais';

  @override
  String get relaySeesIntro =>
      'Votre contenu est chiffré sur vos téléphones. Le relais n’a jamais les clés.';

  @override
  String get relaySeesCannotHeading => 'Il ne peut pas lire';

  @override
  String get relaySeesCannotContent =>
      'Vos logements : leur nombre et leurs noms, pièces, équipements, tâches, notes, budget, intervenants et photos.';

  @override
  String get relaySeesCannotNames => 'Les noms des membres de votre foyer.';

  @override
  String get relaySeesCannotForge =>
      'Il ne peut ni modifier vos données ni ajouter un téléphone : chaque modification est signée et vérifiée.';

  @override
  String get relaySeesSeesHeading => 'Il voit en revanche';

  @override
  String get relaySeesSeesSpace =>
      'Que votre espace du foyer existe, combien de téléphones il compte, et quand un téléphone est ajouté ou retiré.';

  @override
  String get relaySeesSeesRhythm =>
      'Quand chaque téléphone se synchronise et combien (tailles arrondies) : votre activité, à peu près.';

  @override
  String get relaySeesSeesAddress =>
      'L’adresse internet de chaque téléphone, et le jeton qui sert à le réveiller.';

  @override
  String get relaySeesSeesDeleted =>
      'Qu’un logement a été supprimé, et quand, mais pas combien il en reste.';

  @override
  String get relaySeesSeesSubscription =>
      'Si vous êtes abonné, par quelle boutique d’applications, jusqu’à quand. Elle ne reçoit jamais l’identifiant de votre foyer.';

  @override
  String get relaySeesCanHeading => 'Il peut quand même';

  @override
  String get relaySeesCanHarm =>
      'Ne plus répondre, supprimer l’espace du foyer, ou retenir des modifications de sorte que deux téléphones diffèrent un temps.';

  @override
  String get relaySeesOwnServer =>
      'Pour garder tout cela chez vous, utilisez votre propre serveur HouseCairn au lieu du relais.';

  @override
  String get appLockTitle => 'Verrou de l’application';

  @override
  String get appLockSwitch => 'Verrouiller l’application';

  @override
  String get appLockOn => 'Activé';

  @override
  String get appLockOff => 'Désactivé';

  @override
  String get appLockExplain =>
      'Déverrouillage par empreinte, visage ou code du téléphone.';

  @override
  String get appLockInfo =>
      'Après le délai choisi, l’application demande votre empreinte, votre visage ou le code du téléphone. Elle masque aussi son contenu dans la liste des applications récentes. Elle n’a pas de code à elle.';

  @override
  String get appLockUnavailable =>
      'Définissez d’abord une empreinte, un visage ou un code sur le téléphone.';

  @override
  String get appLockDelayHeading => 'Redemander après';

  @override
  String get appLockDelayImmediately => 'Tout de suite';

  @override
  String get appLockDelayOneMinute => '1 minute';

  @override
  String get appLockDelayFiveMinutes => '5 minutes';

  @override
  String get appLockOnReason => 'Activer le verrou de HouseCairn';

  @override
  String get appLockOffReason => 'Désactiver le verrou de HouseCairn';

  @override
  String get appLockUnlockReason => 'Déverrouiller HouseCairn';

  @override
  String get appLockLocked => 'HouseCairn est verrouillé';

  @override
  String get appLockUnlock => 'Déverrouiller';

  @override
  String get appLockRefused =>
      'Le téléphone n’a pas confirmé que c’est vous. Réessayez.';

  @override
  String get appLockNotTurnedOn =>
      'Le verrou reste désactivé : le téléphone n’a pas confirmé que c’est vous.';

  @override
  String get appLockNotTurnedOff =>
      'Le verrou reste activé : le téléphone n’a pas confirmé que c’est vous.';

  @override
  String get secretShow => 'Afficher';

  @override
  String get secretHide => 'Masquer';

  @override
  String secretShowField(String field) {
    return 'Afficher $field';
  }

  @override
  String secretHideField(String field) {
    return 'Masquer $field';
  }

  @override
  String get secretStateHidden => 'Masqué';

  @override
  String get secretStateShown => 'Affiché';

  @override
  String homeSummary(int rooms, int late) {
    String _temp0 = intl.Intl.pluralLogic(
      rooms,
      locale: localeName,
      other: '$rooms pièces',
      one: '$rooms pièce',
    );
    String _temp1 = intl.Intl.pluralLogic(
      late,
      locale: localeName,
      other: '$late en retard',
      zero: 'rien en retard',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get navCosts => 'Coûts';

  @override
  String get tileNothingPlanned => 'Rien de prévu';

  @override
  String summaryOverdue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count choses en retard',
      one: '$count chose en retard',
    );
    return '$_temp0';
  }

  @override
  String get summaryUpToDate => 'Tout est à jour';

  @override
  String summaryWeek(int count) {
    return '$count à faire cette semaine';
  }

  @override
  String get stateOfHome => 'État du logement';

  @override
  String get todayThisWeek => 'Cette semaine';

  @override
  String get todayLater => 'Plus tard';

  @override
  String toBuyLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count articles à racheter',
      one: '$count article à racheter',
    );
    return '$_temp0';
  }

  @override
  String toBuyBefore(int count, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count articles à racheter, dont un pour « $title »',
      one: '1 article à racheter pour « $title »',
    );
    return '$_temp0';
  }

  @override
  String get stockIntro =>
      'Ce que la maison garde pour son entretien : filtres, piles, ampoules, produits.';

  @override
  String get toBuyTitle => 'À racheter';

  @override
  String get stockAllTitle => 'Tout le stock';

  @override
  String get toBuyBought => 'Acheté';

  @override
  String toBuyBoughtLabel(String name) {
    return '$name acheté';
  }

  @override
  String get toBuyAdded => 'Ajouté au stock.';

  @override
  String toBuyGet(String quantity) {
    return 'à prendre : $quantity';
  }

  @override
  String toBuyInStock(String amount) {
    return '$amount en stock';
  }

  @override
  String get toBuyRunningLow => 'Bientôt épuisé';

  @override
  String toBuyFor(String title, String day) {
    return 'Pour « $title », $day';
  }

  @override
  String get addTaskHere => 'Ajouter une tâche ici';

  @override
  String get toBuyForRoom => 'À racheter pour cette pièce';

  @override
  String get toBuyHowMany => 'Combien en avez-vous acheté ?';

  @override
  String get toBuyPutInStock => 'Remettre en stock';

  @override
  String get toBuySub =>
      'Ce qui manque, et ce que demandent les tâches des 30 prochains jours.';

  @override
  String get toBuyShare => 'Partager la liste';

  @override
  String get toBuyShareHint =>
      'Texte simple, à envoyer par message. Le foyer voit déjà la liste dans l\'appli.';

  @override
  String toBuyShareHead(String home) {
    return 'À racheter pour la maison ($home)';
  }

  @override
  String get toBuyShareSend => 'Partager';

  @override
  String get stockTabLow => 'Bientôt épuisé';

  @override
  String get taskRowLongPressHint => 'Reporter ou passer';

  @override
  String get moreDetails => 'Plus de détails';

  @override
  String get moreActions => 'Autres actions';

  @override
  String partOfProjectTitle(String title) {
    return 'Fait partie du projet : $title';
  }

  @override
  String projectTasksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tâches',
      one: '$count tâche',
    );
    return '$_temp0';
  }

  @override
  String get noTaskYet => 'Pas encore de tâche.';

  @override
  String get welcomeKicker => 'Bienvenue';

  @override
  String get promiseTitle =>
      'L\'entretien de votre maison, sans rien avoir à retenir.';

  @override
  String get promiseWhat =>
      'Ce qu\'il faut faire, pièce par pièce, au bon moment';

  @override
  String get promiseOneTap =>
      'Fait en un geste, la prochaine fois se planifie seule';

  @override
  String get promiseBuy => 'Ce qu\'il faut racheter avant d\'en manquer';

  @override
  String get createMyHome => 'Créer mon logement';

  @override
  String get seeExampleHome => 'Voir une maison d\'exemple';
}
