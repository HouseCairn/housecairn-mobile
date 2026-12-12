// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:math' show Random;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/crypto.dart';
import '../data/repository.dart';
import '../design/info.dart';
import '../design/qr_code.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/app_localizations.dart';
import '../sync/crypto/keys.dart';
import '../sync/crypto/wire.dart';
import '../sync/family/family_space.dart';
import '../sync/family/invitation.dart';
import '../sync/family/membership.dart';
import '../sync/family/recovery.dart';
import '../sync/family/relay_transport.dart' show RelayPaymentRequired;
import '../sync/family/space_relay.dart';
import '../sync/server_http.dart';

// The screens of the family (lot 5b2d, docs/plan.md lot 5): invite a phone
// with the QR code and the six-digit code, join, the phones of the family
// and the removal of one, the recovery code shown once and typed again.
// They work on the classes of `lib/sync/family` through a [SpaceRelay];
// Settings leads to them since lot 6e3 (`family_setup.dart`).
// No code, passphrase or key is ever logged or put in a message: an error
// says what went wrong, never with what value.

/// What a family screen needs of this phone: its keys and device id, the
/// relay and its address, and the repository the member of this phone is
/// kept in.
class FamilyContext {
  const FamilyContext({
    required this.crypto,
    required this.relay,
    required this.relayAddress,
    required this.repo,
    required this.deviceId,
    required this.keys,
    required this.now,
    this.relayOf,
  });

  final Crypto crypto;
  final SpaceRelay relay;

  /// The client of the relay for another identity (the recovery member
  /// during a recovery): over HTTP each holds the token of its own device.
  /// `null` uses [relay] (the in-memory relay of the tests).
  final SpaceRelay Function(Uint8List id, DeviceKeys keys)? relayOf;
  final String relayAddress;
  final Repository repo;
  final Uint8List deviceId;
  final DeviceKeys keys;
  final DateTime Function() now;

  /// Starts a space with this phone as its admin. Returns the phone and the
  /// recovery code to show once ([RecoveryCodeScreen]). The genesis names
  /// no member: a member this phone already chose is kept, and without one
  /// the person chooses it in [WhoAreYouScreen] ([needsOwnMember]), which
  /// `RelayAddressScreen` shows after the recovery code (lot 6e3).
  Future<(FamilyDevice, RecoveryCode)> start() =>
      FamilyDevice.create(crypto, relay, id: deviceId, keys: keys, now: now);

  /// Sets the member of this phone to the one its device has in the log
  /// (the `member` of its `add` record), so that what it marks done names
  /// it (`completed_by_id`). A device the log names no member for (the
  /// genesis, a phone added without one, a recovered phone) leaves the
  /// member of this phone as it is.
  Future<void> keepOwnMember(FamilyDevice device) async {
    final member = device.state.device(device.id)?.member;
    if (member != null) {
      await repo.setOwnMember(member, space: b64(device.space));
    }
  }

  /// Whether this phone has no member yet, one of the family's: then
  /// `RelayAddressScreen` shows [WhoAreYouScreen] at the end of a start, a
  /// join or a recovery (lot 6e3).
  Future<bool> needsOwnMember() async => await repo.ownMember() == null;
}

/// "Who are you?": the person picks their member among those of the
/// family, or adds one by first name, and that member becomes the member
/// of this phone ([Repository.setOwnMember]): what this phone marks done
/// names it. For a phone that has none ([FamilyContext.needsOwnMember]),
/// after a space is started, joined or recovered (`RelayAddressScreen`, lot
/// 6e3). [onChosen] gets its id.
class WhoAreYouScreen extends StatefulWidget {
  const WhoAreYouScreen({
    super.key,
    required this.repo,
    required this.onChosen,
    this.skippable = false,
  });

  final Repository repo;
  final void Function(String memberId) onChosen;

  /// The person may go back without choosing: when the screen is offered
  /// at the opening or from Settings, not at the end of a start, a join or
  /// a recovery.
  final bool skippable;

  @override
  State<WhoAreYouScreen> createState() => _WhoAreYouScreenState();
}

class _WhoAreYouScreenState extends State<WhoAreYouScreen> {
  final _name = TextEditingController();
  List<FamilyMember> _members = const [];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final members = await widget.repo.members();
    if (mounted) setState(() => _members = members);
  }

  Future<void> _choose(String id) async {
    await widget.repo.setOwnMember(id);
    widget.onChosen(id);
  }

  /// The member [_add] created and the name it was created for, kept when
  /// choosing it failed, so that a new try with the same name does not
  /// create a second one.
  (String, String)? _created;

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final name = _name.text.trim();
      var created = _created;
      if (created == null || created.$2 != name) {
        created = (await widget.repo.addMember(_name.text), name);
        _created = created;
      }
      await _choose(created.$1);
    } on Refused catch (e) {
      if (mounted) {
        setState(
          () => _error = e.reason == Refusal.tooLong
              ? l10n.whoAreYouNameTooLong
              : l10n.whoAreYouNameRequired,
        );
      }
    } on Object {
      if (mounted) setState(() => _error = l10n.familyFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: widget.skippable,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.whoAreYouTitle),
          automaticallyImplyLeading: widget.skippable,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(HcSpace.s4),
            children: [
              Text(l10n.whoAreYouHelp, style: HcText.body),
              if (_members.isNotEmpty) ...[
                const SizedBox(height: HcSpace.s4),
                HcCardList(
                  children: [
                    for (final m in _members)
                      HcRow(
                        key: Key('who-member-${m.id}'),
                        title: m.name,
                        onTap: _busy ? null : () => _choose(m.id),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: HcSpace.s4),
              HcField(
                label: l10n.whoAreYouNewLabel,
                child: TextField(
                  key: const Key('who-new-name'),
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  onSubmitted: (_) => _add(),
                ),
              ),
              const SizedBox(height: HcSpace.s3),
              FilledButton(
                key: const Key('who-add'),
                onPressed: _busy ? null : _add,
                child: Text(l10n.whoAreYouAdd),
              ),
              _errorLine(_error),
            ],
          ),
        ),
      ),
    );
  }
}

/// The words of why a family step failed, without any value of it.
String familyProblem(AppLocalizations l10n, Object error) => switch (error) {
  WrongCode() => l10n.familyWrongCode,
  ServerHttpException(failure: ServerHttpFailure.unreachable) =>
    l10n.familyRelayUnreachable,
  RelayRefused(code: 'not_found') => l10n.familyNotFound,
  // The space is not paid (lot 7): the screen of the subscription says more.
  RelayPaymentRequired() => l10n.familySyncReadOnly,
  RelayRefused() => l10n.familyRelayRefused,
  FormatRejected() => l10n.familyDamaged,
  _ => l10n.familyFailed,
};

Widget _errorLine(String? text) => text == null
    ? const SizedBox.shrink()
    : Padding(
        padding: const EdgeInsets.only(top: HcSpace.s3),
        child: Text(
          text,
          key: const Key('family-error'),
          style: HcText.body.copyWith(color: HcColors.danger),
        ),
      );

/// The six-digit code, large, as both phones show it.
class _BigCode extends StatelessWidget {
  const _BigCode(this.code, {super.key});

  final String code;

  @override
  Widget build(BuildContext context) => Text(
    '${code.substring(0, 3)} ${code.substring(3)}',
    textAlign: TextAlign.center,
    style: HcText.pageTitle,
  );
}

/// On a phone of the family, an admin: the QR code of a new invitation;
/// once the other phone scanned it, the person types here the six-digit
/// code that phone shows, and this phone adds it ([FamilyDevice.admit]).
class FamilyInviteScreen extends StatefulWidget {
  const FamilyInviteScreen({
    super.key,
    required this.family,
    required this.device,
    this.member,
  });

  final FamilyContext family;
  final FamilyDevice device;

  /// The `family.member` the new phone is for, named in its `add` record:
  /// that phone takes it as its own member when it joins.
  final String? member;

  @override
  State<FamilyInviteScreen> createState() => _FamilyInviteScreenState();
}

class _FamilyInviteScreenState extends State<FamilyInviteScreen> {
  final _code = TextEditingController();
  Invitation? _invitation;
  JoinClaim? _claim;
  bool _busy = true;
  bool _added = false;
  bool _waiting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() step) async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await step();
    } on Object catch (e) {
      if (mounted) setState(() => _error = familyProblem(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _start() async {
    // After the first frame: the words of an error need the localizations.
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    await _run(() async {
      final invitation = await widget.device.invite(widget.family.relayAddress);
      if (mounted) setState(() => _invitation = invitation);
    });
  }

  Future<void> _check() => _run(() async {
    final claim = await widget.device.request(_invitation!);
    if (mounted) {
      setState(() {
        _claim = claim;
        _waiting = claim == null;
      });
    }
  });

  Future<void> _admit() => _run(() async {
    await widget.device.admit(
      _claim!,
      typed: _code.text,
      member: widget.member,
    );
    if (mounted) setState(() => _added = true);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final invitation = _invitation;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.familyInviteTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(HcSpace.s4),
          children: [
            if (_added)
              Text(
                l10n.familyInviteAdded,
                key: const Key('family-invite-added'),
                style: HcText.body,
              )
            else if (_claim == null) ...[
              Text(l10n.familyInviteHelp, style: HcText.body),
              const SizedBox(height: HcSpace.s4),
              if (invitation != null)
                Center(
                  child: HcQrCode(
                    key: const Key('family-invite-qr'),
                    text: invitation.toText(),
                    semanticLabel: l10n.familyInviteQrLabel,
                  ),
                ),
              if (_waiting) ...[
                const SizedBox(height: HcSpace.s3),
                Text(
                  l10n.familyInviteNoPhoneYet,
                  key: const Key('family-invite-waiting'),
                  style: HcText.body,
                ),
              ],
              const SizedBox(height: HcSpace.s4),
              FilledButton(
                key: const Key('family-invite-check'),
                onPressed: _busy || invitation == null ? null : _check,
                child: Text(l10n.familyInviteCheck),
              ),
            ] else ...[
              Text(l10n.familyInviteTypeCode, style: HcText.body),
              const SizedBox(height: HcSpace.s4),
              HcField(
                label: l10n.familyCodeLabel,
                child: TextField(
                  key: const Key('family-invite-code'),
                  controller: _code,
                  keyboardType: TextInputType.number,
                  autocorrect: false,
                  enableSuggestions: false,
                  maxLength: 6,
                  onSubmitted: (_) => _admit(),
                ),
              ),
              const SizedBox(height: HcSpace.s3),
              FilledButton(
                key: const Key('family-invite-admit'),
                onPressed: _busy ? null : _admit,
                child: Text(l10n.familyInviteAdmit),
              ),
            ],
            _errorLine(_error),
          ],
        ),
      ),
    );
  }
}

/// On the new phone: the text of the invitation, scanned or pasted, then
/// the six-digit code to type on the other phone, then the space once that
/// phone added this one. [onJoined] gets the space; the member of this
/// phone is set first ([FamilyContext.keepOwnMember]).
class FamilyJoinScreen extends StatefulWidget {
  const FamilyJoinScreen({
    super.key,
    required this.family,
    required this.name,
    required this.onJoined,
    this.scan,
  });

  final FamilyContext family;

  /// The name of this phone, sent sealed to the inviting phone.
  final String name;
  final void Function(FamilyDevice device) onJoined;

  /// Opens the camera and returns the text of the QR code, or `null`
  /// when the person cancelled; without it, the text is pasted.
  final Future<String?> Function()? scan;

  @override
  State<FamilyJoinScreen> createState() => _FamilyJoinScreenState();
}

class _FamilyJoinScreenState extends State<FamilyJoinScreen> {
  final _text = TextEditingController();
  JoiningPhone? _joining;
  String? _code;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() step) async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await step();
    } on Object catch (e) {
      if (mounted) setState(() => _error = familyProblem(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scan() async {
    final text = await widget.scan!();
    if (text == null || !mounted) return;
    _text.text = text;
    await _claim();
  }

  Future<void> _claim() => _run(() async {
    final f = widget.family;
    final joining = JoiningPhone(
      f.crypto,
      f.relay,
      Invitation.parse(_text.text.trim()),
      id: f.deviceId,
      keys: f.keys,
      name: widget.name,
    );
    final code = await joining.claim();
    if (mounted) {
      setState(() {
        _joining = joining;
        _code = code;
      });
    }
  });

  Future<void> _join() => _run(() async {
    final device = await _joining!.join(now: widget.family.now);
    await widget.family.keepOwnMember(device);
    widget.onJoined(device);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final code = _code;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.familyJoinTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(HcSpace.s4),
          children: [
            if (code == null) ...[
              Text(l10n.familyJoinHelp, style: HcText.body),
              const SizedBox(height: HcSpace.s4),
              if (widget.scan != null) ...[
                FilledButton(
                  key: const Key('family-join-scan'),
                  onPressed: _busy ? null : _scan,
                  child: Text(l10n.familyJoinScan),
                ),
                const SizedBox(height: HcSpace.s4),
              ],
              HcField(
                label: l10n.familyJoinPasteLabel,
                child: TextField(
                  key: const Key('family-join-text'),
                  controller: _text,
                  autocorrect: false,
                  enableSuggestions: false,
                  maxLines: 3,
                ),
              ),
              const SizedBox(height: HcSpace.s3),
              OutlinedButton(
                key: const Key('family-join-claim'),
                onPressed: _busy ? null : _claim,
                child: Text(l10n.familyJoinContinue),
              ),
            ] else ...[
              Text(l10n.familyJoinShowCode, style: HcText.body),
              const SizedBox(height: HcSpace.s4),
              _BigCode(code, key: const Key('family-join-code')),
              const SizedBox(height: HcSpace.s4),
              FilledButton(
                key: const Key('family-join-done'),
                onPressed: _busy ? null : _join,
                child: Text(l10n.familyJoinDone),
              ),
            ],
            _errorLine(_error),
          ],
        ),
      ),
    );
  }
}

/// The phones of the family, as the verified log lists them, with the
/// member each one is for. An admin removes a phone (lost, or of someone
/// who leaves), after a confirmation: the key changes, and that phone reads
/// nothing new.
class FamilyDevicesScreen extends StatefulWidget {
  const FamilyDevicesScreen({
    super.key,
    required this.family,
    required this.device,
  });

  final FamilyContext family;
  final FamilyDevice device;

  @override
  State<FamilyDevicesScreen> createState() => _FamilyDevicesScreenState();
}

class _FamilyDevicesScreenState extends State<FamilyDevicesScreen> {
  Map<String, String> _names = const {};
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final members = await widget.family.repo.members();
    if (!mounted) return;
    setState(() => _names = {for (final m in members) m.id: m.name});
  }

  Future<void> _remove(MemberDevice d) async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.familyRemoveConfirm),
        actions: [
          TextButton(
            key: const Key('family-remove-cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.familyCancel),
          ),
          TextButton(
            key: const Key('family-remove-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.familyRemove),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.device.remove(d.id);
    } on Object catch (e) {
      if (mounted) setState(() => _error = familyProblem(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final device = widget.device;
    final phones = [
      for (final d in device.state.devices.values)
        if (!d.removed) d,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.familyDevicesTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(HcSpace.s4),
          children: [
            HcCardList(
              children: [
                for (final (i, d) in phones.indexed)
                  HcRow(
                    key: Key('family-device-$i'),
                    title: sameBytes(d.id, device.id)
                        ? l10n.familyThisPhone
                        : _names[d.member] ?? l10n.familyPhoneNumber(i + 1),
                    pills: [if (d.admin) HcPill(l10n.familyAdmin)],
                    trailing: device.isAdmin && !sameBytes(d.id, device.id)
                        ? IconButton(
                            key: Key('family-remove-$i'),
                            tooltip: l10n.familyRemove,
                            onPressed: _busy ? null : () => _remove(d),
                            icon: const Icon(Icons.phonelink_erase),
                          )
                        : null,
                  ),
              ],
            ),
            _errorLine(_error),
          ],
        ),
      ),
    );
  }
}

/// The recovery code, shown once when the space starts or a new code is
/// made: the person writes it down, then types two groups of it to show it
/// is written. The step cannot be left before: no back, no skip (lot 8).
/// Nothing keeps the code on this phone once it is confirmed.
class RecoveryCodeScreen extends StatefulWidget {
  const RecoveryCodeScreen({
    super.key,
    required this.text,
    required this.onWritten,
    this.check,
  });

  /// The 56 characters of the code, in groups.
  final String text;
  final VoidCallback onWritten;

  /// The two groups (1 to 8, first before second) the person types back;
  /// two random ones when `null`.
  final (int, int)? check;

  @override
  State<RecoveryCodeScreen> createState() => _RecoveryCodeScreenState();
}

class _RecoveryCodeScreenState extends State<RecoveryCodeScreen> {
  late final List<String> _groups = widget.text.split('-');
  late final (int, int) _asked = widget.check ?? _pick();
  final _first = TextEditingController();
  final _second = TextEditingController();
  bool _wrong = false;

  /// Two different groups, drawn at random.
  static (int, int) _pick() {
    final random = Random.secure();
    final a = 1 + random.nextInt(8);
    var b = 1 + random.nextInt(7);
    if (b >= a) b++;
    return a < b ? (a, b) : (b, a);
  }

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  static String _clean(String text) =>
      text.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');

  void _confirm() {
    final ok =
        _clean(_first.text) == _groups[_asked.$1 - 1] &&
        _clean(_second.text) == _groups[_asked.$2 - 1];
    if (!ok) {
      setState(() => _wrong = true);
      return;
    }
    widget.onWritten();
  }

  Widget _group(
    AppLocalizations l10n,
    Key key,
    int number,
    TextEditingController c,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: HcSpace.s3),
    child: HcField(
      label: l10n.recoveryCodeGroupLabel(number),
      child: TextField(
        key: key,
        controller: c,
        autocorrect: false,
        enableSuggestions: false,
        textCapitalization: TextCapitalization.characters,
        textInputAction: TextInputAction.next,
        onChanged: (_) {
          if (_wrong) setState(() => _wrong = false);
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          // On one line, smaller rather than cut, at 320 px with text at
          // twice the size (docs/writing.md, principle 11).
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(l10n.recoveryCodeTitle),
          ),
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(HcSpace.s4),
            children: [
              Text(l10n.recoveryCodeHelp, style: HcText.body),
              const SizedBox(height: HcSpace.s4),
              HcCard(
                child: Padding(
                  padding: const EdgeInsets.all(HcSpace.s4),
                  // A group is never cut in two: each one is a unit of a
                  // Wrap, which breaks between groups only (a line of text
                  // would break inside a group on a narrow phone or at a
                  // large text size). The code stays selectable and copied
                  // by the system; the field that takes it back ignores
                  // spaces, line breaks and hyphens.
                  child: SelectionArea(
                    child: Wrap(
                      key: const Key('recovery-code'),
                      spacing: HcSpace.s2,
                      runSpacing: HcSpace.s1,
                      children: [
                        for (final (i, group) in _groups.indexed)
                          Text(
                            i < _groups.length - 1 ? '$group-' : group,
                            key: Key('recovery-code-group-${i + 1}'),
                            style: HcText.cardTitle,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: HcSpace.s3),
              Text(
                l10n.recoveryCodeLost,
                key: const Key('recovery-code-lost'),
                style: HcText.body,
              ),
              const SizedBox(height: HcSpace.s3),
              // The code may still be selected and copied (a password
              // manager); the warning says where it must not stay, and its
              // ⓘ why, and what the code alone gives.
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.recoveryCodeWarning,
                      key: const Key('recovery-code-warning'),
                      style: HcText.body.copyWith(color: HcColors.danger),
                    ),
                  ),
                  HcInfoButton(
                    key: const Key('recovery-code-info'),
                    subject: l10n.recoveryCodeTitle,
                    text: l10n.recoveryCodeInfo,
                  ),
                ],
              ),
              const SizedBox(height: HcSpace.s4),
              Text(
                l10n.recoveryCodeCheckHelp(_asked.$1, _asked.$2),
                key: const Key('recovery-code-check-help'),
                style: HcText.body,
              ),
              const SizedBox(height: HcSpace.s3),
              _group(l10n, const Key('recovery-check-1'), _asked.$1, _first),
              _group(l10n, const Key('recovery-check-2'), _asked.$2, _second),
              if (_wrong)
                Padding(
                  padding: const EdgeInsets.only(bottom: HcSpace.s3),
                  child: Text(
                    l10n.recoveryCodeCheckWrong,
                    key: const Key('recovery-code-wrong'),
                    style: HcText.body.copyWith(color: HcColors.danger),
                  ),
                ),
              FilledButton(
                key: const Key('recovery-code-written'),
                onPressed: _confirm,
                child: Text(l10n.recoveryCodeWritten),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A new install takes the family back from the recovery code alone
/// ([FamilyDevice.recover]): this phone becomes an admin, and the phones
/// in [lost] (none unless known) are removed. [onRecovered] gets the space.
class RecoverFamilyScreen extends StatefulWidget {
  const RecoverFamilyScreen({
    super.key,
    required this.family,
    required this.onRecovered,
  });

  final FamilyContext family;
  final void Function(FamilyDevice device) onRecovered;

  @override
  State<RecoverFamilyScreen> createState() => _RecoverFamilyScreenState();
}

class _RecoverFamilyScreenState extends State<RecoverFamilyScreen> {
  final _text = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _recover() async {
    final l10n = AppLocalizations.of(context);
    final f = widget.family;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final code = RecoveryCode.parse(f.crypto, _text.text);
      final device = await FamilyDevice.recover(
        f.crypto,
        f.relay,
        code,
        id: f.deviceId,
        keys: f.keys,
        now: f.now,
        relayOf: f.relayOf,
      );
      await f.keepOwnMember(device);
      widget.onRecovered(device);
    } on FormatRejected catch (e) {
      if (mounted) {
        setState(
          () => _error = e.reason.startsWith('recovery code')
              ? l10n.recoveryCodeInvalid
              : familyProblem(l10n, e),
        );
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = familyProblem(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.recoverTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(HcSpace.s4),
          children: [
            Text(l10n.recoverHelp, style: HcText.body),
            const SizedBox(height: HcSpace.s4),
            HcField(
              label: l10n.recoveryCodeLabel,
              child: TextField(
                key: const Key('recover-code'),
                controller: _text,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.characters,
                maxLines: 3,
              ),
            ),
            const SizedBox(height: HcSpace.s3),
            FilledButton(
              key: const Key('recover-continue'),
              onPressed: _busy ? null : _recover,
              child: Text(l10n.recoverContinue),
            ),
            _errorLine(_error),
          ],
        ),
      ),
    );
  }
}
