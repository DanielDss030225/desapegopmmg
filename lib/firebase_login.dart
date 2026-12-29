import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'layout.dart';

const _blue = Color(0xFF2D6FA8);
const _red = Color(0xFFB51F2B);
const _muted = Color(0xFF6B6556);
Future<void>? _googleInitialization;

class FirebaseLoginScreen extends StatefulWidget {
  const FirebaseLoginScreen(
      {required this.onAuthenticated,
      this.reason,
      this.announce = false,
      super.key});
  final String? reason;
  final bool announce;
  final Future<void> Function(User user, bool announce) onAuthenticated;

  @override
  State<FirebaseLoginScreen> createState() => _FirebaseLoginScreenState();
}

class _FirebaseLoginScreenState extends State<FirebaseLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _registering = false;
  bool _showPassword = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _saveAccount(User user) async {
    final ref = FirebaseDatabase.instance.ref('users/${user.uid}');
    final snapshot = await ref.get().timeout(const Duration(seconds: 4));
    final savedName = snapshot.child('displayName').value;
    final name = '${savedName ?? ''}'.trim().isNotEmpty
        ? '${savedName ?? ''}'.trim()
        : user.displayName?.trim().isNotEmpty == true
            ? user.displayName!.trim()
            : _name.text.trim();
    await ref.update({
      'email': user.email ?? _email.text.trim(),
      'displayName': name,
      'photoUrl': user.photoURL ?? '',
      if (!snapshot.exists) 'createdAt': ServerValue.timestamp,
    }).timeout(const Duration(seconds: 4));
  }

  Future<void> _saveAccountBestEffort(User user) async {
    try {
      await _saveAccount(user);
    } catch (error) {
      debugPrint(
          'Perfil autenticado não foi salvo no Realtime Database: $error');
    }
  }

  Future<void> _finish(UserCredential credential) async {
    final user = credential.user;
    if (user == null) throw StateError('O Firebase não retornou a conta.');
    // A gravação do perfil não pode bloquear a navegação depois que o Firebase
    // Auth já confirmou a conta.
    unawaited(_saveAccountBestEffort(user));
    // A authStateChanges do Firebase pode reconstruir a árvore que abriu esta
    // tela. O callback usa o Navigator raiz e precisa concluir a navegação
    // mesmo que este formulário já tenha sido removido.
    await widget.onAuthenticated(user, widget.announce);
  }

  Future<void> _emailAction() async {
    if (_loading || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = FirebaseAuth.instance;
      final credential = _registering
          ? await auth.createUserWithEmailAndPassword(
              email: _email.text.trim(), password: _password.text)
          : await auth.signInWithEmailAndPassword(
              email: _email.text.trim(), password: _password.text);
      if (_registering) {
        try {
          await credential.user?.updateDisplayName(_name.text.trim());
          await credential.user?.sendEmailVerification();
        } on FirebaseAuthException catch (error) {
          debugPrint(
              'Conta criada; atualização de perfil/verificação falhou: ${error.code}');
        }
      }
      await _finish(credential);
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _error = _authMessage(error));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Não foi possível entrar. Tente novamente.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _googleAction() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = FirebaseAuth.instance;
      late final UserCredential credential;
      if (kIsWeb) {
        credential = await auth.signInWithPopup(GoogleAuthProvider());
      } else {
        final google = GoogleSignIn.instance;
        await (_googleInitialization ??= google.initialize());
        final account = await google.authenticate();
        final googleAuth = account.authentication;
        credential =
            await auth.signInWithCredential(GoogleAuthProvider.credential(
          idToken: googleAuth.idToken,
        ));
      }
      await _finish(credential);
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _error = _authMessage(error));
    } on GoogleSignInException catch (error) {
      if (error.code != GoogleSignInExceptionCode.canceled && mounted) {
        setState(() => _error = 'Não foi possível entrar com Google.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Não foi possível entrar com Google.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Informe seu e-mail para receber o link.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) {
        setState(() => _error = 'Enviamos um link de redefinição para $email.');
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _error = _authMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _authMessage(FirebaseAuthException error) => switch (error.code) {
        'email-already-in-use' => 'Este e-mail já tem uma conta. Entre nela.',
        'invalid-email' => 'Confira o formato do e-mail.',
        'weak-password' => 'Escolha uma senha com pelo menos 6 caracteres.',
        'user-not-found' ||
        'wrong-password' ||
        'invalid-credential' =>
          'E-mail ou senha incorretos.',
        'too-many-requests' => 'Muitas tentativas. Aguarde e tente de novo.',
        'network-request-failed' => 'Sem conexão. Confira sua internet.',
        'popup-blocked' => 'Permita a janela do Google e tente de novo.',
        _ => 'Não foi possível autenticar (${error.code}).',
      };

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: _blue),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFD7DEEA)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFD7DEEA)),
        ),
      );

  Widget _panel() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 42, vertical: 36),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Acesso à Conta',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Color(0xFF18263A),
                          fontSize: 22,
                          fontWeight: FontWeight.w500)),
                  if (widget.reason != null) ...[
                    const SizedBox(height: 10),
                    Text(widget.reason!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: _muted)),
                  ],
                  const SizedBox(height: 30),
                  if (_registering) ...[
                    TextFormField(
                      controller: _name,
                      enabled: !_loading,
                      textCapitalization: TextCapitalization.words,
                      decoration: _decoration('Nome', Icons.person_outline),
                      validator: (value) =>
                          value!.trim().length < 2 ? 'Informe seu nome.' : null,
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextFormField(
                    controller: _email,
                    enabled: !_loading,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: _decoration('E-mail', Icons.email_outlined),
                    validator: (value) =>
                        value == null || !value.trim().contains('@')
                            ? 'Informe um e-mail válido.'
                            : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _password,
                    enabled: !_loading,
                    obscureText: !_showPassword,
                    autofillHints: [
                      _registering
                          ? AutofillHints.newPassword
                          : AutofillHints.password
                    ],
                    decoration:
                        _decoration('Senha', Icons.lock_outline).copyWith(
                      suffixIcon: IconButton(
                        tooltip:
                            _showPassword ? 'Ocultar senha' : 'Mostrar senha',
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                        icon: Icon(_showPassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined),
                      ),
                    ),
                    validator: (value) => value == null || value.length < 6
                        ? 'A senha precisa ter pelo menos 6 caracteres.'
                        : null,
                    onFieldSubmitted: (_) => _emailAction(),
                  ),
                  if (!_registering)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _loading ? null : _resetPassword,
                        child: const Text('Esqueci minha senha'),
                      ),
                    )
                  else
                    const SizedBox(height: 18),
                  if (_error != null) ...[
                    const SizedBox(height: 4),
                    Text(_error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color:
                                _error!.startsWith('Enviamos') ? _blue : _red)),
                  ],
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: _loading ? null : _emailAction,
                    style: FilledButton.styleFrom(
                      backgroundColor: _blue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: _loading
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : Text(_registering ? 'Criar conta' : 'Entrar'),
                  ),
                  const SizedBox(height: 18),
                  const Row(children: [
                    Expanded(child: Divider()),
                    Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text('ou', style: TextStyle(color: _muted))),
                    Expanded(child: Divider()),
                  ]),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _loading ? null : _googleAction,
                    icon: const Text('G',
                        style: TextStyle(
                            fontSize: 19,
                            color: Color(0xFF4285F4),
                            fontWeight: FontWeight.w800)),
                    label: const Text('Continuar com Google'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF26374A),
                      minimumSize: const Size.fromHeight(48),
                      side: const BorderSide(color: Color(0xFFD7DEEA)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(_registering
                          ? 'Já tem uma conta? '
                          : 'Não tem uma conta? '),
                      TextButton(
                        onPressed: _loading
                            ? null
                            : () => setState(() {
                                  _registering = !_registering;
                                  _error = null;
                                }),
                        child: Text(_registering ? 'Entrar' : 'Cadastre-se'),
                      ),
                    ],
                  ),
                  if (Navigator.of(context).canPop())
                    TextButton(
                      onPressed:
                          _loading ? null : () => Navigator.of(context).pop(),
                      child: const Text('Continuar como visitante'),
                    ),
                ],
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final wide = isWideLayout(context);
    return Scaffold(
      backgroundColor: Colors.white,
      body: wide
          ? Row(children: [
              Expanded(
                child: Stack(fit: StackFit.expand, children: [
                  Image.asset('assets/login_bg.jpg', fit: BoxFit.cover),
                  ColoredBox(color: Colors.black.withValues(alpha: .42)),
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(48),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image(
                              image: AssetImage('assets/shield_logo.png'),
                              height: 94),
                          SizedBox(height: 18),
                          Text('Desapego PMMG',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800)),
                          SizedBox(height: 8),
                          Text('Compra, venda e desapego entre policiais.',
                              textAlign: TextAlign.center,
                              style:
                                  TextStyle(color: Colors.white, fontSize: 17)),
                        ],
                      ),
                    ),
                  ),
                ]),
              ),
              Expanded(child: _panel()),
            ])
          : SafeArea(child: _panel()),
    );
  }
}
