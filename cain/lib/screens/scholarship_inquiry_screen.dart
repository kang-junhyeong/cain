// ===== [구조] scholarship_inquiry_screen.dart =====
// 역할: 학생이 장학금 공지 URL로 담당 부서를 찾고, 통역 통화를 요청하는 화면(장면 01).
// 계층: View
// 누가 나를 쓰나: home_screen.dart _ScholarshipCallCard (Navigator.push)
// 내가 쓰는 것: ScholarshipInquiryViewModel, ScholarshipRepository·ContactRepository·CallRepository·FormRepository(read로 ViewModel에 주입), ProfileViewModel, kStudentLang(영어 고정), CallScreen, url_launcher
// 관련 흐름: [흐름:장학금문의 1] [흐름:장학금문의 2] [흐름:장학금문의 3] [흐름:장학금문의 4] [흐름:장학금문의 5]
// 수업 개념: [수업:2장 Dart] [수업:3장 레이아웃] [수업:4장 상태관리] [수업:7장 Provider MVVM]
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../repositories/call_repository.dart';
import '../repositories/contact_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/scholarship_repository.dart';
import '../viewmodels/profile_view_model.dart';
import '../viewmodels/scholarship_inquiry_view_model.dart';
import 'call_screen.dart';

/// 장면 01: 학생이 장학금 문의(통역 통화)를 요청한다.
/// [구조] StatelessWidget: ViewModel을 만들어 _InquiryBody에 내려주는 껍데기
/// [흐름:장학금문의 1] home_screen.dart _ScholarshipCallCard에서 Navigator.push로 열린다 (생성자 인자 없음)
/// 결과: 통화 쪽에서 'home'이 돌아오면 pop(context, 'home')
class ScholarshipInquiryScreen extends StatelessWidget {
  const ScholarshipInquiryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // 7장: ChangeNotifierProvider(create:)로 ViewModel 수명을 화면에 맞춤
    // [상태관리] [흐름:장학금문의 2] ChangeNotifierProvider(create): 화면이 열릴 때 ScholarshipInquiryViewModel 생성, 닫히면 dispose
    // Repository 4개는 main의 MultiProvider에 등록된 것을 context.read로 주입
    return ChangeNotifierProvider(
      create: (context) => ScholarshipInquiryViewModel(
        scholarships: context.read<ScholarshipRepository>(),
        contacts: context.read<ContactRepository>(),
        calls: context.read<CallRepository>(),
        forms: context.read<FormRepository>(),
      ),
      child: const _InquiryBody(),
    );
  }
}

class _InquiryBody extends StatefulWidget {
  const _InquiryBody();

  @override
  State<_InquiryBody> createState() => _InquiryBodyState();
}

class _InquiryBodyState extends State<_InquiryBody> {
  // [입력검증] [수업:4장 상태관리] 요청 메모 최대 300자, Form 키, URL·요청 TextEditingController
  static const _maxLength = 300;
  final _formKey = GlobalKey<FormState>();
  final _urlCtrl = TextEditingController();
  final _requestCtrl = TextEditingController();

  /// [수업:4장 상태관리] dispose: 컨트롤러 2개 정리
  @override
  void dispose() {
    _urlCtrl.dispose();
    _requestCtrl.dispose();
    super.dispose();
  }

  /// [흐름:장학금문의 2] [부서 찾기] 버튼: Form validate → vm.lookup(url, locale)
  /// 이전 단계: [흐름:장학금문의 1] 화면 진입 → 다음 단계: [흐름:장학금문의 3] ScholarshipInquiryViewModel.lookup()
  /// [시험:Q08] [Find the office] 버튼 → _InquiryBodyState._lookup() → ScholarshipInquiryViewModel.lookup(url, locale)
  Future<void> _lookup() async {
    // 4주차 Form + validator
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    const locale = kStudentLang; // [시연 고정] 앱 언어 대신 영어
    // [비동기] [상태관리] read로 ViewModel 호출. 결과(scholarship·contact·errorMessage)는 build의 watch가 받아 _ResultCard로 표시
    // [시험:Q08] lookup 안에서 ScholarshipRepository.findByUrl → ContactRepository.getById 순서로 부른다
    await context.read<ScholarshipInquiryViewModel>().lookup(_urlCtrl.text, locale);
  }

  /// [흐름:장학금문의 4] [흐름:장학금문의 5] [통화 요청] 버튼: vm.startCall → callId를 받으면 CallScreen으로 이동
  /// 이전 단계: [흐름:장학금문의 3] lookup() 결과 카드 → 다음 단계: [흐름:통역통화 3] CallScreen
  /// [시험:Q09] [Start interpreted call] 버튼 → _InquiryBodyState._startCall()
  Future<void> _startCall() async {
    const locale = kStudentLang; // [시연 고정] 앱 언어 대신 영어
    // [상태관리] 시연용 학생 프로필(앱 전체 ProfileViewModel) → 신청서 초기값(FormRepository.initFromProfile)에 쓰인다
    final profile = context.read<ProfileViewModel>().profile;
    // [비동기] [흐름:장학금문의 4] startCall: CallRepository.createCall(status 'calling') → FormRepository.initFromProfile. 실패하면 null
    // [시험:Q09][시험:Q26] ScholarshipInquiryViewModel.startCall(locale, profile): createCall → initFromProfile(인적사항 6칸, source 'profile')
    final callId = await context.read<ScholarshipInquiryViewModel>().startCall(locale, profile);
    if (!mounted || callId == null) return; // await 뒤 mounted 확인
    // 4주차: Navigator.push(MaterialPageRoute) + 생성자 전달, pop 결과 'home'은 위로 전달
    // [화면이동] [흐름:장학금문의 5] 생성자로 callId, role: 'student' 전달. pop으로 String('home')을 돌려받는다
    // [시험:Q09] Navigator.push<String>(CallScreen(callId: callId, role: 'student'))
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => CallScreen(callId: callId, role: 'student')),
    );
    if (!mounted) return;
    // [화면이동] 'home'이면 이 화면도 pop(context, 'home')으로 위(HomeScreen)에 전달
    // [시험:Q09] 'home'을 돌려받으면 Navigator.pop(context, 'home')으로 HomeScreen까지 전달
    if (result == 'home') Navigator.pop(context, 'home');
  }

  /// [비동기] 연락처 출처(officialUrl)를 외부 브라우저로 연다 (url_launcher)
  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// [수업:3장 레이아웃] 위젯 트리: Scaffold(AppBar) > ListView[Form(Column[URL TextFormField, 요청 TextFormField]), [부서 찾기] 버튼, 진행 바, 오류 Text, _ResultCard + [통화 요청] 버튼]
  /// 상태별 표시: isLoading·isStarting → LinearProgressIndicator / errorMessage → 오류 문구 / scholarship·contact가 있으면 결과 카드
  @override
  Widget build(BuildContext context) {
    const locale = kStudentLang; // [시연 고정] 앱 언어 대신 영어
    const strings = AppStrings(locale);
    // [상태관리] watch: ViewModel이 notifyListeners할 때마다 재빌드
    // [시험:Q43] context.watch: notifyListeners마다 build 재실행 (버튼 콜백 안에서는 context.read)
    final vm = context.watch<ScholarshipInquiryViewModel>();
    // [비동기] 조회 중·통화 생성 중에는 버튼을 막는다
    final busy = vm.isLoading || vm.isStarting;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(strings.inquiryTitle)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Form(
            key: _formKey,
            child: Column(
              children: [
                // [시험:Q36] 장학금 공지 URL 칸: validator 없음
                TextFormField(
                  controller: _urlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(labelText: strings.noticeUrlLabel, hintText: strings.noticeUrlHint),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _requestCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: strings.requestLabel, hintText: strings.requestHint),
                  // [입력검증] 요청 메모 300자 초과 차단 (URL 칸에는 validator가 없다)
                  // [시험:Q36] validator ①: 요청 메모 trim 길이가 300자(_maxLength) 초과면 requestTooLong 문구. 빈 값은 허용
                  validator: (value) {
                    if ((value ?? '').trim().length > _maxLength) return strings.requestTooLong(_maxLength);
                    return null;
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            // [시험:Q08] [Find the office] 버튼 onPressed: 조회·통화 생성 중(busy)이면 null(비활성), 아니면 _lookup
            onPressed: busy ? null : _lookup,
            icon: const Icon(Icons.search),
            label: Text(strings.findDepartment),
          ),
          if (busy) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (vm.errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(vm.errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          // [흐름:장학금문의 3] lookup 성공 → 결과 카드와 [통화 요청] 버튼 표시
          if (vm.scholarship != null && vm.contact != null) ...[
            const SizedBox(height: 20),
            _ResultCard(
              strings: strings,
              scholarshipName: vm.scholarship!.name.resolve(locale),
              deadline: vm.scholarship!.deadline.toLocal(),
              department: vm.contact!.department.resolve(locale),
              phone: vm.contact!.phone,
              officialUrl: vm.contact!.officialUrl,
              request: _requestCtrl.text.trim(),
              onOpenUrl: _openUrl,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              // [흐름:장학금문의 4] [통화 요청] → _startCall()
              // [시험:Q09] [Start interpreted call] 버튼 onPressed → _startCall
              onPressed: busy ? null : _startCall,
              icon: const Icon(Icons.call),
              label: Text(strings.startInterpretCall),
            ),
          ],
        ],
      ),
    );
  }
}

/// 결과 카드: 장학금 이름 · 담당 부서 · 연락처 출처 · 통역 언어
/// [수업:2장 Dart] 표시 값과 onOpenUrl 콜백을 생성자로 받는 StatelessWidget
class _ResultCard extends StatelessWidget {
  final AppStrings strings;
  final String scholarshipName;
  final DateTime deadline;
  final String department;
  final String phone;
  final String? officialUrl;
  final String request;
  final Future<void> Function(String url) onOpenUrl;

  const _ResultCard({
    required this.strings,
    required this.scholarshipName,
    required this.deadline,
    required this.department,
    required this.phone,
    required this.officialUrl,
    required this.request,
    required this.onOpenUrl,
  });

  /// [수업:3장 레이아웃] 위젯 트리: Container > Column[_row(장학금), _row(마감), _row(부서·번호), 출처 링크, _row(통역 언어), _row(요청)]
  @override
  Widget build(BuildContext context) {
    String two(int n) => n.toString().padLeft(2, '0');
    final deadlineText =
        '${deadline.year}-${two(deadline.month)}-${two(deadline.day)} ${two(deadline.hour)}:${two(deadline.minute)}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _row(strings.scholarshipLabel, scholarshipName),
          _row(strings.deadlineLabel, deadlineText),
          // 데모 연락처: 번호는 숫자만 저장하고 '(시연용)'은 화면 문구로만 붙인다
          _row(strings.departmentLabel, '$department\n$phone (${strings.demoLabel})'),
          if (officialUrl != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strings.contactSourceLabel, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  GestureDetector(
                    onTap: () => onOpenUrl(officialUrl!),
                    child: Text(
                      officialUrl!,
                      style: const TextStyle(color: AppTheme.primary, decoration: TextDecoration.underline),
                    ),
                  ),
                ],
              ),
            ),
          _row(strings.interpretLanguage, strings.languagePair),
          if (request.isNotEmpty) _row(strings.requestLabel, request),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 15, color: AppTheme.textPrimary)),
        ],
      ),
    );
  }
}
