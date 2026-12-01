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

// 10장 28쪽: Firebase는 runApp 전에 초기화한다.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: firebaseOptions);

  const apiBase = String.fromEnvironment('CAIN_API_BASE');
  final ServiceRepository serviceRepository = LocalServiceRepository();
  final ChatRepository chatRepository = apiBase.isEmpty
      ? DemoChatRepository(serviceRepository: serviceRepository)
      : ApiChatRepository(service: ChatApiService(baseUrl: apiBase));
  final cloudCallService = CloudCallService();
  final profileRepository = ProfileRepository(service: cloudCallService);
  // 기획서 1-2: CallRepository는 Demo 없이 Firestore 구현만, ScholarshipRepository는 Demo만
  final CallRepository callRepository = FirebaseCallRepository(service: cloudCallService);
  final ScholarshipRepository scholarshipRepository = DemoScholarshipRepository();
  // 실제 구현이 아직 없는 Repository는 Demo만 쓴다 (CLAUDE.md 구현 교체)
  final FormRepository formRepository = DemoFormRepository(service: cloudCallService, fill: FormFillService());

  // 장학금 통역 통화: CAIN_API_BASE 방식을 확장. 키가 없으면 Demo로 P2~P8 전체를 시험한다
  const openAiKey = String.fromEnvironment('OPENAI_API_KEY');
  final TranslationRepository translationRepository = openAiKey.isEmpty
      ? const DemoTranslationRepository()
      : ApiTranslationRepository(AiTextService());
  final VoiceRepository voiceRepository = openAiKey.isEmpty
      ? DemoVoiceRepository() // 소리 없이 글자 수만큼 대기 후 '재생 완료'
      : ApiVoiceRepository(VoiceService()); // [강의 밖] AI 음성 + audioplayers

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LocaleProvider()..load()),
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
        ChangeNotifierProvider(
          create: (context) => ProfileViewModel(repository: context.read<ProfileRepository>())
            ..load(context.read<LocaleProvider>().locale),
        ),
      ],
      child: const CainApp(),
    ),
  );
}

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

/// LocaleProvider, ProfileViewModel 상태에 따라 첫 화면을 고른다.
/// 언어 선택·가입이 끝나면 화면 이동 없이 이 위젯이 다시 그려져 다음 화면으로 바뀐다.
class _StartScreen extends StatelessWidget {
  const _StartScreen();

  @override
  Widget build(BuildContext context) {
    final localeProvider = context.watch<LocaleProvider>();

    if (!localeProvider.isLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!localeProvider.hasSelected) return const LanguageSelectScreen();

    // 언어 선택이 끝난 뒤에만 ProfileViewModel을 읽는다 → 이때 익명 로그인·프로필 로드가 시작된다.
    final profileVm = context.watch<ProfileViewModel>();

    if (!profileVm.isLoaded || profileVm.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (profileVm.loadFailed) {
      return _LoadErrorView(
        message: profileVm.errorMessage ?? AppStrings(localeProvider.locale).profileLoadFailed,
        retryLabel: AppStrings(localeProvider.locale).retry,
        onRetry: () => profileVm.load(localeProvider.locale),
      );
    }
    final profile = profileVm.profile;
    if (profile == null) return const RoleSelectScreen();
    // 담당자는 통화 요청 대기 화면을 홈으로 쓴다 (화면 이동이 아닌 상태 분기)
    if (profile.role == 'staff' && profile.departmentId != null) {
      return StaffWaitingScreen(departmentId: profile.departmentId!);
    }
    return const HomeScreen();
  }
}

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
                const Icon(Icons.cloud_off, size: 48, color: AppTheme.textSecondary),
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
