import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import 'access_log.dart';
import 'app_header.dart';
import 'auth.dart';
import 'bottom_nav.dart';
import 'category_icon.dart';
import 'city_field.dart';
import 'contact_phone.dart';
import 'firebase_login.dart';
import 'guest_contact_sheet.dart';
import 'layout.dart';
import 'lazy_masonry_grid.dart';
import 'listing_video.dart';
import 'municipios_mg.dart';
import 'notifications.dart';
import 'product_feed.dart';
import 'product_images.dart';
import 'product_stats.dart';
import 'registration.dart';
import 'side_panel.dart';
import 'skeleton.dart';
import 'whatsapp_text.dart';

const _apiKey = 'AIzaSyDzYCE7MBMSHS6Ur0rGosXRXa5U9L2V4Sg';
const _appId = '1:113957015395:web:ac445595f16ddcf82c8d56';
const _projectId = 'desapego-pmmg';
const _databaseUrl = String.fromEnvironment(
  'FIREBASE_DATABASE_URL',
  defaultValue: 'https://desapego-pmmg-default-rtdb.firebaseio.com',
);
final _recordedFirebaseSessions = <String>{};
bool _guestAccessRecorded = false;
final _appNavigatorKey = GlobalKey<NavigatorState>();
const _adminEmail = String.fromEnvironment(
  'ADMIN_EMAIL',
  defaultValue: 'maispraticodesenvolvimento@gmail.com',
);
bool _isAdminEmail(String email, bool emailVerified) =>
    emailVerified &&
    _adminEmail.isNotEmpty &&
    email.trim().toLowerCase() == _adminEmail.toLowerCase();

// Paleta em azul, preto e marfim.
const _coral = Color(0xFFB51F2B);
const _teal = Color(0xFF2D6FA8);
const _ink = Color(0xFF151412);
const _muted = Color(0xFF6B6556);
const _paper = Color(0xFFF8F7F3);
const _cardBg = Color(0xFFF3F0E9);
const _cardBorder = Color(0xFFE5DECE);
const _blueAccent = Color(0xFF527FA8);

/// Verdadeiro só até a primeira resposta. Não usa ConnectionState.waiting
/// porque ele volta a ocorrer a cada rebuild, mesmo já havendo dados.
bool _isLoading(AsyncSnapshot<Object?> snapshot) =>
    !snapshot.hasData && !snapshot.hasError;

OverlayEntry? _activeNotice;
Timer? _noticeTimer;

void _dismissBaseMessage() {
  _noticeTimer?.cancel();
  final entry = _activeNotice;
  _activeNotice = null;
  entry?.remove();
}

void _showBaseMessage(BuildContext context, String message) {
  final overlay = Overlay.of(context, rootOverlay: true);
  _noticeTimer?.cancel();
  _activeNotice?.remove();
  final entry = OverlayEntry(
    builder: (overlayContext) => Positioned(
      left: 16,
      right: 16,
      bottom: MediaQuery.paddingOf(overlayContext).bottom + 18,
      child: SafeArea(
        top: false,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: _ink,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                    color: Colors.black26, blurRadius: 16, offset: Offset(0, 5))
              ],
            ),
            child: Row(children: [
              const Icon(Icons.info_outline, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(message,
                      style: const TextStyle(color: Colors.white))),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Fechar mensagem',
                onPressed: _dismissBaseMessage,
                icon: const Icon(Icons.close, color: Colors.white, size: 18),
              ),
            ]),
          ),
        ),
      ),
    ),
  );
  _activeNotice = entry;
  overlay.insert(entry);
  _noticeTimer = Timer(const Duration(seconds: 4), () {
    entry.remove();
    if (identical(_activeNotice, entry)) _activeNotice = null;
  });
}

class BrazilianPhoneInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('55') &&
        (digits.length == 12 || digits.length == 13)) {
      digits = digits.substring(2);
    }
    if (digits.length > 11) digits = digits.substring(0, 11);
    String formatted;
    if (digits.isEmpty) {
      formatted = '';
    } else if (digits.length <= 2) {
      formatted = '($digits';
    } else if (digits.length <= 6) {
      formatted = '(${digits.substring(0, 2)}) ${digits.substring(2)}';
    } else if (digits.length <= 10) {
      formatted =
          '(${digits.substring(0, 2)}) ${digits.substring(2, digits.length - 4)}-${digits.substring(digits.length - 4)}';
    } else {
      formatted =
          '(${digits.substring(0, 2)}) ${digits.substring(2, 7)}-${digits.substring(7)}';
    }
    return TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length));
  }
}

class BrazilianRealInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return const TextEditingValue(text: '');
    if (digits.length > 14) digits = digits.substring(0, 14);
    final cents = int.tryParse(digits) ?? 0;
    final whole = (cents ~/ 100).toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => '.',
        );
    final fraction = (cents % 100).toString().padLeft(2, '0');
    final formatted = '$whole,$fraction';
    return TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length));
  }
}

String _formatBrazilianReal(double value) {
  final cents = (value * 100).round();
  final whole = (cents ~/ 100).toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (_) => '.',
      );
  return '$whole,${(cents % 100).toString().padLeft(2, '0')}';
}

double? _parseBrazilianReal(String value) => double.tryParse(
      value.replaceAll('.', '').replaceAll(',', '.'),
    );

const _videoFirebaseAppName = 'orange-fast-videos';

Future<FirebaseStorage> _videosStorage() async {
  FirebaseApp app;
  try {
    app = Firebase.app(_videoFirebaseAppName);
  } on FirebaseException {
    app = await Firebase.initializeApp(
      name: _videoFirebaseAppName,
      options: const FirebaseOptions(
        apiKey: 'AIzaSyC1RJfeivPXLm8EpU_7MiVFm24cljonfrs',
        appId: '1:816303515640:web:5971b02627bcb573d3580d',
        messagingSenderId: '816303515640',
        projectId: 'orange-fast',
        authDomain: 'orange-fast.firebaseapp.com',
        storageBucket: 'orange-fast.appspot.com',
      ),
    );
  }
  return FirebaseStorage.instanceFor(app: app);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (kIsWeb) {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: _apiKey,
          appId: _appId,
          messagingSenderId: '113957015395',
          projectId: _projectId,
          authDomain: 'desapego-pmmg.firebaseapp.com',
          storageBucket: 'desapego-pmmg.firebasestorage.app',
          databaseURL: _databaseUrl,
        ),
      );
    } else {
      // Native apps read their own app IDs and keys from Firebase config files.
      await Firebase.initializeApp();
    }
    runApp(const DesapegoApp());
  } catch (error) {
    runApp(StartupError(message: error.toString()));
  }
}

class DesapegoApp extends StatelessWidget {
  const DesapegoApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        navigatorKey: _appNavigatorKey,
        title: 'Desapego PMMG',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: _paper,
          colorScheme: ColorScheme.fromSeed(seedColor: _teal).copyWith(
              primary: _teal,
              secondary: _coral,
              surface: _paper,
              surfaceContainerLow: _cardBg,
              surfaceContainer: _cardBg,
              outlineVariant: _cardBorder),
          cardTheme: CardThemeData(
            color: _cardBg,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: _cardBorder),
            ),
          ),
          fontFamily: 'Arial',
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: _cardBg,
            hintStyle: const TextStyle(color: _muted),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: _cardBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: _teal, width: 1.5),
            ),
          ),
        ),
        home: const FirebaseSessionGate(),
      );
}

class StartupError extends StatelessWidget {
  const StartupError({required this.message, super.key});
  final String message;

  @override
  Widget build(BuildContext context) => MaterialApp(
        home: Scaffold(
          backgroundColor: _paper,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Não foi possível iniciar o Firebase.\n$message',
                  textAlign: TextAlign.center),
            ),
          ),
        ),
      );
}

Widget _shellFor(PoliceUser user, {bool startAnnouncing = false}) => MainShell(
    userId: user.number,
    userName: user.name,
    userPhone: user.phone,
    userUnit: user.unit,
    startAnnouncing: startAnnouncing);

/// O app para quem ainda não entrou: vê os anúncios, mas não publica.
const _guestShell = MainShell(userId: '', userName: '', userPhone: '');

Future<void> _requestLogin(BuildContext context, String reason,
        {bool announce = false, bool openProfile = false}) =>
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => FirebaseLoginScreen(
              reason: reason,
              announce: announce,
              onAuthenticated: (user, startAnnouncing) =>
                  _enterFirebaseAccount(user, startAnnouncing,
                      openProfile: openProfile),
            )));

Future<void> _enterFirebaseAccount(User user, bool startAnnouncing,
    {bool openProfile = false}) async {
  var data = const <String, Object?>{};
  var needsPhone = false;
  try {
    final snapshot = await FirebaseDatabase.instance
        .ref('users/${user.uid}')
        .get()
        .timeout(const Duration(seconds: 3));
    final value = snapshot.value;
    if (value is Map) data = Map<String, Object?>.from(value);
    // No primeiro acesso, começa pela tela que pede o telefone.
    needsPhone = !isValidContactPhone('${data['phone'] ?? ''}');
  } catch (error) {
    debugPrint('Perfil do Firebase Auth indisponível: $error');
  }
  unawaited(recordFirebaseAccess(user.uid,
      '${data['displayName'] ?? user.displayName ?? user.email ?? ''}'));
  _appNavigatorKey.currentState?.pushAndRemoveUntil(
    MaterialPageRoute(
      builder: (_) => MainShell(
        userId: user.uid,
        userName: '${data['displayName'] ?? user.displayName ?? ''}',
        userPhone: '${data['phone'] ?? ''}',
        userEmail: user.email ?? '',
        userEmailVerified: user.emailVerified,
        startAnnouncing: startAnnouncing,
        startOnProfile: openProfile || needsPhone,
      ),
    ),
    (_) => false,
  );
}

final _databaseRegistry = PoliceRegistry(
  read: (path) async => (await FirebaseDatabase.instance.ref(path).get()).value,
  write: (values) => FirebaseDatabase.instance.ref().update(values),
);

Future<void> _sendAccountPasswordReset(
    BuildContext context, String email) async {
  if (email.isEmpty) {
    _showBaseMessage(context, 'Esta conta não usa e-mail e senha.');
    return;
  }
  try {
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
    if (context.mounted) {
      _showBaseMessage(context, 'Enviamos um link de senha para $email.');
    }
  } on FirebaseAuthException catch (error) {
    if (context.mounted) {
      _showBaseMessage(
          context, 'Não foi possível enviar o link (${error.code}).');
    }
  }
}

/// Liga ao número de polícia os anúncios que ainda estão no telefone (de
/// antes da mudança, ou publicados pelo administrador antes do cadastro).
Future<void> _syncProducts(PoliceUser user) async {
  try {
    final database = FirebaseDatabase.instance.ref();
    for (final owner in {user.phone, user.number}) {
      final products = await database
          .child('products')
          .orderByChild('ownerId')
          .equalTo(owner)
          .get();
      for (final child in products.children) {
        final data = child.value;
        if (data is! Map ||
            (data['ownerId'] == user.number &&
                data['ownerName'] == user.name &&
                data['ownerPhone'] == user.phone)) {
          continue;
        }
        final notice = await database.child('notifications/${child.key}').get();
        await database.update({
          'products/${child.key}/ownerId': user.number,
          'products/${child.key}/ownerName': user.name,
          'products/${child.key}/ownerPhone': user.phone,
          if (notice.exists) ...{
            'notifications/${child.key}/ownerId': user.number,
            'notifications/${child.key}/ownerName': user.name,
          },
        });
      }
    }
  } catch (error) {
    debugPrint('Anúncios não atualizados: $error');
  }
}

/// Passa para a conta [uid] os anúncios antigos publicados com o [phone] dela
/// e atualiza o nome e o telefone nos que já são dela. Devolve quantos foram
/// vinculados agora. Anúncios que já têm outra conta não são alterados.
Future<int> _linkAdsByPhone(String uid, String phone, String fallbackName) async {
  final database = FirebaseDatabase.instance.ref();
  final variants = phoneVariants(phone);
  if (variants.isEmpty) return 0;
  // As regras do banco só liberam anúncios com um destes telefones.
  await database
      .child('users/$uid/claimPhones')
      .set({for (final variant in variants) variant: true});
  final savedName =
      (await database.child('users/$uid/displayName').get()).value;
  final name = '${savedName ?? fallbackName}'.trim();
  final products = database.child('products');
  final found = await Future.wait([
    for (final variant in variants)
      products.orderByChild('ownerPhone').equalTo(variant).get(),
    products.orderByChild('ownerId').equalTo(uid).get(),
  ]);
  final ads = {
    for (final snapshot in found)
      for (final child in snapshot.children)
        if (child.value case final Map data) child.key!: data
  };
  var linked = 0;
  for (final MapEntry(key: id, value: data) in ads.entries) {
    final owner = '${data['ownerId'] ?? ''}';
    final mine = owner == uid;
    // Só números: telefone ou número de polícia, de antes das contas.
    if (!mine && !RegExp(r'^[0-9]+$').hasMatch(owner)) continue;
    final newName = name.length >= 3 ? name : data['ownerName'];
    if (mine && data['ownerName'] == newName && data['ownerPhone'] == phone) {
      continue;
    }
    final notice = await database.child('notifications/$id').get();
    await database.update({
      'products/$id/ownerId': uid,
      'products/$id/ownerName': newName,
      'products/$id/ownerPhone': phone,
      if (notice.exists) ...{
        'notifications/$id/ownerId': uid,
        'notifications/$id/ownerName': newName,
      },
    });
    if (!mine) linked++;
  }
  return linked;
}

Future<void> _logout(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Sair da conta?'),
      content:
          const Text('Você poderá entrar novamente com seu e-mail ou Google.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sair')),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await Session.clear();
    await FirebaseAuth.instance.signOut();
  } catch (_) {
    if (context.mounted) {
      _showBaseMessage(context, 'Não foi possível sair. Tente novamente.');
    }
    return;
  }
  if (!context.mounted) return;
  _guestAccessRecorded = true;
  unawaited(recordAccess(null));
  Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => _guestShell), (_) => false);
}

/// Quem ficou conectado neste aparelho, ou nulo para abrir como visitante.
Future<PoliceUser?> _restoreSession() async {
  final session = await Session.read();
  if (session == null) return null;
  final (:number, :phone) = session;
  final (user, linkedPhone) = await (
    _databaseRegistry.load(number, phone),
    _databaseRegistry.read('policiais/$number/phone')
  ).wait.timeout(const Duration(seconds: 15));
  if (user == null || '$linkedPhone' != phone) {
    // Saiu da lista, trocou o telefone em outro aparelho ou teve o cadastro
    // desfeito pelo administrador.
    await Session.clear();
    return null;
  }
  return user;
}

/// Primeira tela: entra direto quando a pessoa não saiu da conta.
/// Abertura do app: descobre quem é e conta o acesso.
Future<PoliceUser?> _openApp() async {
  final user = await _restoreSession();
  unawaited(recordAccess(user));
  return user;
}

class SessionGate extends StatefulWidget {
  const SessionGate(
      {this.restore = _openApp,
      this.shellBuilder = _shellFor,
      this.guest = _guestShell,
      super.key});
  final Future<PoliceUser?> Function() restore;
  final Widget Function(PoliceUser user) shellBuilder;
  final Widget guest;
  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final user = await widget.restore();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder(
          pageBuilder: (_, __, ___) =>
              user == null ? widget.guest : widget.shellBuilder(user),
          transitionsBuilder: (_, animation, __, child) =>
              FadeTransition(opacity: animation, child: child)));
    } catch (error) {
      debugPrint('Sessão não restaurada: $error');
      // Continua conectado: basta tentar de novo.
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Brand(size: 40),
            const SizedBox(height: 28),
            if (!_failed)
              const CircularProgressIndicator(color: _coral)
            else ...[
              const Text('Não foi possível conectar.',
                  style: TextStyle(color: _muted)),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: () {
                    setState(() => _failed = false);
                    _restore();
                  },
                  child: const Text('Tentar novamente')),
            ],
          ]),
        ),
      );
}

/// Restaura a sessão persistida pelo Firebase Authentication.
class FirebaseSessionGate extends StatelessWidget {
  const FirebaseSessionGate({this.startAnnouncing = false, super.key});
  final bool startAnnouncing;

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          final user = snapshot.data;
          if (user == null) {
            if (!_guestAccessRecorded) {
              _guestAccessRecorded = true;
              unawaited(recordAccess(null));
            }
            return _guestShell;
          }
          return FutureBuilder<DataSnapshot>(
            future: FirebaseDatabase.instance.ref('users/${user.uid}').get(),
            builder: (context, profile) {
              final value = profile.data?.value;
              final data = value is Map ? value : const <String, Object?>{};
              if (profile.hasData && _recordedFirebaseSessions.add(user.uid)) {
                unawaited(recordFirebaseAccess(user.uid,
                    '${data['displayName'] ?? user.displayName ?? user.email ?? ''}'));
              }
              return MainShell(
                userId: user.uid,
                userName: '${data['displayName'] ?? user.displayName ?? ''}',
                userPhone: '${data['phone'] ?? ''}',
                userEmail: user.email ?? '',
                userEmailVerified: user.emailVerified,
                startAnnouncing: startAnnouncing,
              );
            },
          );
        },
      );
}

enum _LoginStep { identify, createPassword, password }

class LoginScreen extends StatefulWidget {
  const LoginScreen(
      {this.registry,
      this.passwords = const DatabasePasswords(),
      this.onEntered,
      this.reason,
      this.announce = false,
      super.key});

  /// Por que a entrada foi pedida ao visitante.
  final String? reason;

  /// Abre o formulário de anúncio logo depois de entrar.
  final bool announce;

  /// Só são informados nos testes.
  final PoliceRegistry? registry;
  final PasswordChecker passwords;
  final ValueChanged<PoliceUser>? onEntered;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  final _number = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  late final _registry = widget.registry ?? _databaseRegistry;
  _LoginStep _step = _LoginStep.identify;
  PoliceUser? _user;
  bool _linked = false;
  // O número de polícia só é pedido quando o telefone não tem cadastro.
  bool _askNumber = false;
  bool _loading = false;
  bool _showPassword = false;
  String? _error;
  RegistrationIssue? _issue;

  @override
  void dispose() {
    _phone.dispose();
    _number.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _clearMessages(String _) {
    if (_error == null && _issue == null) return;
    setState(() {
      _error = null;
      _issue = null;
    });
  }

  void _submit() {
    if (_loading) return;
    switch (_step) {
      case _LoginStep.identify:
        _identify();
      case _LoginStep.createPassword:
        _createPassword();
      case _LoginStep.password:
        _signIn();
    }
  }

  void _fail(String message) => setState(() {
        _issue = null;
        _error = message;
      });

  /// Executa [action] mostrando o carregamento e traduzindo os erros.
  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _loading = true;
      _error = null;
      _issue = null;
    });
    try {
      await action();
    } on TimeoutException {
      if (mounted) {
        _fail('Sem conexão. Confira a internet e tente de novo.');
      }
    } on FirebaseException catch (error) {
      if (mounted) _fail(_firebaseMessage(error));
    } catch (error) {
      if (mounted) _fail('Falha ao entrar: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _firebaseMessage(FirebaseException error) => switch (error.code) {
        'permission-denied' =>
          'O Realtime Database negou acesso. Confira as regras de leitura e gravação.',
        'network-request-failed' =>
          'Sem conexão. Confira a internet e tente de novo.',
        _ =>
          'Erro no Firebase (${error.code}): ${error.message ?? 'tente novamente.'}',
      };

  Future<void> _identify() async {
    final phone = onlyDigits(_phone.text);
    if (phone.length < 10) {
      return _fail('Informe um número de telefone válido.');
    }
    if (_askNumber && _number.text.isEmpty) {
      return _fail('Informe seu número de polícia.');
    }
    await _run(() async {
      final number =
          _askNumber ? _number.text : await _registry.numberFor(phone);
      if (!mounted) return;
      if (number == null) {
        setState(() => _askNumber = true);
        return;
      }
      final result = await _registry.check(phone: phone, number: number);
      if (!mounted) return;
      setState(() {
        _issue = result.issue;
        _user = result.user;
        _linked = result.linked;
        if (result.user != null) {
          _step = result.hasPassword
              ? _LoginStep.password
              : _LoginStep.createPassword;
        }
      });
    });
  }

  Future<void> _createPassword() async {
    if (!isValidPassword(_password.text)) {
      return _fail('A senha precisa ter 5 números e 1 letra.');
    }
    final password = normalizePassword(_password.text);
    if (password != normalizePassword(_confirmation.text)) {
      return _fail('As senhas não são iguais.');
    }
    final user = _user!;
    await _run(() async {
      await _registry
          .register(user,
              linked: _linked,
              timestamp: ServerValue.timestamp,
              passwordHash: hashPassword(user.number, password))
          .timeout(const Duration(seconds: 20));
      await Session.save(number: user.number, phone: user.phone);
      _open(user);
    });
  }

  Future<void> _signIn() async {
    if (!isValidPassword(_password.text)) {
      return _fail('A senha tem 5 números e 1 letra.');
    }
    final user = _user!;
    await _run(() async {
      final ok = await widget.passwords.check(user.number,
          hashPassword(user.number, normalizePassword(_password.text)));
      if (ok) {
        await Session.save(number: user.number, phone: user.phone);
        _open(user);
      } else if (mounted) {
        _fail('Senha incorreta.');
      }
    });
  }

  void _open(PoliceUser user) {
    if (!mounted) return;
    if (widget.onEntered case final onEntered?) return onEntered(user);
    unawaited(_syncProducts(user));
    unawaited(recordAccess(user));
    // Também fecha a tela inicial de visitante, que está por baixo.
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
            builder: (_) => _shellFor(user, startAnnouncing: widget.announce)),
        (_) => false);
  }

  void _back() => setState(() {
        _step = _LoginStep.identify;
        _askNumber = false;
        _number.clear();
        _user = null;
        _error = null;
        _issue = null;
        _showPassword = false;
        _password.clear();
        _confirmation.clear();
      });

  Widget _passwordField(TextEditingController controller, String label,
          {bool last = true}) =>
      TextField(
        key: ValueKey(label),
        controller: controller,
        enabled: !_loading,
        autofocus: controller == _password,
        obscureText: !_showPassword,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: TextInputType.visiblePassword,
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp('[0-9A-Za-z]')),
          LengthLimitingTextInputFormatter(6),
        ],
        onChanged: _clearMessages,
        onSubmitted: last ? (_) => _submit() : null,
        decoration: InputDecoration(
            labelText: label,
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
                tooltip: _showPassword ? 'Ocultar senha' : 'Mostrar senha',
                onPressed: () => setState(() => _showPassword = !_showPassword),
                icon: Icon(_showPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined))),
      );

  List<Widget> _identifyFields() => [
        TextField(
          controller: _phone,
          enabled: !_loading,
          keyboardType: TextInputType.phone,
          inputFormatters: [BrazilianPhoneInputFormatter()],
          onChanged: (text) {
            _clearMessages(text);
            // Outro telefone pode já ter cadastro: confere de novo.
            if (_askNumber) {
              setState(() {
                _askNumber = false;
                _number.clear();
              });
            }
          },
          onSubmitted: (_) => _submit(),
          decoration: const InputDecoration(
              labelText: 'Número de telefone',
              hintText: '(31) 99999-9999',
              prefixIcon: Icon(Icons.phone_outlined)),
        ),
        if (_askNumber) ...[
          const SizedBox(height: 14),
          TextField(
            controller: _number,
            enabled: !_loading,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            onChanged: _clearMessages,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
                labelText: 'Número de polícia',
                hintText: 'Somente números, com o dígito',
                prefixIcon: Icon(Icons.badge_outlined)),
          ),
        ],
      ];

  List<Widget> _passwordFields(bool creating) => [
        _passwordField(_password, creating ? 'Crie uma senha' : 'Senha',
            last: !creating),
        if (creating) ...[
          const SizedBox(height: 14),
          _passwordField(_confirmation, 'Repita a senha'),
          const SizedBox(height: 8),
          const Text(
              '6 caracteres: 5 números e 1 letra, em qualquer posição. Exemplo de formato: 00000A.',
              style: TextStyle(color: Color(0xFF9AA3B2), fontSize: 12.5)),
        ],
      ];

  @override
  Widget build(BuildContext context) {
    final creating = _step == _LoginStep.createPassword;
    final identifying = _step == _LoginStep.identify;
    final wide = isWideLayout(context);
    final panel = _LoginPanel(
      title: switch (_step) {
        _LoginStep.createPassword => 'Olá, ${_user!.name}!',
        _LoginStep.identify || _LoginStep.password => 'Desapego PMMG',
      },
      subtitle: switch (_step) {
        _LoginStep.identify => _askNumber
            ? 'Este telefone ainda não tem cadastro. Informe seu número de polícia para criar.'
            : widget.reason ?? 'Entre com seu e-mail ou Google.',
        _LoginStep.createPassword => 'Crie uma senha para proteger sua conta.',
        _LoginStep.password =>
          'Digite a senha do telefone ${formatPhone(_user!.phone)}.',
      },
      fields: identifying ? _identifyFields() : _passwordFields(creating),
      issueCard: switch (_issue) {
        final issue? => RegistrationIssueCard(
            issue: issue,
            number:
                identifying && _number.text.isNotEmpty ? _number.text : null,
            onContact: () => _openLink(
                context,
                issue.whatsAppUri(
                    phone: _phone.text, number: _user?.number ?? _number.text)),
          ),
        null => null,
      },
      error: _error,
      loading: _loading,
      buttonLabel: switch (_step) {
        _LoginStep.identify => 'Continuar',
        _LoginStep.createPassword => 'Criar senha e entrar',
        _LoginStep.password => 'Entrar',
      },
      onSubmit: _submit,
      showInstitutionNotice: !wide,
      trailingAction: identifying
          ? null
          : TextButton(
              onPressed: _loading
                  ? null
                  : creating
                      ? _back
                      : () => setState(() {
                            _error = null;
                            _issue = RegistrationIssue.forgotPassword;
                          }),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFB4B9C2),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                creating ? 'Voltar' : 'Esqueci minha senha',
                style: const TextStyle(fontSize: 13.5),
              ),
            ),
      footer: identifying
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text(
                'Se já tiver cadastro, vamos pedir só a senha.',
                style: TextStyle(color: Color(0xFF808692), fontSize: 12.5),
              ),
              if (Navigator.of(context).canPop()) ...[
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed:
                      _loading ? null : () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFB4B9C2),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text('Continuar como visitante',
                      style: TextStyle(fontSize: 13.5)),
                ),
              ],
            ])
          : !creating
              ? Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _loading ? null : _back,
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF9AA3B2),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 0, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.arrow_back, size: 16),
                    label: const Text('Voltar', style: TextStyle(fontSize: 13)),
                  ),
                )
              : null,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _loginPanelBg,
        body: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Expanded(child: _LoginHeroBanner()),
                  SizedBox(width: 384, child: panel),
                ],
              )
            : panel,
      ),
    );
  }
}

const _loginHeaderBlue = Color(0xFF355F86);
const _loginPanelBg = Color(0xFF101010);
const _loginInputBg = Color(0xFF262E3B);
const _loginInputBorder = Color(0xFF343E4F);
const _loginFocusBlue = Color(0xFFA9C9E5);
const _loginButtonBlue = Color(0xFF9DBFDD);
const _loginErrorRed = Color(0xFFFF7A82);

class _LoginHeroBanner extends StatelessWidget {
  const _LoginHeroBanner();

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/login_bg.jpg',
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
          SafeArea(
            right: false,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: const _LoginOverlayCard(
                        text:
                            'Um espaço exclusivo de compra, venda e desapego entre profissionais da segurança pública.',
                        fontSize: 17,
                        borderRadius: 20,
                        backgroundColor: Color(0x881A1815),
                        padding:
                            EdgeInsets.symmetric(horizontal: 22, vertical: 15),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 380),
                      child: const _LoginOverlayCard(
                        text:
                            'Importante: Este não é um sistema institucional!',
                        fontSize: 20,
                        borderRadius: 22,
                        backgroundColor: Color(0x991E242E),
                        padding:
                            EdgeInsets.symmetric(horizontal: 22, vertical: 15),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
}

class _LoginOverlayCard extends StatelessWidget {
  const _LoginOverlayCard({
    required this.text,
    required this.fontSize,
    required this.borderRadius,
    required this.backgroundColor,
    required this.padding,
  });

  final String text;
  final double fontSize;
  final double borderRadius;
  final Color backgroundColor;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: radius,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.09),
            ),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: Colors.white,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              height: 1.28,
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginPanel extends StatelessWidget {
  const _LoginPanel({
    required this.title,
    required this.subtitle,
    required this.fields,
    required this.issueCard,
    required this.error,
    required this.loading,
    required this.buttonLabel,
    required this.onSubmit,
    this.showInstitutionNotice = false,
    this.trailingAction,
    this.footer,
  });

  final String title;
  final String subtitle;
  final List<Widget> fields;
  final Widget? issueCard;
  final String? error;
  final bool loading;
  final String buttonLabel;
  final VoidCallback onSubmit;
  final bool showInstitutionNotice;
  final Widget? trailingAction;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final baseTheme = Theme.of(context);
    final darkInputTheme = baseTheme.copyWith(
      brightness: Brightness.dark,
      textTheme: baseTheme.textTheme.apply(
        bodyColor: const Color(0xFFF3F4F6),
        displayColor: Colors.white,
      ),
      colorScheme: baseTheme.colorScheme.copyWith(
        brightness: Brightness.dark,
        primary: _loginFocusBlue,
        onSurface: const Color(0xFFF3F4F6),
        onSurfaceVariant: const Color(0xFFCBD2DC),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: _loginFocusBlue,
        selectionColor: Color(0x669DBFDD),
        selectionHandleColor: _loginButtonBlue,
      ),
      iconTheme: const IconThemeData(color: Color(0xFFD5DAE2)),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _loginInputBg,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        prefixIconColor: const Color(0xFFD5DAE2),
        suffixIconColor: const Color(0xFFD5DAE2),
        labelStyle: const TextStyle(color: Color(0xFF9AA3B2), fontSize: 14),
        floatingLabelStyle:
            const TextStyle(color: _loginFocusBlue, fontSize: 12.5),
        hintStyle: const TextStyle(color: Color(0xFF7B8596), fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(5),
          borderSide: const BorderSide(color: _loginInputBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(5),
          borderSide: const BorderSide(color: _loginInputBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(5),
          borderSide: const BorderSide(color: _loginFocusBlue, width: 1.2),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(5),
          borderSide: const BorderSide(color: _loginInputBg, width: 1),
        ),
      ),
    );

    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return ColoredBox(
      color: _loginPanelBg,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _LoginHeader(bandHeight: constraints.maxHeight * .25),
                  Expanded(
                      child: Center(
                          child: Theme(
                    data: darkInputTheme,
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(color: Color(0xFFF3F4F6)),
                      child: Padding(
                        padding:
                            EdgeInsets.fromLTRB(24, 24, 24, 28 + bottomInset),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (showInstitutionNotice) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1B2530),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                      color: _loginFocusBlue.withOpacity(.2)),
                                ),
                                child: const Text(
                                  'Um espaço exclusivo de compra, venda e desapego entre profissionais da segurança pública.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFFD5DAE2),
                                    fontSize: 13.5,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 13),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF21384D),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                      color: _loginFocusBlue.withOpacity(.35)),
                                ),
                                child: const Text(
                                  'Importante: Este não é um sistema institucional!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                            ],
                            Text(
                              title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              subtitle,
                              style: const TextStyle(
                                color: Color(0xFF9AA3B2),
                                fontSize: 13.5,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 22),
                            ...fields,
                            if (issueCard != null) ...[
                              const SizedBox(height: 16),
                              issueCard!,
                            ],
                            if (error != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                error!,
                                style: const TextStyle(
                                  color: _loginErrorRed,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                            const SizedBox(height: 22),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: FilledButton(
                                    onPressed: loading ? null : onSubmit,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: _loginButtonBlue,
                                      foregroundColor: const Color(0xFF1A1814),
                                      disabledBackgroundColor:
                                          const Color(0xFF21384D),
                                      minimumSize: const Size(104, 42),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 24, vertical: 10),
                                      shape: const StadiumBorder(),
                                      textStyle: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    child: loading
                                        ? const SizedBox.square(
                                            dimension: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Color(0xFF1A1814),
                                            ),
                                          )
                                        : FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(buttonLabel),
                                          ),
                                  ),
                                ),
                                if (trailingAction != null) ...[
                                  const SizedBox(width: 12),
                                  Flexible(
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerRight,
                                        child: trailingAction!,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (footer != null) ...[
                              const SizedBox(height: 16),
                              footer!,
                            ],
                          ],
                        ),
                      ),
                    ),
                  ))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginHeader extends StatelessWidget {
  const _LoginHeader({required this.bandHeight});
  final double bandHeight;

  @override
  Widget build(BuildContext context) {
    const stripeHeight = 12.0;
    const logoHeight = 86.0;
    const overhang = 22.0;
    return SizedBox(
      height: bandHeight + overhang,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: bandHeight,
            child: const ColoredBox(color: _loginHeaderBlue),
          ),
          Positioned(
            top: bandHeight - stripeHeight,
            left: 0,
            right: 0,
            height: stripeHeight,
            child: const CustomPaint(painter: _DiagonalStripesPainter()),
          ),
          Positioned(
            bottom: 0,
            child: Image.asset(
              'assets/shield_logo.png',
              height: logoHeight,
              fit: BoxFit.contain,
              semanticLabel: 'Brasão Desapego PMMG',
            ),
          ),
        ],
      ),
    );
  }
}

class _DiagonalStripesPainter extends CustomPainter {
  const _DiagonalStripesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final darkPaint = Paint()..color = _loginPanelBg;
    canvas.drawRect(Offset.zero & size, darkPaint);
    final bluePaint = Paint()..color = _loginHeaderBlue;
    const stripeWidth = 10.0;
    const gap = 10.0;
    final skew = size.height;
    for (var x = -skew - stripeWidth;
        x < size.width + skew;
        x += stripeWidth + gap) {
      final path = Path()
        ..moveTo(x + skew, 0)
        ..lineTo(x + skew + stripeWidth, 0)
        ..lineTo(x + stripeWidth, size.height)
        ..lineTo(x, size.height)
        ..close();
      canvas.drawPath(path, bluePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class MainShell extends StatefulWidget {
  const MainShell(
      {required this.userId,
      required this.userName,
      required this.userPhone,
      this.userUnit = '',
      this.userEmail = '',
      this.userEmailVerified = false,
      this.startAnnouncing = false,
      this.startOnProfile = false,
      super.key});

  /// O [userId] vazio indica um visitante.
  final String userId, userName, userPhone, userUnit;
  final String userEmail;
  final bool userEmailVerified;
  final bool startAnnouncing;

  /// Abre no perfil, onde ficam os anúncios da pessoa.
  final bool startOnProfile;
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _index = widget.startOnProfile ? 1 : 0;
  late final _isGuest = widget.userId.isEmpty;
  String _query = '';
  // Trocar este número recria as telas, que buscam os dados de novo.
  int _reloads = 0;
  // O mesmo, mas só para o catálogo.
  int _catalogVisits = 0;
  final _header = GlobalKey<AppHeaderState>();
  late final NotificationCenter _notifications;
  OverlayEntry? _banner;

  /// Nulo enquanto não se sabe; vazio quando a conta ainda não tem telefone.
  late String? _phone =
      isValidContactPhone(widget.userPhone) ? localPhone(widget.userPhone) : null;
  StreamSubscription<DatabaseEvent>? _phoneSubscription;
  bool _phoneFailed = false;
  bool _savingPhone = false;
  bool _changingPhone = false;
  bool _announceWhenReady = false;
  bool _adsLinked = false;

  bool get _hasPhone => _phone?.isNotEmpty ?? false;

  void _listenToPhone() {
    _phoneSubscription?.cancel();
    _phoneSubscription = FirebaseDatabase.instance
        .ref('users/${widget.userId}/phone')
        .onValue
        .listen((event) {
      if (!mounted || _savingPhone) return;
      final saved = '${event.snapshot.value ?? ''}';
      _setPhone(isValidContactPhone(saved) ? localPhone(saved) : '');
    }, onError: (Object _) {
      if (mounted) setState(() => _phoneFailed = true);
    });
  }

  void _setPhone(String phone) {
    setState(() {
      _phone = phone;
      _phoneFailed = false;
      if (phone.isEmpty && _announceWhenReady) _index = 1;
    });
    if (phone.isEmpty) return;
    if (_index == 1) unawaited(_linkAdsInBackground());
    if (_announceWhenReady) {
      _announceWhenReady = false;
      _announce();
    }
  }

  /// Uma vez por abertura: pega também os anúncios que o administrador
  /// publicou para este telefone depois do cadastro.
  Future<void> _linkAdsInBackground() async {
    if (_adsLinked || !_hasPhone || !_isFirebaseAccount) return;
    _adsLinked = true;
    try {
      await _linkAdsByPhone(widget.userId, _phone!, widget.userName);
    } catch (error) {
      debugPrint('Anúncios não vinculados: $error');
    }
  }

  bool get _isFirebaseAccount =>
      !_isGuest && FirebaseAuth.instance.currentUser?.uid == widget.userId;

  Future<void> _savePhone(String phone) async {
    _savingPhone = true;
    String message;
    try {
      await FirebaseDatabase.instance
          .ref('users/${widget.userId}/phone')
          .set(phone)
          .timeout(const Duration(seconds: 15));
      _adsLinked = true;
      try {
        final linked = await _linkAdsByPhone(
                widget.userId, phone, widget.userName)
            .timeout(const Duration(seconds: 30));
        message = switch (linked) {
          0 => 'Telefone salvo!',
          1 => 'Telefone salvo! 1 anúncio foi trazido para o seu perfil.',
          _ => 'Telefone salvo! $linked anúncios foram trazidos para o seu perfil.',
        };
      } catch (error) {
        debugPrint('Anúncios não vinculados: $error');
        message = 'Telefone salvo, mas não foi possível trazer seus anúncios '
            'antigos agora. Tentaremos de novo na próxima vez.';
      }
    } finally {
      _savingPhone = false;
    }
    if (!mounted) return;
    _changingPhone = false;
    _setPhone(phone);
    _showBaseMessage(context, message);
  }

  Widget _profileTab() {
    final phone = _phone;
    if (phone == null) {
      return Center(
        child: _phoneFailed
            ? Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Não foi possível carregar seu perfil.'),
                TextButton(
                    onPressed: () {
                      setState(() => _phoneFailed = false);
                      _listenToPhone();
                    },
                    child: const Text('Tentar novamente')),
              ])
            : const CircularProgressIndicator(),
      );
    }
    if (phone.isEmpty || _changingPhone) {
      return ContactPhoneGate(
        formatter: BrazilianPhoneInputFormatter(),
        initialPhone: phone.isEmpty ? '' : formatPhone(phone),
        onSave: _savePhone,
        onCancel: phone.isEmpty
            ? null
            : () => setState(() => _changingPhone = false),
        onLogout: phone.isEmpty ? () => _logout(context) : null,
      );
    }
    if (_profile?.userPhone != phone) _profile = _buildProfile(phone);
    return _profile!;
  }

  @override
  void initState() {
    super.initState();
    if (_isFirebaseAccount) _listenToPhone();
    if (widget.startAnnouncing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _announce();
      });
    }
    final seen = _isGuest
        ? null
        : FirebaseDatabase.instance
            .ref('users/${widget.userId}/notificationsSeenAt');
    _notifications = NotificationCenter(
      userId: widget.userId,
      notifications: FirebaseDatabase.instance
          .ref('notifications')
          .orderByChild('createdAt')
          .limitToLast(notificationsLimit)
          .onValue
          .map((event) => [
                for (final child in event.snapshot.children)
                  // Sem ownerId são cópias repetidas, de uma versão anterior.
                  if (child.value case final Map data
                      when data['ownerId'] != null)
                    AppNotification.fromMap(child.key ?? '', data)
              ]),
      seenAt: seen == null
          ? Stream.fromFuture(GuestNotifications.readSeenAt())
          : seen.onValue
              .map((event) => (event.snapshot.value as num? ?? 0).toInt()),
      saveSeenAt: seen == null ? GuestNotifications.saveSeenAt : seen.set,
      onNew: _showBanner,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_openSharedProductFromUrl());
    });
  }

  Future<void> _openSharedProductFromUrl() async {
    final productId =
        (Uri.base.queryParameters['produto'] ?? '').trim();
    if (productId.isEmpty) return;
    try {
      final snapshot = await FirebaseDatabase.instance
          .ref('products/$productId')
          .get()
          .timeout(const Duration(seconds: 12));
      if (!mounted) return;
      if (!snapshot.exists || snapshot.value is! Map) {
        _showBaseMessage(context, 'Este anúncio não está mais disponível.');
        return;
      }
      await _showProductSheet(context, _productFrom(snapshot));
    } catch (_) {
      if (mounted) {
        _showBaseMessage(context, 'Não foi possível abrir este anúncio.');
      }
    }
  }

  void _showBanner(AppNotification notification) {
    if (!mounted) return;
    _removeBanner();
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: NotificationBanner(
          key: ValueKey(notification.id),
          notification: notification,
          avatar: _notificationAvatar(notification),
          onTap: () => _openNotification(context, notification),
          onDismissed: _removeBanner,
        ),
      ),
    );
    _banner = entry;
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  void _removeBanner() {
    _banner?.remove();
    _banner = null;
  }

  @override
  void dispose() {
    _phoneSubscription?.cancel();
    _removeBanner();
    _notifications.dispose();
    super.dispose();
  }

  // Uma única instância: assim o perfil não busca tudo de novo a cada letra
  // digitada na pesquisa.
  ProfileScreen? _profile;

  ProfileScreen _buildProfile(String phone) => ProfileScreen(
      userId: widget.userId,
      userName: widget.userName,
      userPhone: phone,
      onChangePhone: _isFirebaseAccount
          ? () => setState(() => _changingPhone = true)
          : null,
      userUnit: widget.userUnit,
      userEmail: widget.userEmail,
      userEmailVerified: widget.userEmailVerified);

  /// Ao vir do perfil, o catálogo recomeça do zero, com o carregamento inicial.
  void _showCatalog() {
    _announceWhenReady = false;
    if (_index == 0) return;
    setState(() {
      _index = 0;
      _catalogVisits++;
    });
  }

  /// Botão "Catálogo": já estando nele, faz o mesmo que tocar na logo.
  void _onCatalogPressed() {
    if (_index != 0) return _showCatalog();
    _header.currentState?.close();
    _reloadHome();
  }

  void _showProfile() {
    if (_isGuest) {
      _requestLogin(context, 'Entre com seu e-mail ou Google.');
      return;
    }
    _header.currentState?.close();
    setState(() => _index = 1);
    unawaited(_linkAdsInBackground());
  }

  void _showFavorites() => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => FavoritesScreen(userId: widget.userId)));

  void _showNotifications() => showSidePanel(
      context, (_) => NotificationsScreen(center: _notifications));

  /// Menu do cabeçalho no computador, no lugar da barra inferior.
  List<Widget> _menu() => [
        NotificationBell(center: _notifications, onTap: _showNotifications),
        HeaderNavButton(
            icon:
                Icon(_index == 0 ? Icons.grid_view : Icons.grid_view_outlined),
            label: 'Catálogo',
            selected: _index == 0,
            onTap: _onCatalogPressed),
        if (!_isGuest)
          HeaderNavButton(
              icon: const Icon(Icons.favorite_outline),
              label: 'Favoritos',
              onTap: _showFavorites),
        HeaderNavButton(
            icon: _isGuest
                ? const Icon(Icons.login)
                : IgnorePointer(
                    child: ProfileAvatar(
                        userId: widget.userId,
                        userName: widget.userName,
                        radius: 17,
                        showCamera: false),
                  ),
            label: _isGuest ? 'Entrar' : 'Perfil',
            selected: _index == 1,
            onTap: _showProfile),
        const SizedBox(width: 4),
        FilledButton.icon(
          onPressed: _announce,
          icon: const Icon(Icons.add),
          label: const Text('Anunciar'),
          style: FilledButton.styleFrom(
              backgroundColor: _ink,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 44),
              shape: const StadiumBorder()),
        ),
      ];

  void _reloadHome() => setState(() {
        _index = 0;
        _query = '';
        _reloads++;
      });

  void _announce() async {
    if (_isGuest) {
      await _requestLogin(
          context, 'Para anunciar, entre com seu e-mail ou Google.',
          announce: true);
      return;
    }
    if (!_hasPhone) {
      // O formulário abre sozinho depois que o telefone for informado.
      _announceWhenReady = true;
      if (_phone != null || _phoneFailed) setState(() => _index = 1);
      return;
    }
    final made = await showAdaptiveModal<bool>(
      context: context,
      backgroundColor: _paper,
      builder: (_) => AddProductSheet(
          userId: widget.userId,
          userName: widget.userName,
          userPhone: _phone!),
    );
    if (made == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWideLayout(context);
    return Scaffold(
      // O arco da barra inferior passa por cima do conteúdo.
      extendBody: true,
      body: Column(children: [
        AppHeader(
          key: _header,
          wide: wide,
          actions: wide ? _menu() : const [],
          mobileAction: wide
              ? null
              : NotificationBell(
                  center: _notifications, onTap: _showNotifications),
          logo: const Brand(size: 24, showShield: true),
          onLogoTap: _reloadHome,
          // A pesquisa é do catálogo, mesmo quando aberta no perfil.
          onSearchOpened: _showCatalog,
          onSearch: (query) => setState(() => _query = query),
        ),
        Expanded(
          // O cabeçalho já reserva o espaço da barra de status.
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            removeBottom: true,
            child: Padding(
              padding: EdgeInsets.only(
                  bottom: (wide ? 0 : AppBottomNav.barHeight) +
                      MediaQuery.paddingOf(context).bottom),
              child: IndexedStack(
                key: ValueKey(_reloads),
                index: _index,
                children: [
                  CatalogScreen(
                    key: ValueKey(_catalogVisits),
                    userId: widget.userId,
                    userName: widget.userName,
                    query: _query,
                    onFilterSelected: () {
                      _header.currentState?.close();
                      if (_query.isNotEmpty) setState(() => _query = '');
                    },
                  ),
                  if (!_isGuest) _profileTab(),
                ],
              ),
            ),
          ),
        ),
      ]),
      bottomNavigationBar: wide
          ? null
          : AppBottomNav(
              catalogSelected: _index == 0,
              onCatalog: _onCatalogPressed,
              onAnnounce: _announce,
              onProfile: _showProfile,
              guest: _isGuest,
            ),
    );
  }
}

class Brand extends StatelessWidget {
  const Brand({this.size = 38, this.showShield = false, super.key});
  final double size;
  final bool showShield;
  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final brandSize = showShield && !isWideLayout(context)
        ? screenWidth < 380
            ? 16.0
            : screenWidth < 440
                ? 18.0
                : 20.0
        : size;
    final text = RichText(
      text: TextSpan(
          style: TextStyle(fontSize: brandSize, fontWeight: FontWeight.w800),
          children: const [
            TextSpan(text: 'Desapego', style: TextStyle(color: _ink)),
            TextSpan(text: ' PMMG', style: TextStyle(color: Color(0xFF2D6FA8))),
          ]),
    );
    if (!showShield) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/shield_logo.png',
          height: brandSize * 1.45,
          fit: BoxFit.contain,
          semanticLabel: 'Brasão Desapego PMMG',
        ),
        const SizedBox(width: 10),
        text,
      ],
    );
  }
}

String _normalizeSearchText(String value) {
  var normalized = value.toLowerCase();
  const replacements = <String, String>{
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'í': 'i',
    'ì': 'i',
    'î': 'i',
    'ï': 'i',
    'ó': 'o',
    'ò': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ú': 'u',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ç': 'c',
  };
  for (final entry in replacements.entries) {
    normalized = normalized.replaceAll(entry.key, entry.value);
  }
  return normalized
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
}

class CatalogScreen extends StatefulWidget {
  const CatalogScreen(
      {required this.userId,
      required this.userName,
      required this.onFilterSelected,
      this.query = '',
      super.key});
  final String userId, userName, query;
  final VoidCallback onFilterSelected;
  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _scroll = ScrollController();
  // Uma lista por categoria, criada quando ela é aberta pela primeira vez.
  final _feeds = <String, ProductFeed<Product>>{};
  ProductFeed<Product> get _feed => _feeds.putIfAbsent(
      _category,
      () =>
          _createProductFeed(category: _category == 'Todos' ? null : _category)
            ..pageSize = _pageSize);
  int _pageSize = feedPageSize;
  bool _started = false;
  String _category = 'Todos';
  String _listingFilter = 'Todos';
  String _priceFilter = 'Todos';
  String _conditionFilter = 'Todos';
  final Map<String, ({String source, String normalized})> _searchIndex = {};
  final Set<String> _favorites = {};
  final Set<String> _favoriteBusy = {};
  StreamSubscription<DatabaseEvent>? _favoritesSubscription;
  StreamSubscription<DatabaseEvent>? _categoriesSubscription;
  List<String> _categories = const ['Todos'];
  bool _categoriesLoading = true;
  Map<String, String> _categoryIconByName = const {};

  @override
  void initState() {
    super.initState();
    if (widget.userId.isNotEmpty) {
      _favoritesSubscription = FirebaseDatabase.instance
          .ref('users/${widget.userId}/favorites')
          .onValue
          .listen((event) {
        final next = <String>{};
        for (final child in event.snapshot.children) {
          if (child.value == true) next.add(child.key ?? '');
        }
        if (mounted) {
          setState(() {
            _favorites
              ..clear()
              ..addAll(next);
          });
        }
      });
    }
    _categoriesSubscription =
        FirebaseDatabase.instance.ref('categories').onValue.listen((event) {
      final categoryRecords = event.snapshot.children
          .map((child) {
            final value = child.value;
            if (value is! Map) return null;
            final data = Map<String, dynamic>.from(value);
            final name = '${data['name'] ?? ''}'.trim();
            if (name.isEmpty) return null;
            return (name: name, iconKey: '${data['iconKey'] ?? 'category'}');
          })
          .whereType<({String name, String iconKey})>()
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (mounted) {
        setState(() {
          _categoriesLoading = false;
          _categories = [
            'Todos',
            ...categoryRecords.map((category) => category.name).toSet()
          ];
          _categoryIconByName = {
            for (final category in categoryRecords)
              category.name: category.iconKey
          };
          if (!_categories.contains(_category)) _category = 'Todos';
        });
      }
    }, onError: (Object _) {
      if (mounted) setState(() => _categoriesLoading = false);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pageSize = gridPageSize(context);
    for (final feed in _feeds.values) {
      feed.pageSize = _pageSize;
    }
    if (!_started) {
      _started = true;
      _feed.loadMore();
    }
  }

  @override
  void didUpdateWidget(covariant CatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Mostra os resultados desde o começo a cada nova pesquisa.
    if (oldWidget.query != widget.query && _scroll.hasClients) {
      _scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    for (final feed in _feeds.values) {
      feed.dispose();
    }
    _favoritesSubscription?.cancel();
    _categoriesSubscription?.cancel();
    super.dispose();
  }

  Future<void> _toggleFavorite(Product product) async {
    if (!_favoriteBusy.add(product.id)) return;
    final wasFavorite = _favorites.contains(product.id);
    setState(() {
      if (wasFavorite) {
        _favorites.remove(product.id);
      } else {
        _favorites.add(product.id);
      }
    });
    try {
      await _setFavoriteState(widget.userId, product, !wasFavorite);
    } catch (_) {
      if (mounted) {
        setState(() {
          if (wasFavorite) {
            _favorites.add(product.id);
          } else {
            _favorites.remove(product.id);
          }
        });
        _showBaseMessage(context, 'Não foi possível atualizar os favoritos.');
      }
    } finally {
      _favoriteBusy.remove(product.id);
    }
  }

  Future<void> _showProduct(BuildContext context, Product product) {
    return _showProductSheet(context, product);
  }

  String _indexedSearchText(Product product) {
    final source =
        '${product.title} ${product.description} ${product.category} ${product.city}';
    final cached = _searchIndex[product.id];
    if (cached?.source == source) return cached!.normalized;
    final normalized = _normalizeSearchText(source);
    _searchIndex[product.id] = (source: source, normalized: normalized);
    return normalized;
  }

  int _relevance(Product product, String query, List<String> terms) {
    final title = _normalizeSearchText(product.title);
    final words = title.split(' ');
    var score = title == query
        ? 1000
        : title.startsWith(query)
            ? 800
            : 0;
    for (final term in terms) {
      if (words.any((word) => word == term)) {
        score += 120;
      } else if (words.any((word) => word.startsWith(term))) {
        score += 80;
      } else if (title.contains(term)) {
        score += 45;
      } else if (_normalizeSearchText(product.description).contains(term)) {
        score += 20;
      } else if (_normalizeSearchText(product.category).contains(term)) {
        score += 10;
      }
    }
    return score;
  }

  bool _matchesPrice(Product product) => switch (_priceFilter) {
        'Até R\$ 100' => !product.isFree && product.price <= 100,
        'R\$ 100–500' =>
          !product.isFree && product.price > 100 && product.price <= 500,
        'Acima de R\$ 500' => !product.isFree && product.price > 500,
        _ => true,
      };

  bool _matchesCondition(Product product) => switch (_conditionFilter) {
        'Grátis' => product.isFree,
        'Com preço' => !product.isFree,
        _ => true,
      };

  Widget _filterRow(String label, List<String> options, String selected,
      ValueChanged<String> onSelected) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Row(children: [
          SizedBox(
            width: 48,
            child: Text(label,
                style: const TextStyle(
                    color: _muted, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final option in options) ...[
                  if (option != options.first) const SizedBox(width: 7),
                  ChoiceChip(
                    label: Text(option),
                    selected: selected == option,
                    onSelected: (_) {
                      widget.onFilterSelected();
                      setState(() => onSelected(option));
                    },
                    selectedColor: _teal,
                    labelStyle: TextStyle(
                        color: selected == option ? Colors.white : _ink,
                        fontSize: 12),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ]),
            ),
          ),
        ]),
      );

  void _openCategory(String category) {
    widget.onFilterSelected();
    if (category == _category) return;
    setState(() => _category = category);
    if (_feed.firstLoad) _feed.loadMore();
  }

  bool _retryFeedWhenScrolled(ScrollNotification notification) {
    if (notification is ScrollEndNotification &&
        notification.depth == 0 &&
        notification.metrics.axis == Axis.vertical &&
        notification.metrics.extentAfter <= 500 &&
        _feed.error != null &&
        !_feed.loading) {
      _feed.loadMore(retry: true);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListenableBuilder(
          listenable: _feed,
          builder: (context, _) {
            final loading = _feed.firstLoad;
            final failed = _feed.error != null;
            final hasMore = _feed.hasMore && !failed;
            final normalizedQuery = _normalizeSearchText(widget.query);
            final terms = normalizedQuery
                .split(' ')
                .where((term) => term.isNotEmpty)
                .toList();
            final filtered = _feed.values.where((product) {
              final matchesCategory =
                  _category == 'Todos' || product.category == _category;
              final matchesListing = _listingFilter == 'Todos' ||
                  (_listingFilter == 'Comprando'
                      ? product.isBuying
                      : !product.isBuying);
              final indexedText = _indexedSearchText(product);
              final words = indexedText.split(' ');
              final matchesText = terms.isEmpty ||
                  terms.every((term) => words.any((word) =>
                      word.startsWith(term) || word.contains(term)));
              return !product.isSold &&
                  matchesCategory &&
                  matchesListing &&
                  _matchesPrice(product) &&
                  _matchesCondition(product) &&
                  matchesText;
            }).toList()
              ..sort((a, b) {
                if (terms.isNotEmpty) {
                  final relevance = _relevance(b, normalizedQuery, terms)
                      .compareTo(_relevance(a, normalizedQuery, terms));
                  if (relevance != 0) return relevance;
                }
                return b.createdAt.compareTo(a.createdAt);
              });
            // No celular, as categorias rolam de uma borda à outra da tela.
            final edge = isWideLayout(context) ? 0.0 : 20.0;
            return NotificationListener<ScrollNotification>(
                onNotification: _retryFeedWhenScrolled,
                child: CustomScrollView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                    sidePadding(context, 0), 14, sidePadding(context, 0), 10),
                sliver: SliverToBoxAdapter(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      SizedBox(
                          height: 94,
                          child: HorizontalStrip(
                              edgePadding: edge,
                              itemCount:
                                  _categoriesLoading ? 6 : _categories.length,
                              itemBuilder: (i) {
                                if (_categoriesLoading) {
                                  return const SizedBox(
                                      width: 70,
                                      child: Column(children: [
                                        SkeletonBox.circle(56),
                                        SizedBox(height: 8),
                                        SkeletonBox(width: 48, height: 10),
                                      ]));
                                }
                                final value = _categories[i];
                                final selected = value == _category;
                                final iconKey =
                                    _categoryIconByName[value] ?? 'category';
                                final iconColor =
                                    selected ? Colors.white : _teal;
                                return InkWell(
                                  onTap: () => _openCategory(value),
                                  borderRadius: BorderRadius.circular(16),
                                  child: SizedBox(
                                      width: 70,
                                      child: Column(children: [
                                        AnimatedContainer(
                                            duration: const Duration(
                                                milliseconds: 160),
                                            width: 56,
                                            height: 56,
                                            decoration: BoxDecoration(
                                                color:
                                                    selected ? _teal : _cardBg,
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                    color: selected
                                                        ? _teal
                                                        : _cardBorder)),
                                            alignment: Alignment.center,
                                            child: value == 'Todos'
                                                ? Icon(Icons.apps_outlined,
                                                    color: iconColor, size: 25)
                                                : CategoryIcon(
                                                    iconKey: iconKey,
                                                    name: value,
                                                    color: iconColor,
                                                    size: 25)),
                                        const SizedBox(height: 5),
                                        Text(value,
                                            maxLines: 2,
                                            textAlign: TextAlign.center,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                color:
                                                    selected ? _teal : _muted,
                                                fontSize: 11,
                                                fontWeight: selected
                                                    ? FontWeight.w700
                                                    : FontWeight.w500)),
                                      ])),
                                );
                              })),
                      const SizedBox(height: 20),
                      Padding(
                          padding: EdgeInsets.symmetric(horizontal: edge),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                                _category == 'Todos'
                                    ? 'Anúncios recentes'
                                    : _category,
                                style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: _ink)),
                          )),
                      const SizedBox(height: 12),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: edge),
                        child: Column(children: [
                          _filterRow(
                              'Tipo',
                              const ['Todos', 'Vendendo', 'Comprando'],
                              _listingFilter,
                              (value) => _listingFilter = value),
                          _filterRow(
                              'Preço',
                              const [
                                'Todos',
                                'Até R\$ 100',
                                'R\$ 100–500',
                                'Acima de R\$ 500'
                              ],
                              _priceFilter,
                              (value) => _priceFilter = value),
                          _filterRow(
                              'Estado',
                              const ['Todos', 'Grátis', 'Com preço'],
                              _conditionFilter,
                              (value) => _conditionFilter = value),
                        ]),
                      ),
                    ])),
              ),
              if (loading)
                SliverToBoxAdapter(
                    child: Padding(
                        padding: EdgeInsets.fromLTRB(sidePadding(context, 16),
                            0, sidePadding(context, 16), 22),
                        child: const ProductGridSkeleton())),
              if (!_feed.hasMore && filtered.isEmpty)
                SliverToBoxAdapter(
                    child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Text(
                            widget.query.trim().isEmpty && _category == 'Todos'
                                ? 'Ainda não há anúncios publicados. Seja o primeiro a anunciar!'
                                : 'Nenhum anúncio encontrado.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: _muted)))),
              if (!loading && (filtered.isNotEmpty || hasMore || failed))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(sidePadding(context, 16), 0,
                        sidePadding(context, 16), 22),
                    child: LazyMasonryGrid(
                      itemCount: filtered.length,
                      hasMore: hasMore,
                      onLoadMore: _feed.loadMore,
                      resetKey: (_category, widget.query),
                      itemBuilder: (i) {
                        final p = filtered[i];
                        return ProductCard(
                          key: ValueKey(p.id),
                          product: p,
                          favorite: _favorites.contains(p.id),
                          onTap: () => _showProduct(context, p),
                          // O visitante não tem favoritos.
                          onFavorite: widget.userId.isEmpty
                              ? null
                              : () => _toggleFavorite(p),
                        );
                      },
                    ),
                  ),
                ),
              if (failed)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                        sidePadding(context, 16), 0, sidePadding(context, 16), 24),
                    child: const Text(
                      'Não foi possível carregar mais anúncios. Role até o final para tentar novamente.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _muted),
                    ),
                  ),
                ),
                ]));
          },
        ),
      );
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen(
      {required this.userId,
      required this.userName,
      required this.userPhone,
      this.userEmail = '',
      this.userEmailVerified = false,
      this.userUnit = '',
      this.onChangePhone,
      super.key});
  final VoidCallback? onChangePhone;
  final String userId;
  final String userName, userPhone, userUnit;
  final String userEmail;
  final bool userEmailVerified;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _avatarKey = GlobalKey<ProfileAvatarState>();
  late final _name = TextEditingController(text: widget.userName);
  late final _unit = TextEditingController(text: widget.userUnit);
  final _email = TextEditingController();
  final _cpf = TextEditingController();
  final _cep = TextEditingController();
  final _street = TextEditingController();
  final _complement = TextEditingController();
  final _neighborhood = TextEditingController();
  final _cityState = TextEditingController();

  late String _savedName = widget.userName;
  bool _loadingDetails = true;
  bool _savingDetails = false;
  String? _detailsError;

  bool get _isComplete =>
      _name.text.trim().isNotEmpty &&
      _email.text.trim().isNotEmpty &&
      _cep.text.trim().isNotEmpty &&
      _street.text.trim().isNotEmpty &&
      _neighborhood.text.trim().isNotEmpty &&
      _cityState.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _unit,
      _email,
      _cpf,
      _cep,
      _street,
      _complement,
      _neighborhood,
      _cityState,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadDetails() async {
    try {
      final snapshot = await FirebaseDatabase.instance
          .ref('users/${widget.userId}')
          .get()
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      final value = snapshot.value;
      if (value is Map) {
        String text(String key) => '${value[key] ?? ''}'.trim();
        final displayName = text('displayName');
        if (displayName.isNotEmpty) {
          _name.text = displayName;
          _savedName = displayName;
        }
        if (value.containsKey('unit')) {
          final unit = text('unit');
          _unit.text = unit;
        }
        _email.text = text('email');
        _cpf.text = text('cpf');
        _cep.text = text('cep');
        _street.text = text('street');
        _complement.text = text('complement');
        _neighborhood.text = text('neighborhood');
        _cityState.text = text('cityState');
      }
    } catch (_) {
      // Se não carregar agora, os campos permanecem vazios para preenchimento.
    } finally {
      if (mounted) setState(() => _loadingDetails = false);
    }
  }

  Future<void> _saveDetails() async {
    if (_savingDetails) return;
    final name = _name.text.trim();
    final unit = _unit.text.trim();
    if (name.length < 3) {
      setState(() => _detailsError = 'Informe seu nome.');
      return;
    }
    setState(() {
      _savingDetails = true;
      _detailsError = null;
    });
    final base = 'users/${widget.userId}';
    try {
      await FirebaseDatabase.instance.ref().update({
        '$base/displayName': name,
        '$base/unit': unit,
        '$base/email': _email.text.trim(),
        '$base/cpf': _cpf.text.trim(),
        '$base/cep': _cep.text.trim(),
        '$base/street': _street.text.trim(),
        '$base/complement': _complement.text.trim(),
        '$base/neighborhood': _neighborhood.text.trim(),
        '$base/cityState': _cityState.text.trim(),
      }).timeout(const Duration(seconds: 15));
      if (!mounted) return;
      final nameChanged = name != _savedName;
      setState(() {
        _savedName = name;
      });
      if (nameChanged) {
        unawaited(_linkAdsByPhone(widget.userId, widget.userPhone, name)
            .then<void>((_) {}, onError: (Object error) {
          debugPrint('Anúncios não atualizados: $error');
        }));
      }
      _showBaseMessage(context, 'Dados salvos com sucesso!');
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(() {
        _detailsError = isPermissionDenied(error)
            ? 'O Firebase recusou o salvamento. Publique as regras atualizadas de database.rules.json.'
            : 'Não foi possível salvar os dados. Tente novamente.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() =>
          _detailsError = 'Não foi possível salvar os dados. Tente novamente.');
    } finally {
      if (mounted) setState(() => _savingDetails = false);
    }
  }

  InputDecoration _profileInput(String hint) => InputDecoration(
        isDense: true,
        filled: true,
        fillColor: _paper,
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF9A9383), fontSize: 13.5),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFDDD5C1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _teal, width: 1.4),
        ),
      );

  Widget _infoRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 142,
              child: Text(label,
                  style: const TextStyle(color: _muted, fontSize: 13.5)),
            ),
            Expanded(
              child: Text(
                value.isEmpty ? 'Não informado' : value,
                style: TextStyle(
                  color: value.isEmpty ? _muted : _ink,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );

  Widget _editableRow(
    String label,
    TextEditingController controller, {
    required String hint,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? formatters,
    bool readOnly = false,
  }) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final field = TextField(
              controller: controller,
              enabled: !_savingDetails && !_loadingDetails,
              readOnly: readOnly,
              keyboardType: keyboardType,
              textCapitalization: textCapitalization,
              inputFormatters: formatters,
              style: const TextStyle(
                  color: _ink, fontSize: 13.5, fontWeight: FontWeight.w600),
              decoration: _profileInput(hint),
            );
            if (constraints.maxWidth < 330) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(color: _muted, fontSize: 13)),
                  const SizedBox(height: 5),
                  field,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 142,
                  child: Text(label,
                      style: const TextStyle(color: _muted, fontSize: 13.5)),
                ),
                Expanded(child: field),
              ],
            );
          },
        ),
      );

  Widget _buildMainCard(BuildContext context, bool wide) {
    final editButton = FilledButton.icon(
      onPressed: () => _sendAccountPasswordReset(context, widget.userEmail),
      style: FilledButton.styleFrom(
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        shape: const StadiumBorder(),
      ),
      icon: const Icon(Icons.lock_outline, size: 17),
      label: const Text('Redefinir senha',
          style: TextStyle(fontWeight: FontWeight.w600)),
    );

    final changePhotoButton = TextButton(
      onPressed: () => _avatarKey.currentState?.choosePhoto(),
      style: TextButton.styleFrom(
        foregroundColor: _teal,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
      child: const Text('Alterar foto'),
    );

    final statusColor =
        _isComplete ? const Color(0xFF1F7A4C) : const Color(0xFF8B6D1F);
    final statusText =
        _isComplete ? 'Cadastro completo' : 'Complete seus dados abaixo';

    final personalColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Dados pessoais',
            style: TextStyle(
                color: _ink, fontSize: 16.5, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        _infoRow('E-mail da conta', widget.userEmail),
        _infoRow('Telefone / WhatsApp', formatPhone(widget.userPhone)),
        if (widget.onChangePhone != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
                onPressed: widget.onChangePhone,
                child: const Text('Alterar telefone')),
          ),
        const SizedBox(height: 4),
        _editableRow(
          'Nome completo',
          _name,
          hint: 'Seu nome',
          textCapitalization: TextCapitalization.words,
          formatters: [LengthLimitingTextInputFormatter(60)],
        ),
        _editableRow(
          'Unidade',
          _unit,
          hint: 'Ex.: 1 CIA / 52 BPM',
          formatters: [LengthLimitingTextInputFormatter(80)],
        ),
        _editableRow(
          'E-mail',
          _email,
          hint: 'seu@email.com',
          keyboardType: TextInputType.emailAddress,
          formatters: [LengthLimitingTextInputFormatter(120)],
          readOnly: true,
        ),
        _editableRow(
          'CPF',
          _cpf,
          hint: '000.000.000-00',
          keyboardType: TextInputType.number,
          formatters: [_CpfInputFormatter()],
        ),
      ],
    );

    final addressColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Endereço',
            style: TextStyle(
                color: _ink, fontSize: 16.5, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        _editableRow(
          'CEP',
          _cep,
          hint: '00000-000',
          keyboardType: TextInputType.number,
          formatters: [_CepInputFormatter()],
        ),
        _editableRow(
          'Rua e número',
          _street,
          hint: 'Ex.: Rua das Flores, 123',
          textCapitalization: TextCapitalization.words,
          formatters: [LengthLimitingTextInputFormatter(140)],
        ),
        _editableRow(
          'Complemento',
          _complement,
          hint: 'Casa, apto, bloco (opcional)',
          formatters: [LengthLimitingTextInputFormatter(80)],
        ),
        _editableRow(
          'Bairro',
          _neighborhood,
          hint: 'Seu bairro',
          textCapitalization: TextCapitalization.words,
          formatters: [LengthLimitingTextInputFormatter(80)],
        ),
        _editableRow(
          'Cidade / UF',
          _cityState,
          hint: 'Ex.: Belo Horizonte - MG',
          textCapitalization: TextCapitalization.words,
          formatters: [LengthLimitingTextInputFormatter(80)],
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.all(wide ? 26 : 18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide)
            Row(
              children: [
                ProfileAvatar(
                  key: _avatarKey,
                  userId: widget.userId,
                  userName: _savedName,
                  radius: 36,
                  showCamera: false,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_savedName,
                          style: const TextStyle(
                              color: _ink,
                              fontSize: 21,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text(statusText,
                          style: TextStyle(
                              color: statusColor,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Text(
                        widget.userEmail,
                        style: const TextStyle(color: _muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                changePhotoButton,
                const SizedBox(width: 10),
                editButton,
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ProfileAvatar(
                      key: _avatarKey,
                      userId: widget.userId,
                      userName: _savedName,
                      radius: 34,
                      showCamera: false,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_savedName,
                              style: const TextStyle(
                                  color: _ink,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 3),
                          Text(statusText,
                              style: TextStyle(
                                  color: statusColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(widget.userEmail,
                              style:
                                  const TextStyle(color: _muted, fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [changePhotoButton, editButton],
                ),
              ],
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Divider(height: 1, color: _cardBorder),
          ),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: personalColumn),
                const SizedBox(width: 40),
                Expanded(child: addressColumn),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                personalColumn,
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Divider(height: 1, color: _cardBorder),
                ),
                addressColumn,
              ],
            ),
          if (_detailsError != null) ...[
            const SizedBox(height: 14),
            Text(_detailsError!,
                style: const TextStyle(color: _coral, fontSize: 13.5)),
          ],
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed:
                  _savingDetails || _loadingDetails ? null : _saveDetails,
              style: FilledButton.styleFrom(
                backgroundColor: _ink,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                shape: const StadiumBorder(),
              ),
              icon: _savingDetails
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.save_outlined, size: 18),
              label:
                  Text(_savingDetails ? 'Salvando...' : 'Salvar informações'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWideLayout(context);
    return SafeArea(
      child: StreamBuilder<DatabaseEvent>(
        stream: FirebaseDatabase.instance
            .ref('products')
            .orderByChild('ownerId')
            .equalTo(widget.userId)
            .onValue,
        builder: (context, snapshot) {
          final loading = _isLoading(snapshot);
          final mine = snapshot.hasData
              ? (_productsFrom(snapshot.data!.snapshot)
                ..sort((a, b) => b.createdAt.compareTo(a.createdAt)))
              : <Product>[];
          return ListView(
            padding: EdgeInsets.fromLTRB(
                sidePadding(context, 18), 20, sidePadding(context, 18), 32),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Meu perfil',
                      style: TextStyle(
                          color: _ink,
                          fontSize: 28,
                          fontWeight: FontWeight.w800)),
                  TextButton.icon(
                    onPressed: () => _logout(context),
                    style: TextButton.styleFrom(foregroundColor: _coral),
                    icon: const Icon(Icons.logout, size: 19),
                    label: const Text('Sair'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _buildMainCard(context, wide),
              if (_isAdminEmail(
                  widget.userEmail, widget.userEmailVerified)) ...[
                const SizedBox(height: 16),
                Align(
                  alignment: wide ? Alignment.centerLeft : Alignment.center,
                  child: FilledButton.tonalIcon(
                    onPressed: () =>
                        Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => AdminScreen(
                          userEmail: widget.userEmail,
                          userEmailVerified: widget.userEmailVerified),
                    )),
                    icon: const Icon(Icons.admin_panel_settings_outlined),
                    label: const Text('Área administrativa'),
                    style: FilledButton.styleFrom(
                      minimumSize: Size(wide ? 240 : double.infinity, 48),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Card(
                color: _cardBg,
                child: ListTile(
                  leading: const CircleAvatar(
                      backgroundColor: Color(0xFFEAE3CE),
                      child: Icon(Icons.favorite_outline, color: _coral)),
                  title: const Text('Meus favoritos',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Anúncios que você salvou'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => FavoritesScreen(userId: widget.userId))),
                ),
              ),
              const SizedBox(height: 26),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Meus anúncios',
                      style: TextStyle(
                          color: _ink,
                          fontSize: 22,
                          fontWeight: FontWeight.w800)),
                  if (loading)
                    const SkeletonBox(width: 20)
                  else
                    Text('${mine.length}',
                        style: const TextStyle(
                            color: _teal, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 12),
              if (snapshot.hasError)
                const Text('Não foi possível carregar seus anúncios.'),
              if (loading) const ProductGridSkeleton(),
              if (snapshot.hasData)
                MyAdsSection(
                  products: mine,
                  cardBuilder: (p) => ProductCard(
                    key: ValueKey(p.id),
                    product: p,
                    onTap: () => _showProductSheet(context, p),
                    onMarkSold: () => _toggleProductSold(context, p),
                    onDelete: FirebaseAuth.instance.currentUser?.uid ==
                            widget.userId
                        ? () => _deleteOwnedProduct(context, p, widget.userId)
                        : null,
                    onEdit: () => showAdaptiveModal<bool>(
                      context: context,
                      backgroundColor: _paper,
                      builder: (_) => AddProductSheet(
                        userId: widget.userId,
                        userName: widget.userName,
                        userPhone: widget.userPhone,
                        editingProduct: p,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CepInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    var d = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > 8) d = d.substring(0, 8);
    final formatted =
        d.length > 5 ? '${d.substring(0, 5)}-${d.substring(5)}' : d;
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _CpfInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    var d = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > 11) d = d.substring(0, 11);
    final buf = StringBuffer();
    for (var i = 0; i < d.length; i++) {
      if (i == 3 || i == 6) buf.write('.');
      if (i == 9) buf.write('-');
      buf.write(d[i]);
    }
    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Anúncios do próprio usuário, separados entre ativos e concluídos.
class MyAdsSection extends StatefulWidget {
  const MyAdsSection(
      {required this.products, required this.cardBuilder, super.key});
  final List<Product> products;
  final Widget Function(Product product) cardBuilder;
  @override
  State<MyAdsSection> createState() => _MyAdsSectionState();
}

class _MyAdsSectionState extends State<MyAdsSection>
    with AutomaticKeepAliveClientMixin {
  bool _showSold = false;

  // Não perde a aba escolhida ao rolar a tela.
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final sold = widget.products.where((p) => p.isSold).toList()
      ..sort((a, b) => b.soldAt.compareTo(a.soldAt));
    final available = widget.products.where((p) => !p.isSold).toList();
    final shown = _showSold ? sold : available;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SegmentedButton<bool>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
            backgroundColor: _cardBg,
            foregroundColor: _muted,
            selectedBackgroundColor: _teal,
            selectedForegroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFEAE3CE)),
            minimumSize: const Size(0, 46),
            textStyle: const TextStyle(fontWeight: FontWeight.w700)),
        segments: [
          ButtonSegment(
              value: false,
              icon: const Icon(Icons.storefront_outlined, size: 19),
              label: Text('Ativos (${available.length})')),
          ButtonSegment(
              value: true,
              icon: const Icon(Icons.check_circle_outline, size: 19),
              label: Text('Concluídos (${sold.length})')),
        ],
        selected: {_showSold},
        onSelectionChanged: (value) => setState(() => _showSold = value.first),
      ),
      const SizedBox(height: 14),
      if (shown.isEmpty)
        Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _cardBorder)),
            child: Column(children: [
              Icon(_showSold ? Icons.sell_outlined : Icons.inventory_2_outlined,
                  size: 38, color: _teal),
              const SizedBox(height: 8),
              Text(
                  _showSold
                      ? 'Anúncios concluídos aparecem aqui.'
                      : widget.products.isEmpty
                          ? 'Você ainda não tem anúncios.'
                          : 'Você não tem anúncios ativos.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _muted))
            ]))
      else
        LazyMasonryGrid(
          key: ValueKey(_showSold),
          itemCount: shown.length,
          itemBuilder: (i) => widget.cardBuilder(shown[i]),
        ),
    ]);
  }
}

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({required this.userId, super.key});
  final String userId;

  Future<void> _removeFavorite(Product product) async {
    await _setFavoriteState(userId, product, false);
  }

  Future<void> _openProduct(BuildContext context, Product product) async {
    await _showProductSheet(context, product);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _paper,
        appBar: AppBar(
            title: const Text('Meus favoritos'), backgroundColor: _paper),
        body: StreamBuilder<DatabaseEvent>(
          stream:
              FirebaseDatabase.instance.ref('users/$userId/favorites').onValue,
          builder: (context, favoriteSnapshot) {
            final favoriteIds = favoriteSnapshot.hasData
                ? favoriteSnapshot.data!.snapshot.children
                    .where((child) => child.value == true)
                    .map((child) => child.key)
                    .whereType<String>()
                    .toList()
                    .reversed
                    .toList()
                : <String>[];
            if (_isLoading(favoriteSnapshot)) {
              return SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                      horizontal: sidePadding(context, 16), vertical: 16),
                  child: const ProductGridSkeleton());
            }
            if (favoriteIds.isEmpty) {
              return const Center(
                  child: Text('Você ainda não salvou anúncios favoritos.',
                      style: TextStyle(color: _muted)));
            }
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                  horizontal: sidePadding(context, 16), vertical: 16),
              child: LazyMasonryGrid(
                itemCount: favoriteIds.length,
                itemBuilder: (i) => _FavoriteCard(
                  key: ValueKey(favoriteIds[i]),
                  productId: favoriteIds[i],
                  onOpen: (product) => _openProduct(context, product),
                  onRemove: _removeFavorite,
                ),
              ),
            );
          },
        ),
      );
}

/// Busca somente o anúncio favoritado, e não o banco inteiro.
class _FavoriteCard extends StatefulWidget {
  const _FavoriteCard(
      {required this.productId,
      required this.onOpen,
      required this.onRemove,
      super.key});
  final String productId;
  final ValueChanged<Product> onOpen, onRemove;

  @override
  State<_FavoriteCard> createState() => _FavoriteCardState();
}

class _FavoriteCardState extends State<_FavoriteCard> {
  late final _stream =
      FirebaseDatabase.instance.ref('products/${widget.productId}').onValue;

  @override
  Widget build(BuildContext context) => StreamBuilder<DatabaseEvent>(
        stream: _stream,
        builder: (context, snapshot) {
          if (_isLoading(snapshot)) return const ProductCardSkeleton();
          final data = snapshot.data?.snapshot;
          // O anúncio pode ter sido excluído depois de favoritado.
          if (data == null || data.value is! Map) return const SizedBox();
          final product = _productFrom(data);
          return ProductCard(
            product: product,
            favorite: true,
            onTap: () => widget.onOpen(product),
            onFavorite: () => widget.onRemove(product),
          );
        },
      );
}

class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar(
      {required this.userId,
      required this.userName,
      this.radius = 42,
      this.showCamera = true,
      this.onTap,
      super.key});
  final String userId, userName;
  final double radius;
  final bool showCamera;
  final VoidCallback? onTap;
  @override
  State<ProfileAvatar> createState() => ProfileAvatarState();
}

class ProfileAvatarState extends State<ProfileAvatar> {
  late final _photo = FirebaseDatabase.instance
      .ref('users/${widget.userId}/profileImageBase64')
      .onValue;
  bool _saving = false;

  Future<void> choosePhoto() async {
    final selected = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
      maxWidth: 700,
    );
    if (selected == null) return;
    setState(() => _saving = true);
    try {
      final encoded = base64Encode(await selected.readAsBytes());
      await FirebaseDatabase.instance
          .ref('users/${widget.userId}/profileImageBase64')
          .set(encoded);
    } catch (_) {
      if (mounted) {
        _showBaseMessage(context, 'Não foi possível salvar a foto do perfil.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
        clipBehavior: Clip.none,
        children: [
          GestureDetector(
            onTap: widget.onTap,
            child: CircleAvatar(
              radius: widget.radius,
              backgroundColor: const Color(0xFFEAE3CE),
              child: ClipOval(
                child: SizedBox.square(
                  dimension: widget.radius * 2,
                  child: StreamBuilder<DatabaseEvent>(
                    stream: _photo,
                    builder: (context, snapshot) {
                      if (_isLoading(snapshot)) {
                        return const SkeletonBox.fill();
                      }
                      return Base64Image(
                        data: snapshot.data?.snapshot.value?.toString() ?? '',
                        fallback: _initial(),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          if (widget.showCamera)
            Positioned(
              right: -2,
              bottom: -2,
              child: IconButton.filled(
                tooltip: 'Adicionar foto de perfil',
                onPressed: _saving ? null : choosePhoto,
                style: IconButton.styleFrom(
                  backgroundColor: _coral,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(32, 32),
                  maximumSize: const Size(32, 32),
                  padding: EdgeInsets.zero,
                ),
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.camera_alt_outlined, size: 17),
              ),
            ),
        ],
      );

  Widget _initial() => Center(
        child: Text(
          widget.userName.isEmpty ? '?' : widget.userName[0].toUpperCase(),
          style: TextStyle(
              color: _teal,
              fontSize: widget.radius * .72,
              fontWeight: FontWeight.bold),
        ),
      );
}

class AdminScreen extends StatefulWidget {
  const AdminScreen(
      {required this.userEmail, required this.userEmailVerified, super.key});
  final String userEmail;
  final bool userEmailVerified;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final Set<String> _selectedProductIds = {};

  Future<void> _registerPolice() async {
    await showAdaptiveModal<bool>(
      context: context,
      backgroundColor: _paper,
      builder: (_) => const AdminPoliceFormSheet(),
    );
  }

  Future<void> _shareSelectedProducts(List<Product> products) async {
    final selected = products
        .where((product) => _selectedProductIds.contains(product.id))
        .toList();
    if (selected.isEmpty) return;
    final result = await showDialog<({String message, bool openWhatsApp})>(
      context: context,
      builder: (_) => _AdminWhatsAppComposer(products: selected),
    );
    if (result == null || !mounted) return;
    if (result.openWhatsApp) {
      await _openLink(context, Uri.https('wa.me', '/', {'text': result.message}));
    } else {
      try {
        await Clipboard.setData(ClipboardData(text: result.message));
        if (mounted) _showBaseMessage(context, 'Mensagem copiada.');
      } catch (_) {
        if (mounted) {
          _showBaseMessage(context, 'Não foi possível copiar a mensagem.');
        }
      }
    }
  }

  Future<void> _deleteProduct(BuildContext context, Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remover anúncio?'),
        content: Text('O anúncio “${product.title}” será removido.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Remover')),
        ],
      ),
    );
    if (confirmed != true) return;
    await FirebaseDatabase.instance.ref().update({
      'products/${product.id}': null,
      'productImages/${product.id}': null,
    });
    try {
      await FirebaseDatabase.instance
          .ref('notifications/${product.id}')
          .remove();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAdminEmail(widget.userEmail, widget.userEmailVerified)) {
      return const Scaffold(
          body: Center(child: Text('Acesso não autorizado.')));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Área administrativa')),
      backgroundColor: _paper,
      body: StreamBuilder<DatabaseEvent>(
        stream: FirebaseDatabase.instance.ref('products').onValue,
        builder: (context, productEvent) => StreamBuilder<DatabaseEvent>(
          stream: FirebaseDatabase.instance.ref('users').onValue,
          builder: (context, userEvent) {
            final productsLoading = _isLoading(productEvent);
            final usersLoading = _isLoading(userEvent);
            final products = productEvent.hasData
                ? (_productsFrom(productEvent.data!.snapshot)
                  ..sort((a, b) {
                    final byDate = b.createdAt.compareTo(a.createdAt);
                    // Desempate fixo para anúncios publicados no mesmo
                    // milissegundo: a seleção não altera a ordem da lista.
                    return byDate != 0 ? byDate : b.id.compareTo(a.id);
                  }))
                : <Product>[];
            final users = userEvent.hasData
                ? userEvent.data!.snapshot.children
                    .where((child) => child.value is Map)
                    .map((child) {
                    final data = Map<String, dynamic>.from(child.value as Map);
                    return (
                      name: '${data['displayName'] ?? 'Sem nome'}',
                      email: '${data['email'] ?? ''}',
                      phone: '${data['phone'] ?? ''}',
                    );
                  }).toList()
                : <({String name, String email, String phone})>[];
            return ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Row(children: [
                  Expanded(
                      child: _AdminMetric(
                          label: 'Usuários',
                          value: usersLoading ? null : '${users.length}',
                          icon: Icons.people_outline)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _AdminMetric(
                          label: 'Anúncios',
                          value: productsLoading ? null : '${products.length}',
                          icon: Icons.inventory_2_outlined)),
                ]),
                const SizedBox(height: 24),
                const AccessPanel(),
                const SizedBox(height: 24),
                const AdminCategoriesPanel(),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: _registerPolice,
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                  label: const Text('Cadastrar policial'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48)),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: () => showAdaptiveModal<bool>(
                    context: context,
                    backgroundColor: _paper,
                    builder: (_) => const AddProductSheet(
                      userId: '',
                      userName: '',
                      userPhone: '',
                      adminMode: true,
                    ),
                  ),
                  icon: const Icon(Icons.add_shopping_cart),
                  label: const Text('Publicar para outro usuário'),
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50)),
                ),
                const SizedBox(height: 20),
                const Text('Usuários cadastrados',
                    style: TextStyle(
                        color: _ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                if (usersLoading) const ListSkeleton(circle: true),
                if (!usersLoading && users.isEmpty)
                  const Text('Nenhum usuário cadastrado.',
                      style: TextStyle(color: _muted)),
                ...users.map((user) => ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: const CircleAvatar(
                          backgroundColor: Color(0xFFEAE3CE),
                          child: Icon(Icons.person_outline, color: _teal)),
                      title: Text(user.name),
                      subtitle: Text(
                          '${user.email}${user.phone.isEmpty ? '' : ' • ${formatPhone(user.phone)}'}'),
                    )),
                const SizedBox(height: 18),
                const Text('Anúncios publicados',
                    style: TextStyle(
                        color: _ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                if (_selectedProductIds.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: FilledButton.icon(
                      onPressed: () => _shareSelectedProducts(products),
                      icon: const Icon(Icons.chat_outlined),
                      label: Text(
                          'Gerar mensagem para WhatsApp (${_selectedProductIds.length})'),
                    ),
                  ),
                if (productsLoading) const ListSkeleton(),
                if (!productsLoading && products.isEmpty)
                  const Text('Nenhum anúncio publicado.',
                      style: TextStyle(color: _muted)),
                ...products.map((product) => Card(
                      color: _cardBg,
                      child: ListTile(
                        leading: Checkbox(
                          value: _selectedProductIds.contains(product.id),
                          onChanged: (selected) => setState(() {
                            if (selected == true) {
                              _selectedProductIds.add(product.id);
                            } else {
                              _selectedProductIds.remove(product.id);
                            }
                          }),
                        ),
                        title: Text(product.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                            '${product.ownerName} • ${_productPriceLabel(product)}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: product.isSold
                                  ? 'Reabrir anúncio'
                                  : product.isBuying
                                      ? 'Marcar procura como concluída'
                                      : 'Marcar como vendido',
                              onPressed: () =>
                                  _toggleProductSold(context, product),
                              icon: Icon(
                                  product.isSold
                                      ? Icons.inventory_2_outlined
                                      : Icons.sell_outlined,
                                  color: product.isSold ? _teal : _coral),
                            ),
                            IconButton(
                              tooltip: 'Editar anúncio',
                              onPressed: () => showAdaptiveModal<bool>(
                                context: context,
                                backgroundColor: _paper,
                                builder: (_) => AddProductSheet(
                                  userId: product.ownerId,
                                  userName: product.ownerName,
                                  userPhone: product.ownerPhone,
                                  adminMode: true,
                                  editingProduct: product,
                                ),
                              ),
                              icon:
                                  const Icon(Icons.edit_outlined, color: _teal),
                            ),
                            IconButton(
                              tooltip: 'Remover anúncio',
                              onPressed: () => _deleteProduct(context, product),
                              icon: const Icon(Icons.delete_outline,
                                  color: _coral),
                            ),
                          ],
                        ),
                      ),
                    )),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AdminWhatsAppComposer extends StatefulWidget {
  const _AdminWhatsAppComposer({required this.products});
  final List<Product> products;

  @override
  State<_AdminWhatsAppComposer> createState() => _AdminWhatsAppComposerState();
}

class _AdminWhatsAppComposerState extends State<_AdminWhatsAppComposer> {
  late String _productId = widget.products.first.id;
  late final _message = TextEditingController(
    text: _messageFor(widget.products.first),
  );
  final _drafts = <String, String>{};

  Product get _product =>
      widget.products.firstWhere((item) => item.id == _productId);

  String _messageFor(Product product) {
    final views = product.viewsCount;
    final viewLabel = views == 1 ? 'visualização' : 'visualizações';
    final link =
        Uri.https('www.desapegopmmg.com.br', '/', {'produto': product.id});
    return [
      'Esse produto alcançou $views $viewLabel! Confira:',
      link.toString(),
      '',
      'Publique seus anúncios direto no sistema e receba visualizações externas de diversos policiais!',
    ].join('\n');
  }

  void _selectProduct(String? id) {
    if (id == null || id == _productId) return;
    _drafts[_productId] = _message.text;
    setState(() {
      _productId = id;
      _message.text = _drafts[id] ?? _messageFor(_product);
      _message.selection = TextSelection.collapsed(offset: _message.text.length);
    });
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Mensagem para o WhatsApp'),
        content: SizedBox(
          width: 500,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (widget.products.length > 1) ...[
              DropdownButtonFormField<String>(
                initialValue: _productId,
                decoration: const InputDecoration(labelText: 'Anúncio'),
                items: [
                  for (final product in widget.products)
                    DropdownMenuItem(
                      value: product.id,
                      child: Text(product.title,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: _selectProduct,
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _message,
              minLines: 6,
              maxLines: 12,
              onChanged: (value) => _drafts[_productId] = value,
              decoration: const InputDecoration(
                labelText: 'Mensagem',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton.icon(
            onPressed: () {
              final message = _message.text.trim();
              if (message.isEmpty) return;
              Navigator.pop(context, (message: message, openWhatsApp: false));
            },
            icon: const Icon(Icons.copy_outlined),
            label: const Text('Copiar'),
          ),
          FilledButton.icon(
            onPressed: () {
              final message = _message.text.trim();
              if (message.isEmpty) return;
              Navigator.pop(context, (message: message, openWhatsApp: true));
            },
            icon: const Icon(Icons.chat_outlined),
            label: const Text('Abrir WhatsApp'),
          ),
        ],
      );
}

class AdminCategoriesPanel extends StatefulWidget {
  const AdminCategoriesPanel({super.key});
  @override
  State<AdminCategoriesPanel> createState() => _AdminCategoriesPanelState();
}

class AdminPoliceFormSheet extends StatefulWidget {
  const AdminPoliceFormSheet({super.key});

  @override
  State<AdminPoliceFormSheet> createState() => _AdminPoliceFormSheetState();
}

class _AdminPoliceFormSheetState extends State<AdminPoliceFormSheet> {
  final _number = TextEditingController();
  final _name = TextEditingController();
  final _unit = TextEditingController();
  final _phone = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _number.dispose();
    _name.dispose();
    _unit.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final number = onlyDigits(_number.text);
    final name = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final unit = _unit.text.trim();
    final phone = onlyDigits(_phone.text);
    if (number.isEmpty) {
      _showBaseMessage(context, 'Informe o número PM.');
      return;
    }
    if (phone.isNotEmpty && phone.length != 10 && phone.length != 11) {
      _showBaseMessage(context, 'Confira o telefone informado.');
      return;
    }
    setState(() => _saving = true);
    try {
      final database = FirebaseDatabase.instance.ref();
      final record = database.child('policiais/$number');
      if ((await record.get()).exists) {
        if (mounted)
          _showBaseMessage(context, 'Este número PM já está cadastrado.');
        return;
      }
      if (phone.isNotEmpty &&
          (await database.child('telefones/$phone').get()).exists) {
        if (mounted)
          _showBaseMessage(context, 'Este telefone já está vinculado.');
        return;
      }
      final displayName = name.isEmpty ? 'Policial $number' : name;
      await database.update({
        'policiais/$number/number': number,
        'policiais/$number/registered': true,
        if (phone.isNotEmpty)
          'policiais/$number/createdAt': ServerValue.timestamp,
        if (name.isNotEmpty) 'policiais/$number/displayName': name,
        if (unit.isNotEmpty) 'policiais/$number/unit': unit,
        if (phone.isNotEmpty) ...{
          'policiais/$number/phone': phone,
          'telefones/$phone': {'number': number, 'name': displayName},
        },
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        _showBaseMessage(context, 'Não foi possível cadastrar o policial.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
            22, 14, 22, MediaQuery.viewInsetsOf(context).bottom + 22),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                const Expanded(
                    child: Text('Cadastrar policial',
                        style: TextStyle(
                            color: _ink,
                            fontSize: 23,
                            fontWeight: FontWeight.w800))),
                IconButton(
                    tooltip: 'Fechar',
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close)),
              ]),
              const Text('Somente o número PM é obrigatório.',
                  style: TextStyle(color: _muted)),
              const SizedBox(height: 16),
              TextField(
                controller: _number,
                enabled: !_saving,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                    labelText: 'Número PM *',
                    prefixIcon: Icon(Icons.badge_outlined)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _name,
                enabled: !_saving,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                    labelText: 'Nome completo (opcional)',
                    prefixIcon: Icon(Icons.person_outline)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _unit,
                enabled: !_saving,
                decoration: const InputDecoration(
                    labelText: 'Unidade (opcional)',
                    prefixIcon: Icon(Icons.shield_outlined)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phone,
                enabled: !_saving,
                keyboardType: TextInputType.phone,
                inputFormatters: [BrazilianPhoneInputFormatter()],
                decoration: const InputDecoration(
                    labelText: 'Telefone (opcional)',
                    prefixIcon: Icon(Icons.phone_outlined)),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50)),
                child: _saving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Cadastrar policial'),
              ),
            ],
          ),
        ),
      );
}

class _AdminCategoriesPanelState extends State<AdminCategoriesPanel> {
  final _name = TextEditingController();
  String _iconKey = 'category';
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _addCategory() async {
    final name = _name.text.trim();
    if (name.length < 2) {
      _showBaseMessage(context, 'Digite um nome de categoria.');
      return;
    }
    setState(() => _saving = true);
    try {
      final categoriesRef = FirebaseDatabase.instance.ref('categories');
      final current = await categoriesRef.get();
      if (!mounted) return;
      final duplicate = current.children.any((child) =>
          child.child('name').value?.toString().trim().toLowerCase() ==
          name.toLowerCase());
      if (duplicate) {
        _showBaseMessage(context, 'Essa categoria já existe.');
        return;
      }
      await categoriesRef.push().set({
        'name': name,
        'iconKey': _iconKey,
        'createdAt': ServerValue.timestamp
      });
      _name.clear();
    } catch (_) {
      if (mounted)
        _showBaseMessage(context, 'Não foi possível salvar a categoria.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _removeCategory(String id, String name) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remover categoria?'),
        content: Text(
            'A categoria "$name" será removida dos filtros e do formulário de anúncio.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Remover')),
        ],
      ),
    );
    if (remove == true)
      await FirebaseDatabase.instance.ref('categories/$id').remove();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Categorias',
              style: TextStyle(
                  color: _ink, fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration:
                  const InputDecoration(labelText: 'Nome da categoria')),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _iconKey,
            decoration: const InputDecoration(labelText: 'Ícone da categoria'),
            items: categoryIconLabels.entries
                .map((entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Row(children: [
                        SizedBox(
                            width: 26,
                            child: Center(
                                child: CategoryIcon(
                                    iconKey: entry.key, color: _teal))),
                        const SizedBox(width: 10),
                        Text(entry.value)
                      ]),
                    ))
                .toList(),
            onChanged: _saving
                ? null
                : (value) => setState(() => _iconKey = value ?? _iconKey),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
              onPressed: _saving ? null : _addCategory,
              icon: const Icon(Icons.add),
              label: Text(_saving ? 'Salvando...' : 'Adicionar categoria')),
          const SizedBox(height: 8),
          StreamBuilder<DatabaseEvent>(
            stream: FirebaseDatabase.instance.ref('categories').onValue,
            builder: (context, snapshot) {
              if (_isLoading(snapshot)) return const ListSkeleton(circle: true);
              final categories = snapshot.hasData
                  ? snapshot.data!.snapshot.children
                      .map((child) {
                        final value = child.value;
                        if (value is! Map) return null;
                        final data = Map<String, dynamic>.from(value);
                        return (
                          id: child.key ?? '',
                          name: '${data['name'] ?? ''}',
                          iconKey: '${data['iconKey'] ?? 'category'}'
                        );
                      })
                      .whereType<({String id, String name, String iconKey})>()
                      .toList()
                  : <({String id, String name, String iconKey})>[];
              if (categories.isEmpty)
                return const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('Nenhuma categoria cadastrada.',
                        style: TextStyle(color: _muted)));
              return Column(
                  children: categories
                      .map((category) => ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            leading: CircleAvatar(
                                backgroundColor: const Color(0xFFEAE3CE),
                                child: CategoryIcon(
                                    iconKey: category.iconKey,
                                    name: category.name,
                                    color: _teal)),
                            title: Text(category.name),
                            trailing: IconButton(
                                tooltip: 'Remover categoria',
                                onPressed: () =>
                                    _removeCategory(category.id, category.name),
                                icon: const Icon(Icons.delete_outline,
                                    color: _coral)),
                          ))
                      .toList());
            },
          ),
        ],
      );
}

class _AdminMetric extends StatelessWidget {
  const _AdminMetric(
      {required this.label, required this.value, required this.icon});
  final String label;

  /// Nulo enquanto o valor está carregando.
  final String? value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _cardBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: _teal),
          const SizedBox(height: 8),
          if (value == null)
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 5),
                child: SkeletonBox(width: 44, height: 22))
          else
            Text(value!,
                style: const TextStyle(
                    color: _ink, fontSize: 24, fontWeight: FontWeight.w800)),
          Text(label, style: const TextStyle(color: _muted)),
        ]),
      );
}

class Product {
  const Product(
      {required this.id,
      required this.title,
      required this.category,
      required this.price,
      required this.city,
      required this.ownerId,
      this.ownerName = '',
      this.ownerPhone = '',
      this.imageBase64 = '',
      this.description = '',
      this.videoUrl = '',
      this.videoStoragePath = '',
      this.videoAspectRatio = 0,
      this.imageAspectRatio = 1.25,
      this.imageCount = 1,
      this.imagesRevision = 0,
      this.favoriteClicks = 0,
      this.viewsCount = 0,
      this.priceNegotiable = false,
      this.isFree = false,
      this.listingType = 'sell',
      this.isSold = false,
      this.soldAt = 0,
      this.createdAt = 0});
  final String id,
      title,
      category,
      city,
      ownerId,
      ownerName,
      ownerPhone,
      imageBase64,
      description,
      videoUrl,
      videoStoragePath;
  final double imageAspectRatio;

  /// 0 em anúncios de antes de a proporção do vídeo ser gravada.
  final double videoAspectRatio;

  /// Total de fotos, contando a capa. As demais ficam em `productImages/{id}`.
  final int imageCount;

  /// Muda a cada edição das fotos, para descartar as que estão em memória.
  final int imagesRevision;
  final int favoriteClicks, viewsCount;
  final bool priceNegotiable, isFree, isSold;

  /// `buy` para quem procura comprar; anúncios antigos são `sell`.
  final String listingType;
  bool get isBuying => listingType == 'buy';
  final double price;
  final int createdAt, soldAt;
}

Future<void> _showProductSheet(BuildContext context, Product product) {
  final onOwnerLogin = FirebaseAuth.instance.currentUser != null
      ? null
      : () => _requestLogin(context, 'Entre para gerenciar seu anúncio.',
          openProfile: true);
  if (isWideLayout(context)) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog.fullscreen(
        backgroundColor: _paper,
        child: ProductDetailSheet(
            product: product, fullScreen: true, onOwnerLogin: onOwnerLogin),
      ),
    ).whenComplete(() => unawaited(_incrementProductView(product)));
  }
  return showAdaptiveModal<void>(
    context: context,
    // O próprio ProductDetailSheet desenha o fundo e os cantos.
    backgroundColor: Colors.transparent,
    elevation: 0,
    builder: (_) =>
        ProductDetailSheet(product: product, onOwnerLogin: onOwnerLogin),
  ).whenComplete(() => unawaited(_incrementProductView(product)));
}

Future<void> _openLink(BuildContext context, Uri uri) async {
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!opened && context.mounted) {
    _showBaseMessage(context, 'Não foi possível abrir o link.');
  }
}

Future<void> _incrementProductView(Product product) async {
  try {
    await FirebaseDatabase.instance
        .ref('products/${product.id}/viewsCount')
        .runTransaction((current) {
      final count = (current as num?)?.toInt() ?? product.viewsCount;
      return Transaction.success(count + 1);
    });
  } catch (_) {}
}

/// Persiste o estado único de favorito e altera o total somente quando o
/// estado realmente mudou. A transação na chave do usuário evita duplicatas.
Future<void> _setFavoriteState(
    String userId, Product product, bool favorite) async {
  var delta = 0;
  final favoriteResult = await FirebaseDatabase.instance
      .ref('users/$userId/favorites/${product.id}')
      .runTransaction((current) {
    final wasFavorite = current == true;
    delta = wasFavorite == favorite
        ? 0
        : favorite
            ? 1
            : -1;
    return Transaction.success(favorite ? true : null);
  });
  if (!favoriteResult.committed || delta == 0) return;
  await FirebaseDatabase.instance
      .ref('products/${product.id}/favoriteClicks')
      .runTransaction((current) {
    final count = (current as num?)?.toInt() ?? product.favoriteClicks;
    return Transaction.success((count + delta).clamp(0, 0x7fffffff));
  });
}

List<Product> _productsFrom(DataSnapshot snap) =>
    snap.children.map(_productFrom).toList();

/// Com [byKey], a data fica de fora para a ordem ser a das chaves.
FeedEntry<Product> _feedEntryFrom(DataSnapshot child, {bool byKey = false}) {
  final createdAt = child.child('createdAt').value;
  return FeedEntry(
      id: child.key ?? '',
      createdAt: !byKey && createdAt is num ? createdAt : null,
      value: child.value is Map ? _productFrom(child) : null);
}

/// Anúncios do mais recente ao mais antigo, buscados aos poucos.
/// Os [limit] anúncios mais recentes, anteriores a [before] se informado.
///
/// Não usa `endBefore`: o servidor conta o próprio [before] no limite e ele é
/// descartado depois. Toda página vinha com um item a menos, e o app entendia
/// que a lista tinha acabado. Aqui pedimos um a mais e o tiramos nós mesmos.
///
/// Com [category], busca só os anúncios dela, em vez de percorrer a lista toda.
/// Dentro da categoria o banco ordena pela chave, que segue a ordem de criação.
Stream<List<FeedEntry<Product>>> productsPage(
    FeedEntry<Product>? before, int limit,
    {String? category}) {
  final products = FirebaseDatabase.instance.ref('products');
  Query query;
  if (category != null) {
    query = products.orderByChild('category').startAt(category);
    query = before == null
        ? query.endAt(category)
        : query.endAt(category, key: before.id);
  } else {
    query = products.orderByChild('createdAt');
    if (before != null) query = query.endAt(before.createdAt, key: before.id);
  }
  return query.limitToLast(before == null ? limit : limit + 1).onValue.map(
      (event) => pageBefore(before, [
            for (final child in event.snapshot.children)
              _feedEntryFrom(child, byKey: category != null)
          ]));
}

ProductFeed<Product> _createProductFeed({String? category}) =>
    ProductFeed<Product>(
      pageSource: (before, limit) =>
          productsPage(before, limit, category: category),
      itemSource: (id) => FirebaseDatabase.instance
          .ref('products/$id')
          .onValue
          .map((event) =>
              event.snapshot.exists
              ? _feedEntryFrom(event.snapshot, byKey: category != null)
              : null),
    );

Product _productFrom(DataSnapshot child) {
  final m = Map<String, dynamic>.from(child.value as Map);
  return Product(
      id: child.key ?? '',
      title: '${m['title'] ?? 'Anúncio'}',
      category: '${m['category'] ?? 'Outros'}',
      price: (m['price'] as num? ?? 0).toDouble(),
      city: '${m['city'] ?? ''}',
      ownerId: '${m['ownerId'] ?? ''}',
      ownerName: '${m['ownerName'] ?? ''}',
      ownerPhone: '${m['ownerPhone'] ?? ''}',
      imageBase64: '${m['imageBase64'] ?? ''}',
      description: '${m['description'] ?? ''}',
      videoUrl: '${m['videoUrl'] ?? ''}',
      videoStoragePath: '${m['videoStoragePath'] ?? ''}',
      videoAspectRatio: (m['videoAspectRatio'] as num? ?? 0).toDouble(),
      imageAspectRatio: (m['imageAspectRatio'] as num? ?? 0).toDouble(),
      imageCount: (m['imageCount'] as num? ?? 1).toInt(),
      imagesRevision: (m['imagesRevision'] as num? ?? 0).toInt(),
      favoriteClicks: (m['favoriteClicks'] as num? ?? 0).toInt(),
      viewsCount: (m['viewsCount'] as num? ?? 0).toInt(),
      priceNegotiable: m['priceNegotiable'] == true,
      isFree: m['isFree'] == true,
      listingType: m['listingType'] == 'buy' ? 'buy' : 'sell',
      isSold: m['isSold'] == true,
      soldAt: (m['soldAt'] as num? ?? 0).toInt(),
      createdAt: (m['createdAt'] as num? ?? 0).toInt());
}

Future<void> _setProductSold(Product product, bool sold) =>
    FirebaseDatabase.instance.ref('products/${product.id}').update({
      'isSold': sold,
      'soldAt': sold ? ServerValue.timestamp : null,
    });

Future<void> _toggleProductSold(BuildContext context, Product product) async {
  try {
    await _setProductSold(product, !product.isSold);
    if (context.mounted) {
      _showBaseMessage(
          context,
          product.isSold
              ? 'O anúncio voltou para o catálogo.'
              : 'Marcado como vendido. O anúncio saiu do catálogo.');
    }
  } catch (_) {
    if (context.mounted) {
      _showBaseMessage(context, 'Não foi possível atualizar o anúncio.');
    }
  }
}

Future<void> _deleteOwnedProduct(
    BuildContext context, Product product, String userId) async {
  if (FirebaseAuth.instance.currentUser?.uid != userId ||
      product.ownerId != userId) {
    _showBaseMessage(context, 'Você só pode remover seus próprios anúncios.');
    return;
  }
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Remover anúncio?'),
      content: Text('“${product.title}” será removido permanentemente.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: FilledButton.styleFrom(backgroundColor: _coral),
          child: const Text('Remover'),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  try {
    await FirebaseDatabase.instance.ref().update({
      'products/${product.id}': null,
      'productImages/${product.id}': null,
      'notifications/${product.id}': null,
    });
    if (product.videoStoragePath.isNotEmpty) {
      try {
        final storage = await _videosStorage();
        await storage.ref(product.videoStoragePath).delete();
      } catch (_) {}
    }
    if (context.mounted) _showBaseMessage(context, 'Anúncio removido.');
  } catch (_) {
    if (context.mounted) {
      _showBaseMessage(context, 'Não foi possível remover o anúncio.');
    }
  }
}

String _productPriceLabel(Product product, {bool showCents = false}) {
  if (product.isFree) return 'Grátis';
  if (product.priceNegotiable) return 'A combinar';
  return 'R\$ ${product.price.toStringAsFixed(showCents ? 2 : 0)}';
}

/// Avisa a todos que há um anúncio novo. Uma falha aqui não desfaz a
/// publicação, que já foi concluída.
Future<void> _notifyNewProduct(
    {required String productId,
    required String ownerId,
    required String ownerName,
    required String title,
    required bool isFree,
    required bool isBuying}) async {
  try {
    await FirebaseDatabase.instance.ref('notifications/$productId').set({
      'productId': productId,
      'productTitle': title,
      'ownerId': ownerId,
      'ownerName': ownerName,
      'isFree': isFree,
      'listingType': isBuying ? 'buy' : 'sell',
      'createdAt': ServerValue.timestamp,
    });
  } catch (error) {
    debugPrint('Notificação não enviada: $error');
  }
}

/// A foto vem do perfil, então está sempre atualizada.
Widget _notificationAvatar(AppNotification notification) => ProfileAvatar(
    key: ValueKey(notification.ownerId),
    userId: notification.ownerId,
    userName: notification.ownerName,
    radius: 23,
    showCamera: false);

Future<void> _openNotification(
    BuildContext context, AppNotification notification) async {
  try {
    final product = await FirebaseDatabase.instance
        .ref('products/${notification.id}')
        .get();
    if (!context.mounted) return;
    if (product.value is Map) {
      await _showProductSheet(context, _productFrom(product));
    } else {
      _showBaseMessage(context, 'Este anúncio não está mais disponível.');
    }
  } catch (_) {
    if (context.mounted) {
      _showBaseMessage(context, 'Não foi possível abrir o anúncio.');
    }
  }
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({required this.center, super.key});
  final NotificationCenter center;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _paper,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Notificações'),
          actions: [
            IconButton(
                tooltip: 'Fechar notificações',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close)),
            const SizedBox(width: 6),
          ],
        ),
        body: NotificationList(
          center: center,
          avatarBuilder: _notificationAvatar,
          onOpen: (n) => _openNotification(context, n),
          loading: const Padding(
              padding: EdgeInsets.all(16), child: ListSkeleton(circle: true)),
        ),
      );
}

class ProductCard extends StatelessWidget {
  const ProductCard(
      {required this.product,
      required this.onTap,
      this.favorite = false,
      this.onFavorite,
      this.onEdit,
      this.onDelete,
      this.onMarkSold,
      super.key});
  final Product product;
  final bool favorite;
  final VoidCallback onTap;

  /// Sem esta ação (nem [onEdit]), o card não mostra botão sobre a foto.
  final VoidCallback? onFavorite;

  /// Nos anúncios do próprio usuário, mostra o lápis no lugar do coração.
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onMarkSold;
  @override
  Widget build(BuildContext context) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
          decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _cardBorder),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x0A000000),
                    blurRadius: 8,
                    offset: Offset(0, 2))
              ]),
          clipBehavior: Clip.antiAlias,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(children: [
              ProductImageFrame(product: product),
              if (product.isSold)
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                        color: _ink.withValues(alpha: .82),
                        borderRadius: BorderRadius.circular(20)),
                    child: Text(product.isBuying ? 'CONCLUÍDO' : 'VENDIDO',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .7)),
                  ),
                ),
              Positioned(
                left: 8,
                top: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                      color: product.isBuying ? _teal : _ink.withOpacity(.82),
                      borderRadius: BorderRadius.circular(20)),
                  child: Text(product.isBuying ? 'COMPRANDO' : 'VENDENDO',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .7)),
                ),
              ),
              if (onEdit != null || onFavorite != null || onDelete != null)
                Positioned(
                    top: 8,
                    right: 8,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (onEdit != null || onFavorite != null)
                        IconButton.filled(
                            tooltip: onEdit != null ? 'Editar anúncio' : null,
                            onPressed: onEdit ?? onFavorite,
                            style: IconButton.styleFrom(
                                backgroundColor: Colors.white.withOpacity(.92),
                                foregroundColor:
                                    onEdit != null ? _teal : _coral,
                                minimumSize: const Size(38, 38)),
                            icon: Icon(
                                onEdit != null
                                    ? Icons.edit_outlined
                                    : favorite
                                        ? Icons.favorite
                                        : Icons.favorite_border,
                                size: 20)),
                      if (onDelete != null)
                        IconButton.filled(
                            tooltip: 'Remover anúncio',
                            onPressed: onDelete,
                            style: IconButton.styleFrom(
                                backgroundColor: Colors.white.withOpacity(.92),
                                foregroundColor: _coral,
                                minimumSize: const Size(38, 38)),
                            icon: const Icon(Icons.delete_outline, size: 20)),
                    ]))
            ]),
            Padding(
                padding: const EdgeInsets.fromLTRB(11, 10, 11, 12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(product.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: _ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(_productPriceLabel(product),
                          style: const TextStyle(
                              color: _coral,
                              fontSize: 20,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      if (product.city.isNotEmpty)
                        Row(children: [
                          const Icon(Icons.location_on_outlined,
                              size: 15, color: _muted),
                          Expanded(
                              child: Text(product.city,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: _muted, fontSize: 11)))
                        ]),
                      const SizedBox(height: 7),
                      Row(children: [
                        const Icon(Icons.favorite_outline,
                            color: _coral, size: 15),
                        const SizedBox(width: 3),
                        Text('${product.favoriteClicks}',
                            style:
                                const TextStyle(color: _muted, fontSize: 11)),
                        const SizedBox(width: 10),
                        const Icon(Icons.visibility_outlined,
                            color: _muted, size: 15),
                        const SizedBox(width: 3),
                        Text('${product.viewsCount}',
                            style: const TextStyle(color: _muted, fontSize: 11))
                      ]),
                      if (onMarkSold != null) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: onMarkSold,
                            style: OutlinedButton.styleFrom(
                                foregroundColor:
                                    product.isSold ? _teal : _coral,
                                side: BorderSide(
                                    color: product.isSold ? _teal : _coral),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                minimumSize: const Size(0, 40)),
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(product.isSold
                                    ? 'Reabrir anúncio'
                                    : product.isBuying
                                        ? 'Marcar como concluído'
                                        : 'Marcar como vendido')),
                          ),
                        ),
                      ],
                    ]))
          ])));
}

class ProductDetailSheet extends StatelessWidget {
  const ProductDetailSheet(
      {required this.product,
      this.fullScreen = false,
      this.onOwnerLogin,
      super.key});
  final Product product;
  final bool fullScreen;

  /// Leva o dono do anúncio à entrada; nulo para quem já está conectado.
  final VoidCallback? onOwnerLogin;

  Future<void> _contact(BuildContext context) async {
    if (!context.mounted) return;
    GuestIdentity? guest;
    if (FirebaseAuth.instance.currentUser == null) {
      guest = await showAdaptiveModal<GuestIdentity>(
        context: context,
        backgroundColor: _paper,
        maxWidth: 460,
        builder: (_) => const GuestContactSheet(),
      );
      if (guest == null || !context.mounted) return;
    }
    var rawPhone = product.ownerPhone;
    if (rawPhone.isEmpty && product.ownerId.isNotEmpty) {
      try {
        final phoneSnapshot = await FirebaseDatabase.instance
            .ref('users/${product.ownerId}/phone')
            .get();
        rawPhone = phoneSnapshot.value?.toString() ?? '';
      } catch (_) {}
    }
    if (!context.mounted) return;
    var phone = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (phone.length == 10 || phone.length == 11) phone = '55$phone';
    if (phone.isEmpty) {
      _showBaseMessage(context, 'Este anúncio não tem telefone de contato.');
      return;
    }
    final message =
        Uri.encodeComponent(contactMessage(product.title, guest: guest));
    final uri = Uri.parse('https://wa.me/$phone?text=$message');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        context.mounted) {
      _showBaseMessage(context, 'Não foi possível abrir o WhatsApp.');
    }
  }

  Future<void> _share(BuildContext context) async {
    final query = Map<String, String>.from(Uri.base.queryParameters)
      ..['produto'] = product.id;
    final link = Uri.base.replace(queryParameters: query).toString();
    try {
      await Clipboard.setData(ClipboardData(text: link));
      if (context.mounted) _showBaseMessage(context, 'Link do anúncio copiado.');
    } catch (_) {
      if (context.mounted) {
        _showBaseMessage(context, 'Não foi possível copiar o link.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => fullScreen
      ? _desktopContent(context)
      : LayoutBuilder(
          builder: (context, constraints) => ClipRRect(
            clipper: SheetClipper(constraints.maxHeight),
            child: Material(color: _paper, child: _content(context)),
          ),
        );

  Widget _desktopContent(BuildContext context) => SafeArea(
        child: Row(children: [
          Expanded(
            flex: 3,
            child: ColoredBox(
              color: _ink,
              child: SizedBox.expand(
                child: product.videoUrl.isNotEmpty
                    ? ListingVideoPlayer(
                        key: ValueKey(product.videoUrl),
                        url: product.videoUrl,
                        fill: true)
                    : ProductImageFrame(
                        product: product,
                        adaptHeight: true,
                        fillAvailable: true,
                      ),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Column(children: [
              Align(
                alignment: Alignment.centerRight,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    tooltip: 'Compartilhar anúncio',
                    onPressed: () => _share(context),
                    icon: const Icon(Icons.share_outlined),
                  ),
                  IconButton(
                    tooltip: 'Fechar anúncio',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ]),
              ),
              Expanded(child: SingleChildScrollView(child: _details(context))),
              Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox(
                  width: double.infinity,
                  child: _contactButton(context),
                ),
              ),
            ]),
          ),
        ]),
      );

  Widget _contactButton(BuildContext context) => FilledButton.icon(
        onPressed: product.isSold ||
                (product.ownerId.isEmpty && product.ownerPhone.isEmpty)
            ? null
            : () => _contact(context),
        icon: Icon(product.isSold
            ? Icons.check_circle_outline
            : Icons.chat_bubble_outline),
        label: Text(product.isSold
            ? product.isBuying
                ? 'Procura encerrada'
                : 'Anúncio vendido'
            : 'Conversar com anunciante'),
        style: FilledButton.styleFrom(
            backgroundColor: _coral,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(54)),
      );

  Widget _details(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              _detailTag(product.category, _teal),
              _detailTag(product.isBuying ? 'COMPRANDO' : 'VENDENDO',
                  product.isBuying ? _teal : _blueAccent),
            ]),
            const SizedBox(height: 10),
            Text(product.title,
                style: const TextStyle(
                    color: _ink, fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 5),
            Text(_productPriceLabel(product, showCents: true),
                style: const TextStyle(
                    color: _coral, fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            if (product.city.isNotEmpty)
              Row(children: [
                const Icon(Icons.location_on_outlined, color: _muted),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(product.city,
                        style: const TextStyle(color: _muted, fontSize: 15)))
              ]),
            if (product.ownerName.isNotEmpty) ...[
              const SizedBox(height: 14),
              Row(children: [
                const Icon(Icons.person_outline, color: _teal),
                const SizedBox(width: 6),
                Expanded(
                    child: Text('Anunciado por ${product.ownerName}',
                        style: const TextStyle(color: _muted)))
              ]),
            ],
            if (product.description.trim().isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text('Descrição',
                  style: TextStyle(
                      color: _ink, fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              WhatsAppText(product.description,
                  onLink: (uri) => _openLink(context, uri),
                  style:
                      const TextStyle(color: _ink, fontSize: 15, height: 1.4)),
            ],
            const SizedBox(height: 22),
            ProductStatsChart(
                // Inclui esta visualização, que só é gravada ao fechar.
                views: product.viewsCount + 1,
                likes: product.favoriteClicks),
            if (onOwnerLogin case final onTap?) ...[
              const SizedBox(height: 20),
              OwnerLoginButton(onTap: onTap),
            ],
          ],
        ),
      );

  Widget _detailTag(String label, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
          color: const Color(0xFFEAE3CE),
          borderRadius: BorderRadius.circular(20)),
      child: Text(label,
          style: TextStyle(color: color, fontWeight: FontWeight.w700)));

  Widget _content(BuildContext context) => SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(alignment: Alignment.topCenter, children: [
                    if (product.videoUrl.isNotEmpty)
                      ListingVideoPlayer(
                          key: ValueKey(product.videoUrl),
                          url: product.videoUrl,
                          aspectRatio: product.videoAspectRatio)
                    else
                      ProductImageFrame(product: product, adaptHeight: true),
                    Container(
                        margin: const EdgeInsets.only(top: 10),
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(4),
                            boxShadow: const [
                              BoxShadow(color: Colors.black45, blurRadius: 4)
                            ])),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton.filled(
                          tooltip: 'Compartilhar anúncio',
                          onPressed: () => _share(context),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withOpacity(.94),
                            foregroundColor: _ink,
                          ),
                          icon: const Icon(Icons.share_outlined),
                        ),
                        IconButton.filled(
                          tooltip: 'Fechar anúncio',
                          onPressed: () => Navigator.of(context).pop(),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withOpacity(.94),
                            foregroundColor: _ink,
                          ),
                          icon: const Icon(Icons.close),
                        ),
                      ]),
                    ),
                  ]),
                  _details(context),
                ],
              ),
            ),
          ),
          // Fora da rolagem: continua visível mesmo com fotos muito altas.
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: FilledButton.icon(
              onPressed: product.isSold ||
                      (product.ownerId.isEmpty && product.ownerPhone.isEmpty)
                  ? null
                  : () => _contact(context),
              icon: Icon(product.isSold
                  ? Icons.check_circle_outline
                  : Icons.chat_bubble_outline),
              label: Text(product.isSold
                  ? product.isBuying
                      ? 'Procura encerrada'
                      : 'Anúncio vendido'
                  : 'Conversar com anunciante'),
              style: FilledButton.styleFrom(
                  backgroundColor: _coral,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(54)),
            ),
          ),
        ]),
      );
}

/// Arredonda o topo do modal, exceto quando ele ocupa toda a altura disponível.
class SheetClipper extends CustomClipper<RRect> {
  const SheetClipper(this.maxHeight);
  final double maxHeight;

  @override
  RRect getClip(Size size) {
    final radius =
        size.height >= maxHeight - .5 ? Radius.zero : const Radius.circular(28);
    return RRect.fromRectAndCorners(Offset.zero & size,
        topLeft: radius, topRight: radius);
  }

  @override
  bool shouldReclip(SheetClipper oldClipper) =>
      oldClipper.maxHeight != maxHeight;
}

class ProductImageFrame extends StatefulWidget {
  const ProductImageFrame(
      {required this.product,
      this.adaptHeight = false,
      this.fillAvailable = false,
      super.key});
  final Product product;
  final bool fillAvailable;

  /// Com várias fotos, ajusta a altura à foto exibida.
  final bool adaptHeight;
  @override
  State<ProductImageFrame> createState() => _ProductImageFrameState();
}

class _ProductImageFrameState extends State<ProductImageFrame> {
  double _ratio = 1.25;
  ProductPhoto? _coverPhoto;

  // Reaproveita a capa entre rebuilds para não decodificá-la de novo.
  ProductPhoto get _cover {
    final current = _coverPhoto;
    if (current != null &&
        current.data == widget.product.imageBase64 &&
        current.ratio == _ratio) {
      return current;
    }
    return _coverPhoto = ProductPhoto(widget.product.imageBase64, _ratio);
  }

  @override
  void initState() {
    super.initState();
    _ratio = widget.product.imageAspectRatio > 0
        ? widget.product.imageAspectRatio
        : 1.25;
    if (widget.product.imageAspectRatio <= 0) _readImageRatio();
  }

  @override
  void didUpdateWidget(covariant ProductImageFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.product.imageBase64 != widget.product.imageBase64 ||
        oldWidget.product.imageAspectRatio != widget.product.imageAspectRatio) {
      _ratio = widget.product.imageAspectRatio > 0
          ? widget.product.imageAspectRatio
          : 1.25;
      if (widget.product.imageAspectRatio <= 0) _readImageRatio();
    }
  }

  Future<void> _readImageRatio() async {
    if (widget.product.imageBase64.isEmpty) return;
    try {
      final codec = await ui
          .instantiateImageCodec(base64Decode(widget.product.imageBase64));
      final frame = await codec.getNextFrame();
      final ratio = frame.image.width / frame.image.height;
      frame.image.dispose();
      codec.dispose();
      if (mounted) setState(() => _ratio = ratio.clamp(.4, 3.0).toDouble());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    if (product.videoUrl.isNotEmpty && !widget.fillAvailable) {
      return AutoplayVideo(
          url: product.videoUrl, aspectRatio: product.videoAspectRatio);
    }
    if (product.imageCount > 1) {
      return PhotoCarousel(
        key: ValueKey(
            '${product.id}:${product.imagesRevision}:${product.imageCount}'),
        cover: _cover,
        count: product.imageCount,
        adaptHeight: widget.adaptHeight,
        fillAvailable: widget.fillAvailable,
        // No celular basta deslizar.
        showArrows: widget.adaptHeight && isWideLayout(context),
        loadExtras: () => loadExtraPhotos(product.id, product.imagesRevision),
        fallback: ProductImage(product: product)._placeholder(),
      );
    }
    if (widget.fillAvailable) {
      return Base64Image(
        data: product.imageBase64,
        fit: BoxFit.contain,
        fallback: ProductImage(product: product)._placeholder(),
      );
    }
    return LayoutBuilder(builder: (context, constraints) {
      final ratio = _ratio.clamp(.4, 3.0).toDouble();
      final width = constraints.maxWidth;
      final height = width / ratio;
      return Center(
          child: SizedBox(
              width: width,
              height: height,
              child: ProductImage(product: product)));
    });
  }
}

class ProductImage extends StatelessWidget {
  const ProductImage({required this.product, super.key});
  final Product product;
  @override
  Widget build(BuildContext context) =>
      Base64Image(data: product.imageBase64, fallback: _placeholder());

  Widget _placeholder() {
    final (icon, colors) = switch (product.category) {
      'Casa' => (Icons.chair_alt, const [Color(0xFFDCE7F0), Color(0xFF779BB9)]),
      'Eletrônicos' => (
          Icons.headphones,
          const [Color(0xFFE1EAF1), Color(0xFF8AA8C0)]
        ),
      'Livros' => (
          Icons.menu_book,
          const [Color(0xFFE5EDF4), Color(0xFF8AA7C0)]
        ),
      _ => (
          Icons.volunteer_activism,
          const [Color(0xFFF0D9D4), Color(0xFFC9837C)]
        ),
    };
    return Container(
        decoration: BoxDecoration(
            gradient: LinearGradient(
                colors: colors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight)),
        child: Center(
            child: Icon(icon, size: 58, color: Colors.white.withOpacity(.9))));
  }
}

/// Nome gravado em anúncios antigos, de quando ele não era pedido ao admin.
const _unknownOwnerName = 'Usuário';

/// Nome de quem se cadastrou com o telefone, ou nulo.
Future<String?> _registeredName(String phone) async {
  final name =
      (await FirebaseDatabase.instance.ref('telefones/$phone/name').get())
          .value;
  final text = '${name ?? ''}'.trim();
  return text.isEmpty ? null : text;
}

/// Telefone e nome do anunciante, quando o administrador publica por ele.
/// Se o telefone já tiver cadastro, o nome vem dele e não pode ser mudado.
class AdvertiserFields extends StatefulWidget {
  const AdvertiserFields(
      {required this.phone,
      required this.name,
      this.lookup = _registeredName,
      this.enabled = true,
      super.key});
  final TextEditingController phone, name;
  final Future<String?> Function(String phone) lookup;
  final bool enabled;
  @override
  State<AdvertiserFields> createState() => _AdvertiserFieldsState();
}

class _AdvertiserFieldsState extends State<AdvertiserFields> {
  bool _registered = false;
  late String _digits = onlyDigits(widget.phone.text);

  @override
  void initState() {
    super.initState();
    _findName();
  }

  void _onPhoneChanged(String text) {
    final digits = onlyDigits(text);
    if (digits == _digits) return;
    _digits = digits;
    if (_registered) {
      // O nome era do cadastro do telefone anterior.
      setState(() => _registered = false);
      widget.name.clear();
    }
    _findName();
  }

  Future<void> _findName() async {
    final digits = _digits;
    if (digits.length < 10) return;
    String? name;
    try {
      name = await widget.lookup(digits);
    } catch (_) {
      // Sem resposta, o administrador digita o nome.
    }
    if (!mounted || name == null || digits != _digits) return;
    widget.name.text = name;
    setState(() => _registered = true);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        TextField(
          controller: widget.phone,
          enabled: widget.enabled,
          keyboardType: TextInputType.phone,
          inputFormatters: [BrazilianPhoneInputFormatter()],
          onChanged: _onPhoneChanged,
          decoration: const InputDecoration(
            labelText: 'Telefone do usuário / contato WhatsApp',
            hintText: '(31) 98826-4515',
            prefixIcon: Icon(Icons.phone_outlined),
            helperText:
                'Vincula o anúncio ao perfil e será usado para conversar.',
            helperMaxLines: 2,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: widget.name,
          enabled: widget.enabled && !_registered,
          textCapitalization: TextCapitalization.words,
          inputFormatters: [LengthLimitingTextInputFormatter(60)],
          decoration: InputDecoration(
            labelText: 'Nome do anunciante',
            prefixIcon: const Icon(Icons.person_outline),
            helperText: _registered
                ? 'Nome do cadastro deste telefone.'
                : 'Aparece no anúncio como “Anunciado por”.',
            helperMaxLines: 2,
          ),
        ),
      ]);
}

class AddProductSheet extends StatefulWidget {
  const AddProductSheet(
      {required this.userId,
      required this.userName,
      required this.userPhone,
      this.adminMode = false,
      this.editingProduct,
      super.key});
  final String userId, userName, userPhone;
  final bool adminMode;
  final Product? editingProduct;
  @override
  State<AddProductSheet> createState() => _AddProductSheetState();
}

class _AddProductSheetState extends State<AddProductSheet> {
  final _title = TextEditingController();
  final _price = TextEditingController();
  final _description = TextEditingController();
  final _picker = ImagePicker();
  final _targetPhone = TextEditingController();
  final _targetName = TextEditingController();
  String? _category;
  String? _city;
  final List<ProductPhoto> _photos = [];
  XFile? _videoFile;
  bool _videoMode = false;
  double? _videoUploadProgress;
  // Na edição, as fotos só podem ser alteradas depois de todas carregarem.
  bool _photosReady = true;
  bool _photosFailed = false;
  bool _picking = false;
  bool _priceNegotiable = false;
  bool _isFree = false;
  bool _isBuying = false;
  bool _saving = false;
  bool _accountContactComplete = false;

  @override
  void initState() {
    super.initState();
    if (!widget.adminMode &&
        FirebaseAuth.instance.currentUser?.uid == widget.userId) {
      unawaited(_loadAccountContact());
    }
    final product = widget.editingProduct;
    if (product == null) return;
    _title.text = product.title;
    _description.text = product.description;
    _price.text = product.priceNegotiable || product.isFree
        ? ''
        : _formatBrazilianReal(product.price);
    _category = product.category;
    _isFree = product.isFree;
    _isBuying = product.isBuying;
    _priceNegotiable = product.isBuying ? false : product.priceNegotiable;
    _videoMode = product.videoUrl.isNotEmpty;
    if (product.imageBase64.isNotEmpty) {
      _photos.add(ProductPhoto(product.imageBase64,
          product.imageAspectRatio > 0 ? product.imageAspectRatio : 1.25));
    }
    if (product.imageCount > 1) {
      _photosReady = false;
      _loadExistingPhotos(product);
    }
    final city = product.city.replaceFirst(RegExp(r',\s*MG$'), '').trim();
    _city = city.isEmpty ? null : city;
    if (widget.adminMode) {
      _targetPhone.text = formatPhone(product.ownerPhone);
      if (product.ownerName != _unknownOwnerName) {
        _targetName.text = product.ownerName;
      }
    }
  }

  Future<void> _loadAccountContact() async {
    try {
      final snapshot = await FirebaseDatabase.instance
          .ref('users/${widget.userId}')
          .get()
          .timeout(const Duration(seconds: 10));
      final value = snapshot.value;
      if (!mounted || value is! Map) return;
      final name = '${value['displayName'] ?? ''}'.trim();
      final phone = '${value['phone'] ?? ''}'.trim();
      if (name.isNotEmpty) _targetName.text = name;
      if (phone.isNotEmpty) _targetPhone.text = formatPhone(phone);
      setState(() {
        _accountContactComplete = name.length >= 3 &&
            phone.replaceAll(RegExp(r'\D'), '').length >= 10;
      });
    } catch (_) {
      // Mantém os campos visíveis para completar os dados manualmente.
    }
  }

  Future<void> _loadExistingPhotos(Product product) async {
    try {
      final extras = await loadExtraPhotos(product.id, product.imagesRevision);
      if (!mounted) return;
      setState(() {
        if (!_videoMode) _photos.addAll(extras);
        _photosReady = true;
      });
    } catch (_) {
      if (mounted) setState(() => _photosFailed = true);
    }
  }

  Future<void> _pickImages() async {
    if (_videoMode) return;
    final remaining = maxProductPhotos - _photos.length;
    if (_picking || remaining <= 0) return;
    setState(() => _picking = true);
    try {
      final List<XFile> files;
      if (remaining == 1) {
        // A seleção múltipla exige limite de pelo menos 2.
        final file = await _picker.pickImage(
            source: ImageSource.gallery, imageQuality: 65, maxWidth: 1000);
        files = [if (file != null) file];
      } else {
        files = await _picker.pickMultiImage(
            imageQuality: 65, maxWidth: 1000, limit: remaining);
      }
      final added = <ProductPhoto>[];
      var failed = 0;
      // Nem toda plataforma respeita o limite da seleção.
      for (final file in files.take(remaining)) {
        try {
          added.add(await ProductPhoto.fromBytes(await file.readAsBytes()));
        } catch (_) {
          failed++;
        }
      }
      if (!mounted) return;
      setState(() => _photos.addAll(added));
      if (failed > 0) {
        _showBaseMessage(context, 'Não foi possível abrir $failed foto(s).');
      } else if (files.length > remaining) {
        _showBaseMessage(
            context, 'O limite é de $maxProductPhotos fotos por anúncio.');
      }
    } catch (_) {
      if (mounted) {
        _showBaseMessage(context, 'Não foi possível selecionar as fotos.');
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickVideo() async {
    if (_saving || _picking) return;
    try {
      final file = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 1),
      );
      if (file == null || !mounted) return;
      final size = await file.length();
      if (size > 100 * 1024 * 1024) {
        _showBaseMessage(context, 'O vídeo deve ter até 100 MB.');
        return;
      }
      setState(() {
        _videoMode = true;
        _videoFile = file;
        _photos.clear();
        _photosReady = true;
      });
    } catch (_) {
      if (mounted) {
        _showBaseMessage(context, 'Não foi possível selecionar o vídeo.');
      }
    }
  }

  void _choosePhotoMode() {
    setState(() {
      _videoMode = false;
      _videoFile = null;
      _videoUploadProgress = null;
    });
  }

  Future<void> _save() async {
    final priceText = _price.text.trim();
    final price = _parseBrazilianReal(priceText);
    // Um preço vazio sem marcação explícita continua sendo "A combinar".
    final negotiable = !_isFree && (_priceNegotiable || priceText.isEmpty);
    final enteredPhone = _targetPhone.text.replaceAll(RegExp(r'\D'), '');
    final targetPhone = widget.adminMode
        ? enteredPhone
        : enteredPhone.isNotEmpty
            ? enteredPhone
            : widget.userPhone.replaceAll(RegExp(r'\D'), '');
    final enteredName =
        _targetName.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final isFirebaseAccount =
        FirebaseAuth.instance.currentUser?.uid == widget.userId;
    final targetName = isFirebaseAccount || enteredName.isNotEmpty
        ? enteredName
        : widget.userName.trim();
    if (_title.text.trim().isEmpty || _category == null) {
      _showBaseMessage(context, 'Preencha o nome do anúncio e a categoria.');
      return;
    }
    if (widget.adminMode &&
        (targetPhone.length < 10 || targetName.isEmpty)) {
      _showBaseMessage(context, 'Preencha telefone e nome do anunciante.');
      return;
    }
    if (isFirebaseAccount &&
        (targetPhone.length < 10 || targetName.length < 3)) {
      _showBaseMessage(context,
          'Informe seu nome e telefone para publicar o primeiro anúncio.');
      return;
    }
    if (!_isFree && !negotiable && (price == null || price < 0)) {
      _showBaseMessage(context, 'Preço inválido. Corrija ou deixe em branco.');
      return;
    }
    setState(() => _saving = true);
    try {
      var ownerName = targetName;
      var ownerId = widget.userId;
      if (isFirebaseAccount) {
        await FirebaseDatabase.instance.ref('users/${widget.userId}').update({
          'displayName': targetName,
          'phone': targetPhone,
        });
        _accountContactComplete = true;
      }
      if (widget.adminMode) {
        // Sem cadastro, o anúncio fica no telefone até a pessoa entrar.
        final editing = widget.editingProduct;
        ownerId =
            editing != null && onlyDigits(editing.ownerPhone) == targetPhone
                ? editing.ownerId
                : targetPhone;
        ownerName = targetName;
        final registered = (await FirebaseDatabase.instance
                .ref('telefones/$targetPhone')
                .get())
            .value;
        if (registered is Map) {
          ownerId = '${registered['number'] ?? targetPhone}';
          ownerName = '${registered['name'] ?? ownerName}';
        }
      }
      final database = FirebaseDatabase.instance.ref();
      final id =
          widget.editingProduct?.id ?? database.child('products').push().key!;
      final oldVideoPath = widget.editingProduct?.videoStoragePath ?? '';
      var videoUrl = widget.editingProduct?.videoUrl ?? '';
      var videoPath = oldVideoPath;
      var videoRatio = widget.editingProduct?.videoAspectRatio ?? 0.0;
      if (_videoMode) {
        if (_videoFile != null) {
          final storage = await _videosStorage();
          final extension = _videoFile!.name.contains('.')
              ? _videoFile!.name.split('.').last.toLowerCase()
              : 'mp4';
          videoPath = 'productVideos/$id/video.$extension';
          final upload = storage.ref(videoPath).putData(
                await _videoFile!.readAsBytes(),
                SettableMetadata(
                  contentType:
                      extension == 'mov' ? 'video/quicktime' : 'video/mp4',
                ),
              );
          upload.snapshotEvents.listen((event) {
            if (mounted && event.totalBytes > 0) {
              setState(() => _videoUploadProgress =
                  event.bytesTransferred / event.totalBytes);
            }
          });
          final snapshot = await upload;
          videoUrl = await snapshot.ref.getDownloadURL();
          videoRatio = await readVideoRatio(videoUrl);
        }
      } else {
        videoUrl = '';
        videoPath = '';
        videoRatio = 0;
      }
      final productData = {
        'title': _title.text.trim(),
        'description': _description.text.trim(),
        'category': _category,
        'price': _isFree || negotiable ? 0 : (price ?? 0),
        'priceNegotiable': negotiable,
        'isFree': _isFree,
        'listingType': _isBuying ? 'buy' : 'sell',
        // Cidades antigas, fora da lista de MG, são mantidas como estavam.
        'city': municipiosMg.contains(_city) ? '$_city, MG' : (_city ?? ''),
        'ownerId': ownerId,
        'ownerName': ownerName,
        'ownerPhone': targetPhone,
        'videoUrl': videoUrl,
        'videoStoragePath': videoPath,
        'videoAspectRatio': videoRatio,
        // Se as fotos atuais não carregaram, mantém as que estão no banco.
        if (_photosReady) ...{
          'imageBase64':
              _videoMode || _photos.isEmpty ? '' : _photos.first.data,
          'imageAspectRatio':
              _videoMode || _photos.isEmpty ? 1.25 : _photos.first.ratio,
          'imageCount': _videoMode ? 0 : _photos.length,
          'imagesRevision': DateTime.now().millisecondsSinceEpoch,
        },
      };
      // Anúncio e fotos são gravados juntos: ou tudo é salvo, ou nada.
      final extraPhotos = {
        if (_photosReady && !_videoMode)
          'productImages/$id': _photos.length > 1
              ? [for (final photo in _photos.skip(1)) photo.toMap()]
              : null,
        if (_photosReady && _videoMode) 'productImages/$id': null,
      };
      if (widget.editingProduct != null) {
        await database.update({
          for (final entry in productData.entries)
            'products/$id/${entry.key}': entry.value,
          ...extraPhotos,
        });
        // Mantém a notificação sincronizada se dados ou tipo mudarem na edição.
        try {
          final notice = database.child('notifications/$id');
          if ((await notice.get()).exists) {
            await notice.update({
              'ownerId': ownerId,
              'ownerName': ownerName,
              'productTitle': productData['title'],
              'isFree': _isFree,
              'listingType': _isBuying ? 'buy' : 'sell',
            });
          }
        } catch (_) {}
      } else {
        await database.update({
          'products/$id': {
            ...productData,
            'favoriteClicks': 0,
            'viewsCount': 0,
            'createdAt': ServerValue.timestamp,
          },
          ...extraPhotos,
        });
        await _notifyNewProduct(
            productId: id,
            ownerId: ownerId,
            ownerName: ownerName,
            title: '${productData['title']}',
            isFree: _isFree,
            isBuying: _isBuying);
      }
      if (oldVideoPath.isNotEmpty && oldVideoPath != videoPath) {
        try {
          final storage = await _videosStorage();
          await storage.ref(oldVideoPath).delete();
        } catch (_) {}
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        _showBaseMessage(
            context, 'Não foi possível publicar. Tente novamente.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    _description.dispose();
    _targetPhone.dispose();
    _targetName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
      padding: EdgeInsets.fromLTRB(
          22, 12, 22, MediaQuery.viewInsetsOf(context).bottom + 22),
      child: SingleChildScrollView(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
            Center(
                child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(3)))),
            const SizedBox(height: 20),
            Text(
                widget.editingProduct != null
                    ? 'Editar anúncio'
                    : widget.adminMode
                        ? 'Anúncio para outro usuário'
                        : 'Novo anúncio',
                style: TextStyle(
                    color: _ink, fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 18),
            if (widget.adminMode) ...[
              AdvertiserFields(
                  phone: _targetPhone, name: _targetName, enabled: !_saving),
              const SizedBox(height: 12),
            ] else if (FirebaseAuth.instance.currentUser?.uid ==
                widget.userId &&
                !_accountContactComplete) ...[
              TextField(
                controller: _targetName,
                enabled: !_saving,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                    labelText: 'Seu nome',
                    prefixIcon: Icon(Icons.person_outline)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _targetPhone,
                enabled: !_saving,
                keyboardType: TextInputType.phone,
                inputFormatters: [BrazilianPhoneInputFormatter()],
                decoration: const InputDecoration(
                    labelText: 'Telefone / WhatsApp',
                    prefixIcon: Icon(Icons.phone_outlined),
                    helperText:
                        'Usaremos estes dados nos seus próximos anúncios.'),
              ),
              const SizedBox(height: 12),
            ],
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                    value: false,
                    icon: Icon(Icons.sell_outlined),
                    label: Text('Vendendo')),
                ButtonSegment(
                    value: true,
                    icon: Icon(Icons.shopping_cart_outlined),
                    label: Text('Comprando')),
              ],
              selected: {_isBuying},
              onSelectionChanged: _saving
                  ? null
                  : (selection) => setState(() {
                        _isBuying = selection.first;
                        if (_isBuying) {
                          _isFree = false;
                          _priceNegotiable = false;
                        }
                      }),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              ChoiceChip(
                label: const Text('Carrossel de imagens'),
                selected: !_videoMode,
                onSelected: _saving ? null : (_) => _choosePhotoMode(),
              ),
              ChoiceChip(
                label: const Text('1 vídeo'),
                selected: _videoMode,
                onSelected: _saving ? null : (_) => _pickVideo(),
              ),
            ]),
            const SizedBox(height: 10),
            if (_videoMode)
              if (_videoFile != null)
                Card(
                  color: Colors.white,
                  child: ListTile(
                    leading:
                        const Icon(Icons.video_file_outlined, color: _teal),
                    title: Text(_videoFile!.name,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(_videoUploadProgress == null
                        ? 'Um vídeo selecionado'
                        : 'Enviando vídeo: ${(_videoUploadProgress! * 100).round()}%'),
                    trailing: IconButton(
                      tooltip: 'Escolher outro vídeo',
                      onPressed: _saving ? null : _pickVideo,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ),
                )
              else if (widget.editingProduct?.videoUrl.isNotEmpty == true)
                Column(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: ListingVideoPlayer(
                      key: ValueKey(widget.editingProduct!.videoUrl),
                      url: widget.editingProduct!.videoUrl,
                      aspectRatio: widget.editingProduct!.videoAspectRatio,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _saving ? null : _pickVideo,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Trocar vídeo'),
                  ),
                ])
              else
                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickVideo,
                  icon: const Icon(Icons.video_library_outlined),
                  label: const Text('Selecionar um vídeo'),
                )
            else if (_photosReady)
              PhotoPickerGrid(
                photos: _photos,
                busy: _picking || _saving,
                onAdd: _pickImages,
                onRemove: (photo) => setState(() => _photos.remove(photo)),
                onMove: (photo, index) => setState(() => _photos
                  ..remove(photo)
                  ..insert(index, photo)),
              )
            else if (_photosFailed)
              const Text(
                  'Não foi possível carregar as fotos. Elas serão mantidas se você salvar.',
                  style: TextStyle(color: _muted))
            else
              const SkeletonBox(height: 130, radius: 18),
            const SizedBox(height: 12),
            TextField(
                controller: _title,
                decoration: const InputDecoration(
                    labelText: 'O que você está anunciando?')),
            const SizedBox(height: 12),
            TextField(
                controller: _description,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                minLines: 4,
                maxLines: 10,
                decoration: const InputDecoration(
                    labelText: 'Descrição',
                    alignLabelWithHint: true,
                    hintText: 'Cole aqui a mesma mensagem do WhatsApp',
                    helperText: 'Use *negrito*, _itálico_ e ~riscado~',
                    helperMaxLines: 2)),
            const SizedBox(height: 12),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _priceNegotiable,
              title: const Text('Preço a combinar'),
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: _saving
                  ? null
                  : (value) => setState(() {
                        _priceNegotiable = value ?? false;
                        if (_priceNegotiable) {
                          _isFree = false;
                          _price.clear();
                        }
                      }),
            ),
            if (!_isBuying)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _isFree,
                title: const Text('Produto grátis'),
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: _saving
                    ? null
                    : (value) => setState(() {
                          _isFree = value ?? false;
                          if (_isFree) {
                            _priceNegotiable = false;
                            _price.clear();
                          }
                        }),
              ),
            if (!_priceNegotiable && !_isFree)
              TextField(
                  controller: _price,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [BrazilianRealInputFormatter()],
                  decoration: InputDecoration(
                      labelText: _isBuying
                          ? 'Quanto você pretende pagar? (opcional)'
                          : 'Preço (opcional)',
                      prefixText: 'R\$ ',
                      helperText:
                          'Digite reais e centavos (2690 = R\$ 26,90)')),
            const SizedBox(height: 12),
            StreamBuilder<DatabaseEvent>(
                stream: FirebaseDatabase.instance.ref('categories').onValue,
                builder: (context, snapshot) {
                  if (_isLoading(snapshot)) {
                    return const SkeletonBox(height: 56, radius: 18);
                  }
                  final categories = snapshot.hasData
                      ? snapshot.data!.snapshot.children
                          .map((child) => '${child.child('name').value ?? ''}')
                          .where((name) => name.trim().isNotEmpty)
                          .toList()
                      : <String>[];
                  if (categories.isEmpty)
                    return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                            'O administrador ainda não cadastrou categorias.',
                            style: TextStyle(color: _muted)));
                  final selected =
                      categories.contains(_category) ? _category : null;
                  return DropdownButtonFormField<String>(
                      value: selected,
                      decoration: const InputDecoration(labelText: 'Categoria'),
                      items: categories
                          .map(
                              (v) => DropdownMenuItem(value: v, child: Text(v)))
                          .toList(),
                      onChanged: (v) => setState(() => _category = v));
                }),
            const SizedBox(height: 12),
            CityField(
                value: _city,
                enabled: !_saving,
                onChanged: (city) => setState(() => _city = city)),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: _saving || _picking ? null : _save,
                style: FilledButton.styleFrom(
                    backgroundColor: _coral,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(52)),
                child: _saving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(widget.editingProduct != null
                        ? 'Salvar alterações'
                        : widget.adminMode
                            ? 'Publicar para usuário'
                            : 'Publicar anúncio')),
          ])));
}
