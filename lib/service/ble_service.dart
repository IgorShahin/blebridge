import 'dart:async';
import 'dart:io';

import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:logging/logging.dart' as log;
import 'package:permission_handler/permission_handler.dart';

class BleService {
  final _ble = FlutterReactiveBle();
  final _log = log.Logger('BleService');

  StreamSubscription<DiscoveredDevice>? _scanSub;
  StreamSubscription<BleStatus>? _statusSub;

  final devices = <String, DiscoveredDevice>{};
  BleStatus status = BleStatus.unknown;

  BleService() {
    _statusSub = _ble.statusStream.listen((s) {
      status = s;
      _log.info('BLE status = $s');
    });
  }

  Future<void> ensurePermissions() async {
    if (Platform.isAndroid) {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
      ].request();
      final bad = statuses.entries
          .where((e) => !e.value.isGranted)
          .map((e) => e.key)
          .toList();
      if (bad.isNotEmpty) {
        throw StateError('Нет разрешений (Android): $bad');
      }
    } else if (Platform.isIOS) {
      if (status == BleStatus.unauthorized) {
        throw StateError('Bluetooth запрещён в Настройках iOS.');
      }
      if (status == BleStatus.poweredOff) {
        throw StateError('Bluetooth выключен на устройстве.');
      }
    }
  }

  Stream<DiscoveredDevice> scan({bool xiaomiOnly = true}) async* {
    await ensurePermissions();
    devices.clear();
    final fe95 = Uuid.parse('0000FE95-0000-1000-8000-00805F9B34FB');
    final withServices = xiaomiOnly ? [fe95] : <Uuid>[];
    _scanSub?.cancel();
    final controller = StreamController<DiscoveredDevice>();
    _scanSub = _ble
        .scanForDevices(
            withServices: withServices, scanMode: ScanMode.lowLatency)
        .listen((d) {
      devices[d.id] = d;
      controller.add(d);
    }, onError: controller.addError, onDone: controller.close);
    yield* controller.stream;
  }

  Future<void> stopScan() async {
    await _scanSub?.cancel();
    _scanSub = null;
  }

  Stream<ConnectionStateUpdate> connect(String deviceId,
      {Duration timeout = const Duration(seconds: 20)}) {
    return _ble.connectToDevice(id: deviceId, connectionTimeout: timeout);
  }

  Future<List<DiscoveredService>> discover(String deviceId) =>
      _ble.discoverServices(deviceId);

  Stream<List<int>> subscribe(
      String deviceId, Uuid service, Uuid characteristic) {
    return _ble.subscribeToCharacteristic(QualifiedCharacteristic(
        deviceId: deviceId,
        serviceId: service,
        characteristicId: characteristic));
  }

  Future<void> writeWithResponse(
      String deviceId, Uuid service, Uuid charId, List<int> value) {
    return _ble.writeCharacteristicWithResponse(
        QualifiedCharacteristic(
            deviceId: deviceId, serviceId: service, characteristicId: charId),
        value: value);
  }

  void dispose() {
    _statusSub?.cancel();
    _scanSub?.cancel();
  }
}
