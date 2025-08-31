import 'package:blebridge/service/ble_service.dart';
import 'package:blebridge/service/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:logging/logging.dart' as log;

import 'drivers/xiaomi_proto_driver.dart';
import 'ui/scan_page.dart';

void main() {
  log.Logger.root.level = log.Level.ALL;
  log.Logger.root.onRecord
      .listen((r) => debugPrint('[${r.level.name}] ${r.message}'));
  runApp(const MiBandApp());
}

class MiBandApp extends StatefulWidget {
  const MiBandApp({super.key});

  @override
  State<MiBandApp> createState() => _MiBandAppState();
}

class _MiBandAppState extends State<MiBandApp> {
  late final BleService _ble;
  late final StorageService _store;
  late final XiaomiProtoDriver _driver;

  @override
  void initState() {
    super.initState();
    _ble = BleService();
    _store = StorageService();
    _driver = XiaomiProtoDriver(ble: _ble, storage: _store);
  }

  @override
  void dispose() {
    _ble.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mi Band Sync',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.deepPurple,
        useMaterial3: true,
        brightness: Brightness.light,
      ),
      home: ScanPage(ble: _ble, storage: _store, driver: _driver),
    );
  }
}
