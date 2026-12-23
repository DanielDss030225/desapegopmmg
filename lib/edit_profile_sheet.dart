import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth.dart';
import 'main.dart' show BrazilianPhoneInputFormatter;
import 'registration.dart';

const _red = Color(0xFFB51F2B);
const _ink = Color(0xFF151412);
const _muted = Color(0xFF706B5D);

/// Formulário dos dados da pessoa. Fecha devolvendo os dados atualizados.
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
  late final _name = TextEditingController(text: widget.user.name);
  late final _phone =
      TextEditingController(text: formatPhone(widget.user.phone));
  late final _unit = TextEditingController(text: widget.user.unit);
  final _newPassword = TextEditingController();
  final _confirmation = TextEditingController();
  final _current = TextEditingController();
  bool _changePassword = false;
  bool _showPasswords = false;
  bool _saving = false;
  String? _error;

  /// O acesso de administrador depende deste telefone.
  bool get _isAdmin => widget.user.phone == adminPhone;

  @override
  void dispose() {
    for (final c in [
      _name,
      _phone,
      _unit,
      _newPassword,
      _confirmation,
      _current
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validate() {
    if (_name.text.trim().length < 3) return 'Informe seu nome.';
    if (onlyDigits(_phone.text).length < 10) {
      return 'Informe um número de telefone válido.';
    }
    if (_changePassword) {
      if (!isValidPassword(_newPassword.text)) {
        return 'A nova senha precisa ter 5 números e 1 letra.';
      }
      if (normalizePassword(_newPassword.text) !=
          normalizePassword(_confirmation.text)) {
        return 'As novas senhas não são iguais.';
      }
    }
    if (!isValidPassword(_current.text)) {
      return 'Digite sua senha atual para salvar.';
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
              name: _name.text.trim(),
              phone: onlyDigits(_phone.text),
              unit: _unit.text.trim(),
              passwords: widget.passwords,
              currentHash: hash(_current),
              newHash: _changePassword ? hash(_newPassword) : null,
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

  Widget _field(TextEditingController controller, String label, IconData icon,
          {bool enabled = true,
          String? helper,
          TextInputType? keyboard,
          TextCapitalization capitalization = TextCapitalization.none,
          List<TextInputFormatter>? formatters}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: controller,
          enabled: enabled && !_saving,
          keyboardType: keyboard,
          textCapitalization: capitalization,
          inputFormatters: formatters,
          decoration: InputDecoration(
              labelText: label,
              helperText: helper,
              helperMaxLines: 2,
              prefixIcon: Icon(icon)),
        ),
      );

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
                      child: Text('Editar dados',
                          style: TextStyle(
                              color: _ink,
                              fontSize: 25,
                              fontWeight: FontWeight.w800))),
                  IconButton(
                      tooltip: 'Fechar',
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close)),
                ]),
                Text('Número de polícia: ${widget.user.number}',
                    style: const TextStyle(color: _muted)),
                const SizedBox(height: 18),
                _field(_name, 'Nome', Icons.person_outline,
                    capitalization: TextCapitalization.words,
                    formatters: [LengthLimitingTextInputFormatter(60)]),
                _field(_phone, 'Telefone', Icons.phone_outlined,
                    enabled: !_isAdmin,
                    helper: _isAdmin
                        ? 'O telefone do administrador não pode ser trocado aqui.'
                        : 'Usado para entrar e para o contato pelo WhatsApp.',
                    keyboard: TextInputType.phone,
                    formatters: [BrazilianPhoneInputFormatter()]),
                _field(_unit, 'Unidade', Icons.shield_outlined,
                    formatters: [LengthLimitingTextInputFormatter(80)]),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _changePassword,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() {
                            _changePassword = value;
                            _newPassword.clear();
                            _confirmation.clear();
                          }),
                  title: const Text('Trocar minha senha'),
                ),
                const SizedBox(height: 8),
                if (_changePassword) ...[
                  _passwordField(_newPassword, 'Nova senha',
                      helper: '5 números e 1 letra, em qualquer posição.'),
                  _passwordField(_confirmation, 'Repita a nova senha'),
                ],
                _passwordField(_current, 'Senha atual',
                    helper: 'Necessária para salvar as alterações.'),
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
                      minimumSize: const Size.fromHeight(54)),
                  child: _saving
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text('Salvar alterações'),
                ),
              ]),
        ),
      );
}
