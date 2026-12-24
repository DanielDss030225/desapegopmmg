import 'package:desapego_pmmg/auth.dart';
import 'package:desapego_pmmg/edit_profile_sheet.dart';
import 'package:desapego_pmmg/main.dart';
import 'package:desapego_pmmg/registration.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakePasswords implements PasswordChecker {
  FakePasswords(this.db);
  final Map<String, Object?> db;
  @override
  Future<bool> check(String number, String passwordHash) async =>
      db['senhas/$number'] == passwordHash;
}

void main() {
  const phone = '31999998888', number = '1000769';
  late Map<String, Object?> db;
  late PoliceRegistry registry;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = {
      'policiais/$number/1': 'CEL FULANO DA SILVA',
      'policiais/$number/3': '1 CIA/52 BPM/3 RM',
    };
    registry = PoliceRegistry(
        read: (path) async => db[path],
        write: (values) async {
          db.addAll(values);
          if (values['telefones/$phone'] case final Map link) {
            db['telefones/$phone/number'] = link['number'];
          }
        });
  });

  test('senha embaralhada depende do número', () {
    expect(hashPassword('1', '12345A'), hashPassword('1', '12345A'));
    expect(hashPassword('1', '12345A'), isNot(hashPassword('2', '12345A')));
    expect(hashPassword('1', '12345A'), isNot(hashPassword('1', '12345B')));
  });

  test('regra da senha', () {
    for (final ok in ['12345A', 'a12345', '12b345']) {
      expect(isValidPassword(ok), isTrue, reason: ok);
    }
    for (final bad in ['123456', '1234AB', '1234A', '123456A', '12345ç', '']) {
      expect(isValidPassword(bad), isFalse, reason: bad);
    }
  });

  test('primeiro acesso grava e aproveita o cadastro antigo', () async {
    db['users/$phone'] = {
      'name': 'Antigo',
      'favorites': {'p1': true}
    };
    final first = await registry.check(phone: phone, number: number);
    expect(
        (first.issue, first.linked, first.hasPassword), (null, false, false));
    expect(first.user!.name, 'Cel Fulano da Silva');
    expect(first.user!.unit, '1 CIA/52 BPM/3 RM');
    await registry.register(first.user!,
        linked: false, timestamp: 1, passwordHash: 'x');
    expect(db['policiais/$number/phone'], phone);
    expect(db['policiais/$number/favorites'], {'p1': true});
    expect(db['senhas/$number'], 'x');

    final again = await registry.check(phone: phone, number: number);
    expect((again.issue, again.linked, again.hasPassword), (null, true, true));
    expect((await registry.check(phone: '31900000000', number: number)).issue,
        RegistrationIssue.numberInUse);
    db['policiais/222/1'] = 'SD OUTRO';
    expect((await registry.check(phone: phone, number: '222')).issue,
        RegistrationIssue.phoneInUse);
    expect((await registry.check(phone: phone, number: '999')).issue,
        RegistrationIssue.notListed);
  });

  test('mensagem para o administrador', () {
    final uri = RegistrationIssue.notListed
        .whatsAppUri(phone: phone, number: '1234567');
    expect((uri.host, uri.path), ('wa.me', '/5531982654515'));
    final text = uri.queryParameters['text']!;
    for (final part in [
      '*Solicitação de cadastro - Desapego PMMG*',
      '*Motivo:* ',
      '*Telefone:* (31) 99999-8888\n',
      '*Número de polícia:* 1234567\n'
    ]) {
      expect(text, contains(part));
    }
  });

  testWidgets('cria a senha e depois entra com ela', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1200);
    addTearDown(tester.view.reset);
    final entered = <String>[];
    Future<void> start() => tester.pumpWidget(MaterialApp(
        home: LoginScreen(
            key: UniqueKey(),
            registry: registry,
            passwords: FakePasswords(db),
            onEntered: (user) => entered.add(user.number))));
    Future<void> type(String label, String text) =>
        tester.enterText(find.widgetWithText(TextField, label), text);
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await start();
    await tap('Continuar');
    expect(find.text('Informe um número de telefone válido.'), findsOneWidget);
    await type('Número de telefone', phone);
    expect(find.text('Número de polícia'), findsNothing);
    await tap('Continuar');
    expect(find.text('Número de polícia'), findsOneWidget);
    await tap('Continuar');
    expect(find.text('Informe seu número de polícia.'), findsOneWidget);
    await type('Número de polícia', '999');
    await tap('Continuar');
    expect(find.text('Militar ainda não cadastrado'), findsOneWidget);
    expect(find.text('Solicitar Cadastro'), findsOneWidget);
    await type('Número de polícia', number);
    await tap('Continuar');

    await type('Crie uma senha', '123456');
    await type('Repita a senha', '123456');
    await tap('Criar senha e entrar');
    expect(
        find.text('A senha precisa ter 5 números e 1 letra.'), findsOneWidget);
    await type('Crie uma senha', '12345a');
    await tap('Criar senha e entrar');
    expect(find.text('As senhas não são iguais.'), findsOneWidget);
    await type('Repita a senha', '12345A');
    await tap('Criar senha e entrar');
    expect(entered.length, 1);
    expect(db['senhas/$number'], hashPassword(number, '12345A'));
    expect(db.toString(), isNot(contains('12345A')));
    expect(await Session.read(), (number: number, phone: phone));
    await Session.clear();
    expect(await Session.read(), isNull);

    await start();
    await type('Número de telefone', phone);
    await tap('Continuar');
    expect(find.text('Número de polícia'), findsNothing);
    expect(find.textContaining('Fulano'), findsNothing);
    await type('Senha', '54321a');
    await tap('Entrar');
    expect(find.text('Senha incorreta.'), findsOneWidget);
    await tap('Esqueci minha senha');
    expect(find.text('Pedir nova senha'), findsOneWidget);
    await type('Senha', '12345a');
    await tap('Entrar');
    expect(entered.length, 2);
    expect(await Session.read(), (number: number, phone: phone));
    expect(tester.takeException(), isNull);
  });

  testWidgets('abre direto para quem está conectado', (tester) async {
    Future<void> start(Future<PoliceUser?> Function() restore) async {
      await tester.pumpWidget(MaterialApp(
          home: SessionGate(
              key: UniqueKey(),
              restore: restore,
              shellBuilder: (user) => Text('dentro ${user.number}'),
              guest: const Text('visitante'))));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await start(() async =>
        const PoliceUser(number: number, name: 'Fulano', phone: phone));
    expect(find.text('dentro $number'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await start(() async => null);
    expect(find.text('visitante'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    var attempts = 0;
    await start(() async => ++attempts == 1
        ? throw Exception('sem rede')
        : const PoliceUser(number: number, name: 'Fulano', phone: phone));
    expect(find.text('visitante'), findsNothing);
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.text('dentro $number'), findsOneWidget);
  });

  testWidgets('visitante: a entrada diz o motivo e permite voltar',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => LoginScreen(
                    registry: registry,
                    passwords: FakePasswords(db),
                    reason: 'Para anunciar, entre.'))),
            child: const Text('catálogo')),
      ),
    ));
    await tester.tap(find.text('catálogo'));
    await tester.pumpAndSettle();
    expect(find.text('Para anunciar, entre.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Continuar como visitante'));
    await tester.pumpAndSettle();
    expect(find.text('catálogo'), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  test('visitante: as notificações vistas ficam no aparelho', () async {
    expect(await GuestNotifications.readSeenAt(), 0);
    await GuestNotifications.saveSeenAt(1766500000000);
    expect(await GuestNotifications.readSeenAt(), 1766500000000);
  });

  testWidgets('altera somente a senha com a senha atual', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1200);
    addTearDown(tester.view.reset);
    final first = await registry.check(phone: phone, number: number);
    await registry.register(first.user!,
        linked: false,
        timestamp: 1,
        passwordHash: hashPassword(number, '12345A'));
    PoliceUser? result;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () async => result =
                        await showModalBottomSheet<PoliceUser>(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => EditProfileSheet(
                                user: first.user!,
                                registry: registry,
                                passwords: FakePasswords(db),
                                timestamp: 2)),
                    child: const Text('abrir'))))));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Nome'), findsNothing);
    expect(find.widgetWithText(TextField, 'Unidade'), findsNothing);
    expect(find.widgetWithText(TextField, 'Telefone'), findsNothing);

    Future<void> type(String label, String text) =>
        tester.enterText(find.widgetWithText(TextField, label), text);
    Future<void> save(String? message) async {
      await tester.ensureVisible(find.text('Salvar nova senha'));
      await tester.tap(find.text('Salvar nova senha'));
      await tester.pumpAndSettle();
      if (message != null) expect(find.text(message), findsOneWidget);
    }

    await save('Digite sua senha atual para salvar.');
    await type('Senha atual', '99999A');
    await type('Nova senha', '54321b');
    await type('Repita a nova senha', '54321b');
    await save('Senha atual incorreta.');

    await type('Senha atual', '12345a');
    await type('Nova senha', '123456');
    await type('Repita a nova senha', '123456');
    await save('A nova senha precisa ter 5 números e 1 letra.');

    await type('Nova senha', '54321b');
    await type('Repita a nova senha', '54321c');
    await save('As novas senhas não são iguais.');

    await type('Repita a nova senha', '54321b');
    await save(null);
    expect((result!.name, result!.phone, result!.unit),
        (first.user!.name, first.user!.phone, first.user!.unit));
    expect(db['senhas/$number'], hashPassword(number, '54321B'));
    expect(tester.takeException(), isNull);
  });
}
