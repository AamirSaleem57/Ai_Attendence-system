import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class FaceEnrollment extends StatefulWidget {
  final int studentId;
  final String studentCode;
  const FaceEnrollment({super.key, required this.studentId, required this.studentCode});
  @override
  State<FaceEnrollment> createState() => _FaceEnrollmentState();
}

class _FaceEnrollmentState extends State<FaceEnrollment> {
  final _api = ApiService();
  final List<Map<String, dynamic>> _frames = [];
  bool _submitting = false;
  bool _complete = false;

  final List<String> _poseSequence = ['front', 'left', 'right', 'up', 'down'];
  int _poseIndex = 0;
  final int _capturesPerPose = 5;
  String? _lastRejection;
  Map<String, dynamic>? _lastMetrics;

  int get _targetCount => _poseSequence.length * _capturesPerPose;

  String _poseHelp(String pose) {
    switch (pose) {
      case 'front': return 'Look directly at the camera';
      case 'left': return 'Turn your head slightly to the left';
      case 'right': return 'Turn your head slightly to the right';
      case 'up': return 'Tilt your head slightly upward';
      case 'down': return 'Tilt your head slightly downward';
      default: return '';
    }
  }

  Future<void> _captureFrame() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.camera, maxWidth: 640, maxHeight: 640);
    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    final b64 = base64Encode(bytes);
    final pose = _poseSequence[_poseIndex % _poseSequence.length];

    setState(() {
      _lastRejection = null;
      _lastMetrics = null;
    });

    try {
      final quality = await _api.verifyEnrollmentFrame(b64, pose);
      if (!mounted) return;

      if (quality['success'] == true) {
        setState(() {
          _frames.add({'image_base64': b64, 'pose': pose});
          _lastMetrics = quality['metrics'] as Map<String, dynamic>?;
          if (_frames.length % _capturesPerPose == 0) {
            _poseIndex++;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${pose.toUpperCase()} pose captured (${_frames.length}/$_targetCount)'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(milliseconds: 1200),
          ),
        );
      } else {
        setState(() {
          _lastRejection = quality['message'] ?? 'Bad frame, try again';
          _lastMetrics = quality['metrics'] as Map<String, dynamic>?;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_lastRejection!),
            backgroundColor: Colors.orange.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Connection error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _submit() async {
    if (_frames.length < 15) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Capture at least 15 frames before submitting (20-30 recommended)'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final res = await _api.registerFaceDataset(_frames);
      setState(() => _submitting = false);
      if (!mounted) return;

      if (res['success'] == true) {
        setState(() => _complete = true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['detail'] ?? res['message'] ?? 'Submission failed'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      setState(() => _submitting = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Connection error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_complete) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Face Registration'),
          backgroundColor: AppConfig.studentColor,
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle, color: Colors.green, size: 80),
                const SizedBox(height: 16),
                Text('Face Data Submitted!',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  'Your face dataset (${_frames.length} frames) has been submitted for admin approval. '
                  'Once approved, you will be able to log in.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey[600], fontSize: 15),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => Navigator.pushNamedAndRemoveUntil(context, '/role_selection', (route) => false),
                  icon: const Icon(Icons.login),
                  label: const Text('Go to Login'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final progress = _frames.length / _targetCount;
    final currentPose = _poseSequence[_poseIndex % _poseSequence.length];
    final capturedThisPose = _frames.length % _capturesPerPose;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Face Enrollment'),
        backgroundColor: AppConfig.studentColor,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Face Registration',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(
              'Capture 20-30 face images from different angles (5 per pose).\n'
              'Each frame is checked for blur, lighting, and liveness.',
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: progress > 1.0 ? 1.0 : progress,
              backgroundColor: Colors.grey[200],
              color: AppConfig.studentColor,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 8),
            Text('${_frames.length} / $_targetCount frames captured',
                style: TextStyle(fontWeight: FontWeight.w500, color: Colors.grey[700])),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppConfig.studentColor.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Icon(Icons.face, size: 40, color: AppConfig.studentColor),
                  const SizedBox(height: 8),
                  Text('Current Pose: ${currentPose.toUpperCase()}',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppConfig.studentColor)),
                  const SizedBox(height: 4),
                  Text('$capturedThisPose / $_capturesPerPose captures',
                      style: TextStyle(color: Colors.grey[600])),
                  const SizedBox(height: 4),
                  Text(_poseHelp(currentPose),
                      style: TextStyle(color: Colors.grey[500], fontSize: 12, fontStyle: FontStyle.italic)),
                ],
              ),
            ),
            if (_lastRejection != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade300),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber, color: Colors.orange, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_lastRejection!, style: TextStyle(color: Colors.orange.shade900, fontSize: 13))),
                  ],
                ),
              ),
            ],
            if (_lastMetrics != null) ...[
              const SizedBox(height: 8),
              _qualityChips(_lastMetrics!),
            ],
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _poseSequence.map((pose) {
                    final count = _frames.where((f) => f['pose'] == pose).length;
                    final done = count >= _capturesPerPose;
                    return Chip(
                      avatar: Icon(done ? Icons.check_circle : Icons.panorama,
                          size: 18, color: done ? Colors.green : Colors.grey),
                      label: Text('${pose[0].toUpperCase()}${pose.substring(1)} ($count)'),
                      backgroundColor: done ? Colors.green.withOpacity(0.1) : null,
                    );
                  }).toList(),
                ),
              ),
            ),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                onPressed: _captureFrame,
                style: FilledButton.styleFrom(
                  backgroundColor: AppConfig.studentColor,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: const Icon(Icons.camera_alt, size: 24),
                label: const Text('Capture Frame', style: TextStyle(fontSize: 16)),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                onPressed: (_frames.length >= 15 && !_submitting) ? _submit : null,
                style: FilledButton.styleFrom(
                  backgroundColor: AppConfig.studentColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: _submitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.cloud_upload),
                label: Text(_submitting ? 'Submitting...' : 'Submit Face Dataset (${_frames.length} frames)'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _qualityChips(Map<String, dynamic> metrics) {
    final chips = <Widget>[];
    if (metrics['blur'] != null) {
      final blur = (metrics['blur'] as num).toDouble();
      chips.add(_chip('Blur', blur, blur < 100));
    }
    if (metrics['lighting'] != null) {
      final light = (metrics['lighting'] as num).toDouble();
      chips.add(_chip('Light', light, light >= 40 && light <= 220));
    }
    if (metrics['liveness'] != null) {
      final live = (metrics['liveness'] as num).toDouble();
      chips.add(_chip('Live', live, live >= 0.5));
    }
    if (chips.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 6, runSpacing: 4, children: chips);
  }

  Widget _chip(String label, num value, bool pass) {
    final color = pass ? Colors.green : Colors.orange;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text('$label ${value.toStringAsFixed(2)}',
          style: TextStyle(fontSize: 11, color: color.shade800, fontWeight: FontWeight.w500)),
    );
  }
}
