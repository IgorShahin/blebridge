import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:logging/logging.dart' as log;

import '../service/ble_service.dart';
import '../service/storage_service.dart';

class XiaomiProtoDriver {
  final BleService ble;
  final StorageService storage;
  final _log = log.Logger('XiaomiProtoDriver');

  XiaomiProtoDriver({required this.ble, required this.storage});

  static final uuidHrsService =
      Uuid.parse('0000180D-0000-1000-8000-00805F9B34FB');
  static final uuidHrsMeasurement =
      Uuid.parse('00002A37-0000-1000-8000-00805F9B34FB');
  static final uuidHrsCtrlPoint =
      Uuid.parse('00002A39-0000-1000-8000-00805F9B34FB');

  Uuid? vendorService;
  Uuid? vendorWriteChar;
  Uuid? vendorNotifyChar;

  Future<XiaomiSession> open(String deviceId, {String? authKeyHex}) async {
    final services = await ble.discover(deviceId);
    _guessVendorUuids(services);

    final hex = authKeyHex?.trim().isNotEmpty == true
        ? authKeyHex!.trim()
        : (await storage.readAuthKeyHex()) ?? '';

    if (hex.isNotEmpty &&
        vendorService != null &&
        vendorWriteChar != null &&
        vendorNotifyChar != null) {
      _log.info('Аутентификация с ключом (${hex.length} hex-символов)…');
      final ok = await _handshake(deviceId, _hexToBytes(hex));
      if (!ok) {
        _log.warning(
            'Аутентификация не удалась. Продолжаю без неё (только HRS, если доступен).');
      }
    } else {
      _log.info(
          'Ключ не задан или не найдены vendor-характеристики. Пробую стандартные сервисы без аутентификации.');
    }

    final hrStream =
        ble.subscribe(deviceId, uuidHrsService, uuidHrsMeasurement);

    Stream<List<int>>? rawVendorStream;
    if (vendorService != null && vendorNotifyChar != null) {
      rawVendorStream =
          ble.subscribe(deviceId, vendorService!, vendorNotifyChar!);
    }

    return XiaomiSession(
      deviceId: deviceId,
      hrStream: hrStream,
      vendorRawStream: rawVendorStream,
    );
  }

  void _guessVendorUuids(List<DiscoveredService> services) {
    for (final s in services) {
      // Эвристика: ищем сервисы с короткими UUID в зоне FEE0..FEFF или нестандартные 128-битные, где есть WRITE+NOTIFY char
      final chars = s.characteristics;
      final hasNotify = chars.any((c) => c.isNotifiable);
      final hasWrite = chars
          .any((c) => c.isWritableWithResponse || c.isWritableWithoutResponse);
      if (hasNotify && hasWrite && _looksVendor(s.serviceId)) {
        vendorService ??= s.serviceId;
        vendorWriteChar ??= chars
            .firstWhere(
                (c) => c.isWritableWithResponse || c.isWritableWithoutResponse)
            .characteristicId;
        vendorNotifyChar ??=
            chars.firstWhere((c) => c.isNotifiable).characteristicId;
      }
    }
  }

  bool _looksVendor(Uuid u) {
    final short = u.toString().split('-').first.toLowerCase();
    return short.startsWith('0000fee') ||
        !short.startsWith('000018') /* не стандартные SIG */;
  }

  Future<bool> _handshake(String deviceId, List<int> key) async {
    final s = vendorService!, w = vendorWriteChar!, n = vendorNotifyChar!;
    final completer = Completer<bool>();

    StreamSubscription<List<int>>? sub;

    sub = ble.subscribe(deviceId, s, n).listen((evt) async {
      if (_looksChallenge(evt)) {
        final nonce = _extractNonce(evt);
        final response = _calcResponse(key, nonce);
        await ble.writeWithResponse(deviceId, s, w, response);
      } else if (_looksAuthOk(evt)) {
        await sub?.cancel();
        completer.complete(true);
      } else if (_looksAuthFail(evt)) {
        await sub?.cancel();
        completer.complete(false);
      }
    }, onError: (e) {
      completer.completeError(e);
    });

    await ble.writeWithResponse(deviceId, s, w, <int>[0x00, 0x01, 0x00]);

    // Таймаут на всякий
    Future.delayed(const Duration(seconds: 8), () async {
      if (!completer.isCompleted) {
        await sub?.cancel();
        completer.complete(false);
      }
    });

    return completer.future;
  }

  bool _looksChallenge(List<int> p) =>
      p.length >= 18 && p[0] == 0x10; // пример: 0x10 = CHALLENGE
  bool _looksAuthOk(List<int> p) =>
      p.isNotEmpty && p[0] == 0x90; // пример: 0x90 = OK
  bool _looksAuthFail(List<int> p) =>
      p.isNotEmpty && p[0] == 0x91; // пример: 0x91 = FAIL

  List<int> _extractNonce(List<int> p) => p.sublist(p.length - 16);

  List<int> _calcResponse(List<int> key, List<int> nonce) {
    final out = Uint8List(nonce.length);
    for (var i = 0; i < nonce.length; i++) {
      out[i] = nonce[i] ^ key[i % key.length];
    }
    return out;
  }

  List<int> _hexToBytes(String hex) {
    final s = hex.replaceAll(RegExp(r'\s+'), '');
    final out = <int>[];
    for (var i = 0; i < s.length; i += 2) {
      out.add(int.parse(s.substring(i, i + 2), radix: 16));
    }
    return out;
  }
}

class XiaomiSession {
  final String deviceId;
  final Stream<List<int>> hrStream;
  final Stream<List<int>>? vendorRawStream;

  XiaomiSession({
    required this.deviceId,
    required this.hrStream,
    required this.vendorRawStream,
  });
}
