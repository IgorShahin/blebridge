import 'dart:async';

import 'package:blebridge/ui/session_page.dart';
import 'package:blebridge/ui/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';

import '../drivers/xiaomi_proto_driver.dart';
import '../service/ble_service.dart';
import '../service/storage_service.dart';

class ScanPage extends StatefulWidget {
  final BleService ble;
  final StorageService storage;
  final XiaomiProtoDriver driver;

  const ScanPage(
      {super.key,
      required this.ble,
      required this.storage,
      required this.driver});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  StreamSubscription<DiscoveredDevice>? _scanSub;
  bool _scanning = false;
  bool _xiaomiOnly = true;

  @override
  void initState() {
    super.initState();
    _startScan();
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    super.dispose();
  }

  Future<void> _startScan() async {
    if (_scanning) return;
    setState(() => _scanning = true);
    _scanSub = widget.ble.scan(xiaomiOnly: _xiaomiOnly).listen((_) {
      setState(() {});
    }, onError: (e) {
      _snack('Ошибка сканирования: $e');
      setState(() => _scanning = false);
    }, onDone: () {
      setState(() => _scanning = false);
    });

    Future.delayed(const Duration(seconds: 12), () {
      if (!mounted) return;
      if (_scanning) _stopScan();
    });
  }

  Future<void> _stopScan() async {
    await widget.ble.stopScan();
    setState(() => _scanning = false);
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    final list = widget.ble.devices.values.toList()
      ..sort((a, b) => (b.rssi ?? -999).compareTo(a.rssi ?? -999));

    return Scaffold(
      appBar: AppBar(
        title: const Text('BLE Диагностика'),
        actions: [
          IconButton(
            onPressed: _scanning ? _stopScan : _startScan,
            icon: Icon(_scanning ? Icons.stop : Icons.search),
          ),
          IconButton(
            onPressed: () => setState(() => _xiaomiOnly = !_xiaomiOnly),
            icon: Icon(_xiaomiOnly ? Icons.filter_alt : Icons.filter_alt_off),
            tooltip: _xiaomiOnly ? 'Фильтр: Xiaomi' : 'Фильтр: все',
          ),
          IconButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => SettingsPage(storage: widget.storage),
            )),
            icon: const Icon(Icons.key),
            tooltip: 'Auth-key',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
              padding: const EdgeInsets.all(8),
              child: Text('BLE статус: ${widget.ble.status}')),
          Expanded(
            child: ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final d = list[i];
                final name = d.name.isEmpty ? '(без имени)' : d.name;
                final services = d.serviceUuids
                    .map((u) => u.toString().split('-').first)
                    .take(4)
                    .join(', ');
                final manu = _manufacturerIdHex(d);
                return ListTile(
                  title: Text('$name'),
                  subtitle: Text(
                      '${d.id}\nRSSI: ${d.rssi} | Mfg: $manu\nServices: ${services.isEmpty ? "—" : services}'),
                  isThreeLine: true,
                  trailing: const Icon(Icons.bluetooth),
                  onTap: () => _connect(d),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: !_scanning
          ? FloatingActionButton.extended(
              onPressed: _startScan,
              icon: const Icon(Icons.search),
              label: const Text('Сканировать'))
          : null,
    );
  }

  Future<void> _connect(DiscoveredDevice d) async {
    await _stopScan();
    _snack('Подключаюсь к ${d.name.isEmpty ? d.id : d.name}…');

    StreamSubscription<ConnectionStateUpdate>? sub;

    sub = widget.ble.connect(d.id, timeout: const Duration(seconds: 20)).listen(
        (u) async {
      if (u.connectionState == DeviceConnectionState.connected) {
        _snack('Подключено');
        await sub?.cancel();
        try {
          final session = await widget.driver.open(d.id);
          if (!mounted) return;
          await Navigator.of(context).push(
            MaterialPageRoute(
                builder: (_) => SessionPage(device: d, session: session)),
          );
        } catch (e) {
          _snack('Ошибка сессии: $e');
        }
      } else if (u.connectionState == DeviceConnectionState.disconnected) {}
    }, onError: (e) async {
      await sub?.cancel();
      _snack('Ошибка подключения: $e');
    });
  }

  String _manufacturerIdHex(DiscoveredDevice d) {
    final md = d.manufacturerData;
    if (md.length >= 2) {
      final id = (md[1] << 8) | md[0];
      return '0x${id.toRadixString(16).padLeft(4, '0').toUpperCase()}';
    }
    return '—';
  }
}
