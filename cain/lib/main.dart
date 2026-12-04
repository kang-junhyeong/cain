// ===== [구조] main.dart =====
// 역할: 앱 시작점. Firebase 초기화, Demo/Api Repository 선택, MultiProvider 등록, 첫 화면 상태 분기를 맡는다.
// 계층: 앱 진입점
// 누가 나를 쓰나: Flutter 실행기(flutter run --dart-define-from-file=env.json)
// 내가 쓰는 것: LocaleProvider, ProfileViewModel, 각 Repository(Local/Demo/Api/Firebase), ChatApiService, AiTextService, VoiceService, CloudCallService, FormFillService, LanguageSelectScreen, RoleSelectScreen, StaffWaitingScreen, HomeScreen, AppTheme, AppStrings
// 관련 흐름: [흐름:앱시작 1] [흐름:앱시작 2] [흐름:앱시작 4] [흐름:앱시작 5] [흐름:앱시작 6], [흐름:언어선택 4], [흐름:가입 5]
// 수업 개념: [수업:2장 Dart] [수업:4장 상태관리] [수업:6장 비동기HTTP] [수업:7장 Provider MVVM]
//
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app_strings.dart';
import 'app_theme.dart';
import 'config/firebase_config.dart';
import 'repositories/api_chat_repository.dart';
import 'repositories/api_translation_repository.dart';
import 'repositories/api_voice_repository.dart';
import 'repositories/building_repository.dart';
import 'repositories/call_repository.dart';
import 'repositories/chat_repository.dart';
import 'repositories/contact_repository.dart';
import 'repositories/demo_chat_repository.dart';
import 'repositories/demo_form_repository.dart';
import 'repositories/demo_scholarship_repository.dart';
import 'repositories/demo_translation_repository.dart';
import 'repositories/firebase_call_repository.dart';
import 'repositories/form_repository.dart';
import 'repositories/demo_voice_repository.dart';
import 'repositories/local_service_repository.dart';
import 'repositories/profile_repository.dart';
import 'repositories/scholarship_repository.dart';
import 'repositories/service_repository.dart';
import 'repositories/translation_repository.dart';
import 'repositories/voice_repository.dart';
import 'screens/home_screen.dart';
import 'screens/language_select_screen.dart';
import 'screens/role_select_screen.dart';
import 'screens/staff_waiting_screen.dart';
import 'services/ai_text_service.dart';
import 'services/chat_api_service.dart';
import 'services/cloud_call_service.dart';
import 'services/form_fill_service.dart';
import 'services/voice_service.dart';
import 'viewmodels/locale_provider.dart';
import 'viewmodels/profile_view_model.dart';

// [흐름:앱시작 1] [비동기] main(): 앱에서 가장 먼저 실행된다.
// - ensureInitialized → await Firebase.initializeApp → String.fromEnvironment로 Demo/Api Repository 선택
// - 이전 단계: 없음(앱 실행) → 다음 단계: runApp(MultiProvider) [흐름:앱시작 2]
// [수업:6장 비동기HTTP] Future<void> + async/await, [수업:7장 Provider MVVM] Repository 교체
// 10장 28쪽: Firebase는 runApp 전에 초기화한다.
Future<void> main() async {
  // runApp 전에 await를 쓰려면 Flutter 엔진 바인딩을 먼저 준비해야 한다.
  WidgetsFlutterBinding.ensureInitialized();
  // [비동기] [통신] Firebase 초기화가 끝날 때까지 기다린다 (Firestore·익명 로그인 사용 준비)
  await Firebase.initializeApp(options: firebaseOptions);

  // [수업:7장 Provider MVVM] 컴파일 시 값(--dart-define)으로 구현 교체: 비면 Demo, 있으면 Api
  // [수업:2장 Dart] const + String.fromEnvironment
  const apiBase = String.fromEnvironment('CAIN_API_BASE');
  // [수업:2장 Dart] 타입은 abstract(ServiceRepository), 실제 객체는 구현(LocalServiceRepository)
  final ServiceRepository serviceRepository = LocalServiceRepository();
  // [AI] CAIN_API_BASE가 비면 DemoChatRepository(대본·키워드 답), 있으면 ApiChatRepository(ChatApiService HTTP)
  final ChatRepository chatRepository = apiBase.isEmpty
      ? DemoChatRepository(serviceRepository: serviceRepository)
      : ApiChatRepository(service: const ChatApiService(baseUrl: apiBase));
  // [통신] Firestore·Firebase Auth 접근을 맡는 Service 하나를 여러 Repository가 함께 쓴다.
  final cloudCallService = CloudCallService();
  final profileRepository = ProfileRepository(service: cloudCallService);
  // 기획서 1-2: CallRepository는 Demo 없이 Firestore 구현만, ScholarshipRepository는 Demo만
  final CallRepository callRepository =
      FirebaseCallRepository(service: cloudCallService);
  final ScholarshipRepository scholarshipRepository =
      DemoScholarshipRepository();
  // 실제 구현이 아직 없는 Repository는 Demo만 쓴다 (CLAUDE.md 구현 교체)
  final FormRepository formRepository =
      DemoFormRepository(service: cloudCallService, fill: FormFillService());

  // 실제 통역이 기본이다. 키 누락은 오류로 표시하고 모의 응답으로 숨기지 않는다.
  // 모의 모드는 --dart-define=CAIN_DEMO=true로 명시한 경우에만 사용한다.
  const demoMode = bool.fromEnvironment('CAIN_DEMO', defaultValue: false);
  final TranslationRepository translationRepository = demoMode
      ? const DemoTranslationRepository()
      : ApiTranslationRepository(AiTextService());
  final VoiceRepository voiceRepository = demoMode
      ? DemoVoiceRepository() // 소리 없이 글자 수만큼 대기 후 '재생 완료'
      : ApiVoiceRepository(VoiceService()); // [강의 밖] AI 음성 + audioplayers

  // [흐름:앱시작 2] [상태관리] runApp(MultiProvider): 앱 전체에서 쓸 객체를 위젯 트리 맨 위에 등록한다.
  // - 이전 단계: main()의 Repository 선택 [흐름:앱시작 1] → 다음 단계: LocaleProvider.load() [흐름:앱시작 3], _StartScreen.build() [흐름:앱시작 4]
  // [수업:7장 Provider MVVM] ChangeNotifierProvider(ViewModel) + Provider<T>.value(Repository 공유)
  runApp(
    MultiProvider(
      providers: [
        // [상태관리] [흐름:앱시작 2] LocaleProvider를 만들고 바로 load() 시작 (main에서 await하지 않음, 로드 전에는 _StartScreen이 로딩 표시)
        ChangeNotifierProvider(create: (_) => LocaleProvider()..load()),
        // [상태관리] Repository는 Provider<T>.value로 공유 → 화면·ViewModel은 context.read<T>()로만 가져온다.
        Provider<ServiceRepository>.value(value: serviceRepository),
        Provider<ContactRepository>.value(value: ContactRepository()),
        Provider<BuildingRepository>.value(value: BuildingRepository()),
        Provider<ChatRepository>.value(value: chatRepository),
        Provider<TranslationRepository>.value(value: translationRepository),
        Provider<VoiceRepository>.value(value: voiceRepository),
        Provider<ProfileRepository>.value(value: profileRepository),
        Provider<CallRepository>.value(value: callRepository),
        Provider<ScholarshipRepository>.value(value: scholarshipRepository),
        Provider<FormRepository>.value(value: formRepository),
        // 시작 화면이 처음 읽을 때 만들어진다(언어 선택 뒤). 그때의 언어로 오류 문구를 만든다.
        // [상태관리] [흐름:앱시작 5] ProfileViewModel은 처음 watch될 때 create가 실행되어 load() 시작
        // - context.read<ProfileRepository>()로 Repository를 넘기고, context.read<LocaleProvider>()의 언어로 오류 문구를 만든다.
        ChangeNotifierProvider(
          create: (context) =>
              ProfileViewModel(repository: context.read<ProfileRepository>())
                ..load(context.read<LocaleProvider>().locale),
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
/// [흐름:앱시작 4] [흐름:앱시작 5] [흐름:앱시작 6] [흐름:언어선택 4] [흐름:가입 5]
/// LocaleProvider, ProfileViewModel 상태에 따라 첫 화면을 고른다.
/// 언어 선택·가입이 끝나면 화면 이동 없이 이 위젯이 다시 그려져 다음 화면으로 바뀐다.
class _StartScreen extends StatelessWidget {
  const _StartScreen();

  // [흐름:앱시작 4] [흐름:앱시작 6] build(): 상태에 따라 반환할 화면 하나를 고른다 (Navigator 이동 없음).
  // - 이전 단계: LocaleProvider.load() / ProfileViewModel.load()의 notifyListeners
  // - 다음 단계: LanguageSelectScreen / RoleSelectScreen / StaffWaitingScreen / HomeScreen
  // [수업:7장 Provider MVVM] context.watch: 값이 바뀌면 이 build가 다시 실행된다.
  @override
  Widget build(BuildContext context) {
    // [상태관리] [흐름:앱시작 4] watch<LocaleProvider>: isLoaded·hasSelected가 바뀌면 재빌드
    final localeProvider = context.watch<LocaleProvider>();

    // [흐름:앱시작 4] 저장된 언어를 아직 읽는 중 → 로딩 표시
    if (!localeProvider.isLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // [흐름:앱시작 4] [흐름:언어선택 4] 언어 저장 이력이 없으면 언어 선택 화면. setLocale 뒤 재빌드되어 아래로 진행
    if (!localeProvider.hasSelected) return const LanguageSelectScreen();

    // 언어 선택이 끝난 뒤에만 ProfileViewModel을 읽는다 → 이때 익명 로그인·프로필 로드가 시작된다.
    // [상태관리] [흐름:앱시작 5] watch<ProfileViewModel>: 처음 읽는 순간 create → load() → ProfileRepository.load()
    final profileVm = context.watch<ProfileViewModel>();

    // [비동기] [흐름:앱시작 5] 프로필 로드 중(익명 로그인·Firestore 읽기) → 로딩 표시
    if (!profileVm.isLoaded || profileVm.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // [흐름:앱시작 6] [비동기] 로드 실패 → 오류 문구 + 다시 시도 버튼(profileVm.load 재호출)
    if (profileVm.loadFailed) {
      return _LoadErrorView(
        message: profileVm.errorMessage ??
            AppStrings(localeProvider.locale).profileLoadFailed,
        retryLabel: AppStrings(localeProvider.locale).retry,
        onRetry: () => profileVm.load(localeProvider.locale),
      );
    }
    // [흐름:앱시작 6] [흐름:가입 5] 가입 정보가 없으면 역할 선택(가입) 화면, save 성공 뒤 재빌드되면 아래 분기로 이동
    final profile = profileVm.profile;
    if (profile == null) return const RoleSelectScreen();
    // 담당자는 통화 요청 대기 화면을 홈으로 쓴다 (화면 이동이 아닌 상태 분기)
    // [흐름:앱시작 6] [흐름:가입 5] role 'staff' → StaffWaitingScreen에 departmentId를 생성자로 전달
    if (profile.role == 'staff' && profile.departmentId != null) {
      return StaffWaitingScreen(departmentId: profile.departmentId!);
    }
    // [흐름:앱시작 6] 학생(그 외) → HomeScreen
    return const HomeScreen();
  }
}

/// [흐름:앱시작 6] [비동기] message·retryLabel·onRetry를 생성자로 받는 오류 화면
/// [수업:2장 Dart] 명명된 매개변수(required) + 콜백(VoidCallback)
/// 가입 정보 로드 실패: 오류 문구 + 다시 시도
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
