import 'package:catcola/draw_surf/punctuality_page.dart';
import 'package:catcola/draw_surf/station_board_page.dart';
import 'package:catcola/draw_surf/station_train_query_page.dart';
import 'package:catcola/draw_surf/train_query_page.dart';
import 'package:catcola/theme/image_theme.dart';
import 'package:material_ui/material_ui.dart';

/// 首页四宫格查询入口，两列、1:1 长宽比。
class QueryGrid extends StatelessWidget {
  const QueryGrid({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: _QueryCard(
                        title: '车站车次查询',
                        color: const Color.fromRGBO(255, 235, 156, 0.4),
                        imageAsset: 'assets/icon2.png',
                        onTap: () => _push(context, const StationTrainQueryPage()),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: _QueryCard(
                        title: '车站大屏',
                        color: const Color.fromRGBO(206, 170, 235, 0.4),
                        imageAsset: 'assets/icon3.png',
                        onTap: () => _push(context, const StationBoardPage()),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: _QueryCard(
                        title: '车次查询',
                        color: const Color.fromRGBO(230, 80, 170, 0.4),
                        imageAsset: 'assets/icon5.png',
                        onTap: () => _push(context, const TrainQueryPage()),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: _QueryCard(
                        title: '正晚点查询',
                        color: const Color.fromRGBO(80, 140, 230, 0.4),
                        imageAsset: 'assets/icon4.png',
                        onTap: () => _push(context, const PunctualityPage()),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }
}

class _QueryCard extends StatelessWidget {
  const _QueryCard({
    required this.title,
    required this.color,
    required this.imageAsset,
    required this.onTap,
  });

  final String title;
  final Color color;
  final String imageAsset;
  final void Function() onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: color,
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
              padding: const EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.topLeft,
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF374151),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
