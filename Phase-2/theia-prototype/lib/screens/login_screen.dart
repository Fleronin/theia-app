// LOGIN screen from the WRS mock-up, plus a simulated access-card tap
// for simplified authentication (NFR2 OFR1).

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  Role _role = Role.user;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_user.text.trim().isEmpty || _pass.text.isEmpty) {
      setState(() => _error = 'Enter your username and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await context.read<AppState>().login(
      _user.text,
      _pass.text,
      _role,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
  }

  Future<void> _accessCard() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    await context.read<AppState>().loginWithAccessCard();
    if (mounted) setState(() => _busy = false);
  }

  void _forgot() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Demo accounts'),
        content: const Text(
          'This prototype has no password reset.\n\n'
          'User: dana / 1234\n'
          'Caretaker: caretaker / 1234',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final caretaker = _role == Role.caretaker;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      label: 'THEIA',
                      child: Container(
                        width: 48,
                        height: 48,
                        color: TheiaColors.ink,
                        child: Transform.rotate(
                          angle: 0.6,
                          child: const Icon(
                            Icons.navigation,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Semantics(
                      header: true,
                      child: Text(
                        caretaker ? 'CARETAKER LOGIN' : 'LOGIN',
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      caretaker
                          ? 'Sign in to manage buildings and users.'
                          : 'Sign in to start your route.',
                      style: const TextStyle(color: TheiaColors.muted),
                    ),
                    const SizedBox(height: 32),
                    const Text('USER', style: kLabelStyle),
                    const SizedBox(height: 6),
                    Semantics(
                      label: 'Username',
                      textField: true,
                      child: TextField(
                        controller: _user,
                        autofillHints: const [AutofillHints.username],
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text('PASS', style: kLabelStyle),
                    const SizedBox(height: 6),
                    Semantics(
                      label: 'Password',
                      textField: true,
                      child: TextField(
                        controller: _pass,
                        obscureText: true,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) => _submit(),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          style: const TextStyle(color: TheiaColors.closure),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Enter'),
                      ),
                    ),
                    if (!caretaker) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _accessCard,
                          icon: const Icon(Icons.nfc),
                          label: const Text('Tap access card'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: _forgot,
                        child: const Text('Forgot password?'),
                      ),
                    ),
                    Center(
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: TheiaColors.muted,
                          textStyle: const TextStyle(fontSize: 13),
                        ),
                        onPressed: () => setState(() {
                          _role = caretaker ? Role.user : Role.caretaker;
                          _error = null;
                        }),
                        child: Text(
                          caretaker
                              ? 'Sign in as user'
                              : 'Sign in as caretaker',
                        ),
                      ),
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
}
