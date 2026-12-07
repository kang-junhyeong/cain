// ===== [구조] main.dart =====
// 역할: 앱 시작점. Firebase 초기화, Demo/Api/Script Repository 선택(실행 옵션 스위치), MultiProvider 등록, 첫 화면 상태 분기를 맡는다.
// 계층: 앱 진입점
// 누가 나를 쓰나: Flutter 실행기(flutter run --dart-define-from-file=env.json)
// 내가 쓰는 것: ProfileViewModel, 각 Repository(Local/Demo/Api/Firebase/Firestore/Script/Fallback·Device·Live Stt, Contact·Notice·Glossary·Profile),
//              AiTextService, VoiceService, CloudCallService, FormFillService, NoticeService, LiveSttService, FileMicService, SpeechService, AssetAudioService,
//              StaffWaitingScreen, HomeScreen, AppTheme, AppStrings(kAppRole·kAppLang·kScriptOn 등 스위치 상수)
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
import 'repositories/device_stt_repository.dart';
import 'repositories/fallback_stt_repository.dart';
import 'repositories/script_analysis_repository.dart';
import 'repositories/script_repository.dart';
import 'repositories/script_stt_repository.dart';
import 'repositories/script_translation_repository.dart';
import 'repositories/script_voice_repository.dart';
import 'services/asset_audio_service.dart';
import 'services/speech_service.dart';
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
import 'services/file_mic_service.dart';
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
  // [시험:Q04] CAIN_DEMO 스위치는 app_strings.dart가 아니라 여기 main()의 지역 상수 demoMode (bool.fromEnvironment)
  const demoMode = bool.fromEnvironment('CAIN_DEMO', defaultValue: false);

  // [흐름:요구사항분석 1] 신청서 칸 채우기: CAIN_FORM=api(기본) → AI 대화 분석 + 병합(ApiFormRepository)
  //   CAIN_FORM=demo → 이전과 같은 키워드 규칙(DemoFormRepository)
  // 분석 자체는 CAIN_DEMO=true면 키워드 Demo(DemoAnalysisRepository), 아니면 Gemini(ApiAnalysisRepository)
  // [흐름:공지수집 3] 공지: CAIN_NOTICE=demo(기본) → assets/data/notices_demo.json 3건, firestore → 크롤러가 채운 Firestore notices
  // [시연 고정] 기본값 demo: Firestore notices는 규칙 미배포면 permission-denied (읽기 실패해도 분석은 빈 목록으로 계속)
  final NoticeRepository noticeRepository = kNoticeMode == 'firestore'
      ? FirestoreNoticeRepository(NoticeService())
      : DemoNoticeRepository();
  final GlossaryRepository glossaryRepository = LocalGlossaryRepository();
  // [시연 고정] [흐름:시연대본 1] CAIN_SCRIPT=true|auto: 시연 대본(assets/demo/script.json). 같은 계약의 Script 구현으로 바꿔 끼운다
  // [시험:Q47] 대본(assets/demo/script.json)을 읽는 LocalScriptRepository 하나를 Script 구현들이 함께 쓴다
  final ScriptRepository scriptRepository = LocalScriptRepository();
  // [시험:Q47] 칸 값 분석: B모드(kScriptOn) ScriptAnalysisRepository / 실제 ApiAnalysisRepository(Gemini) / CAIN_DEMO면 DemoAnalysisRepository
  final ConversationAnalysisRepository analysisRepository = kScriptOn
      ? ScriptAnalysisRepository(script: scriptRepository) // 대본 순서대로 칸 값·카드 (AI 아님)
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
  //   Live 첫 연결이 실패하면 FallbackSttRepository가 바로 폰 음성 인식(DeviceSttRepository)으로 바꾼다 (화면 한 줄 표시)
  //   CAIN_STT=device → CallScreen이 이 Repository를 넘기지 않아 CallViewModel이 기존 SpeechService를 그대로 쓴다
  //   CAIN_SCRIPT=auto → 마이크 없이 대본 대사를 자막처럼 흘려보내는 ScriptSttRepository
  final SttRepository sttRepository = kScriptAuto
      ? ScriptSttRepository(script: scriptRepository)
      : FallbackSttRepository(
          // [자체 테스트 전용] CAIN_MIC=file이면 마이크 대신 대사 음성 파일 (기본 off: 실제 마이크)
          primary: LiveSttRepository(
              service: LiveSttService(fileMic: kFileMic ? FileMicService() : null), glossary: glossaryRepository),
          fallback: DeviceSttRepository(SpeechService()),
        );
  // 실제 구현 (CAIN_SCRIPT=true에서는 대본에 없는 말을 이 구현이 처리한다)
  // auto는 네트워크 없이 돌도록 Demo를 대체 경로로 쓴다
  // [시험:Q47] 실제 모드 구현: ApiTranslationRepository(AiTextService)·ApiVoiceRepository(VoiceService) = Gemini
  final TranslationRepository realTranslation = demoMode || kScriptAuto
      ? const DemoTranslationRepository()
      : ApiTranslationRepository(AiTextService());
  final VoiceRepository realVoice = demoMode || kScriptAuto
      ? DemoVoiceRepository() // 소리 없이 글자 수만큼 대기 후 '재생 완료'
      : ApiVoiceRepository(VoiceService()); // [강의 밖] AI 음성 + audioplayers
  // [시연 고정] [흐름:시연대본 2] [흐름:시연대본 3] 대본 문장이면 대본 번역문·음성 파일, 아니면 위 실제 구현
  // [시험:Q06][시험:Q47] 계약 TranslationRepository에 B모드(kScriptOn)면 ScriptTranslationRepository(대본 문장이면 대본 번역, 아니면 fallback=realTranslation)를 끼운다. VM은 계약 타입만 안다
  final TranslationRepository translationRepository = kScriptOn
      ? ScriptTranslationRepository(script: scriptRepository, fallback: realTranslation)
      : realTranslation;
  // [시험:Q47] 음성: B모드면 ScriptVoiceRepository(미리 만든 음성 파일, AssetAudioService), 대본에 없는 말은 fallback=realVoice
  final VoiceRepository voiceRepository = kScriptOn
      ? ScriptVoiceRepository(script: scriptRepository, files: AssetAudioService(), fallback: realVoice)
      : realVoice;

  // [흐름:앱시작 2] [상태관리] runApp(MultiProvider): 앱 전체에서 쓸 객체를 위젯 트리 맨 위에 등록한다.
  // - 이전 단계: main()의 Repository 선택 [흐름:앱시작 1] → 다음 단계: _StartScreen.build() [흐름:앱시작 3]
  // [수업:7장 Provider MVVM] ChangeNotifierProvider(ViewModel) + Provider<T>.value(Repository 공유)
  // [시험:Q03][시험:Q43] 앱 전체 등록 위치: main()의 runApp(MultiProvider(...))
  runApp(
    // [시험:Q05] 4계층: View(lib/screens/, lib/widgets/) → ViewModel(lib/viewmodels/) → Repository(lib/repositories/, abstract 계약 + 구현) → Service(lib/services/, 외부 통신). 여기서 Repository를 계약 타입으로 등록한다
    MultiProvider(
      providers: [
        // [상태관리] Repository는 Provider<T>.value로 공유 → 화면·ViewModel은 context.read<T>()로만 가져온다.
        // [시험:Q03][시험:Q43] Repository 공유: Provider<T>.value(value: 구현 객체)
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
        Provider<ScriptRepository>.value(value: scriptRepository), // [시연 고정] 통화 화면: 마지막 대사 뒤 자동 종료 판단
        // [상태관리] [흐름:앱시작 4] ProfileViewModel은 처음 watch될 때 create가 실행되어 load() 시작
        // - context.read<ProfileRepository>()로 Repository를 넘기고, 앱 언어(kAppLang)로 오류 문구를 만든다.
        // [시험:Q03][시험:Q43] 전역 ViewModel: ChangeNotifierProvider(create: (context) => ProfileViewModel(...)..load(kAppLang))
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
/// [시험:Q12] named route 없음: routes·onGenerateRoute·pushNamed를 쓰지 않는다
class CainApp extends StatelessWidget {
  const CainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cain',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // [시험:Q01][시험:Q12] 앱을 켜면 처음 그려지는 위젯: MaterialApp(home: const _StartScreen()) 하나뿐 (routes 없음)
      home: const _StartScreen(),
    );
  }
}

/// [구조] [상태관리] _StartScreen: MaterialApp의 home. 상태를 보고 첫 화면을 고르는 분기 위젯
/// [흐름:앱시작 3] [흐름:앱시작 4] [흐름:앱시작 5]
/// ProfileViewModel 상태(익명 로그인 + 시연용 프로필)에 따라 첫 화면을 고른다.
/// [시험:Q01][시험:Q02] 첫 위젯 _StartScreen: 로딩 / _LoadErrorView / StaffWaitingScreen / HomeScreen 중 하나를 고르는 상태 분기
class _StartScreen extends StatelessWidget {
  const _StartScreen();

  // [흐름:앱시작 3] [흐름:앱시작 5] build(): 상태에 따라 반환할 화면 하나를 고른다 (Navigator 이동 없음).
  // - 이전 단계: ProfileViewModel.load()의 notifyListeners
  // - 다음 단계: StaffWaitingScreen / HomeScreen
  // [수업:7장 Provider MVVM] context.watch: 값이 바뀌면 이 build가 다시 실행된다.
  // [시험:Q01][시험:Q02] _StartScreen.build(): Navigator 이동이 아니라 ProfileViewModel 상태를 보고 반환할 위젯 하나를 고른다
  @override
  Widget build(BuildContext context) {
    const strings = AppStrings(kAppLang);
    // [상태관리] [흐름:앱시작 4] watch<ProfileViewModel>: 처음 읽는 순간 create → load() → ProfileRepository.load()
    // [시험:Q02][시험:Q43] context.watch로 ProfileViewModel 상태를 구독한다 (notifyListeners → build 다시 실행)
    final profileVm = context.watch<ProfileViewModel>();

    // [비동기] [흐름:앱시작 4] 익명 로그인 중 → 로딩 표시
    if (!profileVm.isLoaded || profileVm.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // [흐름:앱시작 5] [비동기] 로그인 실패 → 오류 문구 + 다시 시도 버튼(profileVm.load 재호출)
    final profile = profileVm.profile;
    if (profileVm.loadFailed || profile == null) {
      // [시험:Q02][시험:Q44] 프로필(익명 로그인) 실패 → _LoadErrorView: 오류 문구(errorMessage ?? profileLoadFailed) + [다시 시도]
      return _LoadErrorView(
        message: profileVm.errorMessage ?? strings.profileLoadFailed,
        retryLabel: strings.retry,
        onRetry: () => profileVm.load(kAppLang),
      );
    }
    // [흐름:앱시작 5] 담당자는 통화 요청 대기 화면을 홈으로 쓴다 (화면 이동이 아닌 상태 분기)
    if (profile.role == 'staff' && profile.departmentId != null) {
      // [시험:Q01][시험:Q02] 담당자 → StaffWaitingScreen(lib/screens/staff_waiting_screen.dart)
      return StaffWaitingScreen(departmentId: profile.departmentId!);
    }
    // [흐름:앱시작 5] 학생 → HomeScreen
    // [시험:Q01][시험:Q02] 학생 → HomeScreen(lib/screens/home_screen.dart)
    return const HomeScreen();
  }
}

/// [흐름:앱시작 5] [비동기] message·retryLabel·onRetry를 생성자로 받는 오류 화면
/// [수업:2장 Dart] 명명된 매개변수(required) + 콜백(VoidCallback)
/// 익명 로그인 실패: 오류 문구 + 다시 시도
/// [시험:Q44] 프로필(익명 로그인) 실패 때 화면에 오류 메시지를 보여 주는 위젯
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
