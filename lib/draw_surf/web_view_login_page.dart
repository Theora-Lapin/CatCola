import 'dart:async';

import 'package:catcola/data/ticket_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// 内嵌 12306 登录页的 WebView 页面。
///
/// 用户可在页面内使用 12306 的扫码或账号方式登录；登录成功后点击右上角
/// “完成登录”，应用会：
/// 1. 读取 WebView 的会话 Cookie 并保存到 [TicketStore]；
/// 2. 在 WebView 内用同源 fetch 拉取订单 JSON（避免 Cookie 提取不全导致失败）。
class WebViewLoginPage extends StatefulWidget {
  const WebViewLoginPage({super.key});

  @override
  State<WebViewLoginPage> createState() => _WebViewLoginPageState();
}

class _WebViewLoginPageState extends State<WebViewLoginPage> {
  static const String _loginUrl =
      'https://kyfw.12306.cn/otn/resources/login.html';
  static final Uri _cookieProbeUrl =
      Uri.parse('https://kyfw.12306.cn/otn/leftTicket/init');

  late final WebViewController _controller;
  Completer<String>? _orderCompleter;

  bool _pageLoading = true;
  bool _capturing = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..addJavaScriptChannel(
        'OrderChannel',
        onMessageReceived: (JavaScriptMessage message) {
          final Completer<String>? completer = _orderCompleter;
          if (completer != null && !completer.isCompleted) {
            completer.complete(message.message);
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            if (mounted) {
              setState(() => _pageLoading = true);
            }
          },
          onPageFinished: (String url) {
            if (mounted) {
              setState(() => _pageLoading = false);
            }
            _maybeAutoCapture(url);
          },
          onWebResourceError: (WebResourceError error) {
            if (error.isForMainFrame ?? false) {
              _showMessage('页面加载失败：${error.description}');
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(_loginUrl));
  }

  void _maybeAutoCapture(String url) {
    if (_capturing) {
      return;
    }
    final String lower = url.toLowerCase();
    final bool loggedIn = lower.contains('/otn/view/index.html') ||
        lower.contains('/otn/index/initmy12306') ||
        lower.contains('/otn/personal/');
    if (loggedIn) {
      _captureAndFinish(auto: true);
    }
  }

  Future<void> _captureAndFinish({bool auto = false}) async {
    if (_capturing) {
      return;
    }
    setState(() => _capturing = true);
    try {
      // 仍停留在登录页时，说明尚未登录成功。
      final String? currentUrl = await _controller.currentUrl();
      if (currentUrl != null &&
          currentUrl.toLowerCase().contains('login.html')) {
        if (!mounted) {
          return;
        }
        setState(() => _capturing = false);
        _showMessage('请先在页面内完成 12306 登录');
        return;
      }

      // 1) 抓取会话 Cookie（供后续刷新使用）
      String cookieHeader = '';
      try {
        final List<WebViewCookie> cookies =
            await WebViewCookieManager().getCookies(domain: _cookieProbeUrl);
        cookieHeader = cookies
            .where((WebViewCookie cookie) => cookie.name.isNotEmpty)
            .map((WebViewCookie cookie) => '${cookie.name}=${cookie.value}')
            .join('; ');
      } catch (_) {
        // 忽略：下面仍可依赖 WebView 内 fetch 完成首次同步。
      }

      // 2) 在 WebView 内同源拉取订单 JSON（Cookie 自动携带）
      String? orderJson;
      try {
        orderJson = await _fetchOrderJsonViaWebView();
      } catch (_) {
        orderJson = null;
      }

      final bool hasOrders =
          orderJson != null && orderJson.trimLeft().startsWith('{');
      if (cookieHeader.isEmpty && !hasOrders) {
        if (!mounted) {
          return;
        }
        setState(() => _capturing = false);
        _showMessage('未获取到登录状态，请确认已在页面内完成 12306 登录');
        return;
      }

      await TicketStore.instance.completeLogin(
        cookieHeader,
        initialOrdersJson: hasOrders ? orderJson : null,
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _capturing = false);
      _showMessage('抓取登录状态失败：$error');
    }
  }

  Future<String> _fetchOrderJsonViaWebView() {
    final Completer<String> completer = Completer<String>();
    _orderCompleter = completer;
    _controller.runJavaScript(_orderQueryScript());
    return completer.future.timeout(const Duration(seconds: 20));
  }

  String _orderQueryScript() {
    final DateTime now = DateTime.now();
    String day(DateTime value) {
      return '${value.year.toString().padLeft(4, '0')}-'
          '${value.month.toString().padLeft(2, '0')}-'
          '${value.day.toString().padLeft(2, '0')}';
    }

    final String start = day(now.subtract(const Duration(days: 30)));
    final String end = day(now);
    final String url = 'https://kyfw.12306.cn/otn/queryOrder/queryMyOrder'
        '?come_from_flag=my_order&pageIndex=0&pageSize=8&query_where=G'
        '&queryStartDate=$start&queryEndDate=$end&queryType=1'
        '&sequeue_train_name=';

    return '''
(function () {
  try {
    fetch('$url', {
      credentials: 'include',
      headers: {
        'X-Requested-With': 'XMLHttpRequest',
        'Accept': 'application/json, text/javascript, */*; q=0.01'
      }
    })
      .then(function (response) { return response.text(); })
      .then(function (text) { OrderChannel.postMessage(text); })
      .catch(function (error) { OrderChannel.postMessage('ERROR:' + error); });
  } catch (error) {
    OrderChannel.postMessage('ERROR:' + error);
  }
})();
''';
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('登录 12306'),
        actions: <Widget>[
          TextButton(
            onPressed: _capturing ? null : () => _captureAndFinish(),
            child: _capturing
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : const Text('完成登录'),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (_pageLoading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: WebViewWidget(controller: _controller),
          ),
        ],
      ),
    );
  }
}
