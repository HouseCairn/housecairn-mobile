// SPDX-License-Identifier: AGPL-3.0-only

/// The way a phone is used, one at a time
/// (docs/adr/0010-three-ways-to-use-the-app.md): alone on the phone, in a
/// family on the relay, or on a Housecairn server. Stored in `local_settings`
/// under `sync_mode`, never synced.
enum SyncMode {
  alone,
  relay,
  server;

  /// The value written in `local_settings`.
  String get stored => name;

  /// The mode of a stored value; `null` for none or an unknown one.
  static SyncMode? parse(String? value) {
    for (final mode in values) {
      if (mode.name == value) return mode;
    }
    return null;
  }
}

/// Every way can be in use since lot 6e3: the family on a relay is reached
/// from Settings, with the address of a relay the person types. A stored
/// way is still checked for what it needs (an address, a space) before it
/// is put in use.
bool wayAvailable(SyncMode way) => true;

/// The ways the first-start screen offers: family sync stays shown,
/// disabled, with "Coming later" until the subscription of lot 7 turns the
/// choice on (docs/plan.md, lot 7); Settings offers it from lot 6e3.
bool wayAtFirstStart(SyncMode way) => way != SyncMode.relay;
