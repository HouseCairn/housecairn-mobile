// SPDX-License-Identifier: AGPL-3.0-only

import 'package:material_ui/material_ui.dart';

import '../data/database.dart' show HomeRow;
import '../design/adaptive.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/app_localizations.dart';
import '../sync/server_address.dart';
import '../sync/server_http.dart';
import '../sync/server_sign_in.dart';
import '../sync/server_transport.dart';
import 'backup_rows.dart' show openExport;
import 'state.dart';

/// The words of why connecting to a server failed.
String serverProblem(AppLocalizations l10n, Object error) => switch (error) {
  SignInException(error: SignInError.tooOld) => l10n.serverTooOld(
    minimumServerVersion,
  ),
  ServerStopped(reason: ServerStop.tooOld) => l10n.serverTooOld(
    minimumServerVersion,
  ),
  SignInException(error: SignInError.mobileAppOff) ||
  ServerStopped(reason: ServerStop.mobileAppOff) => l10n.serverMobileAppOff,
  SignInException(error: SignInError.cancelled) => l10n.serverSignInCancelled,
  SignInException() => l10n.serverSignInFailed,
  ServerStopped(reason: ServerStop.insecureTransport) =>
    l10n.serverInsecureRefused,
  ServerStopped(reason: ServerStop.disconnected) => l10n.serverDisconnected,
  ServerStopped(reason: ServerStop.updateApp) => l10n.serverUpdateApp,
  ServerHttpException(failure: ServerHttpFailure.certificate) =>
    l10n.serverCertificate,
  ServerHttpException(failure: ServerHttpFailure.otherHost) =>
    l10n.serverOtherHost,
  _ => l10n.serverUnreachable,
};

/// The words of why a move to a server failed: the server refused the homes
/// of this phone (lot 4c), or [serverProblem].
String homesProblem(AppLocalizations l10n, Object error) => switch (error) {
  HomeRefused(code: 'cannot_create_homes') => l10n.serverCannotCreateHomes,
  HomeRefused() => l10n.serverHomesRefused,
  _ => serverProblem(l10n, error),
};

/// The confirmation typed before the homes of this phone are removed for
/// the server's (docs/adr/0010, "Moving from one way to another"): the
/// button stays off until the word is typed.
class _RemoveHomesDialog extends StatefulWidget {
  const _RemoveHomesDialog({required this.names});

  final List<String> names;

  @override
  State<_RemoveHomesDialog> createState() => _RemoveHomesDialogState();
}

class _RemoveHomesDialogState extends State<_RemoveHomesDialog> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final word = l10n.serverRemoveWord;
    final matches = _typed.text.trim().toLowerCase() == word.toLowerCase();
    return HcDialog(
      key: const Key('server-remove-confirm'),
      // Scrolls at large text scales: the field and the buttons stay reachable.
      scrollable: true,
      title: l10n.serverRemoveTitle,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.serverRemoveText(word, widget.names.join(', '))),
          const SizedBox(height: HcSpace.s4),
          HcField(
            label: l10n.serverRemoveLabel,
            child: TextField(
              key: const Key('server-remove-word'),
              controller: _typed,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
      actions: [
        HcDialogAction(
          key: const Key('server-remove-cancel'),
          label: l10n.cancel,
          kind: HcDialogKind.cancel,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        HcDialogAction(
          key: const Key('server-remove-go'),
          label: l10n.serverRemoveConfirm,
          kind: HcDialogKind.danger,
          onPressed: matches ? () => Navigator.of(context).pop(true) : null,
        ),
      ],
    );
  }
}

/// The second screen of the third way (docs/adr/0010): the server's
/// address, then the sign-in in the system browser. `http://` is taken only
/// towards a local IP literal, after a warning (docs/protocol.md section
/// 2.10).
class ServerAddressScreen extends StatefulWidget {
  const ServerAddressScreen({super.key});

  @override
  State<ServerAddressScreen> createState() => _ServerAddressScreenState();
}

class _ServerAddressScreenState extends State<ServerAddressScreen> {
  final _text = TextEditingController();
  String? _error;
  ServerAddress? _plainHttp;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _continue({bool plainHttpAccepted = false}) async {
    final l10n = AppLocalizations.of(context);
    final (address, error) = ServerAddress.parse(_text.text);
    if (address == null) {
      setState(() {
        _plainHttp = null;
        _error = error == ServerAddressError.httpNeedsLocalIp
            ? l10n.serverHttpNeedsLocalIp
            : l10n.serverAddressInvalid;
      });
      return;
    }
    if (address.plainHttp && !plainHttpAccepted) {
      setState(() {
        _error = null;
        _plainHttp = address;
      });
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    final state = AppScope.of(context);
    final navigator = Navigator.of(context);
    try {
      await state.signInToServer(address);
      final homes = await state.serverHomesOffered(address);
      // The empty phone of the first start, facing homes of the server: it
      // is treated as empty (docs/adr/0022). With no home on the server the
      // phone's own home is what it can send.
      final fresh = homes.isNotEmpty && await state.phoneIsFresh();
      if (!mounted) return;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => ServerConfirmScreen(
            address: address,
            homes: homes,
            freshPhone: fresh,
          ),
        ),
      );
    } on Object catch (e) {
      if (mounted) setState(() => _error = serverProblem(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.wayServerTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(HcSpace.s4),
          children: [
            Text(l10n.serverAddressHelp, style: HcText.body),
            const SizedBox(height: HcSpace.s4),
            HcField(
              label: l10n.serverAddressLabel,
              child: TextField(
                key: const Key('server-address'),
                controller: _text,
                keyboardType: TextInputType.url,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.go,
                decoration: InputDecoration(
                  hintText: 'https://housecairn.example.com',
                  errorText: _error,
                  errorMaxLines: 4,
                ),
                onSubmitted: (_) => _continue(),
              ),
            ),
            if (_plainHttp != null) ...[
              const SizedBox(height: HcSpace.s4),
              HcCard(
                child: Padding(
                  padding: const EdgeInsets.all(HcSpace.s4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        key: const Key('server-http-warning'),
                        l10n.serverHttpWarning,
                        style: HcText.body,
                      ),
                      const SizedBox(height: HcSpace.s3),
                      OutlinedButton(
                        key: const Key('server-http-continue'),
                        onPressed: _busy
                            ? null
                            : () => _continue(plainHttpAccepted: true),
                        child: Text(l10n.serverHttpContinue),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: HcSpace.s4),
            if (_busy) ...[
              Text(l10n.serverSigningIn, style: HcText.body),
              const SizedBox(height: HcSpace.s3),
            ],
            FilledButton(
              key: const Key('server-sign-in'),
              onPressed: _busy || _plainHttp != null ? null : _continue,
              child: Text(l10n.serverSignIn),
            ),
          ],
        ),
      ),
    );
  }
}

/// The confirmation before anything of the homes is sent or received: it
/// names the server and says what it gets (docs/adr/0010, "What the screen
/// says"), with the homes the access covers. With [reconnect], after a new
/// sign-in to the server in use: it also names the homes of the phone the
/// new access no longer covers, Connect stores the new access and resumes
/// the sync where it was, and leaving otherwise forgets the new access only.
class ServerConfirmScreen extends StatefulWidget {
  const ServerConfirmScreen({
    super.key,
    required this.address,
    required this.homes,
    this.reconnect = false,
    this.freshPhone = false,
  });

  final ServerAddress address;
  final List<ServerHome> homes;
  final bool reconnect;

  /// The phone is the empty one of the first start (its only home is the one
  /// just named, with nothing in it): the screen is that of an empty phone,
  /// and Connect brings the server's homes in place of that home.
  final bool freshPhone;

  @override
  State<ServerConfirmScreen> createState() => _ServerConfirmScreenState();
}

class _ServerConfirmScreenState extends State<ServerConfirmScreen> {
  bool _busy = false;
  String? _error;

  /// Runs [move], then goes back to the app; its failure is said on the
  /// screen, and the person may try again or cancel.
  Future<void> _run(Future<void> Function(AppState state) move) async {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await move(state);
      navigator.popUntil((route) => route.isFirst);
    } on Object catch (e) {
      if (mounted) setState(() => _error = homesProblem(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connect() => _run(
    (state) => widget.reconnect
        ? state.confirmSignInAgain()
        : widget.freshPhone
        // The home just named is empty: it goes, the server's come.
        ? state.keepServerHomes(widget.address)
        : state.startServer(widget.address),
  );

  /// "Keep this phone's homes": they are created on the server and sent.
  Future<void> _keepPhone() =>
      _run((state) => state.sendHomesToServer(widget.address));

  /// "Keep the server's homes": an export is offered, then the word typed,
  /// then the homes of the phone are removed and the server's come.
  Future<void> _keepServer() async {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    final export = await showHcDialog<bool>(
      context,
      (context) => HcDialog(
        key: const Key('server-offer-export'),
        scrollable: true,
        title: l10n.serverKeepServer,
        content: Text(l10n.serverExportFirst),
        actions: [
          HcDialogAction(
            key: const Key('server-export-cancel'),
            label: l10n.cancel,
            kind: HcDialogKind.cancel,
            onPressed: () => Navigator.of(context).pop(),
          ),
          HcDialogAction(
            key: const Key('server-export-skip'),
            label: l10n.serverExportSkip,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          HcDialogAction(
            key: const Key('server-export'),
            label: l10n.serverExportNow,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (export == null || !mounted) return;
    if (export) {
      await openExport(context);
      if (!mounted) return;
    }
    final names = [for (final h in state.homes) h.name];
    final go = await showHcDialog<bool>(
      context,
      (_) => _RemoveHomesDialog(names: names),
    );
    if (go != true || !mounted) return;
    await _run((state) => state.keepServerHomes(widget.address));
  }

  Future<void> _cancel() async {
    final state = AppScope.of(context);
    final navigator = Navigator.of(context);
    // A new sign-in to the server in use is dropped by the screen that
    // opened this one, whatever way the person leaves it.
    if (!widget.reconnect) await state.forgetServer(widget.address);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final offered = {for (final h in widget.homes) h.id};
    final leaving = widget.reconnect
        ? [
            for (final h in AppScope.of(context).homes)
              if (!offered.contains(h.id)) h.name,
          ]
        : const <String>[];
    // The homes of this phone, on a move from the first way (lot 4c): kept
    // on the server, or removed for the server's when it has some.
    final mine = widget.reconnect || widget.freshPhone
        ? const <HomeRow>[]
        : AppScope.of(context).homes;
    final both = mine.isNotEmpty && widget.homes.isNotEmpty;
    final buttons = [
      if (mine.isEmpty)
        FilledButton(
          key: const Key('server-connect'),
          onPressed: _busy || widget.homes.isEmpty ? null : _connect,
          child: Text(l10n.serverConnect),
        )
      else if (!both)
        FilledButton(
          key: const Key('server-send-homes'),
          onPressed: _busy ? null : _keepPhone,
          child: Text(l10n.serverSendHomes),
        )
      else ...[
        FilledButton(
          key: const Key('server-keep-phone'),
          onPressed: _busy ? null : _keepPhone,
          child: Text(l10n.serverKeepPhone),
        ),
        const SizedBox(height: HcSpace.s2),
        OutlinedButton(
          key: const Key('server-keep-server'),
          onPressed: _busy ? null : _keepServer,
          child: Text(l10n.serverKeepServer),
        ),
      ],
      const SizedBox(height: HcSpace.s2),
      TextButton(
        key: const Key('server-cancel'),
        onPressed: _busy ? null : _cancel,
        child: Text(l10n.serverCancel),
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.serverConfirmTitle)),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(HcSpace.s4),
                children: [
                  Text(
                    widget.address.display,
                    key: const Key('server-confirm-address'),
                    style: HcText.cardTitle,
                  ),
                  if (widget.address.plainHttp) ...[
                    const SizedBox(height: HcSpace.s2),
                    HcPill(l10n.serverNotEncrypted, tone: HcPillTone.warning),
                  ],
                  const SizedBox(height: HcSpace.s3),
                  Text(
                    l10n.serverSeesEverything,
                    key: const Key('server-sees-everything'),
                    style: HcText.body,
                  ),
                  const SizedBox(height: HcSpace.s4),
                  if (widget.homes.isNotEmpty || mine.isEmpty)
                    HcSectionHeading(l10n.serverHomesHeading),
                  if (widget.homes.isEmpty && mine.isEmpty)
                    HcEmpty(l10n.serverNoHomes)
                  else if (widget.homes.isNotEmpty)
                    HcCardList(
                      children: [
                        for (final home in widget.homes)
                          HcRow(
                            key: Key('server-home-${home.id}'),
                            title: home.name,
                            text: home.members.map((m) => m.name).join(', '),
                            pills: [
                              if (home.readOnly) HcPill(l10n.serverReadOnly),
                            ],
                          ),
                      ],
                    ),
                  if (mine.isNotEmpty) ...[
                    const SizedBox(height: HcSpace.s4),
                    HcSectionHeading(l10n.serverPhoneHomesHeading),
                    HcCardList(
                      children: [
                        for (final home in mine)
                          HcRow(
                            key: Key('server-phone-home-${home.id}'),
                            title: home.name,
                          ),
                      ],
                    ),
                  ],
                  if (both) ...[
                    const SizedBox(height: HcSpace.s3),
                    Text(
                      l10n.serverBothSides,
                      key: const Key('server-both-sides'),
                      style: HcText.body,
                    ),
                  ],
                  if (leaving.isNotEmpty) ...[
                    const SizedBox(height: HcSpace.s3),
                    Text(
                      l10n.settingsServerReconnectDropped(leaving.join(', ')),
                      key: const Key('server-reconnect-dropped'),
                      style: HcText.body.copyWith(color: HcColors.warning),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: HcSpace.s3),
                    Text(
                      _error!,
                      style: HcText.body.copyWith(color: HcColors.danger),
                    ),
                  ],
                  // With homes on the phone, the choices scroll with the two
                  // lists: the largest text keeps them in reach, after the
                  // sentence that says what each does.
                  if (mine.isNotEmpty) ...[
                    const SizedBox(height: HcSpace.s4),
                    ...buttons,
                  ],
                ],
              ),
            ),
            if (mine.isEmpty)
              Padding(
                padding: const EdgeInsets.all(HcSpace.s4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: buttons,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
