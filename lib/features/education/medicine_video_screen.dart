import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

class MedicineVideoScreen extends StatefulWidget {
  const MedicineVideoScreen({super.key});

  @override
  State<MedicineVideoScreen> createState() => _MedicineVideoScreenState();
}

class _MedicineVideoScreenState extends State<MedicineVideoScreen> {
  static const _videoId = '5SP3FVgznrs';
  static const _packageId = String.fromEnvironment(
    'MEDIMATE_ANDROID_PACKAGE',
    defaultValue: 'com.forhan.medimate_app',
  );
  static final _embed = Uri.https(
    'www.youtube-nocookie.com',
    '/embed/$_videoId',
    {'playsinline': '1'},
  );
  WebViewController? _controller;
  bool _failed = false;
  bool _loading = false;

  bool _isEmbed(Uri? target) =>
      target?.scheme == _embed.scheme &&
      target?.host == _embed.host &&
      target?.port == _embed.port &&
      target?.path == _embed.path;

  Future<void> _loadPlayer() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final controller = WebViewController();
      void showFailure() {
        if (mounted && identical(_controller, controller)) {
          setState(() => _failed = true);
        }
      }

      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (!request.isMainFrame) return NavigationDecision.navigate;
            return _isEmbed(Uri.tryParse(request.url))
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true) showFailure();
          },
          onHttpError: (error) {
            if (_isEmbed(error.request?.uri ?? error.response?.uri)) {
              showFailure();
            }
          },
        ),
      );
      if (!mounted) return;
      setState(() {
        _failed = false;
        _controller = controller;
      });
      await controller.loadRequest(
        _embed,
        headers: {'Referer': 'https://$_packageId/'},
      );
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openYoutube() async {
    try {
      final url = Uri.https('www.youtube.com', '/watch', {'v': _videoId});
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Show the same recoverable message if no external viewer is available.
    }
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to open YouTube.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      appBar: AppBar(title: const Text('Medication education')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Create and Keep a Medication List for Your Health'),
          const Text('U.S. Food and Drug Administration'),
          const SizedBox(height: 12),
          if (controller != null && !_failed)
            SizedBox(height: 250, child: WebViewWidget(controller: controller))
          else ...[
            Text(
              _failed
                  ? 'The embedded player is unavailable.'
                  : 'Load the video from YouTube.',
            ),
            FilledButton(
              onPressed: _loading ? null : _loadPlayer,
              child: Text(
                _failed ? 'Retry embedded video' : 'Load embedded video',
              ),
            ),
          ],
          TextButton(
            onPressed: _openYoutube,
            child: const Text('Open on YouTube'),
          ),
        ],
      ),
    );
  }
}
