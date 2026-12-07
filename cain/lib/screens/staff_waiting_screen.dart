// ===== [구조] staff_waiting_screen.dart =====
// 역할: 담당자 홈. 내 부서로 들어오는 통화 요청을 실시간으로 보여 주고 [받기]로 통화를 연결한다(장면 02).
// 계층: View
// 누가 나를 쓰나: main.dart _StartScreen.build() (profile이 담당자일 때 departmentId를 넘겨 표시)
// 내가 쓰는 것: StaffWaitingViewModel(start, accept, requests), CallRepository·ContactRepository(read로 주입), AppStrings(kAppLang), CallRoom, CallScreen
// 관련 흐름: [흐름:통역통화 1] [흐름:통역통화 2]
// 수업 개념: [수업:3장 레이아웃] [수업:4장 상태관리] [수업:7장 Provider MVVM] [수업:8장 실시간통신]
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/call_room.dart';
import '../repositories/call_repository.dart';
import '../repositories/contact_repository.dart';
import '../viewmodels/staff_waiting_view_model.dart';
import 'call_screen.dart';

/// 장면 02: 담당자 홈. 내 부서로 들어오는 통화 요청을 기다린다.
/// [구조] StatelessWidget. 생성자로 departmentId(담당 부서 id)를 받는다
/// [흐름:통역통화 1] 이전 단계: [흐름:앱시작 5] _StartScreen 분기 → 다음 단계: [흐름:통역통화 2] _WaitingBody._accept()
class StaffWaitingScreen extends StatelessWidget {
  final String departmentId;

  const StaffWaitingScreen({super.key, required this.departmentId});

  @override
  Widget build(BuildContext context) {
    // [상태관리] [흐름:통역통화 1] ChangeNotifierProvider(create: StaffWaitingViewModel..start(locale))
    // start → CallRepository.watchIncoming(where + snapshots) 구독 → requests 갱신 → notifyListeners
    // [시험:Q10] StaffWaitingViewModel..start(kAppLang): CallRepository.watchIncoming(departmentId)(Firestore where + snapshots)를 listen
    return ChangeNotifierProvider(
      create: (context) => StaffWaitingViewModel(
        calls: context.read<CallRepository>(),
        contacts: context.read<ContactRepository>(),
        departmentId: departmentId,
      )..start(kAppLang),
      child: const _WaitingBody(),
    );
  }
}

/// 담당자 대기 화면 본문: 요청 목록(vm.requests)과 [받기] 버튼
class _WaitingBody extends StatelessWidget {
  const _WaitingBody();

  /// [흐름:통역통화 2] [받기]: vm.accept(callId) → CallRepository.accept(status 'talking') → CallScreen(role: 'staff')
  /// 이전 단계: [흐름:통역통화 1] 요청 목록 → 다음 단계: [흐름:통역통화 3] CallScreen
  /// [시험:Q10] [받기] → _WaitingBody._accept(context, request) → StaffWaitingViewModel.accept → Navigator.push(CallScreen(role: 'staff'))
  Future<void> _accept(BuildContext context, CallRoom request) async {
    const locale = kAppLang; // [시연 고정] 담당자 폰은 한국어
    // [비동기] [상태관리] read로 ViewModel 호출, 수락 성공 여부 bool
    // [시험:Q10] StaffWaitingViewModel.accept(callId, locale) → CallRepository.accept(트랜잭션, status: 'talking')
    final accepted = await context.read<StaffWaitingViewModel>().accept(request.id, locale);
    // [비동기] StatelessWidget이라 State.mounted 대신 context.mounted로 확인
    if (!context.mounted || !accepted) return; // await 뒤 mounted 확인
    // [화면이동] 생성자로 callId(request.id), role: 'staff' 전달. 통화가 끝나면 CallScreen이 값 없이 pop → 이 대기 화면으로 복귀
    // [시험:Q10] 수락 성공(true)이면 Navigator.push(CallScreen(callId: request.id, role: 'staff'))
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CallScreen(callId: request.id, role: 'staff')),
    );
  }

  /// [수업:3장 레이아웃] 위젯 트리: Scaffold(AppBar + 부서명 bottom) > ListView[진행 바, 오류 Text, 빈 목록 안내(Column), 요청마다 Card(ListTile + [받기] FilledButton)]
  /// 상태별 표시: isAccepting → 진행 바 / requests가 비면 "요청 기다리는 중" / 있으면 요청 카드
  @override
  Widget build(BuildContext context) {
    const locale = kAppLang; // [시연 고정] 담당자 폰은 한국어
    final strings = AppStrings(locale);
    // [상태관리] [수업:8장 실시간통신] watch: Firestore snapshots로 requests가 바뀔 때마다 목록 재빌드
    // [시험:Q10][시험:Q43] context.watch<StaffWaitingViewModel>(): 새 요청이 오면(notifyListeners) 목록을 다시 그린다
    final vm = context.watch<StaffWaitingViewModel>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text(strings.staffWaitingTitle),
        bottom: vm.department == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(24),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    vm.department!.department.resolve(locale),
                    style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                  ),
                ),
              ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (vm.isAccepting) const LinearProgressIndicator(),
          if (vm.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(vm.errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (vm.requests.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 80),
              child: Column(
                children: [
                  const Icon(Icons.phone_in_talk_outlined, size: 56, color: AppTheme.textSecondary),
                  const SizedBox(height: 12),
                  Text(strings.waitingForCalls, style: const TextStyle(color: AppTheme.textSecondary)),
                ],
              ),
            ),
          for (final request in vm.requests)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                title: Text(strings.incomingCallTitle, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(strings.languagePairFor(request.studentLang)),
                trailing: FilledButton(
                  // [흐름:통역통화 2] [받기] → _accept(). 수락 처리 중에는 비활성화(중복 수락 방지)
                  // [시험:Q10] [받기] 버튼 onPressed: 수락 중이면 null, 아니면 _accept(context, request)
                  onPressed: vm.isAccepting ? null : () => _accept(context, request),
                  child: Text(strings.acceptCall),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
