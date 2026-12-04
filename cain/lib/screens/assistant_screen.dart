// ===== [구조] assistant_screen.dart =====
// 역할: AI 도우미 화면(S09). 질문을 Form으로 받아 AssistantViewModel.send()로 보내고, 답·출처·오류 문구를 보여 준다.
// 계층: View
// 누가 나를 쓰나: screens/home_screen.dart _AiAssistantCard (인자 없이 push), screens/guide_step_screen.dart GuideStepScreen의 _openAssistant() (serviceId, stepId를 넘기고 await push<String>)
// 내가 쓰는 것: viewmodels/assistant_view_model.dart AssistantViewModel, repositories/chat_repository.dart ChatRepository(context.read), models/chat_message.dart ChatMessage, viewmodels/locale_provider.dart LocaleProvider
// 관련 흐름: [흐름:AI도우미 1], [흐름:AI도우미 2], [흐름:AI도우미 3], [흐름:AI도우미 6], [흐름:AI도우미 7]
// 수업 개념: [수업:4장 상태관리] (Form, dispose, pop<T>), [수업:5장 생성형AI] (로딩/에러 화면), [수업:7장 Provider MVVM] (ChangeNotifierProvider, watch/read), [수업:3장 레이아웃]
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../app_strings.dart';
import '../models/chat_message.dart';
import '../repositories/chat_repository.dart';
import '../viewmodels/assistant_view_model.dart';
import '../viewmodels/locale_provider.dart';

// [입력검증] 질문 최대 길이. validator에서 300자 초과를 막는다.
const int _kMaxQuestionLength = 300;

/// [구조] S09 AI 도우미 화면의 바깥 위젯. ViewModel을 만들어 아래 _AssistantView에 제공한다.
/// [화면이동] 생성자로 serviceId, stepId(둘 다 선택)를 받는다. 홈에서는 null, 단계 화면(S05)에서는 값을 넘긴다.
/// [화면이동] 결과: 단계 화면에서 열렸을 때만 추천 서비스 id를 Navigator.pop<String>으로 돌려준다.
class AssistantScreen extends StatelessWidget {
  final String? serviceId;
  final String? stepId;

  const AssistantScreen({super.key, this.serviceId, this.stepId});

  /// [흐름:AI도우미 2] ChangeNotifierProvider(create)로 AssistantViewModel을 만든다(화면 수명과 같음).
  /// 이전 단계: _AiAssistantCard / _GuideStepViewState._openAssistant()의 Navigator.push → 다음 단계: _AssistantViewState._submit()
  @override
  Widget build(BuildContext context) {
    // [상태관리] [수업:7장 Provider MVVM] ChangeNotifierProvider(create): 화면이 닫히면 ViewModel도 dispose된다.
    return ChangeNotifierProvider(
      // [상태관리] main의 MultiProvider에 등록된 ChatRepository(Demo/Api)를 context.read로 받아 ViewModel에 주입한다.
      create: (context) => AssistantViewModel(
        repository: context.read<ChatRepository>(),
        serviceId: serviceId,
        stepId: stepId,
      ),
      child: _AssistantView(serviceId: serviceId, stepId: stepId),
    );
  }
}

/// [구조] 실제 화면. 입력 컨트롤러·스크롤 컨트롤러를 가지므로 StatefulWidget이다.
class _AssistantView extends StatefulWidget {
  final String? serviceId;
  final String? stepId;

  const _AssistantView({this.serviceId, this.stepId});

  @override
  State<_AssistantView> createState() => _AssistantViewState();
}

class _AssistantViewState extends State<_AssistantView> {
  // [입력검증] Form 상태 키: _submit()에서 validate() 호출에 쓴다.
  final _formKey = GlobalKey<FormState>();
  // [입력검증] 질문 입력 TextEditingController
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  // [수업:4장 상태관리] dispose: 컨트롤러를 정리한다(메모리 누수 방지).
  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  // [수업:3장 레이아웃] 위젯 트리 요약:
  // Scaffold(AppBar) > Column
  //   ├ (serviceId 있을 때) 컨텍스트 배지 Container > Row
  //   ├ Expanded > _EmptyState 또는 ListView.builder(_MessageBubble)
  //   ├ (전송 중) LinearProgressIndicator
  //   ├ (오류 있을 때) 오류 문구 Container > Text
  //   └ 입력창 Container > Form > Row(Expanded(TextFormField), IconButton.filled)
  /// [흐름:AI도우미 6] watch 재빌드: isSending → LinearProgressIndicator, errorMessage → 오류 문구, messages → _MessageBubble.
  @override
  Widget build(BuildContext context) {
    // [상태관리] context.watch<LocaleProvider>: 언어가 바뀌면 문구를 다시 그린다.
    final locale = context.watch<LocaleProvider>().locale;
    final strings = AppStrings(locale);
    // [상태관리] context.watch<AssistantViewModel>: send()의 notifyListeners마다 이 build가 다시 실행된다.
    final vm = context.watch<AssistantViewModel>();

    return Scaffold(
      appBar: AppBar(title: Text(strings.assistantTitle)),
      backgroundColor: AppTheme.background,
      body: Column(
        children: [
          // 컨텍스트 배지 (서비스/단계 참고 중)
          if (widget.serviceId != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: AppTheme.primary.withOpacity(0.07),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 15, color: AppTheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    '${widget.serviceId}${widget.stepId != null ? ' · ${widget.stepId}' : ''} 참고 중',
                    style: const TextStyle(fontSize: 12, color: AppTheme.primary),
                  ),
                ],
              ),
            ),

          // 메시지 목록
          Expanded(
            child: vm.messages.isEmpty
                ? _EmptyState(strings: strings)
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.all(16),
                    itemCount: vm.messages.length,
                    itemBuilder: (ctx, i) => _MessageBubble(
                      message: vm.messages[i],
                      strings: strings,
                      // 추천 서비스를 받는 화면은 단계 화면(S05)뿐이다.
                      // [흐름:AI도우미 7] [화면이동] 추천 서비스 탭 → Navigator.pop<String>(context, id)로 서비스 id를 돌려준다.
                      // → _GuideStepViewState._openAssistant()가 받아 vm.serviceTitle()로 제목을 찾고 SnackBar 표시. 홈에서 열면 null(탭 불가).
                      onServiceTap: widget.serviceId != null
                          ? (id) => Navigator.pop<String>(context, id)
                          : null,
                    ),
                  ),
          ),

          // 전송 중 표시
          // [AI] [비동기] [수업:5장 생성형AI] 로딩 화면: AI 응답을 기다리는 동안 LinearProgressIndicator
          if (vm.isSending) const LinearProgressIndicator(),

          // 오류 문구
          // [AI] [수업:5장 생성형AI] 에러 화면: ViewModel이 만든 오류 문구(타임아웃·409·429·기타)를 표시
          if (vm.errorMessage != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              color: Colors.white,
              child: Text(
                vm.errorMessage!,
                style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.error),
              ),
            ),

          // 입력창
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            color: Colors.white,
            // [입력검증] [수업:4장 상태관리] Form + GlobalKey<FormState>로 입력칸을 묶는다.
            child: Form(
              key: _formKey,
              child: Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _inputCtrl,
                      decoration: InputDecoration(
                        hintText: strings.assistantHint,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      // [입력검증] validator: 빈 값 → questionEmpty, 300자 초과 → questionTooLong, 통과 → null
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (text.isEmpty) return strings.questionEmpty;
                        if (text.length > _kMaxQuestionLength) {
                          return strings.questionTooLong(_kMaxQuestionLength);
                        }
                        return null;
                      },
                      // 키보드 완료 키로도 전송
                      onFieldSubmitted: (_) => _submit(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.filled(
                    // [상태관리] 전송 중(vm.isSending)에는 onPressed를 null로 두어 버튼을 비활성화한다(중복 전송 차단).
                    onPressed: vm.isSending ? null : _submit,
                    icon: const Icon(Icons.send, size: 20),
                    style: IconButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppTheme.textSecondary,
                      disabledForegroundColor: Colors.white,
                      fixedSize: const Size(44, 44),
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// [흐름:AI도우미 3] 질문 전송: validate(빈 값·300자 초과 차단) → vm.send(text, locale).
  /// 이전 단계: AssistantScreen.build()의 ChangeNotifierProvider → 다음 단계: AssistantViewModel.send() ([흐름:AI도우미 4])
  Future<void> _submit() async {
    // [상태관리] 이벤트 처리 안에서는 context.read로 ViewModel을 가져온다.
    final vm = context.read<AssistantViewModel>();
    if (vm.isSending) return;
    // [입력검증] _formKey.currentState!.validate(): validator가 하나라도 문구를 돌려주면 전송하지 않는다.
    if (!_formKey.currentState!.validate()) return;

    final text = _inputCtrl.text.trim();
    _inputCtrl.clear();
    // [AI] [비동기] send()를 먼저 시작해 두고(Future 보관) 질문 말풍선이 보이도록 바로 스크롤한다.
    final sending = vm.send(text, context.read<LocaleProvider>().locale);
    _scrollToBottom();
    // [비동기] AI 답(또는 오류)이 올 때까지 기다린다.
    await sending;
    // [비동기] await 뒤 화면이 닫혔으면 중단
    if (!mounted) return;
    _scrollToBottom();
  }

  // 다음 프레임이 그려진 뒤 목록 맨 아래로 스크롤한다.
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }
}

/// [구조] 말풍선 하나. 사용자 질문은 오른쪽, AI 답은 왼쪽에 출처 라벨·피드백 버튼과 함께 그린다.
/// [수업:2장 Dart] onServiceTap: 추천 서비스 탭 시 부모가 넘긴 콜백(ValueChanged<String>)을 호출한다.
class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final AppStrings strings;
  final ValueChanged<String>? onServiceTap;

  const _MessageBubble({required this.message, required this.strings, this.onServiceTap});

  @override
  Widget build(BuildContext context) {
    if (message.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12, left: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(
            color: AppTheme.primary,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(4),
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(16),
            ),
          ),
          child: Text(message.text, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.5)),
        ),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12, right: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(4),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(16),
            bottomRight: Radius.circular(16),
          ),
          border: Border.all(color: AppTheme.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // AI 아이콘
            const Row(
              children: [
                Icon(Icons.smart_toy, size: 14, color: AppTheme.accent),
                SizedBox(width: 4),
                Text('AI', style: TextStyle(fontSize: 11, color: AppTheme.accent, fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 8),
            Text(message.text, style: const TextStyle(fontSize: 14, color: AppTheme.textPrimary, height: 1.6)),

            // 출처 라벨
            // [AI] AI 응답의 references(Map 목록)에서 kind·label·serviceId를 꺼내 Wrap으로 라벨을 그린다.
            if (message.references.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                children: message.references.map((ref) {
                  final kind = ref['kind'] as String? ?? 'official';
                  final label = ref['label'] as String? ?? '';
                  final serviceId = ref['serviceId'] as String?;
                  return GestureDetector(
                    // [흐름:AI도우미 7] serviceId가 있고 콜백이 있을 때만 탭 가능 → onServiceTap(serviceId) → pop<String>
                    onTap: serviceId != null && onServiceTap != null
                        ? () => onServiceTap!(serviceId)
                        : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: kind == 'official'
                            ? AppTheme.primary.withOpacity(0.08)
                            : AppTheme.accent.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '${kind == 'official' ? strings.officialLabel : strings.tipLabel}: $label',
                        style: TextStyle(
                          fontSize: 11,
                          color: kind == 'official' ? AppTheme.primary : AppTheme.accent,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],

            // 도움 됐어요 / 다시 질문
            // 두 버튼의 onTap은 현재 빈 함수다(동작 없음).
            const SizedBox(height: 10),
            Row(
              children: [
                const Spacer(),
                _FeedbackButton(
                  icon: Icons.thumb_up_outlined,
                  label: strings.helpful,
                  onTap: () {},
                ),
                const SizedBox(width: 8),
                _FeedbackButton(
                  icon: Icons.refresh,
                  label: strings.askAgain,
                  onTap: () {},
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedbackButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _FeedbackButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.textSecondary),
          const SizedBox(width: 3),
          Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ],
      ),
    );
  }
}

// 메시지가 하나도 없을 때 보여 주는 안내 화면
class _EmptyState extends StatelessWidget {
  final AppStrings strings;
  const _EmptyState({required this.strings});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppTheme.accent.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.smart_toy, size: 40, color: AppTheme.accent),
          ),
          const SizedBox(height: 16),
          Text(
            strings.assistantTitle,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              strings.aiAssistantDesc,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
