import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth.dart';

const _red = Color(0xFFB51F2B);
const _ink = Color(0xFF151412);
const _muted = Color(0xFF706B5D);

/// Mensagem enviada ao anunciante; o visitante se identifica nela.
String contactMessage(String title, {GuestIdentity? guest}) => [
      'Olá! Tenho interesse no anúncio "$title".',
      if (guest != null)
        '\n*Nome:* ${guest.name}\n*É policial:* ${guest.isPolice ? 'Sim' : 'Não'}',
    ].join('\n');

/// Pede nome e confirmação sobre ser policial antes da conversa. Fecha
/// devolvendo um [GuestIdentity], ou nulo se a pessoa desistir.
class GuestContactSheet extends StatefulWidget {
  const GuestContactSheet({super.key});
  @override
  State<GuestContactSheet> createState() => _GuestContactSheetState();
}

class _GuestContactSheetState extends State<GuestContactSheet> {
  final _name = TextEditingController();
  bool? _isPolice;
  bool _saving = false;
  String? _nameError, _policeError;

  @override
  void initState() {
    super.initState();
    _fillFromLastTime();
  }

  Future<void> _fillFromLastTime() async {
    final last = await GuestIdentity.read();
    // Não apaga o que a pessoa já começou a digitar.
    if (last == null || !mounted || _name.text.isNotEmpty || _isPolice != null) {
      return;
    }
    _name.text = last.name;
    _isPolice = last.isPolice;
    setState(() {});
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final name = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    setState(() {
      _nameError = name.length < 3 ? 'Informe seu nome.' : null;
      _policeError = _isPolice == null ? 'Selecione Sim ou Não.' : null;
      _saving = _nameError == null && _policeError == null;
    });
    if (!_saving) return;
    final guest = GuestIdentity(name: name, isPolice: _isPolice!);
    await guest.save();
    if (mounted) Navigator.pop(context, guest);
  }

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
                      child: Text('Identifique-se',
                          style: TextStyle(
                              color: _ink,
                              fontSize: 24,
                              fontWeight: FontWeight.w800))),
                  IconButton(
                      tooltip: 'Fechar',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close)),
                ]),
                const Text(
                    'Informe seu nome e diga se você é policial. Essas informações vão na mensagem para o anunciante.',
                    style: TextStyle(color: _muted, height: 1.4)),
                const SizedBox(height: 18),
                TextField(
                  controller: _name,
                  enabled: !_saving,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [LengthLimitingTextInputFormatter(60)],
                  decoration: InputDecoration(
                      labelText: 'Nome',
                      errorText: _nameError,
                      prefixIcon: const Icon(Icons.person_outline)),
                ),
                const SizedBox(height: 14),
                const Text('Você é policial?',
                    style: TextStyle(color: _ink, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('Sim')),
                    ButtonSegment(value: false, label: Text('Não')),
                  ],
                  selected: _isPolice == null ? {} : {_isPolice!},
                  showSelectedIcon: false,
                  onSelectionChanged: _saving
                      ? null
                      : (selection) => setState(() {
                            _isPolice = selection.first;
                            _policeError = null;
                          }),
                ),
                if (_policeError != null) ...[
                  const SizedBox(height: 6),
                  Text(_policeError!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12)),
                ],
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _saving ? null : _submit,
                  style: FilledButton.styleFrom(
                      backgroundColor: _red,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(52)),
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.chat_bubble_outline),
                  label: Text(_saving ? 'Salvando...' : 'Abrir conversa'),
                ),
              ]),
        ),
      );
}
