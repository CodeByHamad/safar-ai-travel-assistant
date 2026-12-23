import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/safar_logo.dart';
import 'email_otp_service.dart';

class EmailOtpScreen extends StatefulWidget {
  const EmailOtpScreen({
    super.key,
    required this.onVerified,
    required this.onCancel,
    this.service,
  });
  final VoidCallback onVerified;
  final Future<void> Function() onCancel;
  final EmailOtpService? service;
  @override
  State<EmailOtpScreen> createState() => _EmailOtpScreenState();
}

class _EmailOtpScreenState extends State<EmailOtpScreen> {
  late final _service = widget.service ?? EmailOtpService();
  final _code = TextEditingController();
  final _form = GlobalKey<FormState>();
  final _remaining = ValueNotifier<int>(0);
  Timer? _timer;
  EmailOtpChallenge? _challenge;
  bool _sending = false, _verifying = false, _cancelling = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _send();
    });
  }

  void _cooldown(int seconds) {
    _timer?.cancel();
    _remaining.value = seconds;
    if (seconds <= 0) return;
    final until = DateTime.now().add(Duration(seconds: seconds));
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final left = until.difference(DateTime.now()).inSeconds.clamp(0, 86400);
      _remaining.value = left;
      if (left == 0) timer.cancel();
    });
  }

  Future<void> _send({bool resend = false}) async {
    if (_sending || _verifying) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final challenge = await _service.request(resend: resend);
      if (!mounted) return;
      if (challenge.verified) {
        widget.onVerified();
        return;
      }
      setState(() {
        _challenge = challenge;
        _code.clear();
      });
      _cooldown(challenge.retryAfter);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is EmailOtpException
              ? error.message
              : 'The verification email could not be sent. Try again.',
        );
        if (error is EmailOtpException) _cooldown(error.retryAfter);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verify() async {
    if (_sending ||
        _verifying ||
        _challenge == null ||
        !_form.currentState!.validate())
      return;
    FocusScope.of(context).unfocus();
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      await _service.verify(_challenge!.id, _code.text.trim());
      if (mounted) widget.onVerified();
    } catch (error) {
      if (mounted)
        setState(
          () => _error = error is EmailOtpException
              ? error.message
              : 'Verification could not finish. Please retry.',
        );
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _cancel() async {
    if (_cancelling) return;
    setState(() => _cancelling = true);
    try {
      await widget.onCancel();
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _remaining.dispose();
    _code.dispose();
    if (widget.service == null) _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Verify Your Email'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: SafarLogo(height: 56)),
                  const SizedBox(height: 28),
                  Text(
                    'Check Your Inbox',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _sending
                        ? 'Sending a six-digit verification code to\n${_service.email}'
                        : 'Enter the six-digit code sent to\n${_service.email}',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _code,
                            enabled: !_sending && !_verifying,
                            keyboardType: TextInputType.number,
                            autofillHints: const [AutofillHints.oneTimeCode],
                            textAlign: TextAlign.center,
                            maxLength: 6,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 8,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Verification Code',
                              hintText: '000000',
                              counterText: '',
                            ),
                            validator: (s) =>
                                RegExp(r'^\d{6}$').hasMatch(s ?? '')
                                ? null
                                : 'Enter all six digits.',
                            onFieldSubmitted: (_) => _verify(),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'The code expires in 5 minutes. Check Spam or Junk if it does not arrive.',
                            textAlign: TextAlign.center,
                          ),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            onPressed:
                                _sending || _verifying || _challenge == null
                                ? null
                                : _verify,
                            icon: _verifying
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.verified_outlined),
                            label: Text(
                              _sending
                                  ? 'Sending Code…'
                                  : _verifying
                                  ? 'Verifying…'
                                  : 'Verify Email',
                            ),
                          ),
                          ValueListenableBuilder<int>(
                            valueListenable: _remaining,
                            builder: (context, seconds, _) => TextButton(
                              onPressed: _sending || _verifying || seconds > 0
                                  ? null
                                  : () => _send(resend: _challenge != null),
                              child: Text(
                                seconds > 0
                                    ? 'Resend Code in ${seconds}s'
                                    : 'Send Code Again',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: _cancelling ? null : _cancel,
                    child: const Text('Use Another Account'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
