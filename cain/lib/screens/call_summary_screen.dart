// ===== [구조] call_summary_screen.dart =====
// 역할: 통화가 끝난 뒤 대화 내용을 AI로 요약한 5항목(자격·서류·양식 위치·제출 방법·마감)을 보여 준다(장면 04 끝).
// 계층: View
// 누가 나를 쓰나: CallScreen _CallBodyState._openSummary(), FormReviewScreen _FormReviewScreenState._openSummary()
// 내가 쓰는 것: CallRepository(getMessages), TranslationRepository(summarize), CallSummary, AiApiException, kStudentLang(영어 고정), FormWorkScreen
// 관련 흐름: [흐름:통화요약 1] [흐름:통화요약 2] [흐름:통화요약 4] [흐름:통화요약 5]
// 수업 개념: [수업:3장 레이아웃] [수업:4장 상태관리] [수업:5장 생성형AI] [수업:6장 비동기HTTP]
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/call_summary.dart';
import '../repositories/call_repository.dart';
import '../repositories/translation_repository.dart';
import '../services/ai_text_service.dart' show AiApiException;
import 'form_work_screen.dart';

/// 장면 04 끝: 통화 종료 후 대화 요약 5항목
/// 결과: [홈으로] → pop(context, 'home')
/// [구조] StatefulWidget(setState 구조, ViewModel 없음). 생성자로 callId를 받는다
/// [흐름:통화요약 1] _CallBodyState._openSummary()에서 await Navigator.push<String>으로 열린다
/// [시험:Q13] ViewModel 없이 StatefulWidget + setState만 쓰는 화면 ① (한 번 불러와 보여 주는 화면)
class CallSummaryScreen extends StatefulWidget {
  final String callId;

  const CallSummaryScreen({super.key, required this.callId});

  @override
  State<CallSummaryScreen> createState() => _CallSummaryScreenState();
}

class _CallSummaryScreenState extends State<CallSummaryScreen> {
  // [상태관리] setState로 바꾸는 상태: 요약 결과, 로딩 여부, 오류 문구
  CallSummary? _summary;
  bool _isLoading = true;
  String? _errorMessage;

  /// [흐름:통화요약 2] [수업:4장 상태관리] initState: 화면이 열리자마자 _load() 시작
  @override
  void initState() {
    super.initState();
    _load();
  }

  // CLAUDE.md 비동기 로드 규칙: try { … if (!mounted) return; setState } catch { 오류 문구 } finally { 로딩 해제 }
  /// [흐름:통화요약 2] [흐름:통화요약 4] [비동기] [AI] 메시지 읽기 → AI 요약 → setState
  /// 이전 단계: [흐름:통화요약 1] _CallBodyState._openSummary() → 다음 단계: [흐름:통화요약 3] TranslationRepository.summarize() → 결과 표시 후 [흐름:통화요약 5] _openFormWork()
  /// [수업:5장 생성형AI] 로딩/에러 화면, [수업:6장 비동기HTTP] async/await
  Future<void> _load() async {
    // [상태관리] await 전에 read로 Repository·언어를 미리 꺼내 둔다 (await 뒤 context 사용 회피)
    final callRepo = context.read<CallRepository>();
    final translation = context.read<TranslationRepository>();
    const locale = kStudentLang; // [시연 고정] 앱 언어 대신 영어
    try {
      // [통신] [비동기] [흐름:통화요약 2] CallRepository.getMessages: 이 통화의 발화 목록 읽기
      final messages = await callRepo.getMessages(widget.callId);
      // [AI] [비동기] [흐름:통화요약 2] TranslationRepository.summarize: Api 구현이면 AI 요약([흐름:통화요약 3]), CAIN_DEMO면 Demo 구현, CAIN_SCRIPT면 대본 요약(Script 구현)
      final summary = await translation.summarize(messages, lang: locale);
      if (!mounted) return;
      // [상태관리] [흐름:통화요약 4] 성공: setState(_summary) → _SummaryRow 5개 표시
      setState(() => _summary = summary);
    } catch (e) {
      if (!mounted) return;
      // [비동기] [흐름:통화요약 4] 실패: _aiError로 오류 종류별 문구 → 오류 화면 + [다시 시도]
      setState(() => _errorMessage = _aiError(const AppStrings(locale), e));
    } finally {
      // [비동기] finally: 성공·실패 모두 로딩 해제
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// AI 오류 문구: 키 없음 / 키 오류 / 차단 / 사용량 초과(429) / 모델 없음(404) / 시간 초과 / 그 밖은 요약 실패 (6장 상태 코드)
  /// [AI] [비동기] [흐름:통화요약 4] TimeoutException → aiTimeout / AiApiException.kind noKey → aiNoKey, invalidKey → aiKeyInvalid, blocked → aiKeyBlocked, quota → aiBusy, model → aiModelNotFound / 그 외 → summaryFailed
  /// [시험:Q44] 요약 화면도 AiApiException.kind(noKey·invalidKey·blocked·quota·model)·시간 초과별 오류 문구 + [다시 시도]
  String _aiError(AppStrings strings, Object e) {
    if (e is TimeoutException) return strings.aiTimeout;
    if (e is AiApiException) {
      // [강의 밖] 오류 종류(kind)별 문구: 키 없음 / 키 값 오류 / 사용 제한 키 / 사용량 초과 / 모델 이름
      if (e.kind == 'noKey') return strings.aiNoKey;
      if (e.kind == 'invalidKey') return strings.aiKeyInvalid;
      if (e.kind == 'blocked') return strings.aiKeyBlocked;
      if (e.kind == 'quota') return strings.aiBusy;
      if (e.kind == 'model') return strings.aiModelNotFound;
    }
    return strings.summaryFailed;
  }

  /// 장면 05~07 신청서 작업. 'home'이면 위로 전달
  /// [흐름:통화요약 5] [화면이동] 생성자로 callId 전달 → FormWorkScreen. pop으로 String('home')을 돌려받는다
  /// 이전 단계: [흐름:통화요약 4] 요약 표시 → 다음 단계: [흐름:신청서작성 2] FormWorkScreen
  Future<void> _openFormWork() async {
    // [화면이동] [비동기] await Navigator.push<String>(FormWorkScreen(callId))
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => FormWorkScreen(callId: widget.callId)),
    );
    if (!mounted) return;
    // [화면이동] 'home'이면 위(CallScreen 또는 FormReviewScreen)로 다시 'home' 전달
    if (result == 'home') Navigator.pop(context, 'home');
  }

  // initState에서는 setState를 부를 수 없으므로 로딩 상태 초기화는 [다시 시도]에서만 한다
  /// [흐름:통화요약 4] [상태관리] [다시 시도]: setState로 로딩 표시·오류 지움 → _load() 다시 호출
  void _retry() {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    _load();
  }

  /// [수업:3장 레이아웃] 위젯 트리: Scaffold(AppBar) > SafeArea > Column[Expanded(로딩 / 오류+다시 시도 / ListView(요약 카드: _SummaryRow x5)), 하단 Column[신청서 작성, 홈으로]]
  /// 상태별 표시: _isLoading → CircularProgressIndicator / _errorMessage → 오류 문구 + [다시 시도] / 성공 → 요약 5항목
  @override
  Widget build(BuildContext context) {
    const strings = AppStrings(kStudentLang);
    final summary = _summary;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(strings.callSummaryTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              // [비동기] 로딩 → 오류 → 결과 순서로 삼항 연산자 분기
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _errorMessage != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_errorMessage!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
                                const SizedBox(height: 12),
                                OutlinedButton(onPressed: _retry, child: Text(strings.retry)),
                              ],
                            ),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.all(20),
                          children: [
                            if (summary != null)
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppTheme.divider),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _SummaryRow(label: strings.summaryEligibility, value: summary.eligibility),
                                    _SummaryRow(label: strings.summaryDocuments, value: summary.documents),
                                    _SummaryRow(label: strings.summaryFormLocation, value: summary.formLocation),
                                    _SummaryRow(label: strings.summarySubmitMethod, value: summary.submitMethod),
                                    _SummaryRow(label: strings.summaryDeadline, value: summary.deadline),
                                  ],
                                ),
                              ),
                          ],
                        ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 장면 05: AI 신청서 작업 화면 (4주차 Navigator.push + 생성자 전달)
                  FilledButton(
                    // [흐름:통화요약 5] [화면이동] [신청서 작성] → _openFormWork()
                    onPressed: _openFormWork,
                    child: Text(strings.writeApplication),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    // [화면이동] [흐름:통화요약 5] [홈으로] → pop(context, 'home')
                    onPressed: () => Navigator.pop(context, 'home'),
                    child: Text(strings.goHome),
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

/// [수업:2장 Dart] 요약 한 줄(label, value)을 생성자로 받는다. 값이 비면 '-' 표시
class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          const SizedBox(height: 4),
          Text(value.isEmpty ? '-' : value, style: const TextStyle(fontSize: 15, color: AppTheme.textPrimary)),
        ],
      ),
    );
  }
}
