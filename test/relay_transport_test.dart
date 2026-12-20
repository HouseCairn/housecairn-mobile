// SPDX-License-Identifier: AGPL-3.0-only

// The relay client of lot 6e1 against a scripted relay: the address rule,
// the token (asked once, kept in memory, renewed before it expires, asked
// again once on a 401), and the errors of docs/protocol.md section 3.6 as
// typed errors. The same client against the real relay image:
// test_relay/relay_e2e_test.dart.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:housecairn_mobile/sync/family/relay_transport.dart';
import 'package:housecairn_mobile/sync/family/space_relay.dart';
import 'package:housecairn_mobile/sync/server_address.dart';
import 'package:housecairn_mobile/sync/server_http.dart';

import 'support/family_fixture.dart';

/// A relay that answers each request with the next reply its test gave,
/// and keeps the requests.
class ScriptedRelay implements ServerHttp {
  final replies = <ServerReply Function(String method, Uri url)>[];
  final sent = <({String method, Uri url, Map<String, String> headers})>[];
  final bodies = <String>[];
  int tokens = 0;

  /// The nonce the challenge route gives (a wrong one, for a test).
  Object? challengeNonce;

  /// Answers the challenge and the token routes on its own, then the
  /// scripted replies for the others.
  @override
  Future<ServerReply> send(
    String method,
    Uri url, {
    Map<String, String> headers = const {},
    Uint8List? body,
  }) async {
    sent.add((method: method, url: url, headers: headers));
    bodies.add(body == null ? '' : utf8.decode(body, allowMalformed: true));
    if (url.path == '/v1/auth/challenge') {
      return json(200, {
        'nonce': challengeNonce ?? b64(Uint8List(32)),
        'expires': 0,
      });
    }
    if (url.path == '/v1/auth/token') {
      tokens += 1;
      return json(200, {'token': 'token-$tokens', 'expires_in': 3600});
    }
    return replies.removeAt(0)(method, url);
  }

  List<String?> get authorizations => [
    for (final r in sent)
      if (!r.url.path.startsWith('/v1/auth/')) r.headers['authorization'],
  ];
}

ServerReply json(int status, Object body, {Map<String, String>? headers}) =>
    ServerReply(
      status,
      Uint8List.fromList(utf8.encode(jsonEncode(body))),
      headers: headers ?? const {},
    );

ServerReply error(int status, String code, {int? retryAfter, int? limit}) =>
    json(status, {
      'error': code,
      'detail': 'x',
      'retry_after': ?retryAfter,
      'limit': ?limit,
    });

ServerAddress address(String text) => ServerAddress.parse(text).$1!;

void main() {
  final space = Uint8List.fromList(List.filled(16, 7));
  final keys = newKeys();
  final device = Uint8List.fromList(List.filled(16, 3));
  late ScriptedRelay relay;
  late DateTime clock;
  late RelayTransport client;

  setUp(() {
    relay = ScriptedRelay();
    clock = DateTime.utc(2026, 12, 1, 10);
    client = RelayTransport(
      crypto,
      relay,
      address('https://relay.example.com'),
      device: device,
      signSecretKey: keys.sign.secretKey,
      now: () => clock,
    );
  });

  ServerReply head(String method, Uri url) => json(200, {
    'pos': 3,
    'log': 1,
    'epoch': 1,
    'snapshot_covers': 0,
    'oldest_pos': 0,
    'usage': {'bytes': 10, 'limit': 100},
    'entitlement': <String, Object?>{},
  });

  group('address', () {
    test('https only; plain HTTP only to a loopback address, when allowed', () {
      RelayTransport make(String text, {required bool loopback}) =>
          RelayTransport(
            crypto,
            relay,
            address(text),
            device: device,
            signSecretKey: keys.sign.secretKey,
            allowLoopbackHttp: loopback,
          );
      expect(make('https://relay.example.com', loopback: false), isNotNull);
      expect(make('http://127.0.0.1:8000', loopback: true), isNotNull);
      expect(make('http://[::1]:8000', loopback: true), isNotNull);
      for (final text in ['http://192.0.2.10:8000', 'http://198.51.100.7']) {
        expect(
          () => make(text, loopback: true),
          throwsA(isA<RelayAddressRefused>()),
        );
      }
      expect(
        () => make('http://127.0.0.1:8000', loopback: false),
        throwsA(isA<RelayAddressRefused>()),
      );
    });

    test('loopback literals', () {
      expect(isLoopbackLiteral('127.0.0.1'), isTrue);
      expect(isLoopbackLiteral('127.10.0.1'), isTrue);
      expect(isLoopbackLiteral('::1'), isTrue);
      expect(isLoopbackLiteral('[::1]'), isTrue);
      expect(isLoopbackLiteral('128.0.0.1'), isFalse);
      expect(isLoopbackLiteral('127.0.0.01'), isFalse);
      expect(isLoopbackLiteral('localhost'), isFalse);
      expect(isRelayLoopbackHost('localhost'), isTrue);
      expect(
        isRelayLoopbackHost(
          '10.0.2'
          '.2',
        ),
        isTrue,
      );
      expect(
        isRelayLoopbackHost(
          '10.0.2'
          '.3',
        ),
        isFalse,
      );
    });
  });

  group('token', () {
    test('the challenge is signed by the device key, the token is asked once '
        'and sent as a bearer', () async {
      relay.replies.addAll([head, head]);
      await client.head(space);
      await client.head(space);
      expect(relay.tokens, 1);
      expect(relay.authorizations, ['Bearer token-1', 'Bearer token-1']);
      final token = relay.sent.firstWhere(
        (r) => r.url.path == '/v1/auth/token',
      );
      expect(token.headers['authorization'], isNull);
    });

    test('the head carries the relay\'s clock: the Date header, or nothing '
        'when absent or not a date', () async {
      ServerReply dated(String? date) => json(
        200,
        {
          'pos': 3,
          'log': 1,
          'epoch': 1,
          'snapshot_covers': 0,
          'oldest_pos': 0,
          'usage': {'bytes': 10, 'limit': 100},
        },
        headers: {'date': ?date},
      );
      relay.replies.addAll([
        (_, _) => dated('Tue, 01 Dec 2026 10:20:30 GMT'),
        (_, _) => dated(null),
        (_, _) => dated('not a date'),
      ]);
      expect(
        (await client.head(space)).time,
        DateTime.utc(2026, 12, 1, 10, 20, 30),
      );
      expect((await client.head(space)).time, isNull);
      expect((await client.head(space)).time, isNull);
    });

    test('a new token a minute before the old one expires', () async {
      relay.replies.addAll([head, head, head]);
      await client.head(space);
      clock = clock.add(const Duration(minutes: 58, seconds: 59));
      await client.head(space);
      expect(relay.tokens, 1);
      clock = clock.add(const Duration(seconds: 2));
      await client.head(space);
      expect(relay.tokens, 2);
      expect(relay.authorizations.last, 'Bearer token-2');
    });

    test('a 401 asks for a new token and sends the call once more', () async {
      relay.replies.addAll([(_, _) => error(401, 'unauthorized'), head]);
      final answer = await client.head(space);
      expect(answer.pos, 3);
      expect(relay.tokens, 2);
      expect(relay.authorizations, ['Bearer token-1', 'Bearer token-2']);
    });

    test('a second 401 is refused, without a third try', () async {
      relay.replies.addAll([
        (_, _) => error(401, 'unauthorized'),
        (_, _) => error(401, 'unauthorized'),
      ]);
      await expectLater(
        client.head(space),
        throwsA(
          isA<RelayRefused>().having((e) => e.code, 'code', 'unauthorized'),
        ),
      );
      expect(relay.authorizations, hasLength(2));
    });

    test('no token, key or body in what an error says', () async {
      relay.replies.add((_, _) => error(403, 'forbidden'));
      try {
        await client.head(space);
        fail('no refusal');
      } on RelayRefused catch (e) {
        expect(e.toString(), 'RelayRefused(forbidden)');
        expect(e.toString(), isNot(contains('token-')));
      }
    });
  });

  group('errors of section 3.6', () {
    test('413 is a quota error with its limit', () async {
      relay.replies.add((_, _) => error(413, 'too_large', limit: 100));
      await expectLater(
        client.putBlob(space, Uint8List(16), Uint8List(4)),
        throwsA(
          isA<RelayQuotaExceeded>()
              .having((e) => e.limit, 'limit', 100)
              .having((e) => e.code, 'code', 'too_large'),
        ),
      );
    });

    test(
      '429: nothing is sent before retry_after, then calls go again',
      () async {
        relay.replies.addAll([
          (_, _) => error(429, 'rate_limited', retryAfter: 30),
          head,
        ]);
        await expectLater(
          client.head(space),
          throwsA(
            isA<RelayRateLimited>().having((e) => e.retryAfter, 'wait', 30),
          ),
        );
        final count = relay.sent.length;
        clock = clock.add(const Duration(seconds: 10));
        await expectLater(
          client.head(space),
          throwsA(
            isA<RelayRateLimited>().having((e) => e.retryAfter, 'wait', 20),
          ),
        );
        expect(relay.sent, hasLength(count));
        clock = clock.add(const Duration(seconds: 20));
        expect((await client.head(space)).pos, 3);
      },
    );

    test('429 without a body reads Retry-After', () async {
      relay.replies.add(
        (_, _) => ServerReply(429, Uint8List(0), headers: {'retry-after': '7'}),
      );
      await expectLater(
        client.head(space),
        throwsA(isA<RelayRateLimited>().having((e) => e.retryAfter, 'w', 7)),
      );
    });

    test('410 asks for the snapshot', () async {
      relay.replies.add((_, _) => error(410, 'gone'));
      await expectLater(
        client.batches(space, after: 2),
        throwsA(isA<RelaySnapshotNeeded>()),
      );
    });

    test('402 is typed, and nothing more', () async {
      relay.replies.add((_, _) => error(402, 'payment_required'));
      await expectLater(
        client.postBatch(space, Uint8List(8)),
        throwsA(isA<RelayPaymentRequired>()),
      );
    });

    test('a page that is not JSON is refused by its status', () async {
      relay.replies.add(
        (_, _) => ServerReply(404, Uint8List.fromList(utf8.encode('<html>'))),
      );
      await expectLater(
        client.head(space),
        throwsA(isA<RelayRefused>().having((e) => e.code, 'code', 'not_found')),
      );
    });

    for (final status in [500, 502, 503, 504]) {
      test('$status, with or without JSON, is the relay out of service: '
          'unavailable, not a refusal', () async {
        relay.replies.addAll([
          (_, _) =>
              ServerReply(status, Uint8List.fromList(utf8.encode('<html>'))),
          (_, _) => error(status, 'internal'),
          (_, _) => error(status, 'unavailable'),
        ]);
        for (var i = 0; i < 3; i++) {
          await expectLater(
            client.head(space),
            throwsA(
              isA<RelayRefused>().having((e) => e.code, 'code', 'unavailable'),
            ),
          );
        }
      });
    }
  });

  group('routes', () {
    test('batches are read page by page, after the cursor', () async {
      Uint8List data(int n) => Uint8List.fromList([n]);
      relay.replies.addAll([
        (_, url) {
          expect(url.queryParameters['after'], '4');
          return json(200, {
            'batches': [
              {'pos': 5, 'data': b64(data(5))},
              {'pos': 6, 'data': b64(data(6))},
            ],
            'more': true,
          });
        },
        (_, url) {
          expect(url.queryParameters['after'], '6');
          return json(200, {
            'batches': [
              {'pos': 7, 'data': b64(data(7))},
            ],
            'more': false,
          });
        },
      ]);
      final got = await client.batches(space, after: 4);
      expect([for (final (pos, _) in got) pos], [5, 6, 7]);
      expect(got.last.$2, data(7));
    });

    test('log(from: n) asks for the records after n - 1', () async {
      relay.replies.addAll([
        (_, url) {
          expect(url.queryParameters, isEmpty);
          return json(200, {'records': <Object?>[]});
        },
        (_, url) {
          expect(url.queryParameters['after'], '2');
          return json(200, {'records': <Object?>[]});
        },
      ]);
      await client.log(space);
      await client.log(space, from: 3);
    });

    test('a missing blob, snapshot or recovery key is null; a delete of a '
        'missing blob is done', () async {
      relay.replies.addAll([
        (_, _) => error(404, 'not_found'),
        (_, _) => error(404, 'not_found'),
        (_, _) => error(404, 'not_found'),
        (_, _) => error(404, 'not_found'),
      ]);
      expect(await client.blob(space, Uint8List(16)), isNull);
      expect(await client.snapshot(space), isNull);
      expect(await client.spaceOfRecovery(Uint8List(16)), isNull);
      await client.deleteBlob(space, Uint8List(16));
    });

    test('the relay gives only the envelopes of the caller', () {
      expect(() => client.envelopes(space, Uint8List(16)), throwsArgumentError);
    });

    test('info reads the protocols, push and limits', () async {
      relay.replies.add(
        (_, _) => json(200, {
          'protocols': [1],
          'features': <String>[],
          'entitlement_required': false,
          'push': {'apns': false, 'fcm': true},
          'limits': {'space_bytes': 1024},
        }),
      );
      final info = await client.info();
      expect(info.speaksV1, isTrue);
      expect(info.fcm, isTrue);
      expect(info.apns, isFalse);
      expect(info.limits['space_bytes'], 1024);
      expect(relay.sent.single.headers['authorization'], isNull);
    });
  });

  group('answers that are not the relay of the protocol', () {
    test('a malformed nonce in the challenge is bad_answer', () async {
      for (final nonce in ['not base64 !', b64(Uint8List(8)), 7, '']) {
        relay.challengeNonce = nonce;
        await expectLater(
          client.head(space),
          throwsA(
            isA<RelayRefused>().having((e) => e.code, 'code', 'bad_answer'),
          ),
        );
      }
    });

    test(
      'info with protocols, features, push or limits of another type',
      () async {
        for (final field in ['protocols', 'features', 'push', 'limits']) {
          relay.replies.add((_, _) => json(200, {field: 'nope'}));
          await expectLater(
            client.info(),
            throwsA(
              isA<RelayRefused>().having((e) => e.code, 'code', 'bad_answer'),
            ),
            reason: field,
          );
        }
      },
    );

    test('blobs: a page that does not move the cursor is refused', () async {
      Map<String, Object?> blob(int n) => {
        'id': b64(Uint8List.fromList(List.filled(16, n))),
        'size': 1,
        'created': 1,
      };
      // The same page again, with more: true, would loop for ever.
      relay.replies.addAll([
        (_, _) => json(200, {
          'blobs': [blob(1)],
          'more': true,
        }),
        (_, _) => json(200, {
          'blobs': [blob(1)],
          'more': true,
        }),
        (_, _) => json(200, {
          'blobs': [blob(1)],
          'more': true,
        }),
      ]);
      await expectLater(
        client.blobs(space),
        throwsA(isA<RelayRefused>().having((e) => e.code, 'c', 'bad_answer')),
      );
      expect(relay.replies.length, lessThan(3));
      // An id before the one already read, in the same page.
      relay.replies.clear();
      relay.replies.add(
        (_, _) => json(200, {
          'blobs': [blob(2), blob(1)],
          'more': false,
        }),
      );
      await expectLater(
        client.blobs(space),
        throwsA(isA<RelayRefused>().having((e) => e.code, 'c', 'bad_answer')),
      );
      // Ids in order, over two pages.
      relay.replies.clear();
      relay.replies.addAll([
        (_, _) => json(200, {
          'blobs': [blob(1), blob(2)],
          'more': true,
        }),
        (_, _) => json(200, {
          'blobs': [blob(3)],
          'more': false,
        }),
      ]);
      expect((await client.blobs(space)).length, 3);
    });
  });

  group('429 by family of routes', () {
    test('a wait on the invitations does not stop the sync', () async {
      final invite = Uint8List(16);
      relay.replies.addAll([
        (_, _) => error(429, 'rate_limited', retryAfter: 86400),
        head,
      ]);
      await expectLater(
        client.createInvite(space, invite, Uint8List(32)),
        throwsA(
          isA<RelayRateLimited>().having((e) => e.retryAfter, 'w', 86400),
        ),
      );
      expect((await client.head(space)).pos, 3);
      // The invitations themselves stay paused.
      final count = relay.sent.length;
      await expectLater(
        client.invite(space, invite),
        throwsA(isA<RelayRateLimited>()),
      );
      expect(relay.sent, hasLength(count));
    });

    test('a wait on the data does not stop the invitations', () async {
      relay.replies.addAll([
        (_, _) => error(429, 'rate_limited', retryAfter: 30),
        (_, _) => json(200, {'state': 'waiting'}),
      ]);
      await expectLater(client.head(space), throwsA(isA<RelayRateLimited>()));
      expect(await client.invite(space, Uint8List(16)), isNull);
    });

    test('a wait on the data is taken for one hour at most', () async {
      relay.replies.add(
        (_, _) => error(429, 'rate_limited', retryAfter: 86400),
      );
      await expectLater(
        client.head(space),
        throwsA(isA<RelayRateLimited>().having((e) => e.retryAfter, 'w', 3600)),
      );
      clock = clock.add(const Duration(hours: 1, seconds: 1));
      relay.replies.add(head);
      expect((await client.head(space)).pos, 3);
    });
  });

  group('the space of the invitation routes is named', () {
    test('each call signs for the space it is given', () async {
      final other = Uint8List.fromList(List.filled(16, 9));
      relay.replies.addAll([
        head, // space: token-1
        (_, _) => json(200, <String, Object?>{}), // createInvite other: token-2
        (_, _) => json(200, {'state': 'waiting'}), // invite space: token-1
        (_, _) => json(200, <String, Object?>{}), // deleteInvite other
      ]);
      await client.head(space);
      await client.createInvite(other, Uint8List(16), Uint8List(32));
      await client.invite(space, Uint8List(16));
      await client.deleteInvite(other, Uint8List(16));
      expect(relay.authorizations, [
        'Bearer token-1',
        'Bearer token-2',
        'Bearer token-1',
        'Bearer token-2',
      ]);
    });
  });

  group('routes not covered above', () {
    test('deleteSpace deletes the space and forgets its token', () async {
      relay.replies.addAll([(_, _) => json(200, <String, Object?>{}), head]);
      await client.deleteSpace(space);
      final call = relay.sent.last;
      expect(call.method, 'DELETE');
      expect(call.url.path, '/v1/spaces/${b64(space)}');
      await client.head(space);
      expect(relay.tokens, 2);
    });

    test('deleteInvite: DELETE of the invitation, 404 is done', () async {
      final invite = Uint8List.fromList(List.filled(16, 5));
      relay.replies.addAll([
        (_, _) => json(200, <String, Object?>{}),
        (_, _) => error(404, 'not_found'),
        (_, _) => error(403, 'forbidden'),
      ]);
      await client.deleteInvite(space, invite);
      expect(relay.sent.last.method, 'DELETE');
      expect(relay.sent.last.url.path, '/v1/invites/${b64(invite)}');
      await client.deleteInvite(space, invite);
      await expectLater(
        client.deleteInvite(space, invite),
        throwsA(isA<RelayRefused>().having((e) => e.code, 'c', 'forbidden')),
      );
    });

    test('putEnvelopes posts the envelopes to /keys', () async {
      relay.replies.add((_, _) => json(200, <String, Object?>{}));
      await client.putEnvelopes(space, []);
      expect(relay.sent.last.method, 'POST');
      expect(relay.sent.last.url.path, '/v1/spaces/${b64(space)}/keys');
      expect(jsonDecode(relay.bodies.last), {'envelopes': <Object?>[]});
    });

    test(
      'setPushToken for apns, with the sandbox flag; another is refused',
      () async {
        relay.replies.addAll([
          (_, _) => json(200, <String, Object?>{}),
          (_, _) => json(200, <String, Object?>{}),
        ]);
        await client.setPushToken(
          space,
          platform: 'apns',
          token: 'a' * 64,
          sandbox: true,
        );
        expect(relay.sent.last.method, 'PUT');
        expect(relay.sent.last.url.path, '/v1/spaces/${b64(space)}/push');
        expect(jsonDecode(relay.bodies.last), {
          'platform': 'apns',
          'token': 'a' * 64,
          'sandbox': true,
        });
        await client.setPushToken(space, platform: 'apns', token: 'b' * 64);
        expect(jsonDecode(relay.bodies.last)['sandbox'], false);
        expect(
          () => client.setPushToken(space, platform: 'wns', token: 'x'),
          throwsArgumentError,
        );
      },
    );
  });
}
