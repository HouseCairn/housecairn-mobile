// SPDX-License-Identifier: AGPL-3.0-only

// The home of the App Store screenshots (docs/store-screenshots.md): an
// invented house, its rooms, tasks late, due and to come, a stock with what
// is to buy, and a project under way. Nothing in it is real: no person, no
// address, no brand. The words of the data are given in English and French;
// those of the app come from its ARB files.

import 'package:housecairn_mobile/data/repository.dart';

/// The words of the demo home in one language.
class DemoWords {
  const DemoWords({
    required this.home,
    required this.kitchen,
    required this.living,
    required this.bathroom,
    required this.bedroom,
    required this.hallway,
    required this.utility,
    required this.garden,
    required this.boiler,
    required this.hood,
    required this.coffee,
    required this.dishwasher,
    required this.ventilation,
    required this.heatingEngineer,
    required this.painter,
    required this.serviceBoiler,
    required this.cleanHood,
    required this.testAlarm,
    required this.descale,
    required this.leaves,
    required this.bleed,
    required this.ventFilters,
    required this.gutters,
    required this.dishwasherFilter,
    required this.shower,
    required this.mattress,
    required this.washWalls,
    required this.paintCeiling,
    required this.paintWalls,
    required this.battery,
    required this.greaseFilter,
    required this.waterFilter,
    required this.bulbs,
    required this.salt,
    required this.ventFilter,
    required this.repaint,
    required this.repaintGoal,
    required this.paint,
    required this.tools,
    required this.labour,
  });

  final String home;
  final String kitchen, living, bathroom, bedroom, hallway, utility, garden;
  final String boiler, hood, coffee, dishwasher, ventilation;
  final String heatingEngineer, painter;
  final String serviceBoiler, cleanHood, testAlarm, descale, leaves, bleed;
  final String ventFilters, gutters, dishwasherFilter, shower, mattress;
  final String washWalls, paintCeiling, paintWalls;
  final String battery, greaseFilter, waterFilter, bulbs, salt, ventFilter;
  final String repaint, repaintGoal, paint, tools, labour;
}

const demoWords = {
  'en': DemoWords(
    home: 'Linden House',
    kitchen: 'Kitchen',
    living: 'Living room',
    bathroom: 'Bathroom',
    bedroom: 'Bedroom',
    hallway: 'Hallway',
    utility: 'Utility room',
    garden: 'Garden',
    boiler: 'Gas boiler',
    hood: 'Cooker hood',
    coffee: 'Espresso machine',
    dishwasher: 'Dishwasher',
    ventilation: 'Ventilation unit',
    heatingEngineer: 'Heating engineer',
    painter: 'Painter',
    serviceBoiler: 'Service the boiler',
    cleanHood: 'Clean the cooker hood filter',
    testAlarm: 'Test the smoke alarm',
    descale: 'Descale the espresso machine',
    leaves: 'Rake the leaves',
    bleed: 'Bleed the radiators',
    ventFilters: 'Change the ventilation filters',
    gutters: 'Clear the gutters',
    dishwasherFilter: 'Clean the dishwasher filter',
    shower: 'Reseal the shower',
    mattress: 'Turn the mattress',
    washWalls: 'Wash the walls',
    paintCeiling: 'Paint the ceiling',
    paintWalls: 'Paint the walls, two coats',
    battery: '9 V battery',
    greaseFilter: 'Cooker hood grease filter',
    waterFilter: 'Espresso machine water filter',
    bulbs: 'LED bulb E27',
    salt: 'Dishwasher salt',
    ventFilter: 'Ventilation filter G4',
    repaint: 'Repaint the living room',
    repaintGoal: 'Walls and ceiling in a warm white, before the holidays.',
    paint: 'Paint, 10 L',
    tools: 'Rollers, brushes and tape',
    labour: 'Ceiling, by the painter',
  ),
  'fr': DemoWords(
    home: 'Maison des Tilleuls',
    kitchen: 'Cuisine',
    living: 'Séjour',
    bathroom: 'Salle de bains',
    bedroom: 'Chambre',
    hallway: 'Entrée',
    utility: 'Buanderie',
    garden: 'Jardin',
    boiler: 'Chaudière gaz',
    hood: 'Hotte',
    coffee: 'Machine à expresso',
    dishwasher: 'Lave-vaisselle',
    ventilation: 'VMC',
    heatingEngineer: 'Chauffagiste',
    painter: 'Peintre',
    serviceBoiler: 'Entretien de la chaudière',
    cleanHood: 'Nettoyer le filtre de la hotte',
    testAlarm: 'Tester le détecteur de fumée',
    descale: 'Détartrer la machine à expresso',
    leaves: 'Ramasser les feuilles',
    bleed: 'Purger les radiateurs',
    ventFilters: 'Changer les filtres de la VMC',
    gutters: 'Nettoyer les gouttières',
    dishwasherFilter: 'Nettoyer le filtre du lave-vaisselle',
    shower: 'Refaire le joint de la douche',
    mattress: 'Retourner le matelas',
    washWalls: 'Lessiver les murs',
    paintCeiling: 'Peindre le plafond',
    paintWalls: 'Peindre les murs, deux couches',
    battery: 'Pile 9 V',
    greaseFilter: 'Filtre à graisse de hotte',
    waterFilter: 'Filtre à eau de la machine',
    bulbs: 'Ampoule LED E27',
    salt: 'Sel pour lave-vaisselle',
    ventFilter: 'Filtre de VMC G4',
    repaint: 'Repeindre le séjour',
    repaintGoal: 'Murs et plafond en blanc chaud, avant les fêtes.',
    paint: 'Peinture, 10 L',
    tools: 'Rouleaux, pinceaux et adhésif',
    labour: 'Plafond, par le peintre',
  ),
};

/// What the screenshots open, once the demo home is written.
class DemoHome {
  DemoHome._(this.home, this.kitchen, this.project);

  final String home;
  final String kitchen;
  final String project;

  /// Writes the demo home in [locale] into [r] and returns what the
  /// screenshots open. The day is the one of the repository's clock.
  static Future<DemoHome> create(Repository r, String locale) async {
    final w = demoWords[locale]!;
    final today = r.today();
    final home = await r.createHome(name: w.home);

    var position = 0;
    Future<String> room(String name, String kind) =>
        r.createRoom(home, name: name, kind: kind, position: position++);
    final kitchen = await room(w.kitchen, 'kitchen');
    final living = await room(w.living, 'living');
    final bathroom = await room(w.bathroom, 'bathroom');
    final bedroom = await room(w.bedroom, 'bedroom');
    final hallway = await room(w.hallway, 'hallway');
    final utility = await room(w.utility, 'utility');
    final garden = await room(w.garden, 'outdoor');

    final boiler = await r.createItem(home, roomId: utility, name: w.boiler);
    final hood = await r.createItem(home, roomId: kitchen, name: w.hood);
    final coffee = await r.createItem(home, roomId: kitchen, name: w.coffee);
    final dishwasher = await r.createItem(
      home,
      roomId: kitchen,
      name: w.dishwasher,
    );
    final ventilation = await r.createItem(
      home,
      roomId: utility,
      name: w.ventilation,
    );

    final heating = await r.createContractor(
      home,
      name: w.heatingEngineer,
      trade: 'heating_engineer',
    );
    final painter = await r.createContractor(
      home,
      name: w.painter,
      trade: 'painter',
    );

    Future<String> task(
      String title,
      int inDays, {
      String repeat = 'fixed',
      String unit = 'month',
      int every = 1,
      String? roomId,
      String? itemId,
      String? contractorId,
      int? minutes,
    }) => r.createTask(
      home,
      TaskInput(
        title: title,
        dueOn: today.addDays(inDays),
        repeatMode: repeat,
        repeatUnit: unit,
        repeatInterval: every,
        roomId: roomId,
        itemId: itemId,
        contractorId: contractorId,
        estimatedMinutes: minutes,
      ),
    );

    await task(
      w.serviceBoiler,
      -6,
      unit: 'year',
      roomId: utility,
      itemId: boiler,
      contractorId: heating,
      minutes: 60,
    );
    final cleanHood = await task(
      w.cleanHood,
      -2,
      repeat: 'after_last',
      every: 3,
      roomId: kitchen,
      itemId: hood,
      minutes: 20,
    );
    final testAlarm = await task(
      w.testAlarm,
      0,
      every: 6,
      roomId: hallway,
      minutes: 5,
    );
    final descale = await task(
      w.descale,
      2,
      repeat: 'after_last',
      every: 3,
      roomId: kitchen,
      itemId: coffee,
      minutes: 15,
    );
    await task(
      w.leaves,
      3,
      repeat: 'after_last',
      unit: 'week',
      roomId: garden,
      minutes: 45,
    );
    await task(
      w.dishwasherFilter,
      5,
      repeat: 'after_last',
      every: 1,
      roomId: kitchen,
      itemId: dishwasher,
      minutes: 10,
    );
    await task(w.bleed, 8, unit: 'year', roomId: living, minutes: 30);
    final ventFilters = await task(
      w.ventFilters,
      12,
      every: 6,
      roomId: utility,
      itemId: ventilation,
      minutes: 20,
    );
    await task(w.gutters, 20, unit: 'year', roomId: garden, minutes: 90);
    await task(w.shower, 26, unit: 'year', roomId: bathroom, minutes: 60);
    await task(
      w.mattress,
      17,
      repeat: 'after_last',
      every: 6,
      roomId: bedroom,
      minutes: 10,
    );

    // The stock: two articles running low, two that tasks soon need, and
    // two with enough of them.
    Future<String> article(
      String name, {
      required String unit,
      required String threshold,
      required String price,
      required String level,
      List<String> rooms = const [],
      List<String> items = const [],
    }) async {
      final id = await r.addArticle(
        home,
        ArticleInput(
          name: name,
          unit: unit,
          threshold: threshold,
          unitPrice: price,
          roomIds: rooms,
          itemIds: items,
        ),
      );
      if (level != '0') {
        await r.recordMovement(id, kind: 'entry', quantity: level);
      }
      return id;
    }

    final battery = await article(
      w.battery,
      unit: 'piece',
      threshold: '2',
      price: '3.90',
      level: '1',
      rooms: [hallway],
    );
    final grease = await article(
      w.greaseFilter,
      unit: 'piece',
      threshold: '',
      price: '14.90',
      level: '0',
      items: [hood],
    );
    final water = await article(
      w.waterFilter,
      unit: 'piece',
      threshold: '1',
      price: '7.90',
      level: '1',
      items: [coffee],
    );
    final vent = await article(
      w.ventFilter,
      unit: 'piece',
      threshold: '',
      price: '24.50',
      level: '0',
      items: [ventilation],
    );
    await article(
      w.bulbs,
      unit: 'piece',
      threshold: '2',
      price: '4.50',
      level: '6',
      rooms: [utility],
    );
    await article(
      w.salt,
      unit: 'kilogram',
      threshold: '1',
      price: '1.20',
      level: '4',
      items: [dishwasher],
    );
    await r.saveMaterial(testAlarm, battery, '1');
    await r.saveMaterial(cleanHood, grease, '1');
    await r.saveMaterial(descale, water, '1');
    await r.saveMaterial(ventFilters, vent, '2');

    // A project under way, with its budget, what is paid and a quote.
    final project = await r.createProject(
      home,
      ProjectInput(
        title: w.repaint,
        goal: w.repaintGoal,
        status: 'in_progress',
        roomIds: [living],
      ),
    );
    for (final (title, inDays, minutes) in [
      (w.washWalls, 1, 120),
      (w.paintCeiling, 4, 240),
      (w.paintWalls, 6, 360),
    ]) {
      await r.addProjectTask(
        project,
        TaskInput(
          title: title,
          dueOn: today.addDays(inDays),
          roomId: living,
          estimatedMinutes: minutes,
        ),
      );
    }
    await r.createLine(
      project,
      LineInput(
        label: w.paint,
        nature: 'material',
        planned: '320',
        paid: '289.80',
      ),
    );
    await r.createLine(
      project,
      LineInput(
        label: w.tools,
        nature: 'material',
        planned: '60',
        paid: '47.35',
      ),
    );
    final labour = await r.createLine(
      project,
      LineInput(label: w.labour, nature: 'labour', planned: '650'),
    );
    await r.createQuote(
      project,
      QuoteInput(
        contractorId: painter,
        amount: '640',
        issuedOn: today.addDays(-20),
        status: 'accepted',
        budgetLineId: labour,
      ),
    );

    await r.chooseHome(home);
    return DemoHome._(home, kitchen, project);
  }
}
