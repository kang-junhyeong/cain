// ===== [구조] app_strings.dart =====
// 역할: 이 폰의 역할·언어(kAppRole·kAppLang)와 화면 고정 문구(AppStrings, 한국어/영어)를 모아 둔다.
//       kSupportedLocales는 홈 화면 설정 탭의 언어 목록 표시에만 쓴다 ([시연 고정] 바꿀 수 없음).
// 계층: 앱 진입점 (공용 다국어 문구)
// 누가 나를 쓰나: 거의 모든 screens·widgets(AppStrings(locale).xxx), ViewModel 오류 문구(CallViewModel, ApplicationViewModel, ProfileViewModel 등),
//               kAppRole·kAppLang: main.dart, ProfileRepository, home_screen.dart, staff_waiting_screen.dart / home_screen.dart(kSupportedLocales)
//               스위치 상수(kScriptOn·kAiForm·kNoticeMode·kFileMic 등): main.dart, call_screen.dart, form_work_screen.dart, CallViewModel, FileMicService
// 내가 쓰는 것: 없음 (순수 Dart)
// 관련 흐름: 각 기능 문구 묶음은 아래 구역 주석 참고
// 수업 개념: [수업:2장 Dart]
// 규칙: 하드코딩 오류 문구는 여기에 두고 한국어·영어 둘 다 넣는다
/// [구조] [수업:2장 Dart] const List: 홈 화면 설정 탭·언어 표시 버튼이 이 목록으로 언어를 보여 준다.
/// 지원 언어 목록
const List<AppLocale> kSupportedLocales = [
  AppLocale(code: 'ko', label: '한국어', flag: '🇰🇷'),
  AppLocale(code: 'en', label: 'English', flag: '🇺🇸'),
  AppLocale(code: 'zh', label: '中文', flag: '🇨🇳'),
  AppLocale(code: 'bn', label: 'বাংলা', flag: '🇧🇩'),
];

/// [시연 고정] 장학금 통역 통화에서 학생 쪽 언어. 앱 언어 설정과 상관없이
/// 학생 화면(장학금 문의·통화·요약·신청서 작성·검토·수정)과 통역은 영어, 담당자는 한국어로 고정한다.
const String kStudentLang = 'en';

/// [시연 고정] 이 폰의 역할. 가입·역할 선택 화면 없이 실행할 때 정한다.
/// 담당자 폰: flutter run --dart-define-from-file=env.json --dart-define=CAIN_ROLE=staff
/// [시험:Q04] CAIN_ROLE 스위치 → kAppRole (String.fromEnvironment, 기본 'student')
const String kAppRole =
    String.fromEnvironment('CAIN_ROLE', defaultValue: 'student');

/// [시연 고정] 앱 화면 언어: 학생 폰은 영어, 담당자 폰은 한국어 (언어 선택 화면 없음)
const String kAppLang = kAppRole == 'staff' ? 'ko' : kStudentLang;

/// 새 기능 스위치 (실행 옵션 --dart-define). 기본값은 새 방식이고, 끄면 이전 동작과 같다.
/// - CAIN_FORM=api|demo: 신청서 칸 채우기. api = AI 대화 분석 + 병합 + '찾은 서류' 카드 + 원본 양식 오버레이 / demo = 키워드 규칙 + 기존 패널
/// - CAIN_STT=live|device: 받아쓰기. live = Gemini Live 연속 스트림(문장 단위 전송) / device = 폰 음성 인식(speech_to_text, 5초 침묵 전송)
/// - CAIN_NOTICE=demo|firestore: 공지 목록. demo(기본) = assets/data/notices_demo.json 3건 / firestore = 수집기가 채운 notices 컬렉션
///   [시연 고정] 기본값을 demo로 둔다: Firestore notices는 규칙 미배포·빈 컬렉션이면 읽기가 실패한다
/// - CAIN_SCRIPT=off|true|auto: [시연 고정] 시연 영상용 대본 모드 (assets/demo/script.json)
///   off(기본) = 실제 기능 / true = 받아쓰기는 실제, 대본 문장이면 번역·음성·칸·카드를 대본 값으로 / auto = 마이크 없이 대본을 자막처럼 진행
/// - CAIN_SCRIPT_INTERVAL=초: auto에서 내 차례가 오면 이 시간 뒤 다음 대사를 자동 진행 (0이면 [다음 대사] 버튼만)
/// [시험:Q04] 구현 스위치 상수(모두 String.fromEnvironment): kFormMode(CAIN_FORM), kSttMode(CAIN_STT), kNoticeMode(CAIN_NOTICE), kScriptMode(CAIN_SCRIPT)
const String kFormMode = String.fromEnvironment('CAIN_FORM', defaultValue: 'api');
/// [시험:Q04] CAIN_STT 스위치: 받아쓰기 방식 (live 기본 / device)
const String kSttMode = String.fromEnvironment('CAIN_STT', defaultValue: 'live');
/// [시험:Q04] CAIN_NOTICE 스위치: 공지 목록 출처 (demo 기본 / firestore)
const String kNoticeMode = String.fromEnvironment('CAIN_NOTICE', defaultValue: 'demo');
/// [시험:Q04][시험:Q47] CAIN_SCRIPT 스위치: 시연 대본 모드 (off 기본 / true = B모드 / auto)
const String kScriptMode = String.fromEnvironment('CAIN_SCRIPT', defaultValue: 'off');
/// auto 모드에서 내 차례가 온 뒤 다음 대사를 자동 진행할 초 (int.fromEnvironment, 기본 3)
/// [시험:Q04] CAIN_SCRIPT_INTERVAL → kScriptInterval (int.fromEnvironment, 기본 3)
const int kScriptInterval = int.fromEnvironment('CAIN_SCRIPT_INTERVAL', defaultValue: 3);
/// 신청서 칸 채우기를 AI 분석(ApiFormRepository)으로 할지 (CAIN_FORM이 demo가 아니면 true)
const bool kAiForm = kFormMode != 'demo';
/// 연속 받아쓰기(Live)를 쓸지 (CAIN_STT가 device가 아니면 true)
const bool kLiveStt = kSttMode != 'device';
/// [시험:Q47] 대본 모드 켜짐: CAIN_SCRIPT가 true(B모드) 또는 auto면 main()이 Script 구현을 끼운다
const bool kScriptOn = kScriptMode == 'true' || kScriptMode == 'auto';
/// 마이크 없이 대본을 자막처럼 진행하는 auto 모드인지
const bool kScriptAuto = kScriptMode == 'auto';

/// [강의 밖] [자체 테스트 전용] CAIN_MIC=file: 실제 마이크 대신 assets/selftest/voice/의 대사 원문 음성(16kHz PCM)을
/// 실시간 속도로 Live 받아쓰기에 흘려 넣는다 (services/file_mic_service.dart). 나머지 경로(받아쓰기 → 대본 매칭 → 번역 → 전송
/// → 상대 재생 → 칸 채우기)는 그대로. 기본값 mic(끔): 촬영·발표 빌드에는 영향 없음. integration_test/로 두 폰을 자동 조작할 때만 켠다
/// [시험:Q04] 자체 테스트 전용 CAIN_MIC → kFileMic (String.fromEnvironment, 'file'이면 true)
const bool kFileMic = String.fromEnvironment('CAIN_MIC', defaultValue: 'mic') == 'file';

/// [자체 테스트 전용] 횟수 집계용 로그 한 줄 ([DIAG] …). CAIN_MIC=file일 때만 찍는다 (촬영 빌드는 찍지 않음)
void diagLog(String message) {
  // ignore: avoid_print
  if (kFileMic) print('[DIAG] $message');
}

/// [구조] AppLocale: 언어 코드·표시 이름·국기를 묶은 값 클래스
/// [수업:2장 Dart] final 필드 + const 생성자 + 명명된 매개변수(required)
class AppLocale {
  /// 언어 코드 ('ko', 'en' 등)
  final String code;
  /// 그 언어로 쓴 표시 이름
  final String label;
  /// 국기 이모지
  final String flag;

  const AppLocale(
      {required this.code, required this.label, required this.flag});
}

/// [구조] AppStrings: 화면 고정 문구 모음. AppStrings(locale).xxx로 꺼내 쓴다.
/// 학생 화면은 kStudentLang(영어), 담당자 화면은 'ko', 공용 화면은 kAppLang을 넘긴다.
/// [수업:2장 Dart] const 생성자 + getter(=>) + 매개변수가 있는 문구는 메서드
/// 다국어 UI 문자열 (앱 고정 텍스트)
class AppStrings {
  /// 문구 언어 코드: 'ko'면 한국어, 그 밖에는 영어
  final String locale;

  const AppStrings(this.locale);

  String get appName => _t(ko: 'Cain', en: 'Cain');
  String get appSubtitle => _t(
        ko: '교내 시설·서비스 이용 안내',
        en: 'Campus facility & service guide',
      );

  // ===== 구역: 홈 화면 문구 (탭·홈·검색·서비스 카드) [흐름:서비스검색 1] =====
  // 탭 바
  String get tabHome => _t(ko: '홈', en: 'Home');
  String get tabSearch => _t(ko: '검색', en: 'Search');
  String get tabSettings => _t(ko: '설정', en: 'Settings');

  // 홈
  String get searchHint => _t(
        ko: '서비스를 검색해보세요',
        en: 'Search for services',
      );
  String get categoryDocuments => _t(ko: '서류발급', en: 'Documents');
  String get categoryCampus => _t(ko: '캠퍼스 시설', en: 'Campus');
  String get featuredServices => _t(ko: '주요 서비스', en: 'Featured Services');
  String get viewAll => _t(ko: '전체보기', en: 'View all');
  String get helpSection => _t(ko: '도움 기능', en: 'Help');
  String get aiAssistant => _t(ko: 'AI 질문', en: 'AI Assistant');
  String get aiAssistantDesc => _t(
        ko: '교내 생활, 시설, 서비스 등\n무엇이든 물어보세요',
        en: 'Ask anything about campus life,\nfacilities, and services',
      );

  String get verifiedBadge => _t(ko: '검수 완료', en: 'Verified');

  String get goHome => _t(ko: '홈으로', en: 'Go home');

  // ===== 구역: [AI] AI 응답 시간 초과 문구 =====
  String get aiTimeout => _t(
        ko: '응답 시간이 초과되었습니다. 다시 시도해 주세요.',
        en: 'The request timed out. Please try again.',
      );

  // ===== 구역: 설정 탭·캠퍼스 버튼 문구 (홈 화면) =====
  // 설정
  String get settingsTitle => _t(ko: '설정', en: 'Settings');
  String get languageSection => _t(ko: '언어', en: 'Language');
  String get dataVersion => _t(ko: '데이터 버전', en: 'Data version');

  String get mapComingSoon => _t(
        ko: '캠퍼스 지도는 준비 중입니다.',
        en: 'Campus map is coming soon.',
      );

  // ===== 구역: 공통 문구 (retry는 _LoadErrorView 다시 시도 버튼에도 사용) =====
  // [시험:Q44] 오류 화면·통화 화면의 [다시 시도] 버튼 문구
  String get retry => _t(ko: '다시 시도', en: 'Retry');
  String get noData => _t(ko: '데이터가 없습니다', en: 'No data');

  // ===== 구역: 장학금 통역 통화 문구 묶음 (기획서 추가 범위, 이 아래 파일 끝까지) =====
  // [흐름:통역통화 5] [흐름:통역통화 6] 듣기·번역 상태 문구
  // 장학금 통역 통화: 듣기·침묵 감지·번역 (P2, 통화 화면에서 사용)
  String get listeningNow => _t(ko: '듣는 중', en: 'Listening');
  String get translatingNow => _t(ko: '번역 중', en: 'Translating');
  String get recognizedText => _t(ko: '인식 중인 문장', en: 'Recognizing');
  String get translateFailed => _t(
        ko: '번역에 실패했어요. 다시 말해 주세요.',
        en: 'Translation failed. Please say it again.',
      );
  // [AI] [흐름:통역통화 7] AI 음성 재생 상태·실패 문구
  // P3: AI 음성 재생
  String get voiceFailed => _t(
        ko: '음성 재생에 실패했어요. 자막을 확인해 주세요.',
        en: 'Could not play the voice. Please check the subtitles.',
      );
  // [AI] [흐름:통역통화 4] CallViewModel._playIntro()가 AppStrings(_myLang).callIntro로 읽어 재생
  // P4 통화 연결 안내문: ko는 담당자가, en은 학생이 듣는 문장
  String get callIntro => _t(
        ko: 'CAIN 통역 통화입니다. 학생의 말은 한국어로, 담당자님의 말씀은 학생이 선택한 언어로 번역됩니다. 내 차례에 말하기 시작을 누르고 말씀하신 뒤 완료·전송을 눌러 주세요.',
        en: "You are connected through CAIN interpretation. Your words will be translated into Korean, and replies into English. On your turn, tap Start speaking. When finished, tap Send.",
      );
  String get startSpeaking => _t(ko: '말하기 시작', en: 'Start speaking');
  String get sendSpeech => _t(ko: '완료·전송', en: 'Send');
  String get yourTurn => _t(ko: '통화 중 · 내 차례', en: 'Connected · Your turn');
  String get waitingReady => _t(
      ko: '상대 기기의 안내·마이크 준비 대기', en: 'Waiting for the other phone to be ready');
  String get reconnectingCall => _t(
      ko: '서버 연결 확인 중 · 네트워크를 확인해 주세요',
      en: 'Checking connection · Check your network');
  String get sentToPeer =>
      _t(ko: '전달됨 · 상대 음성 재생 대기', en: 'Delivered · Waiting for playback');
  String get playedByPeer =>
      _t(ko: '상대 기기 재생 완료', en: 'Played on the other phone');
  String get demoCallWarning => _t(
      ko: '모의 모드 · 실제 번역·음성이 아닙니다',
      en: 'Demo mode · No real translation or audio');
  String get speechUnavailable => _t(
        ko: '음성 인식을 사용할 수 없어요. 마이크 권한을 확인해 주세요.',
        en: 'Speech recognition is unavailable. Please check the microphone permission.',
      );
  // ===== 구역: 역할 이름·신청서 칸 이름·입력 검증 문구 [입력검증] =====
  String get roleStudent => _t(ko: '학생', en: 'Student');
  String get roleStaff => _t(ko: '담당자', en: 'Staff');
  String get fieldName => _t(ko: '이름', en: 'Name');
  String get fieldStudentId => _t(ko: '학번', en: 'Student ID');
  String get fieldMajor => _t(ko: '학과', en: 'Major');
  String get fieldGrade => _t(ko: '학년', en: 'Year');
  String get fieldPhone => _t(ko: '연락처', en: 'Phone');
  String get fieldEmail => _t(ko: '이메일', en: 'Email');
  String get validationRequired => _t(
        ko: '필수 입력 항목이에요.',
        en: 'This field is required.',
      );
  // [시험:Q44] 프로필(익명 로그인) 실패 문구 → ProfileViewModel.errorMessage → main.dart _LoadErrorView
  String get profileLoadFailed => _t(
        ko: '프로필을 불러오지 못했어요. 인터넷 연결을 확인해 주세요.',
        en: 'Could not load your profile. Please check your internet connection.',
      );

  // ===== 구역: 장학금 문의 문구 [흐름:장학금문의 2] [흐름:장학금문의 3] =====
  // 장면 01: 장학금 문의 (P4)
  String get scholarshipInquiry =>
      _t(ko: '장학금 문의 (통역 통화)', en: 'Scholarship inquiry (interpreted call)');
  String get scholarshipInquiryDesc => _t(
        ko: '공지 링크로 담당 부서를 찾고\nAI 통역으로 전화해요',
        en: 'Find the office from the notice link\nand call with AI interpretation',
      );
  String get inquiryTitle => _t(ko: '장학금 문의', en: 'Scholarship inquiry');
  String get noticeUrlLabel => _t(ko: '공지 링크', en: 'Notice link');
  String get noticeUrlHint => _t(
        ko: '비워 두면 데모 공지를 사용해요',
        en: 'Leave empty to use the demo notice',
      );
  String get requestLabel => _t(ko: '요청 내용', en: 'Your request');
  String get requestHint => _t(
        ko: '예: 이 장학금에 신청할 수 있는지 묻고 싶어요',
        en: 'e.g. I want to ask if I can apply for this scholarship',
      );
  String requestTooLong(int max) => _t(
        ko: '요청 내용은 $max자 이내로 입력해 주세요.',
        en: 'Please keep your request within $max characters.',
      );
  String get findDepartment => _t(ko: '담당 부서 찾기', en: 'Find the office');
  String get scholarshipLabel => _t(ko: '장학금', en: 'Scholarship');
  String get departmentLabel => _t(ko: '담당 부서', en: 'Office');
  String get deadlineLabel => _t(ko: '마감', en: 'Deadline');
  String get contactSourceLabel => _t(ko: '연락처 출처', en: 'Contact source');
  String get interpretLanguage => _t(ko: '통역 언어', en: 'Interpretation');
  String get languagePair => languagePairFor(locale);

  /// 통역 언어 표시 문구 ('English ↔ 한국어'). 목록에 없는 코드면 영어로 표시
  String languagePairFor(String studentLang) {
    final label = kSupportedLocales
        .firstWhere(
          (language) => language.code == studentLang,
          orElse: () => kSupportedLocales[1],
        )
        .label;
    return '$label ↔ 한국어';
  }

  String get startInterpretCall =>
      _t(ko: '통역 통화 시작', en: 'Start interpreted call');
  String get scholarshipNotFound => _t(
        ko: '장학금 정보를 찾지 못했어요.',
        en: 'Could not find the scholarship information.',
      );
  String get callStartFailed => _t(
        ko: '통화를 시작하지 못했어요. 인터넷 연결을 확인해 주세요.',
        en: 'Could not start the call. Please check your internet connection.',
      );

  // ===== 구역: 담당자 대기·받기 문구 [흐름:통역통화 1] [흐름:통역통화 2] =====
  // 장면 02: 담당자 대기·받기 (P4)
  String get staffWaitingTitle => _t(ko: '통화 요청 대기', en: 'Waiting for calls');
  String get waitingForCalls => _t(
        ko: '학생의 통화 요청을 기다리고 있어요',
        en: 'Waiting for call requests from students',
      );
  String get incomingCallTitle =>
      _t(ko: '📞 학생 통역 통화 요청', en: '📞 Interpreted call request');
  String get acceptCall => _t(ko: '받기', en: 'Accept');
  String get acceptFailed => _t(
        ko: '통화를 받지 못했어요. 다시 시도해 주세요.',
        en: 'Could not accept the call. Please try again.',
      );
  String get incomingLoadFailed => _t(
        ko: '통화 요청을 불러오지 못했어요. 인터넷 연결을 확인해 주세요.',
        en: 'Could not load call requests. Please check your internet connection.',
      );

  // ===== 구역: 통화 화면 문구 [흐름:통역통화 3] [흐름:통역통화 8] =====
  // 통화 화면 (P4: 연결·시간·종료)
  String get callConnecting => _t(ko: '연결 중', en: 'Connecting');
  String get callEnded => _t(ko: '통화가 종료되었어요', en: 'The call has ended');
  String get introPlaying =>
      _t(ko: '안내 음성 재생 중', en: 'Playing the guide message');
  String get mute => _t(ko: '음소거', en: 'Mute');
  String get mutedNow => _t(ko: '음소거 중', en: 'Muted');
  String get endCall => _t(ko: '종료', en: 'End');
  String get leaveCall => _t(ko: '나가기', en: 'Leave');
  String get callLoadFailed => _t(
        ko: '통화 상태를 불러오지 못했어요. 인터넷 연결을 확인해 주세요.',
        en: 'Could not load the call status. Please check your internet connection.',
      );
  String get waitingOtherTurn => _t(ko: '상대방 차례', en: "Other person's turn");
  String get playingTranslation =>
      _t(ko: '번역 음성 재생 중', en: 'Playing translation');
  String get demoLabel => _t(ko: '시연용', en: 'Demo');
  String get turnChangeFailed => _t(
        ko: '차례를 넘기지 못했어요. 인터넷 연결을 확인해 주세요.',
        en: 'Could not pass the turn. Please check your internet connection.',
      );
  // ===== 구역: 통화 요약 문구 [흐름:통화요약 4] =====
  // 장면 04 끝: 통화 요약 (P6)
  String get callSummaryTitle => _t(ko: '통화 요약', en: 'Call summary');
  String get summaryEligibility => _t(ko: '신청 대상', en: 'Eligibility');
  String get summaryDocuments => _t(ko: '준비 서류', en: 'Required documents');
  String get summaryFormLocation =>
      _t(ko: '신청서 위치', en: 'Where to get the form');
  String get summarySubmitMethod => _t(ko: '제출 방법', en: 'How to submit');
  String get summaryDeadline => _t(ko: '마감', en: 'Deadline');
  String get writeApplication =>
      _t(ko: '신청서 작성하기', en: 'Write the application');
  String get viewSummary => _t(ko: '요약 보기', en: 'View summary');
  String get summaryFailed => _t(
        ko: '요약을 만들지 못했어요. 다시 시도해 주세요.',
        en: 'Could not create the summary. Please try again.',
      );
  // ===== 구역: 신청서 실시간 패널·AI 작업 진행 문구 [흐름:신청서작성 1] [흐름:신청서작성 2] =====
  // 장면 05: 신청서 실시간 패널·AI 작업 (P7)
  String get formPanelTitle => _t(
        ko: '📝 장학금 신청서 작성 중 (AI 작업)',
        en: '📝 Filling in the application (AI at work)',
      );
  // [흐름:요구사항분석 5] 통화 시작 ~ 서류를 찾기 전: 신청서 영역에 이 한 줄만 (찾은 서류 카드·양식은 숨김)
  String get findingDocuments => _t(
        ko: '대화를 듣고 필요한 서류를 찾는 중…',
        en: 'Listening to find the documents you need…',
      );
  String get formSourceProfile => _t(ko: '프로필', en: 'Profile');
  String get formSourceCall => _t(ko: '통화', en: 'Call');
  String get formSourceStudent => _t(ko: '학생 입력', en: 'Your input');
  String get formEmpty => _t(ko: '비어 있음', en: 'Empty');
  String get fieldReason => _t(ko: '신청 사유', en: 'Reason');
  /// [시험:Q25] kFormFieldKeys의 칸 키(name~reason 11개) → 화면에 보일 칸 이름. 모르는 키는 그대로
  String formFieldLabel(String key) {
    switch (key) {
      case 'name':
        return fieldName;
      case 'studentId':
        return fieldStudentId;
      case 'department':
        return fieldMajor;
      case 'grade':
        return fieldGrade;
      case 'phone':
        return fieldPhone;
      case 'email':
        return fieldEmail;
      case 'eligibility':
        return summaryEligibility;
      case 'documents':
        return summaryDocuments;
      case 'deadline':
        return summaryDeadline;
      case 'submitMethod':
        return summarySubmitMethod;
      case 'reason':
        return fieldReason;
      default:
        return key;
    }
  }

  String get formWorkTitle =>
      _t(ko: '신청서 작성 (AI 작업)', en: 'Application (AI at work)');
  String get formStepOpenNotice =>
      _t(ko: '장학금 공지 열기', en: 'Open the scholarship notice');
  String get formStepFindAttachment =>
      _t(ko: '신청서 첨부파일 찾기', en: 'Find the application attachment');
  String get formStepDownload =>
      _t(ko: '양식 다운로드·항목 확인', en: 'Download the form and check fields');
  String get openNotice => _t(ko: '원본 공지 보기', en: 'View original notice');
  String get nextReviewInfo =>
      _t(ko: '다음: 정보 확인', en: 'Next: Review information');
  String get formLoadFailed => _t(
        ko: '신청서 정보를 불러오지 못했어요. 인터넷 연결을 확인해 주세요.',
        en: 'Could not load the application. Please check your internet connection.',
      );
  // ===== 구역: 신청 사유 받기 문구 [흐름:신청서작성 3] [흐름:신청서작성 4] [입력검증] =====
  // 장면 06: 부족한 정보(신청 사유) 받기 (P8). reasonQuestion의 en은 학생에게 재생하는 질문 음성
  String get reasonQuestion => _t(
        ko: '이 장학금에 신청하는 이유를 말씀해 주세요.',
        en: 'Please tell us why you are applying for this scholarship.',
      );
  String get askingNow => _t(ko: '질문 재생 중', en: 'Playing the question');
  String get polishingNow => _t(ko: '정리 중', en: 'Organizing');
  String get koreanDraftLabel => _t(
        ko: '한국어 정리본 (신청서에 들어갈 문장)',
        en: 'Korean version (goes into the form)',
      );
  String get backTranslationLabel => _t(
        ko: '영어 역번역 (뜻 확인용)',
        en: 'English back-translation (check the meaning)',
      );
  String get confirmCorrect => _t(ko: '맞아요', en: "That's right");
  String get speakAgain => _t(ko: '다시 말하기', en: 'Say it again');
  String get reasonPolishFailed => _t(
        ko: '신청 사유를 정리하지 못했어요. 다시 시도해 주세요.',
        en: 'Could not organize your reason. Please try again.',
      );
  String get answersSaveFailed => _t(
        ko: '신청서에 저장하지 못했어요. 인터넷 연결을 확인해 주세요.',
        en: 'Could not save to the application. Please check your internet connection.',
      );
  String get extraInfoTitle =>
      _t(ko: '추가 정보 입력 (선택)', en: 'Additional information (optional)');
  String extraInfoTooLong(int max) => _t(
        ko: '$max자 이내로 입력해 주세요.',
        en: 'Please keep it within $max characters.',
      );
  String get draftCompleted =>
      _t(ko: '신청서 초안이 완성됐어요', en: 'Your application draft is ready');
  String get nextFormReview =>
      _t(ko: '다음: 신청서 검토', en: 'Next: Review the form');
  // ===== 구역: 원본 양식 검토·수정·공유 문구 [흐름:신청서작성 6] [흐름:신청서작성 7] [흐름:신청서작성 8] =====
  // 장면 07: 원본 양식 검토·수정·공유 (P9)
  String get reviewTitle => _t(ko: '신청서 검토', en: 'Review application');
  String get statusReadyBadge => _t(
        ko: '서류 준비 완료 · 제출 전',
        en: 'Documents ready · Not submitted',
      );
  String get buildingFile =>
      _t(ko: '신청서 파일을 만드는 중', en: 'Creating the application file');
  String get fileBuildFailed => _t(
        ko: '신청서 파일을 만들지 못했어요. 다시 시도해 주세요.',
        en: 'Could not create the application file. Please try again.',
      );
  String get editContent => _t(ko: '내용 수정', en: 'Edit content');
  String get downloadShare =>
      _t(ko: '다운로드(공유·열기)', en: 'Download (share/open)');
  String get viewCallSummary => _t(ko: '통화 요약', en: 'Call summary');
  String get shareFailed =>
      _t(ko: '파일을 공유하지 못했어요.', en: 'Could not share the file.');
  String get checklistTitle => _t(ko: '제출 전 체크리스트', en: 'Before you submit');
  String get checklistDocuments => _t(
        ko: '재학증명서·성적증명서 준비',
        en: 'Prepare the certificate of enrollment and transcript',
      );
  String get checklistSignature =>
      _t(ko: '신청서에 서명', en: 'Sign the application');
  String get checklistDeadline =>
      _t(ko: '마감 12/11 17:00 확인', en: 'Deadline: Dec 11, 17:00');
  String get checklistEmail =>
      _t(ko: '공지에 적힌 이메일로 제출', en: 'Submit to the email in the notice');
  String get editTitle => _t(ko: '신청서 내용 수정', en: 'Edit application');
  String get saveEdit => _t(ko: '저장', en: 'Save');
  // ===== 구역: [AI] 통역·요약·사유 화면 AI 오류 문구 (aiBusy 429 / aiKeyInvalid 401) =====
  // CallViewModel._aiError, ApplicationViewModel._aiError 등이 사용. 아래 callEndFailed는 통화 종료 실패 문구
  // P10: 통역·요약·사유 화면의 AI 사용량 초과 (429). AI 질문 화면은 기존 aiRateLimited 그대로
  // [시험:Q44] 사용량 한도 초과(quota, 429) 오류 문구
  String get aiBusy => _t(
        ko: '사용량 한도를 초과했어요. 잠시 후 다시 시도해 주세요.',
        en: 'The AI is busy right now. Please try again in a moment.',
      );
  // P10: AI 키 오류 (401). 시간 초과는 기존 aiTimeout 재사용
  // [시험:Q44] 키가 잘못됐을 때(invalidKey) 오류 문구
  String get aiKeyInvalid => _t(
        ko: 'AI 키 값이 잘못됐어요. env.json의 GEMINI_API_KEY를 확인해 주세요.',
        en: 'The AI key value is wrong. Please check GEMINI_API_KEY in env.json.',
      );
  // [강의 밖] AI 키 진단 문구: 키 없음 / Gemini 사용 제한 키 / 모델 이름 오류
  // [시험:Q44] 키 없음(noKey) / 아래 aiKeyBlocked = 차단(blocked) / aiModelNotFound = 모델 없음(model, 404)
  String get aiNoKey => _t(
        ko: 'env.json이 실행 옵션으로 전달되지 않았어요.',
        en: 'env.json was not passed as a run option.',
      );
  String get aiKeyBlocked => _t(
        ko: '이 키는 Gemini API 사용이 제한돼 있어요(Firebase 전용 키일 수 있음).',
        en: 'This key is restricted from the Gemini API (it may be a Firebase-only key).',
      );
  String get aiModelNotFound => _t(
        ko: '모델 이름이 잘못됐어요.',
        en: 'The model name is wrong.',
      );
  String get callEndFailed => _t(
        ko: '통화를 종료하지 못했어요. 다시 시도해 주세요.',
        en: 'Could not end the call. Please try again.',
      );

  // ===== 구역: AI 요구사항 분석 '찾은 서류' 카드·신청서 오버레이 [흐름:요구사항분석 5] =====
  String get foundNotice => _t(ko: '찾은 서류', en: 'Document found');
  String get foundDifferentNotice => _t(ko: '다른 서류를 찾았어요', en: 'Found a different document');
  String get noticeDeadline => _t(ko: '마감', en: 'Deadline');
  String get noticeDocuments => _t(ko: '필요 서류', en: 'Required documents');
  String noticeConfidence(int percent) => _t(ko: '확신도 $percent%', en: 'Confidence $percent%');
  String get noticeNoTemplate => _t(
        ko: '이 서류는 자동 작성 양식이 없어요. 원문을 확인하세요.',
        en: 'No fillable form for this document. Please check the original notice.',
      );
  String get followUpLabel => _t(ko: '더 확인할 것', en: 'To ask');
  String get formChecking => _t(ko: '확인 중', en: 'Checking');
  String get formStale => _t(ko: '이전 서류 값', en: 'From previous document');
  // [흐름:통역통화 6] CAIN_STT=live 차례 끝 버튼 (3초 침묵이면 자동)
  String get endTurn => _t(ko: '말 끝내기', en: 'Done speaking');
  String get overlayHideGuide => _t(ko: '안내 숨기기', en: 'Hide guide');
  String get overlayShowGuide => _t(ko: '안내 보기', en: 'Show guide');
  String get overlayExtraTitle => _t(ko: '추가 정보', en: 'Additional info');
  String get overlayExtraNote => _t(
        ko: '원본 양식에 칸이 없는 정보예요. 화면에만 보이고 PDF에는 출력되지 않아요.',
        en: 'The original form has no box for these. Shown here only; not printed on the PDF.',
      );
  // [흐름:통역통화 5] 통합 통화 화면 상단: 내가 말하는 중 / 상대 말을 듣는 중, 실시간 자막 안내
  String get talkSpeaking => _t(ko: '말하는 중', en: 'Speaking');
  String get talkHearing => _t(ko: '듣는 중', en: 'Listening');
  String get liveCaptionHint => _t(ko: '말씀하세요…', en: 'Go ahead…');
  // [흐름:장학금문의 4] 로그인 프로필에서 채운 인적사항 칸 표시
  String get formFromProfile => _t(ko: '프로필에서 가져옴', en: 'From your profile');
  // [흐름:요구사항분석 5] 원본 양식 이미지를 못 열었을 때 한 줄 안내 (오류 내용은 화면에 보이지 않는다)
  String get overlayImageFailed => _t(
        ko: '원본 양식 화면을 열지 못해 칸 목록으로 보여 드려요.',
        en: 'Could not open the original form image, so the fields are shown as a list.',
      );

  // [수업:2장 Dart] switch 식(패턴 ||, _): AI 실패 이유(reason) 코드 → 문구, 그 문구를 넣은 한 줄 안내를 만든다
  // [흐름:요구사항분석 3] AI 분석 실패 → 키워드 규칙 대체 (통화 화면 한 줄, 양쪽 폰)
  String analysisRuleFallback(String? reason) {
    final why = switch (reason) {
      'noKey' || 'invalidKey' || 'blocked' => _t(ko: 'API 키 오류', en: 'API key error'),
      'quota' => _t(ko: '사용량 초과(429)', en: 'quota exceeded (429)'),
      'timeout' => _t(ko: '시간 초과', en: 'timed out'),
      'format' => _t(ko: '응답 형식 오류', en: 'bad response format'),
      'model' => _t(ko: '모델 이름 오류', en: 'model not found'),
      _ => _t(ko: '오류', en: 'error'),
    };
    return _t(
        ko: 'AI 분석 실패($why) → 키워드 규칙으로 채움',
        en: 'AI analysis failed ($why) → filled by keyword rules');
  }

  String get analysisFailed => _t(
      ko: '신청서 분석을 저장하지 못했어요 (통역은 계속됩니다)',
      en: 'Could not save the form analysis (interpretation continues)');
  String get formSyncFailed => _t(
      ko: '신청서 패널을 불러오지 못했어요 (통역은 계속됩니다)',
      en: 'Could not load the form panel (interpretation continues)');
  // [흐름:통역통화 5] Live 받아쓰기 → 폰 음성 인식 자동 전환 / 재연결 중
  // [시험:Q44][시험:Q39] 실시간 받아쓰기 연결 실패 때 통화 화면에 나오는 "기본 음성 인식으로 전환" 한 줄
  String get sttSwitchedToDevice => _t(
      ko: '실시간 받아쓰기 연결 실패 → 기본 음성 인식으로 전환',
      en: 'Live transcription failed → switched to basic speech recognition');
  String get sttReconnecting => _t(
      ko: '실시간 받아쓰기 다시 연결 중…', en: 'Reconnecting live transcription…');
  String get formSourceRule => _t(ko: '통화(규칙)', en: 'Call (rules)');
  // [시연 고정] CAIN_SCRIPT=auto: [말하기 시작] 대신 [다음 대사]
  String get nextScriptLine => _t(ko: '다음 대사', en: 'Next line');

  // [수업:2장 Dart] 명명된 매개변수(required) + 조건 연산자: locale이 'ko'면 ko 문구, 그 밖에는 en 문구를 고른다
  String _t({required String ko, required String en}) =>
      locale == 'ko' ? ko : en;
}
