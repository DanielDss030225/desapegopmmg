import 'dart:async';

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
        '\n*Nome:* ${guest.name}\n*Número de polícia:* ${guest.number}',
    ].join('\n');

/// Pede nome e número de polícia ao visitante antes da conversa. Fecha
/// devolvendo um [GuestIdentity], ou nulo se a pessoa desistir.
class GuestContactSheet extends StatefulWidget {
  const GuestContactSheet({required this.isListed, super.key});

  /// Diz se o número está na lista de militares.
  final Future<bool> Function(String number) isListed;
  @override
  State<GuestContactSheet> createState() => _GuestContactSheetState();
}

class _GuestContactSheetState extends State<GuestContactSheet> {
  final _name = TextEditingController();
  final _number = TextEditingController();
  bool _checking = false;
  String? _nameError, _numberError;

  @override
  void initState() {
    super.initState();
    _fillFromLastTime();
  }

  Future<void> _fillFromLastTime() async {
    final last = await GuestIdentity.read();
    // Não apaga o que a pessoa já começou a digitar.
    if (last == null ||
        !mounted ||
        _name.text.isNotEmpty ||
        _number.text.isNotEmpty) {
      return;
    }
    _name.text = last.name;
    _number.text = last.number;
  }

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_checking) return;
    final name = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final number = _number.text;
    setState(() {
      _nameError = name.length < 3 ? 'Informe seu nome.' : null;
      _numberError = number.isEmpty ? 'Informe seu número de polícia.' : null;
      _checking = _nameError == null && _numberError == null;
    });
    if (!_checking) return;
    String? error;
    try {
      final listed =
          await widget.isListed(number).timeout(const Duration(seconds: 15));
      if (listed) {
        final guest = GuestIdentity(name: name, number: number);
        await guest.save();
        if (mounted) Navigator.pop(context, guest);
        return;
      }
      error = 'Este número não está na lista de militares cadastrados.';
    } catch (_) {
      error =
          'Não foi possível conferir. Verifique a internet e tente de novo.';
    }
    if (mounted) {
      setState(() {
        _numberError = error;
        _checking = false;
      });
    }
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
                    'Seu nome e número de polícia vão na mensagem para o anunciante.',
                    style: TextStyle(color: _muted, height: 1.4)),
                const SizedBox(height: 18),
                TextField(
                  controller: _name,
                  enabled: !_checking,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [LengthLimitingTextInputFormatter(60)],
                  decoration: InputDecoration(
                      labelText: 'Nome',
                      errorText: _nameError,
                      prefixIcon: const Icon(Icons.person_outline)),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _number,
                  enabled: !_checking,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  decoration: InputDecoration(
                      labelText: 'Número de polícia',
                      hintText: 'Somente números, com o dígito',
                      errorText: _numberError,
                      errorMaxLines: 3,
                      prefixIcon: const Icon(Icons.badge_outlined)),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _checking ? null : _submit,
                  style: FilledButton.styleFrom(
                      backgroundColor: _red,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(52)),
                  icon: _checking
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.chat_bubble_outline),
                  label: Text(_checking ? 'Conferindo...' : 'Abrir conversa'),
                ),
              ]),
        ),
      );
}
