// SPDX-License-Identifier: AGPL-3.0-only

import 'package:cupertino_ui/cupertino_ui.dart' show showCupertinoModalPopup;
import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';

import '../design/icons.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/stock.dart' as stock;
import '../l10n/app_localizations.dart';

/// The sheet of Bought, as the mock-up draws it: the article, the quantity
/// got (the one proposed to start with), Put back in stock, Close. The sheet
/// of iOS from the bottom on an iPhone, the bottom sheet of Material on
/// Android (docs/adr/0022). It gives back the quantity, or `null` when it is
/// closed with its button, a swipe down, a tap outside or the back of the
/// system.
Future<Decimal?> showBoughtSheet(
  BuildContext context, {
  required String name,
  required Decimal proposed,
}) => showHcSheet<Decimal>(
  context,
  (context) => BoughtSheet(name: name, proposed: proposed),
);

/// Shows [sheet] as the mock-up's sheets are: the sheet of iOS from the bottom
/// on an iPhone, the bottom sheet of Material on Android, over the bar too.
Future<T?> showHcSheet<T>(BuildContext context, WidgetBuilder sheet) {
  if (hcCupertino(Theme.of(context).platform)) {
    return showCupertinoModalPopup<T>(
      context: context,
      useRootNavigator: true,
      builder: (BuildContext context) =>
          Material(type: MaterialType.transparency, child: sheet(context)),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: HcColors.surface,
    builder: sheet,
  );
}

class BoughtSheet extends StatefulWidget {
  const BoughtSheet({super.key, required this.name, required this.proposed});

  final String name;
  final Decimal proposed;

  @override
  State<BoughtSheet> createState() => _BoughtSheetState();
}

class _BoughtSheetState extends State<BoughtSheet> {
  late final _quantity = TextEditingController(
    text: stock.plain(widget.proposed),
  );
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_form.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(stock.parseQuantity(_quantity.text));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ColoredBox(
      key: const Key('bought-sheet'),
      color: HcColors.surface,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          // Above the keyboard.
          padding: EdgeInsets.fromLTRB(
            HcSpace.s4,
            HcSpace.s4,
            HcSpace.s4,
            HcSpace.s4 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The article in small capitals above the question, as the
                // mock-up has it.
                Semantics(
                  header: true,
                  child: Text(
                    widget.name.toUpperCase(),
                    semanticsLabel: widget.name,
                    key: const Key('bought-sheet-title'),
                    style: HcText.sectionHeading.copyWith(
                      color: HcColors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(height: HcSpace.s3),
                HcField(
                  label: l10n.toBuyHowMany,
                  child: TextFormField(
                    key: const Key('bought-quantity'),
                    controller: _quantity,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _save(),
                    validator: (text) {
                      final value = stock.parseQuantity(text ?? '');
                      if (value == null) return l10n.errQuantityInvalid;
                      if (value <= Decimal.zero) {
                        return l10n.errQuantityNotPositive;
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: HcSpace.s3),
                FilledButton.icon(
                  key: const Key('bought-save'),
                  onPressed: _save,
                  icon: const HcIcon(HcIcons.check),
                  label: Text(l10n.toBuyPutInStock),
                ),
                const SizedBox(height: HcSpace.s2),
                OutlinedButton(
                  key: const Key('bought-close'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.addSheetClose),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
