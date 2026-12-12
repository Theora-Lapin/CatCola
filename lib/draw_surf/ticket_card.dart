import 'package:catcola/theme/image_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../data/ticket.dart';
import 'train_style.dart';

/// 单张车票的展示卡片（票夹列表与首页票夹模块共用）。
class TicketCard extends StatelessWidget {
  const TicketCard({super.key, required this.ticket, this.margin});

  final Ticket ticket;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final TrainStyle style = TrainStyle.of(ticket.trainCode);
    final String? typeLabel = trainTypeLabel(ticket.trainCode);
    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: <Widget>[
          if (style.imageAsset != null)
            Positioned(
              right: -6,
              bottom: -6,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.5,
                  child: Image(
                    image: appImage(style.imageAsset!),
                    width: 84,
                    height: 84,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // 车次 + 车型 …… 出发时间 → 到达时间（右上角 +1/+2）
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          Text(
                            ticket.trainCode,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1F2937),
                            ),
                          ),
                          if (typeLabel != null) ...<Widget>[
                            const SizedBox(width: 6),
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0x99FFFFFF),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  typeLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF4B5563),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      ticket.departureTimeLabel,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(
                        Icons.arrow_forward,
                        size: 16,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                    _buildArriveTime(),
                  ],
                ),
                const SizedBox(height: 6),
                // 出发站 → 到达站 …… 历时
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        ticket.fromName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(
                        Icons.arrow_forward,
                        size: 12,
                        color: Color(0xFF9CA3AF),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        ticket.toName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '历时 ${ticket.durationLabel}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // 乘车日期 / 票种 / 坐席
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    _chip(ticket.departureDateLabel),
                    _chip(ticket.ticketType.label),
                    if (ticket.seatInfo.isNotEmpty) _chip(ticket.seatInfo),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '订单号：${ticket.orderNo}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 到达时间；若跨日，在右上角用小号字标注 +1 / +2。
  Widget _buildArriveTime() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          ticket.arrivalTimeLabel,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1F2937),
          ),
        ),
        if (ticket.dayOffset > 0)
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Text(
              '+${ticket.dayOffset}',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Color(0xFFEF4444),
              ),
            ),
          ),
      ],
    );
  }

  Widget _chip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xB3FFFFFF),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: Color(0xFF374151),
        ),
      ),
    );
  }
}
