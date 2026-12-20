// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/hlc.dart';
import 'package:housecairn_mobile/sync/server_address.dart';
import 'package:housecairn_mobile/sync/server_http.dart';

import 'fixture.dart';

/// A Housecairn server of several homes, as far as the moves of lot 4c can
/// tell (web docs/api/sync.md): `info` with OAuth, the token and its
/// revocation, the list of homes and `POST /api/v1/sync/homes/` (repeatable,
/// `409` `id_taken` for the same id with other fields, `403`
/// `cannot_create_homes` without the right), the snapshot and the feed of
/// each home, pushes that refuse a reference to a row the home does not have
/// (`invalid_reference`, as web `sync/pushing.py` does) and take the same
/// row with the same clock once, and the files. What it gets is written
/// down; [cutAfter] drops the connection after a request was applied, as a
/// phone going out of a tunnel.
class HomesServer implements ServerHttp {
  late ServerAddress address;

  static const device = 'q2Xh0dVt3kWmYc1bS8fP9A';

  /// The homes of the access, by id: name, currency, hemisphere, role.
  final homes = <String, Map<String, Object?>>{};

  /// Every row, by home then `(t, id)`: `{field: [value, clock, device]}`.
  final rows = <String, Map<(String, String), Map<String, List<Object?>>>>{};

  /// The feed of each home: `{'pos', 'device', 'op'}`.
  final changes = <String, List<Map<String, Object?>>>{};

  /// The bodies of `POST /api/v1/sync/homes/`, and the answers given.
  final creations = <Map<String, Object?>>[];
  final created = <String, int>{};

  /// Every operation pushed, in order, and those rejected with their code.
  final pushed = <Map<String, Object?>>[];
  final rejected = <(Map<String, Object?>, String)>[];

  /// The files, by id.
  final files = <String, Uint8List>{};

  /// Every request, as `METHOD path`.
  final log = <String>[];

  bool offline = false;

  /// The answer of every creation, when set: a status and a code.
  (int, String)? refuseCreate;

  /// After this many requests of [cutKind] (`push` or `create`) more, the
  /// next one is applied and its answer lost.
  int? cutAfter;
  String cutKind = 'push';

  /// The server's clock: an hour after the phone's, so that what it writes
  /// is newer than what the phone wrote before.
  int nowMs = testNow.millisecondsSinceEpoch + 3600 * 1000;
  int _counter = 0;

  String _hlc() => Hlc.format((nowMs << 16) | (_counter++ & 0xffff));

  ServerReply _json(int status, Object body) =>
      ServerReply(status, utf8.encode(jsonEncode(body)));

  /// A home of the server, of the access, with a room.
  void addHome(String id, String name, {String role = 'owner'}) {
    homes[id] = {
      'name': name,
      'currency': 'EUR',
      'hemisphere': 'north',
      'role': role,
    };
    _write(
      id,
      'homes.home',
      id,
      {
        'name': name,
        'currency': 'EUR',
        'hemisphere': 'north',
        'archived_at': null,
      },
      _hlc(),
      device,
    );
    _write(
      id,
      'rooms.room',
      id.replaceRange(0, 8, 'aaaaaaaa'),
      {'name': 'Server room', 'kind': 'other'},
      _hlc(),
      device,
    );
  }

  /// A change made on the web to [fields] of the row `(type, id)` of
  /// [home], with the server's clock now.
  void webEdit(
    String home,
    String type,
    String id,
    Map<String, Object?> fields,
  ) => _write(home, type, id, fields, _hlc(), device);

  void _write(
    String home,
    String type,
    String id,
    Map<String, Object?> fields,
    String clock,
    String writer,
  ) {
    final row = (rows[home] ??= {})[(type, id)] ??= {};
    final applied = <String, Object?>{};
    for (final MapEntry(:key, :value) in fields.entries) {
      final was = row[key];
      if (was != null && (was[1]! as String).compareTo(clock) >= 0) continue;
      row[key] = [value, clock, writer];
      applied[key] = value;
    }
    if (applied.isEmpty) return;
    final feed = changes[home] ??= [];
    feed.add({
      'pos': feed.length + 1,
      'device': writer,
      'op': {
        't': type,
        'h': home,
        'id': id,
        'k': 'put',
        'c': clock,
        'f': applied,
      },
    });
  }

  /// The ids of every row of [home] but the home's own.
  Set<(String, String)> rowsOf(String home) => {
    for (final key in (rows[home] ?? const {}).keys)
      if (key.$1 != 'homes.home') key,
  };

  bool _cut(String kind) {
    if (cutAfter == null || cutKind != kind) return false;
    if (cutAfter! > 0) {
      cutAfter = cutAfter! - 1;
      return false;
    }
    cutAfter = null;
    return true;
  }

  @override
  Future<ServerReply> send(
    String method,
    Uri url, {
    Map<String, String> headers = const {},
    Uint8List? body,
  }) async {
    if (offline) {
      throw const ServerHttpException(ServerHttpFailure.unreachable);
    }
    expect(address.owns(url), isTrue, reason: '$url');
    final path = url.path;
    log.add('$method $path');
    if (path == '/api/v1/sync/info') {
      return _json(200, {
        'sync': [1],
        'server': '0.7.0',
        'oauth': {
          'authorize': address.resolve('/o/authorize/').toString(),
          'token': address.resolve('/o/token/').toString(),
          'revoke': address.resolve('/o/revoke_token/').toString(),
          'client_id': 'housecairn-mobile',
        },
        'limits': {'pushes_per_minute': 60, 'reads_per_minute': 600},
      });
    }
    if (path == '/o/token/') {
      return _json(200, {
        'access_token': 'hca_one',
        'refresh_token': 'hcr_one',
      });
    }
    if (path == '/o/revoke_token/') return _json(200, {});
    if (path == '/api/v1/sync/homes/') {
      if (method == 'POST') return _create(body!);
      return _json(200, {
        'homes': [
          for (final MapEntry(key: id, value: h) in homes.entries)
            {
              'id': id,
              'name': h['name'],
              'role': h['role'],
              'archived_at': null,
              'head': changes[id]?.length ?? 0,
              'members': [
                {'id': 'u1', 'name': 'Sam', 'role': 'owner'},
              ],
            },
        ],
        'gone': <Object>[],
      });
    }
    final match = RegExp(
      r'^/api/v1/sync/homes/([0-9a-f-]{36})/(snapshot|changes|push|files/([0-9a-f-]{36}))$',
    ).firstMatch(path);
    if (match == null) return _json(404, {});
    final home = match.group(1)!;
    if (!homes.containsKey(home)) return _json(404, {'code': 'not_found'});
    switch (match.group(2)) {
      case 'snapshot':
        final lines = [
          for (final MapEntry(key: (t, id), value: f)
              in (rows[home] ?? const {}).entries)
            {'t': t, 'h': home, 'id': id, 'f': f},
          {'members': <Object>[]},
          {'covers': changes[home]?.length ?? 0},
        ];
        return ServerReply(
          200,
          utf8.encode(lines.map((l) => '${jsonEncode(l)}\n').join()),
        );
      case 'changes':
        final after = int.parse(url.queryParameters['after'] ?? '0');
        final feed = changes[home] ?? const [];
        return _json(200, {
          'changes': [
            for (final c in feed)
              if ((c['pos']! as int) > after) c,
          ],
          'head': feed.length,
          'more': false,
        });
      case 'push':
        final reply = _push(home, body!);
        if (_cut('push')) {
          throw const ServerHttpException(ServerHttpFailure.unreachable);
        }
        return reply;
    }
    final file = match.group(3)!;
    if (method == 'PUT') {
      files[file] = body!;
      expect(
        headers['hc-sha256'],
        sha256.convert(body).toString(),
        reason: 'the digest of the bytes',
      );
      return _json(201, {'file': file});
    }
    final bytes = files[file];
    return bytes == null ? _json(404, {}) : ServerReply(200, bytes);
  }

  ServerReply _create(Uint8List body) {
    final json = (jsonDecode(utf8.decode(body)) as Map).cast<String, Object?>();
    creations.add(json);
    if (refuseCreate case (final status, final code)?) {
      return _json(status, {'detail': code, 'code': code});
    }
    final id = json['id']! as String;
    final fields = {
      'name': json['name'],
      'currency': json['currency'],
      'hemisphere': json['hemisphere'] ?? 'north',
    };
    final ServerReply reply;
    if (homes[id] case final h?) {
      final same = fields.entries.every((e) => h[e.key] == e.value);
      reply = same
          ? _json(200, {'id': id, ...fields, 'role': 'owner'})
          : _json(409, {'detail': 'taken', 'code': 'id_taken'});
    } else {
      homes[id] = {...fields, 'role': 'owner'};
      created[id] = (created[id] ?? 0) + 1;
      // Every field of the new home with the server's clock (web
      // `sync/rows.py`, `record_saved` of a new row).
      _write(
        id,
        'homes.home',
        id,
        {...fields, 'archived_at': null},
        _hlc(),
        device,
      );
      reply = _json(201, {'id': id, ...fields, 'role': 'owner'});
    }
    if (_cut('create')) {
      throw const ServerHttpException(ServerHttpFailure.unreachable);
    }
    return reply;
  }

  static const _people = {'assignee_id', 'completed_by_id'};

  ServerReply _push(String home, Uint8List body) {
    final json = (jsonDecode(utf8.decode(body)) as Map).cast<String, Object?>();
    final writer = json['device']! as String;
    final ops = (json['ops']! as List).cast<Map<String, dynamic>>();
    final results = <Map<String, Object?>>[];
    final ids = {for (final key in (rows[home] ?? const {}).keys) key.$2};
    for (final (index, op) in ops.indexed) {
      pushed.add(op);
      final fields = (op['f'] as Map?)?.cast<String, Object?>() ?? const {};
      final unknown = [
        for (final MapEntry(:key, :value) in fields.entries)
          if (key.endsWith('_id') &&
              !_people.contains(key) &&
              value is String &&
              !ids.contains(value))
            key,
      ];
      if (unknown.isNotEmpty) {
        rejected.add((op, 'invalid_reference'));
        results.add({
          'i': index,
          'status': 'rejected',
          'code': 'invalid_reference',
        });
        continue;
      }
      final type = op['t'] as String;
      final id = op['id'] as String;
      final clock = op['c'] as String;
      final f = switch (op['k']) {
        'delete' => {'deleted_at': clock},
        'restore' => {'deleted_at': null},
        _ => fields,
      };
      _write(home, type, id, f, clock, writer);
      ids.add(id);
      results.add({'i': index, 'status': 'applied'});
    }
    return _json(200, {'head': changes[home]?.length ?? 0, 'results': results});
  }
}
