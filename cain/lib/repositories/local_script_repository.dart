// ===== [구조] local_script_repository.dart =====
// 역할: assets/demo/script.json을 읽어 DemoScript로 돌려준다 (한 번 읽으면 기억)
// 계층: Repository (ScriptRepository 구현)
// 누가 나를 쓰나: main.dart (CAIN_SCRIPT=true|auto)
// 관련 흐름: [흐름:시나리오 1]
// 수업 개념: [수업:6장 비동기HTTP] rootBundle + jsonDecode, [수업:2장 Dart] fromJson
import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/demo_script.dart';
import 'script_repository.dart';

class LocalScriptRepository implements ScriptRepository {
  DemoScript? _cache;

  /// [흐름:시나리오 1] [비동기] 대본 읽기 (앱이 켜져 있는 동안 1번만)
  @override
  Future<DemoScript> load() async {
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString('assets/demo/script.json');
    _cache = DemoScript.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    return _cache!;
  }
}
