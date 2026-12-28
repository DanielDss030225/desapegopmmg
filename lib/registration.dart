import 'package:flutter/material.dart';

import 'auth.dart';

/// Telefone do administrador, que recebe os pedidos de cadastro.
const adminPhone = '31982654515';

String onlyDigits(String text) => text.replaceAll(RegExp(r'\D'), '');

/// "CEL JOSE DA SILVA" vira "Cel Jose da Silva".
String friendlyName(String name) {
  const lower = {'de', 'da', 'do', 'das', 'dos', 'e'};
  const upper = {'PM', 'BM', 'QOR', 'QPR', 'II', 'III', 'IV'};
  return name
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .map((word) {
    if (upper.contains(word.toUpperCase())) return word.toUpperCase();
    final small = word.toLowerCase();
    return lower.contains(small)
        ? small
        : small[0].toUpperCase() + small.substring(1);
  }).join(' ');
}

String formatPhone(String phone) {
  final d = onlyDigits(phone);
  if (d.length != 10 && d.length != 11) return phone;
  final split = d.length - 4;
  return '(${d.substring(0, 2)}) ${d.substring(2, split)}-${d.substring(split)}';
}

class PoliceUser {
  const PoliceUser(
      {required this.number,
      required this.name,
      required this.phone,
      this.unit = ''});
  final String number, name, phone;

  /// Unidade do militar, como está na lista. Vazia se não informada.
  final String unit;
}

enum RegistrationIssue {
  notListed(
      'Militar ainda não cadastrado',
      'Este número de polícia ainda não foi devidamente cadastrado pelo ADMINISTRADOR.',
      'Solicitar Cadastro',
      'Solicitação de cadastro',
      'Meu número de polícia ainda não consta na lista de militares cadastrados.'),
  numberInUse(
      'Número de polícia já vinculado',
      'Este número de polícia já está vinculado a outro telefone. Confira os dados ou fale com o administrador.',
      'Falar com o administrador',
      'Revisão de cadastro',
      'Meu número de polícia aparece vinculado a outro telefone.'),
  phoneInUse(
      'Telefone já vinculado',
      'Este telefone já está vinculado a outro número de polícia. Confira os dados ou fale com o administrador.',
      'Falar com o administrador',
      'Revisão de cadastro',
      'Meu telefone aparece vinculado a outro número de polícia.'),
  forgotPassword(
      'Esqueceu a senha?',
      'Peça ao administrador para liberar a criação de uma nova senha.',
      'Pedir nova senha',
      'Nova senha',
      'Esqueci minha senha e preciso criar outra.');

  const RegistrationIssue(
      this.title, this.description, this.action, this.subject, this.reason);
  final String title, description, action, subject, reason;

  /// Conversa com o administrador, com a mensagem já escrita.
  Uri whatsAppUri({required String phone, required String number}) {
    final message = '*$subject - Desapego PMMG*\n\n'
        'Olá! Tentei entrar no aplicativo e não consegui.\n\n'
        '*Motivo:* $reason\n'
        '*Telefone:* ${formatPhone(phone)}\n'
        '*Número de polícia:* $number\n\n'
        'Poderia verificar, por favor?';
    return Uri.parse(
        'https://wa.me/55$adminPhone?text=${Uri.encodeComponent(message)}');
  }
}

/// A senha tem 6 caracteres: 5 números e 1 letra, em qualquer posição.
bool isValidPassword(String password) =>
    RegExp(r'^[0-9A-Za-z]{6}$').hasMatch(password) &&
    onlyDigits(password).length == 5;

/// Maiúscula e minúscula valem o mesmo, para não confundir quem digita.
String normalizePassword(String password) => password.toUpperCase();

/// Resultado da conferência de telefone e número: ou a pessoa, ou o problema.
typedef RegistrationCheck = ({
  PoliceUser? user,
  RegistrationIssue? issue,
  bool linked,
  bool hasPassword,
});

/// Cadastro sobre a lista `policiais/{número}`. Os campos 0 a 4 vêm da lista
/// original e nunca são alterados; os do aplicativo ficam ao lado deles.
/// `telefones/{telefone}` indica o número de polícia de quem já se cadastrou.
class PoliceRegistry {
  const PoliceRegistry({required this.read, required this.write});
  final Future<Object?> Function(String path) read;
  final Future<void> Function(Map<String, Object?> values) write;

  static String nameFrom(Object? listed) => friendlyName('${listed ?? ''}');

  /// Nulo se o número não está na lista. O que a pessoa editou (`displayName` e
  /// `unit`) vale mais que os dados originais (`1` e `3`).
  Future<PoliceUser?> load(String number, String phone) async {
    final [listed, listedUnit, name, unit, registered] = await Future.wait([
      for (final field in ['1', '3', 'displayName', 'unit', 'registered'])
        read('policiais/$number/$field')
    ]);
    final listedName = nameFrom(listed);
    if (listedName.isEmpty && registered != true) return null;
    final edited = '${name ?? ''}'.trim();
    return PoliceUser(
        number: number,
        name: edited.isEmpty
            ? listedName.isEmpty
                ? 'Policial $number'
                : listedName
            : edited,
        phone: phone,
        unit: '${unit ?? listedUnit ?? ''}'.trim());
  }

  /// Altera os dados de [user]. A senha atual é conferida antes e vai junto na
  /// gravação, para o banco também poder exigi-la.
  Future<({PoliceUser? user, String? error})> updateProfile(PoliceUser user,
      {required String name,
      required String phone,
      required String unit,
      required PasswordChecker passwords,
      required String currentHash,
      required Object timestamp,
      String? newHash}) async {
    final number = user.number, phoneChanged = phone != user.phone;
    if (phoneChanged) {
      final owner = await read('telefones/$phone/number');
      if (phone == adminPhone || (owner != null && '$owner' != number)) {
        return (user: null, error: 'Este telefone já está em uso.');
      }
    }
    if (!await passwords.check(number, currentHash)) {
      return (user: null, error: 'Senha atual incorreta.');
    }
    await write({
      'tentativas/$number': {'hash': currentHash, 'at': timestamp},
      if (name != user.name) 'policiais/$number/displayName': name,
      if (unit != user.unit) 'policiais/$number/unit': unit,
      if (phoneChanged) ...{
        'policiais/$number/phone': phone,
        'telefones/${user.phone}': null,
        'telefones/$phone': {'number': number, 'name': name},
      } else if (name != user.name)
        'telefones/$phone': {'number': number, 'name': name},
      if (newHash != null) 'senhas/$number': newHash,
    });
    return (
      user: PoliceUser(number: number, name: name, phone: phone, unit: unit),
      error: null
    );
  }

  /// Número de polícia de quem já se cadastrou com este telefone, ou nulo.
  Future<String?> numberFor(String phone) async {
    final number = await read('telefones/$phone/number');
    return number == null ? null : '$number';
  }

  /// Lê só o que as regras liberam para quem ainda não entrou.
  Future<RegistrationCheck> check(
      {required String phone, required String number}) async {
    RegistrationCheck fail(RegistrationIssue issue) =>
        (user: null, issue: issue, linked: false, hasPassword: false);

    final (user, [createdAt, passwordSet, linkedNumber]) = await (
      load(number, phone),
      Future.wait([
        read('policiais/$number/createdAt'),
        read('policiais/$number/passwordSet'),
        read('telefones/$phone/number'),
      ])
    ).wait;
    if (user == null) return fail(RegistrationIssue.notListed);
    if (linkedNumber != null && '$linkedNumber' != number) {
      return fail(RegistrationIssue.phoneInUse);
    }
    final linked = linkedNumber != null;
    if (createdAt != null && !linked) {
      return fail(RegistrationIssue.numberInUse);
    }
    return (
      user: user,
      issue: null,
      linked: linked,
      hasPassword: passwordSet == true,
    );
  }

  /// Grava o primeiro acesso. A senha já chega embaralhada.
  Future<void> register(PoliceUser user,
      {required bool linked,
      required Object timestamp,
      required String passwordHash}) async {
    final base = 'policiais/${user.number}';
    final password = {
      '$base/passwordSet': true,
      'senhas/${user.number}': passwordHash,
    };
    if (linked) return write(password);
    // Aproveita a foto e os favoritos do cadastro antigo, por telefone.
    Object? old;
    try {
      old = await read('users/${user.phone}');
    } catch (_) {}
    await write({
      '$base/phone': user.phone,
      '$base/createdAt': timestamp,
      ...password,
      if (old is Map)
        for (final key in [
          'profileImageBase64',
          'favorites',
          'notificationsSeenAt'
        ])
          if (old[key] case final value?) '$base/$key': value,
      'telefones/${user.phone}': {'number': user.number, 'name': user.name},
    });
  }
}

/// Explica por que a entrada não foi liberada e leva ao administrador.
class RegistrationIssueCard extends StatelessWidget {
  const RegistrationIssueCard(
      {required this.issue, this.number, required this.onContact, super.key});
  final RegistrationIssue issue;
  final String? number;
  final VoidCallback onContact;

  @override
  Widget build(BuildContext context) {
    const red = Color(0xFFB51F2B), ink = Color(0xFF151412);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
            color: const Color(0xFFFBEDEA),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE9C3BF))),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.gpp_maybe_outlined, color: red, size: 28),
            const SizedBox(width: 10),
            Expanded(
                child: Text(issue.title,
                    style: const TextStyle(
                        color: ink,
                        fontSize: 17,
                        fontWeight: FontWeight.w800))),
          ]),
          const SizedBox(height: 8),
          Text(issue.description,
              style: const TextStyle(color: ink, height: 1.4)),
          if (number != null) ...[
            const SizedBox(height: 6),
            Text('Número informado: $number',
                style: const TextStyle(
                    color: Color(0xFF706B5D), fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onContact,
            icon: const Icon(Icons.chat_outlined),
            label: Text(issue.action),
            style: FilledButton.styleFrom(
                // Verde escuro: lembra o WhatsApp e mantém o texto legível.
                backgroundColor: const Color(0xFF0B7A4B),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(50)),
          ),
        ]),
      ),
    );
  }
}
