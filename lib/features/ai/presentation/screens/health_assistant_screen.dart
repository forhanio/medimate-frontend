import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../data/services/health_assistant_api_service.dart';

class HealthAssistantScreen extends StatefulWidget {
  const HealthAssistantScreen({super.key, this.apiService});
  final HealthAssistantApiService? apiService;

  @override
  State<HealthAssistantScreen> createState() => _HealthAssistantScreenState();
}

class _HealthAssistantScreenState extends State<HealthAssistantScreen> {
  late final HealthAssistantApiService _api =
      widget.apiService ??
      HealthAssistantApiService(ApiClient(authService: FirebaseAuthService()));
  final _question = TextEditingController();
  final _scrollController = ScrollController();
  final List<({bool fromUser, String text})> _messages = [];
  bool _sending = false;
  bool _providerConsent = false;
  bool _consentDialogOpen = false;
  String? _retryQuestion;
  String? _requestError;

  @override
  void dispose() {
    _question.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<bool> _confirmProviderConsent() async {
    if (_providerConsent) return true;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Send question to AI provider?'),
        content: const Text(
          'Your question will be sent to the AI service configured by the '
          'MediMate operator. Do not include your name, contact details, or '
          'other identifying information. Chat messages are not saved by '
          'MediMate. AI responses can be wrong and are not medical advice.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (accepted == true) _providerConsent = true;
    return accepted == true;
  }

  Future<void> _send({String? retryQuestion}) async {
    final question = (retryQuestion ?? _question.text).trim();
    if (_sending ||
        _consentDialogOpen ||
        question.isEmpty ||
        question.length > 4000) {
      return;
    }
    if (_retryQuestion != null && retryQuestion == null) return;
    _consentDialogOpen = true;
    try {
      if (!await _confirmProviderConsent() || !mounted) return;
    } finally {
      _consentDialogOpen = false;
    }

    setState(() {
      if (retryQuestion == null) {
        _messages.add((fromUser: true, text: question));
        _question.clear();
      }
      _requestError = null;
      _sending = true;
    });
    try {
      final reply = await _api.ask(question);
      if (!mounted) return;
      setState(() {
        _messages.add((
          fromUser: false,
          text: '${reply.answer}\n\n${reply.disclaimer}',
        ));
        _retryQuestion = null;
      });
      _scrollToLatest();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _retryQuestion = question;
        _requestError = HealthAssistantApiService.errorMessage(error);
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _dismissRequestError() {
    setState(() {
      _retryQuestion = null;
      _requestError = null;
    });
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('AI Health Assistant')),
    body: Column(
      children: [
        Material(
          color: Theme.of(context).colorScheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.health_and_safety_outlined),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'General health education only. Do not use this assistant '
                    'for diagnosis or dosing. For emergencies, contact local '
                    'emergency services immediately. Ask a clinician about '
                    'personal decisions.',
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: _messages.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Ask a general health question. Do not include '
                      'identifying information.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: _messages.length + (_sending ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == _messages.length) {
                      return const ListTile(
                        leading: CircularProgressIndicator(),
                        title: Text('Preparing a response...'),
                      );
                    }
                    final message = _messages[index];
                    return Align(
                      alignment: message.fromUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 520),
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: message.fromUser
                              ? Theme.of(context).colorScheme.primaryContainer
                              : Theme.of(context).colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(message.text),
                      ),
                    );
                  },
                ),
        ),
        if (_requestError case final error? when _retryQuestion != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Material(
              color: Theme.of(context).colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(error),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: _sending
                              ? null
                              : () => _send(retryQuestion: _retryQuestion),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry question'),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: _sending ? null : _dismissRequestError,
                          child: const Text('Dismiss'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _question,
                    maxLength: 4000,
                    minLines: 1,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: 'Ask a general health question',
                      border: OutlineInputBorder(),
                      counterText: '',
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                IconButton(
                  tooltip: 'Send question',
                  onPressed: _sending || _retryQuestion != null ? null : _send,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
