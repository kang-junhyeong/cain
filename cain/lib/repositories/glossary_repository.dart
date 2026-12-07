// ===== [구조] glossary_repository.dart =====
// 역할: 용어 사전 계약(abstract)과 assets/data/glossary.json을 읽는 Local 구현
//       "자주 쓰는 단어를 미리 학습" = 이 사전을 받아쓰기 customVocabulary와 AI 분석 프롬프트에 넣는 것 (모델 미세조정은 하지 않음)
// 계층: Repository
// 누가 나를 쓰나: main.dart → ApiFormRepository(분석 입력), LiveSttRepository(customVocabulary)
// 내가 쓰는 것: rootBundle, jsonDecode, GlossaryTerm.fromJson
// 관련 흐름: [흐름:요구사항분석 2] [흐름:통역통화 5]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP]
import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/glossary_term.dart';

/// [구조] [수업:7장 Provider MVVM] abstract Repository 계약
abstract class GlossaryRepository {
  /// 용어 사전 전체 (ApiFormRepository 분석 입력, LiveSttRepository customVocabulary)
  Future<List<GlossaryTerm>> load();
}

/// assets/data/glossary.json을 한 번 읽어 캐시하는 Local 구현 (LocalServiceRepository와 같은 방식)
class LocalGlossaryRepository implements GlossaryRepository {
  List<GlossaryTerm>? _cache;

  /// 처음 한 번만 glossary.json을 읽고, 그다음부터는 _cache를 돌려준다
  @override
  Future<List<GlossaryTerm>> load() async {
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString('assets/data/glossary.json');
    final list = jsonDecode(raw) as List<dynamic>;
    _cache = list.map((e) => GlossaryTerm.fromJson(e as Map<String, dynamic>)).toList();
    return _cache!;
  }
}
