import 'package:catcola/data/ticket.dart';
import 'package:catcola/data/ticket_store.dart';
import 'package:catcola/draw_surf/login_page.dart';
import 'package:catcola/draw_surf/ticket_card.dart';
import 'package:catcola/draw_surf/ticket_wallet_page.dart';
import 'package:catcola/theme/image_theme.dart';
import 'package:material_ui/material_ui.dart';

/// 首页的“票夹”模块：未登录时引导登录，已登录时显示最近一张车票。
class TicketModule extends StatelessWidget {
  const TicketModule({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: TicketStore.instance,
      builder: (BuildContext context, Widget? child) {
        final TicketStore store = TicketStore.instance;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _buildContent(context, store),
            ),
          ),
        );
      },
    );
  }

  Widget _buildContent(BuildContext context, TicketStore store) {
    if (!store.isLoggedIn) {
      return _TicketStatusCard(
        text: '登录12306账号后可使用票夹功能',
        background: const Color.fromRGBO(255, 160, 160, 0.8),
        imageAsset: 'assets/Picon3.png',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const LoginPage()),
        ),
      );
    }

    if (store.syncing) {
      return _TicketStatusCard(
        text: '正在同步票夹…',
        background: const Color.fromRGBO(255, 160, 160, 0.8),
        imageAsset: 'assets/Picon2.png',
        trailing: const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        onTap: () => _openWallet(context),
      );
    }

    if (store.sessionExpired) {
      return _TicketStatusCard(
        text: '登录已过期，点击重新登录',
        background: const Color.fromRGBO(255, 160, 160, 0.8),
        imageAsset: 'assets/Picon3.png',
        onTap: () async {
          TicketStore.instance.logout();
          await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const LoginPage()),
          );
        },
      );
    }

    if (store.syncError != null) {
      return _TicketStatusCard(
        text: '车票同步失败，点击重试',
        background: const Color.fromRGBO(255, 160, 160, 0.8),
        imageAsset: 'assets/Picon2.png',
        onTap: store.syncTickets,
      );
    }

    final Ticket? ticket = store.nearestTicket;
    if (ticket == null) {
      return _TicketStatusCard(
        text: '票夹内暂无车票哦。',
        background: const Color.fromRGBO(255, 160, 160, 0.8),
        imageAsset: 'assets/Picon2.png',
        onTap: () => _openWallet(context),
      );
    }

    return GestureDetector(
      onTap: () => _openWallet(context),
      child: TicketCard(ticket: ticket, margin: EdgeInsets.zero),
    );
  }

  void _openWallet(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const TicketWalletPage()),
    );
  }
}

/// 状态提示卡片（未登录 / 同步中 / 同步失败 / 票夹为空）。
class _TicketStatusCard extends StatelessWidget {
  const _TicketStatusCard({
    required this.text,
    required this.background,
    required this.imageAsset,
    required this.onTap,
    this.trailing,
  });

  final String text;
  final Color background;
  final String imageAsset;
  final void Function() onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Stack(
          children: <Widget>[
            Positioned(
              right: -6,
              bottom: -6,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.5,
                  child: Image(
                    image: appImage(imageAsset),
                    width: 84,
                    height: 84,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      text,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF374151),
                      ),
                    ),
                  ),
                  trailing ??
                      const Icon(
                        Icons.chevron_right,
                        color: Color(0xFF6B7280),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
