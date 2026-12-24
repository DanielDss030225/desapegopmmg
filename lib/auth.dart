import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Embaralha a senha: o banco nunca guarda o que a pessoa digitou. O número de
/// polícia entra na conta para que senhas iguais gerem resultados diferentes.
String hashPassword(String number, String password) {
  final key = Hmac(sha256, utf8.encode(password));
  var bytes = key.convert(utf8.encode('desapego-pmmg:$number')).bytes;
  for (var i = 0; i < 5000; i++) {
    bytes = key.convert(bytes).bytes;
  }
  return base64Encode(bytes);
}

bool isPermissionDenied(FirebaseException error) =>
    '${error.code} ${error.message}'
        .toLowerCase()
        .replaceAll(RegExp('[-_ ]'), '')
        .contains('permissiondenied');

abstract interface class PasswordChecker {
  Future<bool> check(String number, String passwordHash);
}

/// Confere a senha em `senhas/{número}`.
///
/// As regras não deixam ninguém ler esse nó. A conferência é feita gravando em
/// `tentativas/{número}`, que o banco só aceita se o valor for igual ao da
/// senha. O horário prova, nas alterações de dados, que a conferência é atual. Com regras abertas a leitura funciona, e a comparação é feita aqui.
class DatabasePasswords implements PasswordChecker {
  const DatabasePasswords();
  static const _timeout = Duration(seconds: 15);

  @override
  Future<bool> check(String number, String passwordHash) async {
    final database = FirebaseDatabase.instance.ref();
    try {
      final saved =
          await database.child('senhas/$number').get().timeout(_timeout);
      return saved.value == passwordHash;
    } on FirebaseException catch (error) {
      if (!isPermissionDenied(error)) rethrow;
    }
    try {
      await database
          .child('tentativas/$number')
          .set({'hash': passwordHash, 'at': ServerValue.timestamp}).timeout(
              _timeout);
      return true;
    } on FirebaseException catch (error) {
      if (isPermissionDenied(error)) return false;
      rethrow;
    }
  }
}

/// Quem está conectado neste aparelho. Só é apagado ao sair da conta.
abstract final class Session {
  static const _numberKey = 'session.number', _phoneKey = 'session.phone';

  static Future<void> save(
      {required String number, required String phone}) async {
    try {
      final storage = await SharedPreferences.getInstance();
      await storage.setString(_numberKey, number);
      await storage.setString(_phoneKey, phone);
    } catch (error) {
      // A pessoa entra mesmo assim; só precisará da senha na próxima vez.
      debugPrint('Sessão não salva: $error');
    }
  }

  static Future<({String number, String phone})?> read() async {
    final storage = await SharedPreferences.getInstance();
    final number = storage.getString(_numberKey);
    final phone = storage.getString(_phoneKey);
    return number == null || phone == null
        ? null
        : (number: number, phone: phone);
  }

  static Future<void> clear() async {
    final storage = await SharedPreferences.getInstance();
    await storage.remove(_numberKey);
    await storage.remove(_phoneKey);
  }
}

/// Até onde o visitante já viu as notificações, guardado só no aparelho.
abstract final class GuestNotifications {
  static const _key = 'guest.notificationsSeenAt';

  static Future<int> readSeenAt() async =>
      (await SharedPreferences.getInstance()).getInt(_key) ?? 0;

  static Future<void> saveSeenAt(int createdAt) async =>
      (await SharedPreferences.getInstance()).setInt(_key, createdAt);
}

/// Como o visitante se identificou ao falar com um anunciante. Fica só no
/// aparelho, para não precisar digitar tudo de novo.
class GuestIdentity {
  const GuestIdentity({required this.name, required this.number});
  final String name, number;
  static const _nameKey = 'guest.name', _numberKey = 'guest.number';

  Future<void> save() async {
    try {
      final storage = await SharedPreferences.getInstance();
      await storage.setString(_nameKey, name);
      await storage.setString(_numberKey, number);
    } catch (error) {
      debugPrint('Identificação não salva: $error');
    }
  }

  static Future<GuestIdentity?> read() async {
    try {
      final storage = await SharedPreferences.getInstance();
      final name = storage.getString(_nameKey);
      final number = storage.getString(_numberKey);
      if (name == null || number == null) return null;
      return GuestIdentity(name: name, number: number);
    } catch (_) {
      return null;
    }
  }
}
