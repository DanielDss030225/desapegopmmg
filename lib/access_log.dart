import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'auth.dart';
import 'registration.dart';

const _red = Color(0xFFB51F2B);
const _ink = Color(0xFF151412);
const _muted = Color(0xFF706B5D);
const _blueAccent = Color(0xFF2D6FA8);

/// Quantas vezes uma pessoa, ou um IP de visitante, abriu o sistema.
class AccessEntry {
  const AccessEntry(
      {required this.count,
      required this.lastAt,
      this.name = '',
      this.number = '',
      this.ip = ''});

  factory AccessEntry.fromMap(Map<Object?, Object?> data) => AccessEntry(
      count: (data['count'] as num? ?? 0).toInt(),
      lastAt: (data['lastAt'] as num? ?? 0).toInt(),
      name: '${data['name'] ?? ''}',
      number: '${data['number'] ?? ''}',
      ip: '${data['ip'] ?? ''}');

  final int count, lastAt;
  final String name, number, ip;
  bool get isGuest => number.isEmpty;
}

/// Chave em `acessos`: pontos e dois-pontos do IP viram "_", porque o banco
/// não aceita pontos em chaves.
String accessKey({String? number, String ip = ''}) => number != null
    ? 'm_$number'
    : 'v_${ip.isEmpty ? 'desconhecido' : ip.replaceAll(RegExp('[^0-9A-Za-z]'), '_')}';

/// O navegador e o celular não sabem o próprio IP público; o ipify responde
/// só isso. Vazio se não for possível descobrir.
Future<String> _publicIp() async {
  try {
    final response = await http
        .get(Uri.parse('https://api.ipify.org'))
        .timeout(const Duration(seconds: 10));
    final ip = response.body.trim();
    return response.statusCode == 200 &&
            RegExp(r'^[0-9A-Fa-f.:]{3,45}$').hasMatch(ip)
        ? ip
        : '';
  } catch (_) {
    return '';
  }
}

/// Conta mais um acesso de [user], ou do IP, se for visitante. Uma falha aqui
/// nunca atrapalha o uso do app.
Future<void> recordAccess(PoliceUser? user) async {
  try {
    final ip = user == null ? await _publicIp() : '';
    final name = user?.name ?? '';
    await FirebaseDatabase.instance
        .ref('acessos/${accessKey(number: user?.number, ip: ip)}')
        .update({
      'count': ServerValue.increment(1),
      'lastAt': ServerValue.timestamp,
      if (user != null) ...{
        'number': user.number,
        'name': name.length > 60 ? name.substring(0, 60) : name,
      } else if (ip.isNotEmpty)
        'ip': ip,
    });
  } catch (error) {
    debugPrint('Acesso não registrado: $error');
  }
}

/// Lê os acessos com a senha do administrador; nulo se ela estiver errada.
///
/// O app não usa Firebase Auth, então o banco não sabe quem está lendo. A regra
/// de `acessos` exige que o limite da consulta seja "~" e a senha embaralhada.
/// Nenhuma chave vem depois de "~", por isso a lista chega completa.
Future<List<AccessEntry>?> _loadAccesses(String password) async {
  const timeout = Duration(seconds: 15);
  final database = FirebaseDatabase.instance.ref();
  final number = (await database
          .child('telefones/$adminPhone/number')
          .get()
          .timeout(timeout))
      .value;
  if (number == null) return null;
  final hash = hashPassword('$number', normalizePassword(password));
  if (!await const DatabasePasswords().check('$number', hash)) return null;
  final snapshot = await database
      .child('acessos')
      .orderByKey()
      .endAt('~${hash.replaceAll('/', '_')}')
      .get()
      .timeout(timeout);
  return [
    for (final child in snapshot.children)
      if (child.value case final Map data) AccessEntry.fromMap(data)
  ];
}

String _formatDate(int milliseconds) {
  final d = DateTime.fromMillisecondsSinceEpoch(milliseconds);
  String two(int n) => '$n'.padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} às '
      '${two(d.hour)}:${two(d.minute)}';
}

String _accesses(int count) => count == 1 ? '1 acesso' : '$count acessos';

/// Seção da área administrativa com o total de acessos e quem acessou.
class AccessPanel extends StatefulWidget {
  const AccessPanel({this.load = _loadAccesses, super.key});
  final Future<List<AccessEntry>?> Function(String password) load;
  @override
  State<AccessPanel> createState() => _AccessPanelState();
}

class _AccessPanelState extends State<AccessPanel>
    with AutomaticKeepAliveClientMixin {
  static const _pageSize = 10;
  final _password = TextEditingController();
  List<AccessEntry>? _entries;
  int _visible = _pageSize;
  bool _loading = false;
  String? _error;

  // Continua aberta quando sai da área visível da lista.
  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    if (!isValidPassword(_password.text)) {
      setState(() => _error = 'A senha tem 5 números e 1 letra.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    List<AccessEntry>? entries;
    String? error;
    try {
      entries = await widget.load(_password.text);
      if (entries == null) error = 'Senha incorreta.';
      entries?.sort((a, b) => b.lastAt.compareTo(a.lastAt));
    } on FirebaseException catch (e) {
      error = isPermissionDenied(e)
          ? 'O banco recusou a leitura. Confira se as regras do Firebase estão atualizadas.'
          : 'Não foi possível carregar os acessos.';
    } catch (_) {
      error = 'Não foi possível carregar. Verifique a internet.';
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = error;
      _entries = entries ?? _entries;
    });
  }

  Widget _metric(String label, int value) => Expanded(
        child: Column(children: [
          Text('$value',
              style: const TextStyle(
                  color: _ink, fontSize: 24, fontWeight: FontWeight.w800)),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, fontSize: 12.5)),
        ]),
      );

  List<Widget> _locked() => [
        const Text('Digite sua senha para ver quem acessou.',
            style: TextStyle(color: _muted)),
        const SizedBox(height: 10),
        TextField(
          controller: _password,
          enabled: !_loading,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: TextInputType.visiblePassword,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[0-9A-Za-z]')),
            LengthLimitingTextInputFormatter(6),
          ],
          onSubmitted: (_) => _load(),
          decoration: const InputDecoration(
              labelText: 'Senha do administrador',
              prefixIcon: Icon(Icons.lock_outline)),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.visibility_outlined),
          label: Text(_loading ? 'Carregando...' : 'Ver acessos'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
      ];

  List<Widget> _unlocked(List<AccessEntry> entries) => [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _metric(
              'Total de acessos', entries.fold(0, (sum, e) => sum + e.count)),
          _metric('Militares', entries.where((e) => !e.isGuest).length),
          _metric('Visitantes (IPs)', entries.where((e) => e.isGuest).length),
        ]),
        const SizedBox(height: 8),
        if (entries.isEmpty)
          const Text('Nenhum acesso registrado ainda.',
              style: TextStyle(color: _muted)),
        for (final e in entries.take(_visible))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
                e.isGuest ? Icons.public : Icons.verified_user_outlined,
                color: _blueAccent),
            title: Text(e.isGuest ? 'Visitante' : e.name),
            subtitle: Text(
                '${e.isGuest ? 'IP ${e.ip.isEmpty ? 'não identificado' : e.ip}' : 'Nº ${e.number}'}'
                '\nÚltimo: ${_formatDate(e.lastAt)}'),
            trailing: Text(_accesses(e.count),
                style:
                    const TextStyle(color: _ink, fontWeight: FontWeight.w700)),
          ),
        if (entries.length > _visible)
          TextButton(
              onPressed: () => setState(() => _visible += _pageSize),
              child: Text('Mostrar mais (${entries.length - _visible})')),
      ];

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final entries = _entries;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Expanded(
          child: Text('Acessos ao sistema',
              style: TextStyle(
                  color: _ink, fontSize: 20, fontWeight: FontWeight.w800)),
        ),
        if (entries != null)
          IconButton(
              tooltip: 'Atualizar acessos',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh)),
      ]),
      const SizedBox(height: 8),
      ...entries == null ? _locked() : _unlocked(entries),
      if (_error != null)
        Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: const TextStyle(color: _red))),
    ]);
  }
}
