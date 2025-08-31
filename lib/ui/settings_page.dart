import 'package:flutter/material.dart';
import '../service/storage_service.dart';

class SettingsPage extends StatefulWidget {
  final StorageService storage;

  const SettingsPage({super.key, required this.storage});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _ctrl = TextEditingController();
  String? _saved;

  @override
  void initState() {
    super.initState();
    widget.storage.readAuthKeyHex().then((v) {
      setState(() => _saved = v);
      _ctrl.text = v ?? '';
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Auth-key')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Вставь HEX-ключ (например: A1B2C3...):'),
            const SizedBox(height: 8),
            TextField(
              controller: _ctrl,
              maxLines: 3,
              decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'HEX без 0x, пробелы можно'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                ElevatedButton.icon(
                  onPressed: () async {
                    await widget.storage.saveAuthKeyHex(_ctrl.text);
                    final v = await widget.storage.readAuthKeyHex();
                    setState(() => _saved = v);
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Сохранено')));
                  },
                  icon: const Icon(Icons.save),
                  label: const Text('Сохранить'),
                ),
                const SizedBox(width: 12),
                Text(_saved == null || _saved!.isEmpty
                    ? 'ключ не задан'
                    : 'ключ сохранён (${_saved!.length} симв.)'),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Важно: ключ берётся из официального приложения, автоматически вытянуть его нельзя. '
              'После сохранения вернись на экран сканирования, подключись и дождись “HR:” и NOTIFY-потоков.',
              style: TextStyle(fontSize: 12),
            )
          ],
        ),
      ),
    );
  }
}
