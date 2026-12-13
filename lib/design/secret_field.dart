// SPDX-License-Identifier: AGPL-3.0-only

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'widgets.dart';

/// A field where a secret is typed: a code of the family (invitation,
/// recovery) or the passphrase of an export (OWASP MASWE-0031).
///
/// The text is hidden at the start and the keyboard is told not to learn it:
/// no suggestions, no autocorrection, no smart punctuation, no autofill. A
/// button, Show or Hide, lets the person check what they typed. It is read
/// as "Show *name of the field*" or "Hide *name of the field*", with the
/// state, hidden or shown, as its value.
///
/// The app does not refuse the keyboards of other makers; this is what a
/// keyboard is asked, and it is up to each keyboard to respect it.
class HcSecretField extends StatefulWidget {
  const HcSecretField({
    super.key,
    this.fieldKey,
    this.toggleKey,
    required this.label,
    required this.controller,
    this.keyboardType = TextInputType.visiblePassword,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.maxLength,
    this.maxLinesShown = 1,
    this.onChanged,
    this.onSubmitted,
  });

  /// The key of the [TextField], the one the tests and the screens look for.
  final Key? fieldKey;

  /// The key of the Show / Hide button.
  final Key? toggleKey;

  /// The label above the field, and the name the button is read with.
  final String label;
  final TextEditingController controller;

  /// `visiblePassword` asks for a plain keyboard of letters and digits, with
  /// no suggestions on either platform; a number pad for a code of digits.
  final TextInputType keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final int? maxLength;

  /// The lines of the field once the text is shown; hidden, a field has one
  /// line (a hidden text cannot be multiline).
  final int maxLinesShown;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<HcSecretField> createState() => _HcSecretFieldState();
}

class _HcSecretFieldState extends State<HcSecretField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return HcField(
      label: widget.label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: widget.fieldKey,
            controller: widget.controller,
            obscureText: _hidden,
            enableSuggestions: false,
            autocorrect: false,
            smartDashesType: SmartDashesType.disabled,
            smartQuotesType: SmartQuotesType.disabled,
            enableIMEPersonalizedLearning: false,
            keyboardType: widget.keyboardType,
            textCapitalization: widget.textCapitalization,
            textInputAction: widget.textInputAction,
            maxLength: widget.maxLength,
            maxLines: _hidden ? 1 : widget.maxLinesShown,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Semantics(
              button: true,
              label: _hidden
                  ? l10n.secretShowField(widget.label)
                  : l10n.secretHideField(widget.label),
              value: _hidden ? l10n.secretStateHidden : l10n.secretStateShown,
              excludeSemantics: true,
              onTap: () => setState(() => _hidden = !_hidden),
              child: TextButton(
                key: widget.toggleKey,
                onPressed: () => setState(() => _hidden = !_hidden),
                child: Text(_hidden ? l10n.secretShow : l10n.secretHide),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
