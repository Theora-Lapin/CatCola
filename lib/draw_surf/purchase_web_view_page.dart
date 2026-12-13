import 'dart:convert';

import 'package:catcola/data/train.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// 在 WebView 内使用 12306 同源接口完成“提交订单请求”，随后跳转官方订单页。
///
/// 这样查询、提交、确认都在 WebView 的同一个 12306 会话中完成，避免 dart:io
/// 与 WebView 会话不一致导致官方页显示“系统忙”。
class PurchaseWebViewPage extends StatefulWidget {
  const PurchaseWebViewPage({super.key, required this.train});

  final Train train;

  @override
  State<PurchaseWebViewPage> createState() => _PurchaseWebViewPageState();
}

class _PurchaseWebViewPageState extends State<PurchaseWebViewPage> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..addJavaScriptChannel(
        'PurchaseChannel',
        onMessageReceived: (JavaScriptMessage message) {
          final String text = message.message;
          if (text == 'OK') {
            return;
          }
          if (text.startsWith('ERROR:')) {
            _showMessage(text.substring(6));
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            if (mounted) {
              setState(() => _loading = true);
            }
          },
          onPageFinished: (String url) {
            if (mounted) {
              setState(() => _loading = false);
            }
            if (!_submitted && url.contains('/otn/leftTicket/init')) {
              _submitted = true;
              _controller.runJavaScript(_buildSubmitScript());
            }
          },
        ),
      )
      ..loadRequest(Uri.parse('https://kyfw.12306.cn/otn/leftTicket/init'));
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _buildSubmitScript() {
    final Train train = widget.train;
    final String date = _dashDate(train.startDate);
    final String today = _todayDashed();
    final String fromName = jsonEncode(train.fromName);
    final String toName = jsonEncode(train.toName);

    return '''
(async function () {
  try {
    var q = await fetch('/otn/leftTicket/queryG'
      + '?leftTicketDTO.train_date=$date'
      + '&leftTicketDTO.from_station=${train.fromCode}'
      + '&leftTicketDTO.to_station=${train.toCode}'
      + '&purpose_codes=ADULT',
      { credentials: 'include', headers: { 'X-Requested-With': 'XMLHttpRequest' } });
    var qj = await q.json();
    var rows = (qj.data && qj.data.result) || [];
    var secret = '';
    for (var i = 0; i < rows.length; i++) {
      var c = rows[i].split('|');
      if (c[3] === '${train.trainCode}') { secret = c[0]; break; }
    }
    if (!secret) {
      PurchaseChannel.postMessage('ERROR:未找到车次，可能已停售，请稍后重试');
      return;
    }
    var body = 'secretStr=' + secret
      + '&train_date=$date'
      + '&back_train_date=$today'
      + '&tour_flag=dc'
      + '&purpose_codes=ADULT'
      + '&query_from_station_name=' + encodeURIComponent($fromName)
      + '&query_to_station_name=' + encodeURIComponent($toName)
      + '&undefined=';
    var s = await fetch('/otn/leftTicket/submitOrderRequest', {
      method: 'POST',
      credentials: 'include',
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
        'X-Requested-With': 'XMLHttpRequest'
      },
      body: body
    });
    var sj = await s.json();
    if (!sj.status) {
      var msg = (sj.messages && sj.messages.length) ? sj.messages.join('；') : '提交订单失败';
      PurchaseChannel.postMessage('ERROR:' + msg);
      return;
    }
    PurchaseChannel.postMessage('OK');
    window.location.href = '/otn/confirmPassenger/initDc';
  } catch (e) {
    PurchaseChannel.postMessage('ERROR:' + e);
  }
})();
''';
  }

  String _dashDate(String yyyymmdd) {
    if (yyyymmdd.length == 8) {
      return '${yyyymmdd.substring(0, 4)}-'
          '${yyyymmdd.substring(4, 6)}-'
          '${yyyymmdd.substring(6, 8)}';
    }
    return yyyymmdd;
  }

  String _todayDashed() {
    final DateTime now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('12306 购票')),
      body: Column(
        children: <Widget>[
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: WebViewWidget(controller: _controller)),
        ],
      ),
    );
  }
}
