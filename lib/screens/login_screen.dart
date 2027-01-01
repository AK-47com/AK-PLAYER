import 'package:flutter/material.dart';

import '../storage.dart';
import '../theme.dart';
import '../widgets.dart';
import '../xtream_api.dart';
import 'home_screen.dart';
import 'intro_animation.dart';

class LoginScreen extends StatefulWidget {
  final String? errorMessage;
  const LoginScreen({super.key, this.errorMessage});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _server = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _loading = false;
  bool _hidePass = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = widget.errorMessage;
    introDone.addListener(_focusFirst);
    _focusFirst();
  }

  void _focusFirst() {
    if (!introDone.value) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pf = FocusManager.instance.primaryFocus;
      if (mounted && (pf == null || pf is FocusScopeNode)) {
        FocusScope.of(context).nextFocus();
      }
    });
  }

  @override
  void dispose() {
    introDone.removeListener(_focusFirst);
    _server.dispose();
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  /// If only the address was typed, tries https (protected) first, then http.
  Future<XtreamClient> _connect(String server, String user, String pass) async {
    final lower = server.toLowerCase();
    final typedScheme = lower.startsWith('http://') || lower.startsWith('https://');
    if (!typedScheme) {
      final safe = XtreamClient(server: 'https://$server', username: user, password: pass)
        ..timeout = const Duration(seconds: 6);
      try {
        await safe.login();
        return safe..timeout = const Duration(seconds: 30);
      } on XtreamException catch (e) {
        if (e.message.startsWith('Wrong username')) rethrow;
      }
    }
    final client = XtreamClient(server: server, username: user, password: pass);
    await client.login();
    return client;
  }

  Future<void> _login() async {
    if (_server.text.trim().isEmpty || _user.text.trim().isEmpty || _pass.text.isEmpty) {
      setState(() => _error = 'Fill in all three fields.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final client = await _connect(_server.text.trim(), _user.text.trim(), _pass.text);
      await LoginStorage.save(SavedLogin(client.baseUrl, client.username, client.password));
      await AkStore.useAccount(client.baseUrl, client.username);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => HomeScreen(client: client)),
      );
    } on XtreamException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  InputDecoration _field(String label, {String? hint, Widget? suffix}) => InputDecoration(
        labelText: label,
        hintText: hint,
        suffixIcon: suffix,
        filled: true,
        fillColor: Ak.panel.withOpacity(0.7),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AkBackground(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Center(child: AkLogo(size: 64)),
                  const SizedBox(height: 10),
                  Text('Log in with your Xtream Codes details',
                      textAlign: TextAlign.center, style: TextStyle(color: Ak.muted)),
                  const SizedBox(height: 4),
                  Text('Highlight a box and press OK on the remote to type   •   $kAppVersion',
                      textAlign: TextAlign.center, style: TextStyle(color: Ak.dim, fontSize: 12)),
                  const SizedBox(height: 32),
                  TvTextField(
                    controller: _server,
                    autofocus: true,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.next,
                    decoration: _field('Server URL', hint: 'http://example.com:8080'),
                  ),
                  const SizedBox(height: 16),
                  TvTextField(
                    controller: _user,
                    autofillHints: const [AutofillHints.username],
                    textInputAction: TextInputAction.next,
                    decoration: _field('Username'),
                  ),
                  const SizedBox(height: 16),
                  TvTextField(
                    controller: _pass,
                    obscureText: _hidePass,
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _login(),
                    decoration: _field('Password',
                        suffix: IconButton(
                          tooltip: _hidePass ? 'Show password' : 'Hide password',
                          icon: Icon(_hidePass ? Icons.visibility : Icons.visibility_off),
                          onPressed: () => setState(() => _hidePass = !_hidePass),
                        )),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(_error!, style: const TextStyle(color: Color(0xFFFB7185))),
                  ],
                  const SizedBox(height: 14),
                  Text('Your login is encrypted on this device and only sent to your own server.',
                      textAlign: TextAlign.center, style: TextStyle(color: Ak.dim, fontSize: 12)),
                  const SizedBox(height: 14),
                  DecoratedBox(
                    decoration: BoxDecoration(gradient: Ak.goldGradient, borderRadius: BorderRadius.circular(14)),
                    child: SizedBox(
                      height: 54,
                      child: TextButton(
                        onPressed: _loading ? null : _login,
                        style: TextButton.styleFrom(
                          foregroundColor: Ak.bg,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: _loading
                            ? SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: Ak.bg),
                              )
                            : const Text('LOG IN',
                                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 2)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
