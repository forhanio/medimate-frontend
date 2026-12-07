import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../../../auth/data/services/firebase_auth_service.dart';
import '../../data/push_device_service.dart';

class PushDevicePanel extends StatefulWidget {
  const PushDevicePanel({super.key});

  @override
  State<PushDevicePanel> createState() => _PushDevicePanelState();
}

class _PushDevicePanelState extends State<PushDevicePanel> {
  bool _busy = false;
  String? _status;

  Future<void> _update({required bool enable}) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final service = PushDeviceService(FirebaseAuthService());
      if (enable) {
        await service.register();
      } else {
        await service.remove();
      }
      if (mounted) {
        setState(
          () => _status = enable
              ? 'Device registered.'
              : 'Cloud notifications disabled.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _status = 'Could not change cloud notifications. Check permissions and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = FirebaseMessaging.instance.isAutoInitEnabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton(
          onPressed: _busy ? null : () => _update(enable: !active),
          child: Text(
            active
                ? 'Disable cloud notifications'
                : 'Enable cloud notifications',
          ),
        ),
        if (_status != null) Text(_status!),
        if (active)
          StreamBuilder<RemoteMessage>(
            stream: FirebaseMessaging.onMessage,
            builder: (context, snapshot) => snapshot.hasData
                ? const Text('A cloud notification was received.')
                : const SizedBox.shrink(),
          ),
      ],
    );
  }
}
