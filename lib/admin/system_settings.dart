import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class SystemSettings extends StatefulWidget {
  const SystemSettings({super.key});
  @override
  State<SystemSettings> createState() => _SystemSettingsState();
}

class _SystemSettingsState extends State<SystemSettings> {
  final _api = ApiService();
  bool _loading = true;
  Map<String, dynamic> _settings = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await _api.getSettings();
    if (res['success'] == true) {
      setState(() {
        _settings = res['data'] ?? {};
        _loading = false;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _toggle(String key, bool current) async {
    await _api.updateSetting({'key': key, 'value': !current});
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('System Settings'),
        backgroundColor: AppConfig.superAdminColor,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _settings.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.settings, size: 64, color: Colors.grey[400]),
                      const SizedBox(height: 12),
                      Text('No settings available',
                          style: TextStyle(color: Colors.grey[600])),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: _settings.entries.map((e) {
                    return Card(
                      child: SwitchListTile(
                        title: Text(e.key
                            .replaceAll('_', ' ')
                            .split(' ')
                            .map((w) => w.isNotEmpty
                                ? '${w[0].toUpperCase()}${w.substring(1)}'
                                : '')
                            .join(' ')),
                        subtitle: Text('${e.value}'),
                        value: e.value is bool ? e.value : false,
                        onChanged: e.value is bool
                            ? (v) => _toggle(e.key, e.value)
                            : null,
                        activeThumbColor: AppConfig.adminColor,
                      ),
                    );
                  }).toList(),
                ),
    );
  }
}
