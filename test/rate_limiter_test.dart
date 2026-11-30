import 'dart:io';

import 'package:pyflat_shared_utils/pyflat_shared_utils.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

class _Connection implements HttpConnectionInfo {
  @override
  final InternetAddress remoteAddress;

  _Connection(String address) : remoteAddress = InternetAddress(address);

  @override
  int get localPort => 8080;

  @override
  int get remotePort => 50000;
}

Request _request({String? peer, Map<String, String> headers = const {}}) =>
    Request(
      'GET',
      Uri.parse('http://localhost/'),
      headers: headers,
      context: {
        'shelf.io.connection_info': ?peer == null ? null : _Connection(peer),
      },
    );

void main() {
  group('RateLimitKeys.ip', () {
    final key = RateLimitKeys.ip();

    test('uses the peer without proxy headers', () {
      expect(key(_request(peer: '203.0.113.7')), '203.0.113.7');
    });

    test('ignores proxy headers from a public peer', () {
      final request = _request(
        peer: '203.0.113.7',
        headers: {'cf-connecting-ip': '1.1.1.1', 'x-forwarded-for': '2.2.2.2'},
      );

      expect(key(request), '203.0.113.7');
    });

    test('trusts CF-Connecting-IP from a proxy in a private network', () {
      final request = _request(
        peer: '172.18.0.3',
        headers: {'cf-connecting-ip': '198.51.100.4'},
      );

      expect(key(request), '198.51.100.4');
    });

    test('takes the last X-Forwarded-For hop that is not a proxy', () {
      final request = _request(
        peer: '127.0.0.1',
        headers: {'x-forwarded-for': '6.6.6.6, 198.51.100.4, 10.0.0.2'},
      );

      expect(key(request), '198.51.100.4');
    });

    test('falls back to the peer behind a proxy without headers', () {
      expect(key(_request(peer: '10.0.0.2')), '10.0.0.2');
    });

    test('an empty list trusts no proxy', () {
      final strict = RateLimitKeys.ip(trustedProxies: const []);
      final request = _request(
        peer: '127.0.0.1',
        headers: {'cf-connecting-ip': '198.51.100.4'},
      );

      expect(strict(request), '127.0.0.1');
    });

    test('anyNetwork keeps the old behavior', () {
      final legacy = RateLimitKeys.ip(trustedProxies: RateLimitKeys.anyNetwork);
      final request = _request(
        peer: '203.0.113.7',
        headers: {'x-forwarded-for': '6.6.6.6, 198.51.100.4'},
      );

      expect(legacy(request), '6.6.6.6');
    });

    test('accepts single addresses, ranges and IPv4 in IPv6', () {
      final custom = RateLimitKeys.ip(
        trustedProxies: const ['198.51.100.10', '2001:db8::/32'],
      );
      Map<String, String> forwarded = {'cf-connecting-ip': '192.0.2.1'};

      expect(
        custom(_request(peer: '198.51.100.10', headers: forwarded)),
        '192.0.2.1',
      );
      expect(
        custom(_request(peer: '198.51.100.11', headers: forwarded)),
        '198.51.100.11',
      );
      expect(
        custom(_request(peer: '2001:db8::5', headers: forwarded)),
        '192.0.2.1',
      );
      expect(
        RateLimitKeys.ip()(
          _request(peer: '::ffff:10.0.0.1', headers: forwarded),
        ),
        '192.0.2.1',
      );
    });

    test('rejects invalid ranges', () {
      for (final value in ['nope', '10.0.0.0/33', '10.0.0.0/8/1', '::/129']) {
        expect(
          () => RateLimitKeys.ip(trustedProxies: [value]),
          throwsArgumentError,
          reason: value,
        );
      }
    });

    test('is null without a connection', () {
      expect(key(_request()), isNull);
    });
  });

  group('RateLimiter', () {
    RateLimiter limiter({RateLimitKey? key}) => RateLimiter(
      minInterval: Duration.zero,
      maxPerWindow: 2,
      window: const Duration(minutes: 1),
      keyFromRequest: key,
    );

    test('counts per key', () {
      final perUser = limiter(key: RateLimitKeys.context('user'));
      Request as(String user) => Request(
        'GET',
        Uri.parse('http://localhost/'),
        context: {'user': user},
      );

      expect(perUser.allow(as('alice')), isTrue);
      expect(perUser.allow(as('alice')), isTrue);
      expect(perUser.allow(as('alice')), isFalse);
      expect(perUser.allow(as('bob')), isTrue);
    });

    test('blocks requests without a key', () {
      expect(limiter(key: (_) => null).allow(_request()), isFalse);
    });

    test('uses the client IP by default', () {
      final byIp = limiter();
      Request from(String ip) =>
          _request(peer: '172.18.0.3', headers: {'cf-connecting-ip': ip});

      expect(byIp.allow(from('198.51.100.1')), isTrue);
      expect(byIp.allow(from('198.51.100.1')), isTrue);
      expect(byIp.allow(from('198.51.100.1')), isFalse);
      expect(byIp.allow(from('198.51.100.2')), isTrue);
    });

    test('getIpFromRequest still works', () {
      final old = RateLimiter(
        minInterval: Duration.zero,
        maxPerWindow: 1,
        window: const Duration(minutes: 1),
        // ignore: deprecated_member_use_from_same_package
        getIpFromRequest: (_) => 'fixed',
      );

      expect(old.allow(_request()), isTrue);
      expect(old.allow(_request()), isFalse);
    });
  });
}
