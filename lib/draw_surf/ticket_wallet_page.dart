import 'package:catcola/data/ticket.dart';
import 'package:catcola/data/ticket_store.dart';
import 'package:catcola/draw_surf/back_round.dart';
import 'package:catcola/draw_surf/login_page.dart';
import 'package:catcola/draw_surf/ticket_card.dart';
import 'package:catcola/theme/image_theme.dart';
import 'package:material_ui/material_ui.dart';

/// 票夹页面：按发车时间先后显示全部已购车票。
class TicketWalletPage extends StatelessWidget {
  const TicketWalletPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: <Widget>[
          Positioned.fill(child: Background()),
          SafeArea(
            child: Column(
              children: <Widget>[
                _buildHeader(context),
                Expanded(
                  child: AnimatedBuilder(
                    animation: TicketStore.instance,
                    builder: (BuildContext context, Widget? child) {
                      return _buildBody(context);
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final TicketStore store = TicketStore.instance;

    if (store.syncing) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text(
              '正在同步票夹…',
              style: TextStyle(color: Color(0xFF6B7280)),
            ),
          ],
        ),
      );
    }

    if (store.syncError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.cloud_off, size: 40, color: Color(0xFF9CA3AF)),
              const SizedBox(height: 12),
              Text(
                store.sessionExpired ? '登录已过期，请重新登录' : store.syncError!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF6B7280)),
              ),
              const SizedBox(height: 16),
              if (store.sessionExpired)
                ElevatedButton(
                  onPressed: () async {
                    store.logout();
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const LoginPage(),
                      ),
                    );
                  },
                  child: const Text('重新登录'),
                )
              else
                OutlinedButton(
                  onPressed: store.syncTickets,
                  child: const Text('重试'),
                ),
            ],
          ),
        ),
      );
    }

    final List<Ticket> tickets = store.sortedTickets;
    if (tickets.isEmpty) {
      return _buildEmpty();
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: tickets.length,
      itemBuilder: (BuildContext context, int index) {
        return TicketCard(ticket: tickets[index]);
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 8, 4),
      child: Row(
        children: <Widget>[
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back),
            color: const Color(0xFF1F2937),
            tooltip: '返回',
          ),
          const Text(
            '票夹',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1F2937),
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: TicketStore.instance.syncTickets,
            icon: const Icon(Icons.refresh, size: 20),
            color: const Color(0xFF6B7280),
            tooltip: '刷新',
          ),
          IconButton(
            onPressed: () {
              TicketStore.instance.logout();
              Navigator.pop(context);
            },
            icon: const Icon(Icons.logout, size: 20),
            color: const Color(0xFF6B7280),
            tooltip: '退出登录',
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color.fromRGBO(255, 160, 160, 0.4),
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
                    image: appImage('assets/Picon2.png'),
                    width: 84,
                    height: 84,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 22, 20, 22),
              child: Text(
                '票夹内暂无车票哦。',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF374151),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
