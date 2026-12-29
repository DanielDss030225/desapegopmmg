import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Telefone só com DDD e número, sem o 55 do Brasil.
String localPhone(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  return digits.startsWith('55') && (digits.length == 12 || digits.length == 13)
      ? digits.substring(2)
      : digits;
}

bool isValidContactPhone(String phone) =>
    RegExp(r'^[1-9][1-9]\d{8,9}$').hasMatch(localPhone(phone));

/// Formas em que o mesmo telefone pode estar gravado nos anúncios antigos:
/// com ou sem o nono dígito, e com ou sem o 55.
Set<String> phoneVariants(String phone) {
  if (!isValidContactPhone(phone)) return {};
  final local = localPhone(phone);
  final area = local.substring(0, 2);
  final number = local.substring(2);
  final locals = {
    local,
    if (number.length == 9 && number.startsWith('9'))
      '$area${number.substring(1)}',
    if (number.length == 8 && RegExp('^[6-9]').hasMatch(number))
      '${area}9$number',
  };
  return {...locals, for (final value in locals) '55$value'};
}

/// Pede o telefone de contato antes de liberar o perfil e a publicação.
class ContactPhoneGate extends StatefulWidget {
  const ContactPhoneGate({
    required this.onSave,
    required this.formatter,
    this.initialPhone = '',
    this.onCancel,
    this.onLogout,
    super.key,
  });

  /// Recebe o telefone só com números. Um erro mantém a tela aberta.
  final Future<void> Function(String phone) onSave;
  final TextInputFormatter formatter;
  final String initialPhone;
  final VoidCallback? onCancel, onLogout;

  @override
  State<ContactPhoneGate> createState() => _ContactPhoneGateState();
}

class _ContactPhoneGateState extends State<ContactPhoneGate> {
  late final _phone = TextEditingController(text: widget.initialPhone);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!isValidContactPhone(_phone.text)) {
      setState(() => _error = 'Informe o telefone com DDD.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(localPhone(_phone.text));
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'Não foi possível salvar. Confira sua internet e tente novamente.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.phone_outlined,
                    size: 48, color: Color(0xFF2D6FA8)),
                const SizedBox(height: 16),
                const Text('Seu número de contato',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Color(0xFF151412),
                        fontSize: 24,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text(
                    'Ele aparece para quem quiser falar com você e traz para o '
                    'seu perfil os anúncios já publicados com esse telefone.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF6B6556), height: 1.4)),
                const SizedBox(height: 24),
                TextField(
                  controller: _phone,
                  enabled: !_saving,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  inputFormatters: [widget.formatter],
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Telefone / WhatsApp',
                    hintText: '(31) 99999-9999',
                    errorText: _error,
                    errorMaxLines: 3,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF151412),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 50)),
                  child: _saving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Salvar e continuar'),
                ),
                if (widget.onCancel != null)
                  TextButton(
                      onPressed: _saving ? null : widget.onCancel,
                      child: const Text('Cancelar')),
                if (widget.onLogout != null)
                  TextButton(
                      onPressed: _saving ? null : widget.onLogout,
                      child: const Text('Sair da conta')),
              ],
            ),
          ),
        ),
      );
}
