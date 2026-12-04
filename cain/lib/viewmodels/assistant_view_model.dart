// ===== [구조] assistant_view_model.dart =====
// 역할: AI 도우미 대화 목록과 전송 중·오류 상태를 관리하고, ChatRepository.ask 결과를 메시지로 바꾼다.
// 계층: ViewModel
// 누가 나를 쓰나: assistant_screen.dart AssistantScreen(ChangeNotifierProvider create), _AssistantViewState(watch/read)
// 내가 쓰는 것: ChatRepository(DemoChatRepository / ApiChatRepository), ChatMessage, ChatApiException, AppStrings(AI 오류 문구)
// 관련 흐름: [흐름:AI도우미 2] [흐름:AI도우미 4] [흐름:AI도우미 6]
// 수업 개념: [수업:5장 생성형AI] [수업:6장 비동기HTTP] [수업:7장 Provider MVVM]
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../app_strings.dart';
import '../models/chat_message.dart';
import '../repositories/chat_repository.dart';
import '../services/chat_api_service.dart';

/// [구조] [AI] [상태관리] AssistantViewModel: AssistantScreen 수명 ViewModel
/// [흐름:AI도우미 2] AssistantScreen.build()의 ChangeNotifierProvider(create: AssistantViewModel(repository: context.read<ChatRepository>()))
/// [수업:7장 Provider MVVM] 화면은 이 클래스만 알고, 실제 AI 호출은 Repository가 맡는다.
class AssistantViewModel extends ChangeNotifier {
  // [수업:7장 Provider MVVM] abstract ChatRepository: main에서 Demo/Api 중 하나가 들어온다.
  final ChatRepository _repository;
  // GuideStepScreen에서 열었을 때만 값이 있다 (단계 맥락을 AI 질문에 함께 보냄)
  final String? _serviceId;
  final String? _stepId;

  AssistantViewModel({
    required ChatRepository repository,
    String? serviceId,
    String? stepId,
  })  : _repository = repository,
        _serviceId = serviceId,
        _stepId = stepId;

  // [상태관리] private 상태 변수 묶음: 대화 목록, 전송 중, 오류 문구, dispose 여부
  final List<ChatMessage> _messages = [];
  bool _isSending = false;
  String? _errorMessage;
  // [비동기] dispose 뒤 notifyListeners를 막는 플래그
  bool _disposed = false;

  // [수업:2장 Dart] 수정 불가 목록으로 공개 → 화면이 목록을 직접 바꾸지 못함
  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool get isSending => _isSending;
  String? get errorMessage => _errorMessage;

  /// [흐름:AI도우미 4] [흐름:AI도우미 6] [AI] [비동기] 질문을 보내고 답 또는 오류 문구를 상태에 넣는다.
  /// 이전 단계: _AssistantViewState._submit()의 validate 통과 → vm.send(text, locale) [흐름:AI도우미 3]
  /// 다음 단계: ChatRepository.ask() [흐름:AI도우미 5] → 답/오류 반영·notifyListeners → watch 재빌드 [흐름:AI도우미 6]
  /// [수업:5장 생성형AI] 로딩(isSending)·오류 문구 처리
  Future<void> send(String question, String locale) async {
    // [비동기] 중복 전송 차단: 이미 전송 중이거나 dispose됐으면 무시
    if (_isSending || _disposed) return;

    final strings = AppStrings(locale);
    // [흐름:AI도우미 4] 질문 말풍선을 먼저 추가하고 전송 중으로 바꾼다.
    _messages.add(ChatMessage(text: question, isUser: true));
    _isSending = true;
    _errorMessage = null;
    // [상태관리] notifyListeners → 질문 말풍선·LinearProgressIndicator 표시
    notifyListeners();

    try {
      // [AI] [비동기] [흐름:AI도우미 5] Repository에 질문을 보내고 답(ChatAnswer)을 기다린다.
      final result = await _repository.ask(
        question: question,
        locale: locale,
        serviceId: _serviceId,
        stepId: _stepId,
      );
      // [AI] [흐름:AI도우미 6] 답 말풍선 추가 (빈 답이면 aiUnavailable 문구)
      _messages.add(ChatMessage(
        text: result.answer.isEmpty ? strings.aiUnavailable : result.answer,
        isUser: false,
        status: result.status,
        references: result.references,
      ));
    } on TimeoutException {
      // [AI] [비동기] 시간 초과 → aiTimeout 문구
      _errorMessage = strings.aiTimeout;
    } on ChatApiException catch (e) {
      // [AI] [통신] 서버 상태 코드별 문구: 409 데이터 버전 불일치 / 429 요청 과다 / 그 밖 aiUnavailable
      if (e.statusCode == 409) {
        _errorMessage = strings.aiVersionMismatch;
      } else if (e.statusCode == 429) {
        _errorMessage = strings.aiRateLimited;
      } else {
        _errorMessage = strings.aiUnavailable;
      }
    } catch (_) {
      // [AI] 그 밖의 오류 → aiUnavailable
      _errorMessage = strings.aiUnavailable;
    } finally {
      // [비동기] finally: 성공·실패 모두 전송 중 해제
      _isSending = false;
      // [상태관리] [흐름:AI도우미 6] _disposed가 아니면 notifyListeners → 답·오류 문구 재빌드
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    // [수업:4장 상태관리] dispose: 이후 notifyListeners 차단
    _disposed = true;
    super.dispose();
  }
}
