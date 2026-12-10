// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

import 'space_relay.dart' show RelayRefused;

/// The state of the subscription of a space, as the relay reports it
/// (docs/protocol.md section 3.5, `entitlement.state` of `GET …/head`).
/// `none` is a space that has never been paid for, on a relay that asks for
/// payment.
enum EntitlementState {
  active,
  grace,
  expired,
  refunded,
  none;

  /// The state named [value]; `none` for a value this app does not know, so
  /// that a state a later relay adds reads as read only rather than as paid.
  static EntitlementState parse(Object? value) {
    for (final state in values) {
      if (state.name == value) return state;
    }
    return none;
  }
}

/// What the app tells the person of the end of a subscription, by the days
/// left before the relay deletes the space
/// (docs/adr/0006-subscription.md, "End of a subscription").
enum EntitlementNotice {
  /// Nothing to say: no payment asked, or paid.
  none,

  /// Read only, more than seven days before the deletion.
  readOnly,

  /// Seven days or fewer before the deletion.
  sevenDays,

  /// One day or fewer before the deletion.
  oneDay,
}

/// The `entitlement` object of `GET /v1/spaces/{s}/head`:
/// `{"required": bool, "state", "expires": iso|null, "delete_after": iso|null}`.
///
/// A relay with no such object (a relay older than lot 7, or a self-hosted
/// one) asks for nothing: [Entitlement.notRequired].
class Entitlement {
  const Entitlement({
    required this.required,
    required this.state,
    this.expires,
    this.deleteAfter,
  });

  /// The relay asks for no payment: no screen of purchase, no banner.
  static const notRequired = Entitlement(
    required: false,
    state: EntitlementState.none,
  );

  /// Whether the relay asks for a subscription at all.
  final bool required;
  final EntitlementState state;

  /// The end of the paid period.
  final DateTime? expires;

  /// The end of the read-only period: the relay deletes the space then.
  /// `null` while the space is paid, or when no payment is asked.
  final DateTime? deleteAfter;

  /// Paid: sending and receiving as usual.
  bool get paid =>
      required &&
      (state == EntitlementState.active || state == EntitlementState.grace);

  /// The relay refuses what this phone sends, and still gives what it has:
  /// the phone keeps its changes in the queue (nothing is lost) and keeps
  /// reading.
  bool get readOnly => required && !paid;

  /// What to tell the person at [now], from the days left before
  /// [deleteAfter].
  EntitlementNotice notice(DateTime now) {
    if (!readOnly) return EntitlementNotice.none;
    final end = deleteAfter;
    if (end == null) return EntitlementNotice.readOnly;
    final left = end.difference(now);
    if (left <= const Duration(days: 1)) return EntitlementNotice.oneDay;
    if (left <= const Duration(days: 7)) return EntitlementNotice.sevenDays;
    return EntitlementNotice.readOnly;
  }

  /// Whole days left before the deletion, rounded up; `null` without a date.
  int? daysLeft(DateTime now) {
    final end = deleteAfter;
    if (end == null) return null;
    final left = end.difference(now);
    if (left.isNegative) return 0;
    return (left.inMinutes / Duration.minutesPerDay).ceil();
  }

  /// The object of the head; tolerant: anything that is not the object of
  /// the protocol (absent, of another type) reads as [notRequired], and a
  /// date that does not parse as absent.
  factory Entitlement.fromJson(Object? json) {
    if (json is! Map) return notRequired;
    return Entitlement(
      required: json['required'] == true,
      state: EntitlementState.parse(json['state']),
      expires: _date(json['expires']),
      deleteAfter: _date(json['delete_after']),
    );
  }

  /// The text kept in `local_settings` between two starts.
  Map<String, Object?> toJson() => {
    'required': required,
    'state': state.name,
    'expires': expires?.toUtc().toIso8601String(),
    'delete_after': deleteAfter?.toUtc().toIso8601String(),
  };

  static DateTime? _date(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toUtc() : null;

  @override
  bool operator ==(Object other) =>
      other is Entitlement &&
      other.required == required &&
      other.state == state &&
      other.expires == expires &&
      other.deleteAfter == deleteAfter;

  @override
  int get hashCode => Object.hash(required, state, expires, deleteAfter);

  @override
  String toString() =>
      'Entitlement(required: $required, ${state.name}, '
      'expires: $expires, deleteAfter: $deleteAfter)';
}

/// What a phone sends the relay to attach a purchase to its space
/// (`POST /v1/spaces/{s}/entitlement`). It carries the proof of the store
/// and nothing about the person: the app sets neither `appAccountToken` nor
/// `obfuscatedAccountId` (docs/adr/0006-subscription.md).
sealed class EntitlementProof {
  const EntitlementProof();

  Map<String, Object?> toJson();
}

/// The signed transaction of StoreKit 2 (`signedTransactionInfo`, a JWS).
class AppleProof extends EntitlementProof {
  const AppleProof(this.jws);

  final String jws;

  @override
  Map<String, Object?> toJson() => {'store': 'apple', 'jws': jws};
}

/// The purchase token of Google Play, with the product it is for.
class GoogleProof extends EntitlementProof {
  const GoogleProof({required this.product, required this.token});

  final String product;
  final String token;

  @override
  Map<String, Object?> toJson() => {
    'store': 'google',
    'product': product,
    'token': token,
  };
}

/// The answer `200 {"state", "expires"}` of the relay.
class EntitlementAnswer {
  const EntitlementAnswer({required this.state, this.expires});

  final EntitlementState state;
  final DateTime? expires;

  factory EntitlementAnswer.fromJson(Map<String, Object?> json) {
    final state = json['state'];
    final known = EntitlementState.values.any((s) => s.name == state);
    // `none` is not an answer of this route: a purchase makes a state.
    if (!known || state == EntitlementState.none.name) {
      throw const RelayRefused('bad_answer');
    }
    return EntitlementAnswer(
      state: EntitlementState.parse(state),
      expires: Entitlement._date(json['expires']),
    );
  }
}

/// The route of the purchase, for a relay that has it
/// (`RelayTransport`; the tests give a fake). Kept apart from [SpaceRelay]
/// as the push routes are, so that a relay of the first lots stays one.
abstract interface class EntitlementRelay {
  /// `POST /v1/spaces/{s}/entitlement`. `200`: the answer; `400`
  /// ([RelayRefused] `bad_request`): the purchase is not valid; `409`
  /// (`conflict`): it is attached to another space.
  Future<EntitlementAnswer> sendEntitlement(
    Uint8List space,
    EntitlementProof proof,
  );
}
