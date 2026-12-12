/// 车站数据模型，对应 assets/route_date/stations.json 中的一条记录。
class Station {
  const Station({
    required this.id,
    required this.name,
    required this.code,
    required this.pinyin,
    required this.abbr,
    required this.areaCode,
    required this.city,
  });

  /// 标号
  final String id;

  /// 车站名
  final String name;

  /// 车站代码
  final String code;

  /// 全拼（小写）
  final String pinyin;

  /// 简拼（小写）
  final String abbr;

  /// 区号
  final String areaCode;

  /// 所属城市
  final String city;

  factory Station.fromJson(Map<String, dynamic> json) {
    return Station(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      pinyin: (json['pinyin'] ?? '').toString().toLowerCase(),
      abbr: (json['abbr'] ?? '').toString().toLowerCase(),
      areaCode: (json['areaCode'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
    );
  }

  /// 与输入匹配时返回匹配度分数（越大越靠前），不匹配返回 -1。
  ///
  /// 支持三种相似方式：车站名包含、全拼包含、简拼包含。
  int matchScore(String rawQuery) {
    final String q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) {
      return -1;
    }
    final String n = name;
    if (n == q) {
      return 100;
    }
    if (n.startsWith(q)) {
      return 90;
    }
    if (abbr == q) {
      return 80;
    }
    if (pinyin == q) {
      return 70;
    }
    if (abbr.startsWith(q)) {
      return 60;
    }
    if (pinyin.startsWith(q)) {
      return 55;
    }
    if (n.contains(q)) {
      return 40;
    }
    if (abbr.contains(q)) {
      return 30;
    }
    if (pinyin.contains(q)) {
      return 20;
    }
    return -1;
  }
}
