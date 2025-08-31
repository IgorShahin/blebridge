import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';

import '../drivers/xiaomi_proto_driver.dart';

class SessionPage extends StatefulWidget {
  final DiscoveredDevice device;
  final XiaomiSession session;

  const SessionPage({super.key, required this.device, required this.session});

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  final _lines = <String>[];
  int? _hr;

  @override
  void initState() {
    super.initState();

    widget.session.hrStream.listen((data) {
      final hr = _parseHr(data);
      if (hr != null) {
        setState(() => _hr = hr);
        _log('HR: $hr bpm (raw=${_hex(data)})');
      } else {
        _log('HR raw=${_hex(data)}');
      }
    });

    widget.session.vendorRawStream?.listen((data) {
      _log('NOTIFY vendor len=${data.length} raw=${_hex(data)}');
    });
  }

  void _log(String s) => setState(
      () => _lines.insert(0, '${DateTime.now().toIso8601String()}  $s'));

  @override
  Widget build(BuildContext context) {
    final title =
        widget.device.name.isEmpty ? widget.device.id : widget.device.name;
    return Scaffold(
      appBar: AppBar(title: Text('Сессия: $title')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Text('Пульс: ', style: Theme.of(context).textTheme.titleMedium),
                Text(_hr?.toString() ?? '—',
                    style: Theme.of(context).textTheme.headlineSmall),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              reverse: true,
              itemCount: _lines.length,
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: Text(_lines[i],
                    style: const TextStyle(fontFamily: 'monospace')),
              ),
            ),
          ),
        ],
      ),
    );
  }

  int? _parseHr(List<int> data) {
    if (data.isEmpty) return null;
    final flags = data[0];
    final isU16 = (flags & 0x01) == 0x01;
    if (isU16 && data.length >= 3) {
      return Uint8List.fromList(data.sublist(1, 3))
          .buffer
          .asByteData()
          .getUint16(0, Endian.little);
    } else if (!isU16 && data.length >= 2) {
      return data[1];
    }
    return null;
  }

  String _hex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
}
