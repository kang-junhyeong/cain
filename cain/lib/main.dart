// ===== [구조] main.dart =====
// 역할: 앱 시작점. Firebase 초기화, Demo/Api Repository 선택, MultiProvider 등록, 첫 화면 상태 분기를 맡는다.
// 계층: 앱 진입점
// 누가 나를 쓰나: Flutter 실행기(flutter run --dart-define-from-file=env.json)
// 내가 쓰는 것: ProfileViewModel, 각 Repository(Local/Demo/Api/Firebase), AiTextService, VoiceService, CloudCallService, FormFillService, StaffWaitingScreen, HomeScreen, AppTheme, AppStrings
// 관련 흐름: [흐름:앱시작 1] [흐름:앱시작 2] [흐름:앱시작 3] [흐름:앱시작 4] [흐름:앱시작 5]
// 수업 개념: [수업:2장 Dart] [수업:4장 상태관리] [수업:6장 비동기HTTP] [수업:7장 Provider MVVM] [수업:10장 Firebase]
//
// [시연 고정] 역할은 실행할 때 정한다 (가입·역할 선택 화면 없음)
//   학생 폰:   flutter run --dart-define-from-file=env.json
//   담당자 폰: flutter run --dart-define-from-file=env.json --dart-define=CAIN_ROLE=staff
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app_strings.dart';
import 'app_theme.dart';
import 'config/firebase_config.dart';
import 'repositories/api_analysis_repository.dart';
import 'repositories/api_form_repository.dart';
import 'repositories/api_stt_repository.dart';
import 'repositories/local_script_repository.dart';
import 'repositories/script_analysis_repository.dart';
import 'repositories/script_repository.dart';
import 'repositories/script_stt_repository.dart';
import 'repositories/script_translation_repository.dart';
import 'repositories/script_voice_repository.dart';
import 'repositories/api_translation_repository.dart';
import 'repositories/api_voice_repository.dart';
import 'repositories/call_repository.dart';
import 'repositories/contact_repository.dart';
import 'repositories/conversation_analysis_repository.dart';
import 'repositories/demo_analysis_repository.dart';
import 'repositories/demo_form_repository.dart';
import 'repositories/demo_notice_repository.dart';
import 'repositories/firestore_notice_repository.dart';
import 'services/notice_service.dart';
import 'repositories/demo_scholarship_repository.dart';
import 'repositories/demo_translation_repository.dart';
import 'repositories/firebase_call_repository.dart';
import 'repositories/form_repository.dart';
import 'repositories/demo_voice_repository.dart';
import 'repositories/glossary_repository.dart';
import 'repositories/notice_repository.dart';
import 'repositories/local_service_repository.dart';
import 'repositories/profile_repository.dart';
import 'repositories/scholarship_repository.dart';
import 'repositories/service_repository.dart';
import 'repositories/stt_repository.dart';
import 'repositories/translation_repository.dart';
import 'repositories/voice_repository.dart';
import 'screens/home_screen.dart';
import 'screens/staff_waiting_screen.dart';
import 'services/ai_text_service.dart';
import 'services/cloud_call_service.dart';
import 'services/form_fill_service.dart';
import 'services/live_stt_service.dart';
import 'services/voice_service.dart';
import 'viewmodels/profile_view_model.dart';

// [흐름:앱시작 1] [비동기] main(): 앱에서 가장 먼저 실행된다.
// - ensureInitialized → await Firebase.initializeApp → bool.fromEnvironment로 Demo/Api Repository 선택
// - 이전 단계: 없음(앱 실행) → 다음 단계: runApp(MultiProvider) [흐름:앱시작 2]
// [수업:6장 비동기HTTP] Future<void> + async/await, [수업:7장 Provider MVVM] Repository 교체
// 10장 28쪽: Firebase는 runApp 전에 초기화한다.
Future<void> main() async {
  // runApp 전에 await를 쓰려면 Flutter 엔진 바인딩을 먼저 준비해야 한다.
  WidgetsFlutterBinding.ensureInitialized();
  // [비동기] [통신] Firebase 초기화가 끝날 때까지 기다린다 (Firestore·익명 로그인 사용 준비)
  await Firebase.initializeApp(options: firebaseOptions);

  // [수업:2장 Dart] 타입은 abstract(ServiceRepository), 실제 객체는 구현(LocalServiceRepository)
  // 홈 화면의 서비스 카드 목록(services.json)을 읽는다
  final ServiceRepository serviceRepository = LocalServiceRepository();
  // [통신] Firestore·Firebase Auth 접근을 맡는 Service 하나를 여러 Repository가 함께 쓴다.
  final cloudCallService = CloudCallService();
  // [시연 고정] 실행할 때 정한 역할(kAppRole)의 시연용 프로필을 돌려준다
  final profileRepository =
      ProfileRepository(service: cloudCallService, role: kAppRole);
  // 기획서 1-2: CallRepository는 Demo 없이 Firestore 구현만, ScholarshipRepository는 Demo만
  final CallRepository callRepository =
      FirebaseCallRepository(service: cloudCallService);
  final ScholarshipRepository scholarshipRepository =
      DemoScholarshipRepository();
  // 실제 통역이 기본이다. 키 누락은 오류로 표시하고 모의 응답으로 숨기지 않는다.
  // 모의 모드는 --dart-define=CAIN_DEMO=true로 명시한 경우에만 사용한다.
  const demoMode = bool.fromEnvironment('CAIN_DEMO', defaultValue: false);

  // [흐름:요구사항분석 1] 신청서 칸 채우기: CAIN_FORM=api(기본) → AI 대화 분석 + 병합(ApiFormRepository)
  //   CAIN_FORM=demo → 이전과 같은 키워드 규칙(DemoFormRepository)
  // 분석 자체는 CAIN_DEMO=true면 키워드 Demo(DemoAnalysisRepository), 아니면 Gemini(ApiAnalysisRepository)
  // [흐름:공지수집 3] 공지: CAIN_NOTICE=firestore(기본) → 크롤러가 채운 Firestore notices, demo → assets/data/notices_demo.json 3건
  final NoticeRepository noticeRepository = kNoticeMode == 'demo'
      ? DemoNoticeRepository()
      : FirestoreNoticeRepository(NoticeService());
  final GlossaryRepository glossaryRepository = LocalGlossaryRepository();
  // [시연 고정] [흐름:시나리오 1] CAIN_SCRIPT=true|auto면 대본(assets/demo/script.json)을 읽는 저장소를 함께 쓴다
  final ScriptRepository scriptRepository = LocalScriptRepository();
  final scriptThreshold = double.tryParse(kScriptMatch) ?? 0.5;
  final ConversationAnalysisRepository analysisRepository = kScript
      ? ScriptAnalysisRepository(scriptRepository, threshold: scriptThreshold) // 대본 순서대로 칸·카드
      : demoMode
          ? const DemoAnalysisRepository()
          : ApiAnalysisRepository(AiTextService());
  final FormRepository formRepository = kAiForm
      ? ApiFormRepository(
          service: cloudCallService,
          fill: FormFillService(),
          analysis: analysisRepository,
          notices: noticeRepository,
          glossary: glossaryRepository)
      : DemoFormRepository(service: cloudCallService, fill: FormFillService());

  // [흐름:통역통화 5] 받아쓰기: CAIN_STT=live(기본) → Gemini Live 연속 스트림(LiveSttRepository)
  //   CAIN_STT=device → CallScreen이 이 Repository를 넘기지 않아 CallViewModel이 기존 SpeechService를 그대로 쓴다
  //   CAIN_SCRIPT=auto → 마이크 없이 대본 대사를 흘려보내는 ScriptSttRepository
  final SttRepository sttRepository = kScriptAuto
      ? ScriptSttRepository(scriptRepository, role: kAppRole)
      : LiveSttRepository(service: LiveSttService(), glossary: glossaryRepository);
  final TranslationRepository realTranslation = demoMode
      ? const DemoTranslationRepository()
      : ApiTranslationRepository(AiTextService());
  final voiceService = VoiceService(); // 재생기 1개를 실제 TTS와 대본 음성 파일이 함께 쓴다
  final VoiceRepository realVoice = demoMode
      ? DemoVoiceRepository() // 소리 없이 글자 수만큼 대기 후 '재생 완료'
      : ApiVoiceRepository(voiceService); // [강의 밖] AI 음성 + audioplayers
  // [시연 고정] [흐름:시나리오 2·3] 대본 문장이면 대본 번역문·미리 만든 음성 파일, 아니면 위의 실제 구현으로
  final TranslationRepository translationRepository = kScript
      ? ScriptTranslationRepository(scriptRepository, realTranslation, threshold: scriptThreshold)
      : realTranslation;
  final VoiceRepository voiceRepository =
      kScript ? ScriptVoiceRepository(scriptRepository, voiceService, realVoice) : realVoice;

  // [흐름:앱시작 2] [상태관리] runApp(MultiProvider): 앱 전체에서 쓸 객체를 위젯 트리 맨 위에 등록한다.
  // - 이전 단계: main()의 Repository 선택 [흐름:앱시작 1] → 다음 단계: _StartScreen.build() [흐름:앱시작 3]
  // [수업:7장 Provider MVVM] ChangeNotifierProvider(ViewModel) + Provider<T>.value(Repository 공유)
  runApp(
    MultiProvider(
      providers: [
        // [상태관리] Repository는 Provider<T>.value로 공유 → 화면·ViewModel은 context.read<T>()로만 가져온다.
        Provider<ServiceRepository>.value(value: serviceRepository),
        Provider<ContactRepository>.value(value: ContactRepository()),
        Provider<TranslationRepository>.value(value: translationRepository),
        Provider<VoiceRepository>.value(value: voiceRepository),
        Provider<ProfileRepository>.value(value: profileRepository),
        Provider<CallRepository>.value(value: callRepository),
        Provider<ScholarshipRepository>.value(value: scholarshipRepository),
        Provider<FormRepository>.value(value: formRepository),
        Provider<NoticeRepository>.value(value: noticeRepository),
        Provider<GlossaryRepository>.value(value: glossaryRepository),
        Provider<SttRepository>.value(value: sttRepository),
        // [상태관리] [흐름:앱시작 4] ProfileViewModel은 처음 watch될 때 create가 실행되어 load() 시작
        // - context.read<ProfileRepository>()로 Repository를 넘기고, 앱 언어(kAppLang)로 오류 문구를 만든다.
        ChangeNotifierProvider(
          create: (context) =>
              ProfileViewModel(repository: context.read<ProfileRepository>())
                ..load(kAppLang),
        ),
      ],
      child: const CainApp(),
    ),
  );
}

/// [구조] CainApp: MaterialApp 하나. home은 _StartScreen 하나뿐이다 (named route 미사용).
/// [수업:4장 상태관리] 화면 이동은 각 화면의 Navigator.push로만 한다.
class CainApp extends StatelessWidget {
  const CainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cain',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const _StartScreen(),
    );
  }
}

/// [구조] [상태관리] _StartScreen: MaterialApp의 home. 상태를 보고 첫 화면을 고르는 분기 위젯
/// [흐름:앱시작 3] [흐름:앱시작 4] [흐름:앱시작 5]
/// ProfileViewModel 상태(익명 로그인 + 시연용 프로필)에 따라 첫 화면을 고른다.
class _StartScreen extends StatelessWidget {
  const _StartScreen();

  // [흐름:앱시작 3] [흐름:앱시작 5] build(): 상태에 따라 반환할 화면 하나를 고른다 (Navigator 이동 없음).
  // - 이전 단계: ProfileViewModel.load()의 notifyListeners
  // - 다음 단계: StaffWaitingScreen / HomeScreen
  // [수업:7장 Provider MVVM] context.watch: 값이 바뀌면 이 build가 다시 실행된다.
  @override
  Widget build(BuildContext context) {
    const strings = AppStrings(kAppLang);
    // [상태관리] [흐름:앱시작 4] watch<ProfileViewModel>: 처음 읽는 순간 create → load() → ProfileRepository.load()
    final profileVm = context.watch<ProfileViewModel>();

    // [비동기] [흐름:앱시작 4] 익명 로그인 중 → 로딩 표시
    if (!profileVm.isLoaded || profileVm.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // [흐름:앱시작 5] [비동기] 로그인 실패 → 오류 문구 + 다시 시도 버튼(profileVm.load 재호출)
    final profile = profileVm.profile;
    if (profileVm.loadFailed || profile == null) {
      return _LoadErrorView(
        message: profileVm.errorMessage ?? strings.profileLoadFailed,
        retryLabel: strings.retry,
        onRetry: () => profileVm.load(kAppLang),
      );
    }
    // [흐름:앱시작 5] 담당자는 통화 요청 대기 화면을 홈으로 쓴다 (화면 이동이 아닌 상태 분기)
    if (profile.role == 'staff' && profile.departmentId != null) {
      return StaffWaitingScreen(departmentId: profile.departmentId!);
    }
    // [흐름:앱시작 5] 학생 → HomeScreen
    return const HomeScreen();
  }
}

/// [흐름:앱시작 5] [비동기] message·retryLabel·onRetry를 생성자로 받는 오류 화면
/// [수업:2장 Dart] 명명된 매개변수(required) + 콜백(VoidCallback)
/// 익명 로그인 실패: 오류 문구 + 다시 시도
class _LoadErrorView extends StatelessWidget {
  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  const _LoadErrorView({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  // [수업:3장 레이아웃] Scaffold > SafeArea > Center > Padding > Column(아이콘, 문구, 다시 시도 버튼)
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off,
                    size: 48, color: AppTheme.textSecondary),
                const SizedBox(height: 16),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                ElevatedButton(onPressed: onRetry, child: Text(retryLabel)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
