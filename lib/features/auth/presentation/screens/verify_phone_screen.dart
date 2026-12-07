import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class VerifyPhoneScreen extends StatefulWidget {
  const VerifyPhoneScreen({super.key, this.auth});

  final FirebaseAuth? auth;

  @override
  State<VerifyPhoneScreen> createState() => _VerifyPhoneScreenState();
}

class _VerifyPhoneScreenState extends State<VerifyPhoneScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  late final FirebaseAuth _auth = widget.auth ?? FirebaseAuth.instance;
  late final String? _owner = _auth.currentUser?.uid;
  String? _verificationId;
  String? _message;
  bool _busy = false;
  bool _complete = false;
  int _attempt = 0;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  User? get _verifiedUser {
    final user = _auth.currentUser;
    return user?.uid == _owner && user?.emailVerified == true ? user : null;
  }

  bool _isCurrent(int attempt) => mounted && !_complete && attempt == _attempt;

  Future<void> _send() async {
    if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(_phone.text.trim())) {
      setState(() => _message = 'Enter a number with its country code.');
      return;
    }
    if (_verifiedUser == null) {
      setState(() => _message = 'Sign in with a verified email first.');
      return;
    }
    final attempt = ++_attempt;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: _phone.text.trim(),
        verificationCompleted: (credential) => _link(credential, attempt),
        verificationFailed: (error) => _failed(error, attempt),
        codeSent: (id, _) {
          if (!_isCurrent(attempt)) return;
          if (_verifiedUser == null) {
            _failed(StateError('The signed-in account changed'), attempt);
            return;
          }
          setState(() {
            _verificationId = id;
            _busy = _linking;
            if (!_linking) _message = 'Enter the code sent to your phone.';
          });
        },
        codeAutoRetrievalTimeout: (_) {},
      );
    } catch (error) {
      _failed(error, attempt);
    }
  }

  void _failed(Object error, int attempt) {
    if (!_isCurrent(attempt)) return;
    final code = error is FirebaseAuthException ? error.code : '';
    setState(() {
      _busy = false;
      _message = _verifiedUser == null
          ? 'Sign in with a verified email and try again.'
          : switch (code) {
              'invalid-verification-code' => 'That SMS code is incorrect.',
              'session-expired' => 'The SMS code expired. Ask for a new code.',
              'credential-already-in-use' =>
                'This number is linked to another account.',
              'operation-not-allowed' =>
                'Phone verification is disabled for this project.',
              'too-many-requests' => 'Too many attempts. Try again later.',
              _ => 'Phone verification could not be completed. Try again.',
            };
    });
  }

  bool _linking = false;

  Future<void> _link(PhoneAuthCredential credential, int attempt) async {
    if (!_isCurrent(attempt) || _linking) return;
    final user = _verifiedUser;
    if (user == null) {
      _failed(StateError('The signed-in account changed'), attempt);
      return;
    }
    setState(() {
      _linking = true;
      _busy = true;
    });
    try {
      await user.linkWithCredential(credential);
      if (!_isCurrent(attempt)) return;
      if (_verifiedUser == null) {
        _failed(StateError('The signed-in account changed'), attempt);
        return;
      }
      setState(() {
        _complete = true;
        _busy = false;
        _message = 'Phone verified and linked to your account.';
      });
      _code.clear();
      _phone.clear();
    } catch (error) {
      _failed(error, attempt);
    } finally {
      _linking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = _verificationId;
    final linked =
        _verifiedUser != null &&
        (_complete || _verifiedUser?.phoneNumber != null);
    return Scaffold(
      appBar: AppBar(title: const Text('Verify phone')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (linked)
            Text(_message ?? 'A verified phone is already linked.')
          else ...[
            const Text('Firebase uses your phone number to send an SMS code.'),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              enabled: !_busy && id == null,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone number with country code',
                hintText: '+880…',
              ),
            ),
            if (id == null)
              FilledButton(
                onPressed: _busy ? null : _send,
                child: const Text('Send SMS code'),
              )
            else ...[
              TextField(
                controller: _code,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 6,
                decoration: const InputDecoration(labelText: 'SMS code'),
              ),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () {
                        final code = _code.text;
                        if (code.length != 6) {
                          setState(
                            () => _message = 'Enter the six-digit SMS code.',
                          );
                          return;
                        }
                        _link(
                          PhoneAuthProvider.credential(
                            verificationId: id,
                            smsCode: code,
                          ),
                          _attempt,
                        );
                      },
                child: const Text('Verify and link phone'),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _attempt++;
                        _verificationId = null;
                        _code.clear();
                        _message = null;
                      }),
                child: const Text('Request a new code'),
              ),
            ],
            if (_busy) const LinearProgressIndicator(),
            if (_message != null) Text(_message!),
          ],
        ],
      ),
    );
  }
}
