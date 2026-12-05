import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../data/services/community_api_service.dart';

class CommunityPostFormScreen extends StatefulWidget {
  const CommunityPostFormScreen({super.key, this.apiService});
  final CommunityApiService? apiService;
  @override
  State<CommunityPostFormScreen> createState() =>
      _CommunityPostFormScreenState();
}

class _CommunityPostFormScreenState extends State<CommunityPostFormScreen> {
  late final CommunityApiService _api =
      widget.apiService ??
      CommunityApiService(ApiClient(authService: FirebaseAuthService()));
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _content = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      await _api.createPost(title: _title.text, content: _content.text);
      if (mounted) context.pop(true);
    } catch (error) {
      if (!mounted) return;
      final status = error is DioException ? error.response?.statusCode : null;
      final message = switch (status) {
        401 => 'Please sign in again.',
        403 => 'Email verification required.',
        409 => 'Synchronize your account on Home first.',
        422 => 'Invalid post. Check title and content.',
        _ => 'Unable to publish your post. Please retry.',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('New Community Post')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            controller: _title,
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: 'Title',
              border: OutlineInputBorder(),
            ),
            validator: (value) => (value == null || value.trim().isEmpty)
                ? 'Title is required'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _content,
            maxLength: 5000,
            minLines: 5,
            maxLines: 10,
            decoration: const InputDecoration(
              labelText: 'Content',
              border: OutlineInputBorder(),
            ),
            validator: (value) => (value == null || value.trim().isEmpty)
                ? 'Content is required'
                : null,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.send),
            label: Text(_saving ? 'Publishing...' : 'Publish'),
          ),
        ],
      ),
    ),
  );
}
