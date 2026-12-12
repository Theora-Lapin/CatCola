import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'ticket.dart';
import 'ticket_api.dart';

/// 票夹 / 12306 账号状态。
///
/// 登录成功后保存 WebView 抓取到的会话 Cookie 到应用私有目录，并可通过
/// [TicketApi] 拉取真实已购车票。Cookie 会持久化，重启应用后自动恢复，
/// 直到 Cookie 失效。
class TicketStore extends ChangeNotifier {
  TicketStore._();

  static final TicketStore instance = TicketStore._();

  bool _isLoggedIn = false;
  bool _syncing = false;
  bool _sessionExpired = false;
  String? _syncError;
  List<Ticket> _tickets = const <Ticket>[];
  String? _sessionCookie;

  bool get isLoggedIn => _isLoggedIn;

  /// 是否正在拉取车票。
  bool get syncing => _syncing;

  /// 登录 Cookie 是否已失效（需要重新登录）。
  bool get sessionExpired => _sessionExpired;

  /// 拉取车票失败时的错误信息。
  String? get syncError => _syncError;

  /// WebView 登录成功后抓取到的 12306 会话 Cookie。
  String? get sessionCookie => _sessionCookie;

  List<Ticket> get tickets => List<Ticket>.unmodifiable(_tickets);

  /// 按发车时间先后排序的全部车票。
  List<Ticket> get sortedTickets {
    final List<Ticket> list = List<Ticket>.of(_tickets);
    list.sort((Ticket a, Ticket b) => a.departure.compareTo(b.departure));
    return list;
  }

  /// 距离发车时间最近的一张车票（优先未发车，其次最近已发车）。
  Ticket? get nearestTicket {
    if (_tickets.isEmpty) {
      return null;
    }
    final DateTime now = DateTime.now();
    final List<Ticket> sorted = sortedTickets;
    for (final Ticket ticket in sorted) {
      if (!ticket.departure.isBefore(now)) {
        return ticket;
      }
    }
    return sorted.last;
  }

  /// 启动时恢复已保存的登录 Cookie（若存在）。
  ///
  /// 只读取本地文件，随后异步拉取车票，不阻塞启动。
  Future<void> restoreSession() async {
    if (_isLoggedIn) {
      return;
    }
    final String? cookie = await _readCookie();
    if (cookie == null) {
      return;
    }
    _sessionCookie = cookie;
    _isLoggedIn = true;
    _syncError = null;
    _sessionExpired = false;
    notifyListeners();
    unawaited(syncTickets());
  }

  /// 使用 WebView 登录成功后抓取到的会话 Cookie 完成登录。
  ///
  /// [initialOrdersJson] 为登录页在 WebView 内同源拉取到的订单 JSON；
  /// 提供时直接解析，避免依赖 Cookie 在原生 HTTP 栈中重放。
  Future<void> completeLogin(
    String cookie, {
    String? initialOrdersJson,
  }) async {
    _sessionCookie = cookie.trim().isEmpty ? null : cookie;
    _isLoggedIn = true;
    _syncError = null;
    _sessionExpired = false;
    if (_sessionCookie != null) {
      await _saveCookie(_sessionCookie!);
    }
    if (initialOrdersJson != null) {
      try {
        _tickets = TicketApi.parseOrders(initialOrdersJson);
      } catch (error) {
        _syncError = error.toString();
      }
      notifyListeners();
      return;
    }
    notifyListeners();
    await syncTickets();
  }

  /// 使用当前会话 Cookie 重新拉取已购车票。
  Future<void> syncTickets() async {
    final String? cookie = _sessionCookie;
    if (cookie == null) {
      return;
    }
    _syncing = true;
    _syncError = null;
    notifyListeners();
    try {
      final List<Ticket> result = await TicketApi.fetchMyOrders(cookie);
      _tickets = result;
      _sessionExpired = false;
    } catch (error) {
      if (error is TicketApiException && error.authFailure) {
        _sessionExpired = true;
      }
      _syncError = error.toString();
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  void logout() {
    _isLoggedIn = false;
    _syncing = false;
    _sessionExpired = false;
    _syncError = null;
    _sessionCookie = null;
    _tickets = const <Ticket>[];
    unawaited(_clearCookie());
    notifyListeners();
  }

  Future<File> _cookieFile() async {
    final Directory support = await getApplicationSupportDirectory();
    final Directory dir = Directory('${support.path}/session');
    await dir.create(recursive: true);
    return File('${dir.path}/12306_cookie.txt');
  }

  Future<void> _saveCookie(String cookie) async {
    try {
      final File file = await _cookieFile();
      await file.writeAsString(cookie);
    } catch (_) {
      // 写入失败不影响本次登录。
    }
  }

  Future<String?> _readCookie() async {
    try {
      final File file = await _cookieFile();
      if (!await file.exists()) {
        return null;
      }
      final String text = (await file.readAsString()).trim();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  Future<void> _clearCookie() async {
    try {
      final File file = await _cookieFile();
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // 忽略清理失败。
    }
  }
}
