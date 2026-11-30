import 'dart:io';
import 'dart:typed_data';

import 'package:shelf/shelf.dart';

typedef RateLimitKey = String? Function(Request request);

abstract final class RateLimitKeys {
  static const privateNetworks = [
    '127.0.0.0/8',
    '10.0.0.0/8',
    '172.16.0.0/12',
    '192.168.0.0/16',
    '::1/128',
    'fc00::/7',
  ];

  static const anyNetwork = ['0.0.0.0/0', '::/0'];

  static RateLimitKey ip({List<String> trustedProxies = privateNetworks}) {
    final proxies = trustedProxies.map(_Cidr.parse).toList();
    bool trusted(InternetAddress address) =>
        proxies.any((proxy) => proxy.contains(address));

    return (request) {
      final peer =
          (request.context['shelf.io.connection_info'] as HttpConnectionInfo?)
              ?.remoteAddress;
      if (peer == null || !trusted(peer)) {
        return peer?.address;
      }

      final cloudflare = request.headers['cf-connecting-ip']?.trim();
      if (cloudflare != null && cloudflare.isNotEmpty) {
        return cloudflare;
      }

      final hops = (request.headers['x-forwarded-for'] ?? '')
          .split(',')
          .map((hop) => hop.trim())
          .where((hop) => hop.isNotEmpty)
          .toList();
      for (final hop in hops.reversed) {
        final address = InternetAddress.tryParse(hop);
        if (address == null || !trusted(address)) {
          return hop;
        }
      }
      return hops.isEmpty ? peer.address : hops.first;
    };
  }

  static RateLimitKey context(String key) =>
      (request) => request.context[key]?.toString();
}

class RateLimiter {
  final Duration minInterval;
  final int maxPerWindow;
  final Duration window;

  final Map<String, DateTime> _lastAttempt = {};
  final Map<String, List<DateTime>> _attempts = {};
  DateTime _lastSweep = DateTime.now();

  final RateLimitKey _keyFromRequest;

  RateLimiter({
    required this.minInterval,
    required this.maxPerWindow,
    required this.window,
    RateLimitKey? keyFromRequest,
    @Deprecated('Use keyFromRequest')
    String? Function(Request req)? getIpFromRequest,
  }) : _keyFromRequest =
           keyFromRequest ?? getIpFromRequest ?? RateLimitKeys.ip();

  bool allow(Request req) {
    final key = _keyFromRequest(req);

    if (key == null) {
      return false;
    }

    final now = DateTime.now();

    _sweepStaleEntries(now);

    final last = _lastAttempt[key];

    if (last != null && now.difference(last) < minInterval) {
      _lastAttempt[key] = now;
      return false;
    }
    _lastAttempt[key] = now;

    final attempts = _attempts.putIfAbsent(key, () => []);
    attempts.removeWhere((t) => now.difference(t) > window);

    if (attempts.length >= maxPerWindow) {
      return false;
    }

    attempts.add(now);
    return true;
  }

  void _sweepStaleEntries(DateTime now) {
    if (now.difference(_lastSweep) < window) {
      return;
    }
    _lastSweep = now;

    _lastAttempt.removeWhere((_, last) => now.difference(last) > window);
    _attempts.removeWhere((key, attempts) {
      attempts.removeWhere((t) => now.difference(t) > window);
      return attempts.isEmpty && !_lastAttempt.containsKey(key);
    });
  }
}

final class _Cidr {
  final Uint8List _bytes;
  final int _prefix;

  _Cidr(this._bytes, this._prefix);

  factory _Cidr.parse(String value) {
    final parts = value.split('/');
    final address = InternetAddress.tryParse(parts.first);
    final bits = (address?.rawAddress.length ?? 0) * 8;
    final prefix = parts.length == 2 ? int.tryParse(parts[1]) : bits;
    if (address == null ||
        parts.length > 2 ||
        prefix == null ||
        prefix < 0 ||
        prefix > bits) {
      throw ArgumentError.value(value, 'trustedProxies', 'not an IP or CIDR');
    }
    return _Cidr(address.rawAddress, prefix);
  }

  bool contains(InternetAddress address) {
    var raw = address.rawAddress;
    if (raw.length == 16 && _bytes.length == 4 && _isIpv4Mapped(raw)) {
      raw = raw.sublist(12);
    }
    if (raw.length != _bytes.length) {
      return false;
    }
    final fullBytes = _prefix ~/ 8;
    for (var i = 0; i < fullBytes; i++) {
      if (raw[i] != _bytes[i]) {
        return false;
      }
    }
    final rest = _prefix % 8;
    if (rest == 0) {
      return true;
    }
    final mask = (0xff << (8 - rest)) & 0xff;
    return raw[fullBytes] & mask == _bytes[fullBytes] & mask;
  }

  static bool _isIpv4Mapped(Uint8List raw) {
    for (var i = 0; i < 10; i++) {
      if (raw[i] != 0) {
        return false;
      }
    }
    return raw[10] == 0xff && raw[11] == 0xff;
  }
}
