import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth.dart';
import 'registration.dart';

const _red = Color(0xFFB51F2B);
const _ink = Color(0xFF151412);
const _muted = Color(0xFF706B5D);

/// Formulário para alteração de senha. Fecha devolvendo os dados do usuário.
class EditProfileSheet extends StatefulWidget {
  const EditProfileSheet(
      {required this.user,
      required this.registry,
      required this.timestamp,
      this.passwords = const DatabasePasswords(),
      super.key});
  final PoliceUser user;
  final PoliceRegistry registry;
  final PasswordChecker passwords;
  final Object timestamp;
  @override
  State<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<EditProfileSheet> {
  final _current = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmation = TextEditingController();
  bool _showPasswords = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_current, _newPassword, _confirmation]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validate() {
    if (!isValidPassword(_current.text)) {
      return 'Digite sua senha atual para salvar.';
    }
    if (!isValidPassword(_newPassword.text)) {
      return 'A nova senha precisa ter 5 números e 1 letra.';
    }
    if (normalizePassword(_newPassword.text) !=
        normalizePassword(_confirmation.text)) {
      return 'As novas senhas não são iguais.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    final problem = _validate();
    setState(() {
      _error = problem;
      _saving = problem == null;
    });
    if (problem != null) return;
    String hash(TextEditingController c) =>
        hashPassword(widget.user.number, normalizePassword(c.text));
    String? error;
    try {
      final result = await widget.registry
          .updateProfile(widget.user,
              name: widget.user.name,
              phone: widget.user.phone,
              unit: widget.user.unit,
              passwords: widget.passwords,
              currentHash: hash(_current),
              newHash: hash(_newPassword),
              timestamp: widget.timestamp)
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;
      if (result.user case final user?) {
        Navigator.pop(context, user);
        return;
      }
      error = result.error;
    } on TimeoutException {
      error = 'Sem conexão. Confira a internet e tente de novo.';
    } on FirebaseException catch (e) {
      error = isPermissionDenied(e)
          ? 'O banco recusou a alteração. Confira se as regras do Firebase estão atualizadas.'
          : 'Não foi possível salvar. Tente novamente.';
    } catch (_) {
      error = 'Não foi possível salvar. Tente novamente.';
    }
    if (mounted) {
      setState(() {
        _error = error;
        _saving = false;
      });
    }
  }

  Widget _passwordField(TextEditingController controller, String label,
          {String? helper}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: controller,
          enabled: !_saving,
          obscureText: !_showPasswords,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: TextInputType.visiblePassword,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[0-9A-Za-z]')),
            LengthLimitingTextInputFormatter(6),
          ],
          decoration: InputDecoration(
              labelText: label,
              helperText: helper,
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                  tooltip: _showPasswords ? 'Ocultar senha' : 'Mostrar senha',
                  onPressed: () =>
                      setState(() => _showPasswords = !_showPasswords),
                  icon: Icon(_showPasswords
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined))),
        ),
      );

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              22, 14, 22, MediaQuery.viewInsetsOf(context).bottom + 22),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  const Expanded(
                      child: Text('Alterar senha',
                          style: TextStyle(
                              color: _ink,
                              fontSize: 24,
                              fontWeight: FontWeight.w800))),
                  IconButton(
                      tooltip: 'Fechar',
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close)),
                ]),
                Text('Número de polícia: ${widget.user.number}',
                    style: const TextStyle(color: _muted)),
                const SizedBox(height: 18),
                _passwordField(_current, 'Senha atual',
                    helper: 'Necessária para confirmar a alteração.'),
                _passwordField(_newPassword, 'Nova senha',
                    helper: '5 números e 1 letra, em qualquer posição.'),
                _passwordField(_confirmation, 'Repita a nova senha'),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(_error!, style: const TextStyle(color: _red)),
                  ),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                      backgroundColor: _red,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(52)),
                  child: _saving
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text('Salvar nova senha'),
                ),
              ]),
        ),
      );
}
