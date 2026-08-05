import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class SendHoliday extends StatefulWidget {
  const SendHoliday({super.key});
  @override
  State<SendHoliday> createState() => _SendHolidayState();
}

class _SendHolidayState extends State<SendHoliday> {
  final _api = ApiService();
  final _nameCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();
  DateTime? _startDate;
  DateTime? _endDate;
  String _holidayType = 'public';
  bool _sending = false;

  final _types = ['public', 'university', 'department', 'emergency'];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(Duration(days: isStart ? 1 : 7)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
        } else {
          _endDate = picked;
        }
      });
    }
  }

  Future<void> _send() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      _showSnack('Holiday name is required');
      return;
    }
    if (_startDate == null || _endDate == null) {
      _showSnack('Please select start and end dates');
      return;
    }
    setState(() => _sending = true);
    try {
      final res = await _api.sendNotification({
        'title': 'Holiday: $name',
        'message': _msgCtrl.text.isNotEmpty
            ? _msgCtrl.text.trim()
            : '$_holidayType holiday from ${_startDate!.day}/${_startDate!.month}/${_startDate!.year} to ${_endDate!.day}/${_endDate!.month}/${_endDate!.year}',
        'priority': 'medium',
        'notification_type': 'holiday',
        'target_type': 'university',
        'target_id': null,
      });
      setState(() => _sending = false);
      if (mounted) {
        final msg = res['success'] == true
            ? (res['message'] ?? 'Holiday notice sent')
            : (res['detail'] ?? res['message'] ?? 'Failed');
        _showSnack(msg);
        if (res['success'] == true) {
          _nameCtrl.clear();
          _msgCtrl.clear();
          setState(() {
            _startDate = null;
            _endDate = null;
          });
        }
      }
    } catch (e) {
      setState(() => _sending = false);
      if (mounted) _showSnack('Connection error: $e');
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Send Holiday Notice'),
          backgroundColor: AppConfig.teacherColor,
          foregroundColor: Colors.white),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextFormField(
            controller: _nameCtrl,
            decoration: InputDecoration(
                labelText: 'Holiday Name',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                prefixIcon: const Icon(Icons.celebration)),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _holidayType,
            decoration: InputDecoration(
              labelText: 'Holiday Type',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              prefixIcon: const Icon(Icons.category),
            ),
            items: _types
                .map((t) => DropdownMenuItem(
                    value: t, child: Text(t[0].toUpperCase() + t.substring(1))))
                .toList(),
            onChanged: (v) => setState(() => _holidayType = v ?? 'public'),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () => _pickDate(true),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: 'Start Date',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                prefixIcon: const Icon(Icons.calendar_today),
                suffixIcon: const Icon(Icons.arrow_drop_down),
              ),
              child: Text(_startDate != null
                  ? '${_startDate!.day}/${_startDate!.month}/${_startDate!.year}'
                  : 'Tap to select'),
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () => _pickDate(false),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: 'End Date',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                prefixIcon: const Icon(Icons.calendar_today),
                suffixIcon: const Icon(Icons.arrow_drop_down),
              ),
              child: Text(_endDate != null
                  ? '${_endDate!.day}/${_endDate!.month}/${_endDate!.year}'
                  : 'Tap to select'),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _msgCtrl,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: 'Message (optional)',
              alignLabelWithHint: true,
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              prefixIcon: const Padding(
                  padding: EdgeInsets.only(bottom: 60),
                  child: Icon(Icons.message)),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              onPressed: _sending ? null : _send,
              style: FilledButton.styleFrom(
                backgroundColor: AppConfig.teacherColor,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              icon: _sending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send),
              label: Text(_sending ? 'Sending...' : 'Announce Holiday',
                  style: const TextStyle(fontSize: 16)),
            ),
          ),
        ]),
      ),
    );
  }
}
