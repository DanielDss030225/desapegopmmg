import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

const _blueAccent = Color(0xFF2D6FA8);
const _ink = Color(0xFF151412);
const _muted = Color(0xFF6B6556);

/// Quantas notificações são buscadas, das mais recentes.
const notificationsLimit = 30;

/// Aviso de que alguém publicou um anúncio. O id é o mesmo do anúncio.
class AppNotification {
  const AppNotification(
      {required this.id,
      required this.ownerId,
      required this.ownerName,
      required this.productTitle,
      this.isFree = false,
      this.isBuying = false,
      this.createdAt = 0});

  factory AppNotification.fromMap(String id, Map<Object?, Object?> data) =>
      AppNotification(
          id: id,
          ownerId: '${data['ownerId'] ?? ''}',
          ownerName: '${data['ownerName'] ?? 'Usuário'}',
          productTitle: '${data['productTitle'] ?? 'novo anúncio'}',
          isFree: data['isFree'] == true,
          isBuying: data['listingType'] == 'buy',
          createdAt: (data['createdAt'] as num? ?? 0).toInt());

  final String id, ownerId, ownerName, productTitle;
  final bool isFree, isBuying;
  final int createdAt;
}

/// Mantém as notificações em tempo real e sabe quais ainda não foram vistas.
class NotificationCenter extends ChangeNotifier {
  NotificationCenter(
      {required this.userId,
      required Stream<List<AppNotification>> notifications,
      required Stream<int> seenAt,
      required this.saveSeenAt,
      this.onNew}) {
    _subscriptions = [
      notifications.listen(_onNotifications, onError: (Object _) {
        _failed = true;
        notifyListeners();
      }),
      seenAt.listen((value) {
        _seenAt = math.max(value, _seenAt ?? 0);
        notifyListeners();
      }, onError: (Object _) {}),
    ];
  }

  final String userId;
  final Future<void> Function(int createdAt) saveSeenAt;

  /// Chamado quando outra pessoa anuncia com o app aberto.
  final void Function(AppNotification notification)? onNew;

  late final List<StreamSubscription<Object?>> _subscriptions;
  List<AppNotification>? _items;
  int? _seenAt;
  bool _failed = false;

  bool get loading => _items == null && !_failed;
  bool get failed => _items == null && _failed;
  List<AppNotification> get items => _items ?? const [];
  int get seenAt => _seenAt ?? 0;

  /// Os anúncios da própria pessoa não contam como novidade.
  int get unread => _seenAt == null
      ? 0
      : items.where((n) => n.ownerId != userId && n.createdAt > seenAt).length;

  int get _newest => items.fold(0, (max, n) => math.max(max, n.createdAt));

  void _onNotifications(List<AppNotification> next) {
    final previous = _items;
    final newest = _newest;
    _items = [...next]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    notifyListeners();
    // A primeira resposta traz só o que já existia. Depois, registros antigos
    // podem voltar à lista quando um mais novo é excluído.
    if (previous == null) return;
    final known = {for (final n in previous) n.id};
    for (final n in items) {
      if (n.ownerId != userId &&
          !known.contains(n.id) &&
          n.createdAt > newest) {
        onNew?.call(n);
        break;
      }
    }
  }

  void markAllSeen() {
    final newest = _newest;
    if (_seenAt == null || newest <= seenAt) return;
    _seenAt = newest;
    notifyListeners();
    unawaited(saveSeenAt(newest).catchError((Object _) {}));
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }
}

String timeAgo(int createdAt, DateTime now) {
  final date = DateTime.fromMillisecondsSinceEpoch(createdAt);
  final elapsed = now.difference(date);
  if (elapsed.inMinutes < 1) return 'agora';
  if (elapsed.inHours < 1) return 'há ${elapsed.inMinutes} min';
  if (elapsed.inDays < 1) return 'há ${elapsed.inHours} h';
  if (elapsed.inDays == 1) return 'há 1 dia';
  if (elapsed.inDays < 7) return 'há ${elapsed.inDays} dias';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year}';
}

/// "Lucas Ferreira está vendendo/comprando: Bicicleta".
class NotificationText extends StatelessWidget {
  const NotificationText(
      {required this.notification, this.own = false, this.maxLines, super.key});
  final AppNotification notification;
  final bool own;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    const bold = TextStyle(fontWeight: FontWeight.w800);
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: own ? 'Você' : notification.ownerName, style: bold),
        TextSpan(
            text: notification.isBuying
                ? ' está comprando: '
                : notification.isFree
                    ? ' está doando: '
                    : ' está vendendo: '),
        TextSpan(text: notification.productTitle, style: bold),
      ]),
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: const TextStyle(color: _ink, fontSize: 15, height: 1.3),
    );
  }
}

typedef NotificationAvatarBuilder = Widget Function(
    AppNotification notification);

/// Sino com a quantidade de notificações não vistas.
class NotificationBell extends StatelessWidget {
  const NotificationBell(
      {required this.center, required this.onTap, super.key});
  final NotificationCenter center;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: center,
        builder: (context, _) {
          final unread = center.unread;
          return IconButton(
            tooltip: unread == 0
                ? 'Notificações'
                : 'Notificações ($unread não vistas)',
            onPressed: onTap,
            color: const Color(0xFF222019),
            iconSize: 28,
            icon: Badge(
              isLabelVisible: unread > 0,
              backgroundColor: const Color(0xFFEAC400),
              textColor: _ink,
              label: Text(unread > 9 ? '9+' : '$unread',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              child: Icon(unread > 0
                  ? Icons.notifications
                  : Icons.notifications_outlined),
            ),
          );
        },
      );
}

/// Lista das notificações. Enquanto está aberta, tudo conta como visto.
class NotificationList extends StatefulWidget {
  const NotificationList(
      {required this.center,
      required this.avatarBuilder,
      required this.onOpen,
      required this.loading,
      super.key});
  final NotificationCenter center;
  final NotificationAvatarBuilder avatarBuilder;
  final ValueChanged<AppNotification> onOpen;
  final Widget loading;

  @override
  State<NotificationList> createState() => _NotificationListState();
}

class _NotificationListState extends State<NotificationList> {
  // Guardado ao abrir, para destacar o que era novidade nesta visita.
  late final _seenBefore = widget.center.seenAt;

  @override
  void initState() {
    super.initState();
    _seenBefore;
    widget.center.addListener(_markSeen);
    _markSeen();
  }

  void _markSeen() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.center.markAllSeen();
      });

  @override
  void dispose() {
    widget.center.removeListener(_markSeen);
    super.dispose();
  }

  Widget _message(IconData icon, String text) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 42, color: _blueAccent),
          const SizedBox(height: 10),
          Text(text, style: const TextStyle(color: _muted)),
        ]),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.center,
        builder: (context, _) {
          final center = widget.center;
          if (center.loading) return widget.loading;
          if (center.failed) {
            return _message(Icons.cloud_off_outlined,
                'Não foi possível carregar as notificações.');
          }
          if (center.items.isEmpty) {
            return _message(
                Icons.notifications_none, 'Ainda não há notificações.');
          }
          final now = DateTime.now();
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: center.items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final n = center.items[i];
              final own = n.ownerId == center.userId;
              final isNew = !own && n.createdAt > _seenBefore;
              return Material(
                key: ValueKey(n.id),
                color: isNew ? const Color(0xFFEBE4D1) : const Color(0xFFF3F0E9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: Color(0xFFE5DECE)),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  leading: IgnorePointer(child: widget.avatarBuilder(n)),
                  title: NotificationText(notification: n, own: own),
                  subtitle: Text(timeAgo(n.createdAt, now),
                      style: const TextStyle(color: _muted, fontSize: 12)),
                  trailing: isNew
                      ? const Icon(Icons.circle,
                          size: 10, color: Color(0xFF2D6FA8))
                      : const Icon(Icons.chevron_right, color: _muted),
                  onTap: () => widget.onOpen(n),
                ),
              );
            },
          );
        },
      );
}

/// Aviso que desce do topo e some sozinho.
class NotificationBanner extends StatefulWidget {
  const NotificationBanner(
      {required this.notification,
      required this.avatar,
      required this.onTap,
      required this.onDismissed,
      this.duration = const Duration(seconds: 6),
      super.key});
  final AppNotification notification;
  final Widget avatar;
  final VoidCallback onTap, onDismissed;
  final Duration duration;

  @override
  State<NotificationBanner> createState() => _NotificationBannerState();
}

class _NotificationBannerState extends State<NotificationBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 300))
      ..forward();
    _timer = Timer(widget.duration, _close);
  }

  Future<void> _close() async {
    _timer.cancel();
    await _animation.reverse();
    if (mounted) widget.onDismissed();
  }

  @override
  void dispose() {
    _timer.cancel();
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, -1.3), end: Offset.zero)
                .animate(CurvedAnimation(
                    parent: _animation, curve: Curves.easeOutCubic)),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 460),
              margin: const EdgeInsets.all(12),
              child: Material(
                color: Colors.white,
                elevation: 8,
                shadowColor: Colors.black45,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    widget.onDismissed();
                    widget.onTap();
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                    child: Row(children: [
                      IgnorePointer(child: widget.avatar),
                      const SizedBox(width: 12),
                      Expanded(
                          child: NotificationText(
                              notification: widget.notification, maxLines: 3)),
                      // Sem tooltip: o aviso fica fora do Overlay das telas.
                      IconButton(
                          onPressed: _close,
                          icon:
                              const Icon(Icons.close, size: 20, color: _muted)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
