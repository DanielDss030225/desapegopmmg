import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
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
      this.uid = '',
      this.ip = ''});

  factory AccessEntry.fromMap(Map<Object?, Object?> data) => AccessEntry(
      count: (data['count'] as num? ?? 0).toInt(),
      lastAt: (data['lastAt'] as num? ?? 0).toInt(),
      name: '${data['name'] ?? ''}',
      number: '${data['number'] ?? ''}',
      uid: '${data['uid'] ?? ''}',
      ip: '${data['ip'] ?? ''}');

  final int count, lastAt;
  final String name, number, uid, ip;
  bool get isGuest => number.isEmpty && uid.isEmpty;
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

Future<void> recordFirebaseAccess(String uid, String name) async {
  try {
    await FirebaseDatabase.instance.ref('acessos/u_$uid').update({
      'count': ServerValue.increment(1),
      'lastAt': ServerValue.timestamp,
      'uid': uid,
      'name': name.length > 60 ? name.substring(0, 60) : name,
    });
  } catch (error) {
    debugPrint('Acesso não registrado: $error');
  }
}

/// Lê o painel depois de o Firebase Authentication confirmar a conta admin.
Future<List<AccessEntry>?> _loadAccesses(String _) async {
  const timeout = Duration(seconds: 15);
  final user = FirebaseAuth.instance.currentUser;
  if (user?.emailVerified != true ||
      user?.email?.toLowerCase() != 'maispraticodesenvolvimento@gmail.com') {
    return null;
  }
  final database = FirebaseDatabase.instance.ref();
  final snapshot =
      await database.child('acessos').orderByKey().get().timeout(timeout);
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
  List<AccessEntry>? _entries;
  int _visible = _pageSize;
  bool _loading = false;
  String? _error;

  // Continua aberta quando sai da área visível da lista.
  @override
  bool get wantKeepAlive => true;

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    List<AccessEntry>? entries;
    String? error;
    try {
      entries = await widget.load('');
      if (entries == null) {
        error = 'Entre com a conta administradora verificada.';
      }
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
        const Text('A lista é carregada com a conta administradora.',
            style: TextStyle(color: _muted)),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh),
          label: Text(_loading ? 'Carregando...' : 'Carregar acessos'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
      ];

  List<Widget> _unlocked(List<AccessEntry> entries) => [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _metric(
              'Total de acessos', entries.fold(0, (sum, e) => sum + e.count)),
          _metric('Contas', entries.where((e) => !e.isGuest).length),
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
                '${e.isGuest ? 'IP ${e.ip.isEmpty ? 'não identificado' : e.ip}' : e.uid.isNotEmpty ? 'Conta ${e.uid}' : 'Nº ${e.number}'}'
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
