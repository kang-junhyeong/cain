// ===== [구조] app_strings.dart =====
// 역할: 지원 언어 목록(kSupportedLocales)과 화면 고정 문구(AppStrings)를 4개 언어(ko/en/zh/bn)로 모아 둔다.
// 계층: 앱 진입점 (공용 다국어 문구)
// 누가 나를 쓰나: 거의 모든 screens·widgets(AppStrings(locale).xxx), ViewModel 오류 문구(AssistantViewModel, CallViewModel, ApplicationViewModel 등), LocaleProvider·LanguageSelectScreen·home_screen.dart(kSupportedLocales)
// 내가 쓰는 것: 없음 (순수 Dart)
// 관련 흐름: [흐름:언어선택 4] (AppStrings(locale)로 문구 교체), 각 기능 문구 묶음은 아래 구역 주석 참고
// 수업 개념: [수업:2장 Dart]
// 규칙: 하드코딩 오류 문구는 여기에 두고 지원 언어 전부에 넣는다 (CLAUDE.md 코드 규칙 6)
/// [구조] [수업:2장 Dart] const List: 언어 선택 화면·설정 탭이 이 목록으로 언어 버튼을 만든다.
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

/// [구조] AppLocale: 언어 코드·표시 이름·국기를 묶은 값 클래스
/// [수업:2장 Dart] final 필드 + const 생성자 + 명명된 매개변수(required)
class AppLocale {
  final String code;
  final String label;
  final String flag;

  const AppLocale(
      {required this.code, required this.label, required this.flag});
}

/// [구조] AppStrings: 화면 고정 문구 모음. AppStrings(locale).xxx로 꺼내 쓴다.
/// 화면은 context.watch<LocaleProvider>().locale을 넘기므로 언어가 바뀌면 재빌드되어 문구가 바뀐다 [흐름:언어선택 4]
/// [수업:2장 Dart] const 생성자 + getter(=>) + 매개변수가 있는 문구는 메서드
/// 다국어 UI 문자열 (앱 고정 텍스트)
/// TODO(zh): 중국어 번역 완성 필요
/// TODO(bn): 벵골어 번역 완성 필요
class AppStrings {
  final String locale;

  const AppStrings(this.locale);

  String get appName => _t(ko: 'Cain', en: 'Cain', zh: 'Cain', bn: 'Cain');
  String get appSubtitle => _t(
        ko: '교내 시설·서비스 이용 안내',
        en: 'Campus facility & service guide',
        zh: '校内设施·服务使用指南',
        bn: 'ক্যাম্পাস সুবিধা ও সেবা গাইড',
      );

  // ===== 구역: 기존 안내 화면 문구 (S01~S11: 탭·홈·서비스 목록·상세·준비물·단계·완료·전화번호부·온라인) =====
  // [흐름:서비스안내 1]~[흐름:서비스안내 6], [흐름:서비스검색 1]
  // 탭 바
  String get tabHome => _t(ko: '홈', en: 'Home', zh: '首页', bn: 'হোম');
  String get tabSearch => _t(ko: '검색', en: 'Search', zh: '搜索', bn: 'অনুসন্ধান');
  String get tabSettings =>
      _t(ko: '설정', en: 'Settings', zh: '设置', bn: 'সেটিংস');

  // 홈
  String get searchHint => _t(
        ko: '서비스를 검색해보세요',
        en: 'Search for services',
        zh: '搜索服务',
        bn: 'সেবা অনুসন্ধান করুন',
      );
  String get categoryDocuments =>
      _t(ko: '서류발급', en: 'Documents', zh: '证书申请', bn: 'সার্টিফিকেট');
  String get categoryCampus =>
      _t(ko: '캠퍼스 시설', en: 'Campus', zh: '校园设施', bn: 'ক্যাম্পাস');
  String get featuredServices =>
      _t(ko: '주요 서비스', en: 'Featured Services', zh: '主要服务', bn: 'প্রধান সেবা');
  String get viewAll =>
      _t(ko: '전체보기', en: 'View all', zh: '查看全部', bn: 'সব দেখুন');
  String get helpSection =>
      _t(ko: '도움 기능', en: 'Help', zh: '帮助功能', bn: 'সাহায্য');
  String get aiAssistant =>
      _t(ko: 'AI 질문', en: 'AI Assistant', zh: 'AI问答', bn: 'AI সহকারী');
  String get aiAssistantDesc => _t(
        ko: '교내 생활, 시설, 서비스 등\n무엇이든 물어보세요',
        en: 'Ask anything about campus life,\nfacilities, and services',
        zh: '关于校园生活、设施、服务等\n任何问题都可以询问',
        bn: 'ক্যাম্পাস জীবন, সুবিধা এবং সেবা সম্পর্কে\nযেকোনো প্রশ্ন করুন',
      );

  // 서비스 목록·상세
  String get selectService => _t(
      ko: '필요한 서비스를 선택하세요',
      en: 'Select a service',
      zh: '请选择所需服务',
      bn: 'একটি সেবা নির্বাচন করুন');
  String get locationLabel =>
      _t(ko: '이용 장소', en: 'Location', zh: '使用地点', bn: 'অবস্থান');
  String get hoursLabel =>
      _t(ko: '운영시간', en: 'Hours', zh: '运营时间', bn: 'সময়সূচি');
  String get requirementsLabel =>
      _t(ko: '준비물', en: 'Requirements', zh: '所需材料', bn: 'প্রয়োজনীয় জিনিস');
  String get targetUsersLabel =>
      _t(ko: '이용 대상', en: 'Target users', zh: '适用对象', bn: 'লক্ষ্য ব্যবহারকারী');
  String get checkLocation =>
      _t(ko: '위치 확인', en: 'Check location', zh: '确认位置', bn: 'অবস্থান দেখুন');
  String get startProcedure => _t(
      ko: '절차 시작',
      en: 'Start procedure',
      zh: '开始流程',
      bn: 'প্রক্রিয়া শুরু করুন');
  String get verifiedBadge =>
      _t(ko: '검수 완료', en: 'Verified', zh: '审核完成', bn: 'যাচাইকৃত');

  // 준비물 화면
  String get preVisitTitle => _t(
      ko: '방문 전 준비',
      en: 'Pre-visit checklist',
      zh: '访问前准备',
      bn: 'পরিদর্শনের আগে প্রস্তুতি');
  String get checklist =>
      _t(ko: '준비물 체크리스트', en: 'Checklist', zh: '准备清单', bn: 'চেকলিস্ট');
  String get procedure =>
      _t(ko: '절차', en: 'Procedure', zh: '流程', bn: 'প্রক্রিয়া');
  String get preVisitNotes => _t(
      ko: '방문 전 안내사항',
      en: 'Before you go',
      zh: '访问前注意事项',
      bn: 'যাওয়ার আগে জানুন');

  // 단계 화면
  String get stepOf => ''; // "{current} / {total} 단계" — 포맷 메서드 사용
  String stepProgress(int current, int total) => _t(
        ko: '$current / $total 단계',
        en: 'Step $current of $total',
        zh: '第$current步 / 共$total步',
        bn: 'ধাপ $current / $total',
      );
  String get caution =>
      _t(ko: '주의사항', en: 'Caution', zh: '注意事项', bn: 'সতর্কতা');
  String get askAI =>
      _t(ko: 'AI에게 질문', en: 'Ask AI', zh: '询问AI', bn: 'AI-কে জিজ্ঞেস করুন');
  String get trackProgress =>
      _t(ko: '진행이 막혔어요', en: 'I\'m stuck', zh: '遇到问题了', bn: 'আমি আটকে গেছি');
  String get prevStep => _t(ko: '이전', en: 'Prev', zh: '上一步', bn: 'আগে');
  String get nextStep => _t(ko: '다음', en: 'Next', zh: '下一步', bn: 'পরে');

  // 완료 화면
  String get completionTitle =>
      _t(ko: '절차를 완료했어요!', en: 'All done!', zh: '流程完成！', bn: 'সম্পন্ন হয়েছে!');
  String completionMessage(String serviceName) => _t(
        ko: '$serviceName 절차가 정상적으로 완료되었어요!\n발급된 내용을 꼭 확인해 주세요.',
        en: 'The $serviceName procedure has been completed successfully!\nPlease check the issued document.',
        zh: '$serviceName流程已成功完成！\n请务必确认发放的内容。',
        bn: '$serviceName প্রক্রিয়া সফলভাবে সম্পন্ন হয়েছে!\nইস্যু করা নথি অবশ্যই পরীক্ষা করুন।',
      );
  String get followUpTitle =>
      _t(ko: '후속 확인사항', en: 'Follow-up', zh: '后续确认事项', bn: 'পরবর্তী পদক্ষেপ');
  String get goHome => _t(ko: '홈으로', en: 'Go home', zh: '返回首页', bn: 'হোমে যান');
  String get viewAgain =>
      _t(ko: '다시 보기', en: 'View again', zh: '再次查看', bn: 'আবার দেখুন');

  // 전화번호부
  String get directoryTitle =>
      _t(ko: '전화번호부', en: 'Directory', zh: '电话号码簿', bn: 'ডিরেক্টরি');
  String get searchDept => _t(
      ko: '부서·업무 검색',
      en: 'Search department or duty',
      zh: '搜索部门·业务',
      bn: 'বিভাগ বা কাজ অনুসন্ধান করুন');
  String get call => _t(ko: '전화', en: 'Call', zh: '拨打', bn: 'কল করুন');
  String get copy => _t(ko: '복사', en: 'Copy', zh: '复制', bn: 'কপি করুন');
  String get copied => _t(ko: '복사됨', en: 'Copied', zh: '已复制', bn: 'কপি হয়েছে');
  String get noPhone =>
      _t(ko: '번호 미입력', en: 'No phone number', zh: '未输入号码', bn: 'ফোন নম্বর নেই');

  // 온라인 서비스
  String get onlineTitle => _t(
      ko: '교내 온라인 서비스', en: 'Online Services', zh: '校内在线服务', bn: 'অনলাইন সেবা');
  String get openLink => _t(ko: '열기', en: 'Open', zh: '打开', bn: 'খুলুন');
  String get courseReg => _t(
      ko: '수강신청', en: 'Course Registration', zh: '选课申请', bn: 'কোর্স নিবন্ধন');
  String get syllabus =>
      _t(ko: '강의계획서', en: 'Syllabus', zh: '课程计划书', bn: 'সিলেবাস');
  String get elSystem => _t(
      ko: 'EL (e-Learning)',
      en: 'EL (e-Learning)',
      zh: 'EL（网络学习）',
      bn: 'EL (ই-লার্নিং)');

  // ===== 구역: [AI] AI 도우미 문구 묶음 [흐름:AI도우미 6] =====
  // - [입력검증] questionEmpty / questionTooLong: 질문 Form validator 문구 (빈 값, 300자 초과)
  // - [AI] AI 오류 문구: aiVersionMismatch(409) / aiRateLimited(429) / aiTimeout(시간 초과) / aiUnavailable(그 밖) → AssistantViewModel.send()
  // - [AI] demoAnswer / demoNoMatch / aiRecommendedService: Demo 응답·추천 서비스 문구
  // AI 챗봇
  String get assistantTitle =>
      _t(ko: 'AI 도우미', en: 'AI Assistant', zh: 'AI助手', bn: 'AI সহকারী');
  String get assistantHint => _t(
      ko: '질문을 입력하세요',
      en: 'Type your question',
      zh: '请输入问题',
      bn: 'আপনার প্রশ্ন লিখুন');
  String get officialLabel =>
      _t(ko: '공식 자료', en: 'Official', zh: '官方资料', bn: 'অফিসিয়াল');
  String get tipLabel =>
      _t(ko: '재학생 팁', en: 'Student tip', zh: '在校生经验', bn: 'ছাত্র টিপস');
  String get helpful =>
      _t(ko: '도움이 됐어요', en: 'Helpful', zh: '有帮助', bn: 'সহায়ক');
  String get askAgain =>
      _t(ko: '다시 질문', en: 'Ask again', zh: '再次提问', bn: 'আবার জিজ্ঞেস করুন');
  String get questionEmpty => _t(
        ko: '질문을 입력해 주세요.',
        en: 'Please enter your question.',
        zh: '请输入问题。',
        bn: 'অনুগ্রহ করে আপনার প্রশ্ন লিখুন।',
      );
  String questionTooLong(int max) => _t(
        ko: '질문은 $max자 이내로 입력해 주세요.',
        en: 'Please keep your question within $max characters.',
        zh: '问题请控制在$max字以内。',
        bn: 'অনুগ্রহ করে প্রশ্নটি $max অক্ষরের মধ্যে লিখুন।',
      );
  String get aiVersionMismatch => _t(
        ko: '앱 데이터 버전이 맞지 않습니다. 앱을 업데이트해 주세요.',
        en: 'App data version does not match. Please update the app.',
        zh: '应用数据版本不一致，请更新应用。',
        bn: 'অ্যাপের ডেটা সংস্করণ মিলছে না। অনুগ্রহ করে অ্যাপ আপডেট করুন।',
      );
  String get aiRateLimited => _t(
        ko: '잠시 후 다시 질문해 주세요.',
        en: 'Please try asking again in a moment.',
        zh: '请稍后再提问。',
        bn: 'অনুগ্রহ করে কিছুক্ষণ পরে আবার জিজ্ঞেস করুন।',
      );
  String get aiTimeout => _t(
        ko: '응답 시간이 초과되었습니다. 다시 시도해 주세요.',
        en: 'The request timed out. Please try again.',
        zh: '请求超时，请重试。',
        bn: 'অনুরোধের সময় শেষ হয়েছে। অনুগ্রহ করে আবার চেষ্টা করুন।',
      );
  String demoAnswer(String serviceName, String location, String hours) => _t(
        ko: '[데모 응답] $serviceName 안내입니다.\n이용 장소: $location\n운영시간: $hours',
        en: '[Demo reply] Here is the guide for $serviceName.\nLocation: $location\nHours: $hours',
        zh: '[演示回复] 这是$serviceName的指南。\n使用地点：$location\n运营时间：$hours',
        bn: '[ডেমো উত্তর] $serviceName গাইড।\nঅবস্থান: $location\nসময়সূচি: $hours',
      );
  String get demoNoMatch => _t(
        ko: '[데모 응답] 질문에 맞는 서비스를 찾지 못했습니다.\n앱 내 안내를 확인하거나 관련 부서에 문의하세요.',
        en: '[Demo reply] No matching service was found.\nPlease check in-app guides or contact the relevant office.',
        zh: '[演示回复] 未找到相关服务。\n请查看应用内指南或联系相关部门。',
        bn: '[ডেমো উত্তর] মিল থাকা কোনো সেবা পাওয়া যায়নি।\nঅ্যাপ গাইড দেখুন বা সংশ্লিষ্ট অফিসে যোগাযোগ করুন।',
      );
  String aiRecommendedService(String serviceName) => _t(
        ko: '추천 서비스: $serviceName',
        en: 'Recommended service: $serviceName',
        zh: '推荐服务：$serviceName',
        bn: 'প্রস্তাবিত সেবা: $serviceName',
      );
  String get aiUnavailable => _t(
        ko: 'AI 서비스를 일시적으로 이용할 수 없습니다.\n앱 내 안내를 확인하거나 관련 부서에 문의하세요.',
        en: 'AI service is temporarily unavailable.\nPlease check in-app guides or contact the relevant office.',
        zh: 'AI服务暂时不可用。\n请查看应用内指南或联系相关部门。',
        bn: 'AI সেবা সাময়িকভাবে অনুপলব্ধ।\nঅ্যাপ গাইড দেখুন বা সংশ্লিষ্ট অফিসে যোগাযোগ করুন।',
      );

  // ===== 구역: 설정·캠퍼스 지도·완료 후속 안내 문구 =====
  // 설정
  String get settingsTitle =>
      _t(ko: '설정', en: 'Settings', zh: '设置', bn: 'সেটিংস');
  String get languageSection =>
      _t(ko: '언어', en: 'Language', zh: '语言', bn: 'ভাষা');
  String get dataVersion =>
      _t(ko: '데이터 버전', en: 'Data version', zh: '数据版本', bn: 'ডেটা সংস্করণ');
  String get sourceInfo =>
      _t(ko: '출처 정보', en: 'Source info', zh: '资料来源', bn: 'উৎস তথ্য');

  // 캠퍼스 지도 (보류)
  String get campusTitle =>
      _t(ko: '캠퍼스 지도', en: 'Campus Map', zh: '校园地图', bn: 'ক্যাম্পাস মানচিত্র');
  String get mapComingSoon => _t(
        ko: '캠퍼스 지도는 준비 중입니다.',
        en: 'Campus map is coming soon.',
        zh: '校园地图正在准备中。',
        bn: 'ক্যাম্পাস মানচিত্র শীঘ্রই আসছে।',
      );
  String get locationUnavailable => _t(
        ko: '위치 정보 준비 중',
        en: 'Location info unavailable',
        zh: '位置信息准备中',
        bn: 'অবস্থানের তথ্য প্রস্তুত হচ্ছে',
      );
  String get urlPending =>
      _t(ko: 'URL 준비 중', en: 'URL pending', zh: 'URL准备中', bn: 'URL অপেক্ষমাণ');
  String get cannotOpenLink => _t(
        ko: '링크를 열 수 없습니다.',
        en: 'Cannot open link.',
        zh: '无法打开链接。',
        bn: 'লিঙ্ক খোলা যাচ্ছে না।',
      );

  // 완료 화면 후속 확인사항
  String get followUpCheckDoc => _t(
        ko: '발급된 내용을 꼭 확인해 주세요.',
        en: 'Please check the issued document.',
        zh: '请务必确认发放的内容。',
        bn: 'ইস্যু করা নথি অবশ্যই পরীক্ষা করুন।',
      );
  String get followUpSavePrint => _t(
        ko: '필요한 경우, 저장하거나 출력할 수 있어요.',
        en: 'You can save or print it if needed.',
        zh: '如有需要，可以保存或打印。',
        bn: 'প্রয়োজনে সংরক্ষণ বা প্রিন্ট করতে পারবেন।',
      );

  // ===== 구역: 언어 선택 문구 [흐름:언어선택 1] =====
  // 언어 선택
  String get selectLanguage => _t(
        ko: '사용 언어를 선택하세요',
        en: 'Select your language',
        zh: '请选择使用语言',
        bn: 'আপনার ভাষা নির্বাচন করুন',
      );
  String get languageSelectDesc => _t(
        ko: '앱 메뉴와 안내문이 선택한 언어로 표시됩니다.\n설정에서 언제든지 변경할 수 있습니다.',
        en: 'Menus and guides will be shown in the selected language.\nYou can change this anytime in Settings.',
        zh: '应用菜单和指南将以所选语言显示。\n可以随时在设置中更改。',
        bn: 'মেনু এবং গাইড নির্বাচিত ভাষায় প্রদর্শিত হবে।\nসেটিংসে যেকোনো সময় পরিবর্তন করতে পারবেন।',
      );
  String get confirm =>
      _t(ko: '확인', en: 'Confirm', zh: '确认', bn: 'নিশ্চিত করুন');
  String get complete => _t(ko: '완료', en: 'Done', zh: '完成', bn: 'সম্পন্ন');

  // ===== 구역: 공통 문구 (retry는 _LoadErrorView 다시 시도 버튼에도 사용) =====
  // 공통
  String get loading =>
      _t(ko: '로딩 중...', en: 'Loading...', zh: '加载中...', bn: 'লোড হচ্ছে...');
  String get error => _t(
      ko: '오류가 발생했습니다',
      en: 'An error occurred',
      zh: '发生了错误',
      bn: 'একটি ত্রুটি হয়েছে');
  String get retry =>
      _t(ko: '다시 시도', en: 'Retry', zh: '重试', bn: 'আবার চেষ্টা করুন');
  String get noData =>
      _t(ko: '데이터가 없습니다', en: 'No data', zh: '暂无数据', bn: 'কোনো ডেটা নেই');
  String get close => _t(ko: '닫기', en: 'Close', zh: '关闭', bn: 'বন্ধ করুন');
  String get back => _t(ko: '뒤로', en: 'Back', zh: '返回', bn: 'পেছনে');

  // ===== 구역: 단계 안내 지도·건물 배치도 문구 [흐름:서비스안내 5] =====
  // 단계 안내 지도 (도보 길찾기)
  String get myLocation =>
      _t(ko: '내 위치', en: 'My location', zh: '我的位置', bn: 'আমার অবস্থান');
  String get mapTapMyLocation => _t(
        ko: '오른쪽 아래 버튼을 누르면 현재 위치에서 도보 경로를 보여드려요.',
        en: 'Tap the button at the bottom right to see the walking route from your location.',
        zh: '点击右下角按钮，即可查看从当前位置出发的步行路线。',
        bn: 'আপনার অবস্থান থেকে হাঁটার পথ দেখতে নিচে ডানদিকের বোতামে চাপুন।',
      );
  String get mapFindingRoute => _t(
        ko: '도보 경로를 찾는 중...',
        en: 'Finding walking route...',
        zh: '正在查找步行路线...',
        bn: 'হাঁটার পথ খোঁজা হচ্ছে...',
      );
  String walkingSummary(int minutes, int meters) => _t(
        ko: '도보 약 $minutes분 · ${_distance(meters)}',
        en: 'About $minutes min walk · ${_distance(meters)}',
        zh: '步行约$minutes分钟 · ${_distance(meters)}',
        bn: 'হেঁটে প্রায় $minutes মিনিট · ${_distance(meters)}',
      );
  String get locationPermissionDenied => _t(
        ko: '현재 위치를 표시하려면 위치 권한이 필요해요.',
        en: 'Location permission is required to show your current location.',
        zh: '需要位置权限才能显示您的当前位置。',
        bn: 'আপনার বর্তমান অবস্থান দেখাতে অবস্থানের অনুমতি প্রয়োজন।',
      );
  String get locationPermissionForever => _t(
        ko: '위치 권한이 꺼져 있어요. 설정에서 위치 권한을 허용해 주세요.',
        en: 'Location permission is turned off. Please allow it in Settings.',
        zh: '位置权限已关闭，请在设置中允许。',
        bn: 'অবস্থানের অনুমতি বন্ধ আছে। সেটিংসে অনুমতি দিন।',
      );
  String get locationServiceOff => _t(
        ko: '휴대폰의 위치(GPS)가 꺼져 있어요. 켜고 다시 시도해 주세요.',
        en: 'Location (GPS) is turned off. Please turn it on and try again.',
        zh: '手机定位(GPS)已关闭，请开启后重试。',
        bn: 'ফোনের লোকেশন (GPS) বন্ধ। চালু করে আবার চেষ্টা করুন।',
      );
  String get openSettings =>
      _t(ko: '설정 열기', en: 'Open Settings', zh: '打开设置', bn: 'সেটিংস খুলুন');
  String get routeUnavailable => _t(
        ko: '도보 경로를 불러오지 못했어요. 지도의 건물 위치를 참고해 주세요.',
        en: 'Could not load the walking route. Please use the building marker on the map.',
        zh: '无法加载步行路线，请参考地图上的建筑位置。',
        bn: 'হাঁটার পথ লোড করা যায়নি। মানচিত্রে ভবনের চিহ্ন দেখুন।',
      );

  String _distance(int meters) =>
      meters >= 1000 ? '${(meters / 1000).toStringAsFixed(1)}km' : '${meters}m';

  // 건물 내 배치도 길찾기
  String floorLabel(int floor) =>
      _t(ko: '$floor층', en: '${floor}F', zh: '$floor楼', bn: '$floor তলা');
  String get floorPlanYouAreHere => _t(
      ko: '현위치 (계단·엘리베이터)',
      en: 'You are here (stairs·elevator)',
      zh: '当前位置（楼梯·电梯）',
      bn: 'আপনি এখানে (সিঁড়ি·লিফট)');
  String get floorPlanKiosk => _t(
      ko: '무인발급기',
      en: 'Certificate kiosk',
      zh: '自助发证机',
      bn: 'সার্টিফিকেট কিওস্ক');
  String get floorPlanRoute => _t(ko: '이동 경로', en: 'Route', zh: '路线', bn: 'পথ');
  String get floorPlanZoomHint => _t(
        ko: '배치도를 누르면 크게 볼 수 있어요.',
        en: 'Tap the floor plan to view it larger.',
        zh: '点击平面图可放大查看。',
        bn: 'বড় করে দেখতে ফ্লোর প্ল্যানে চাপুন।',
      );

  // ===== 구역: 장학금 통역 통화 문구 묶음 (기획서 추가 범위, 이 아래 파일 끝까지) =====
  // [흐름:통역통화 5] [흐름:통역통화 6] 듣기·번역 상태 문구, pleaseSayAgain은 10초 무응답 안내(_onNoSpeech)
  // 장학금 통역 통화: 듣기·침묵 감지·번역 (P2, 통화 화면에서 사용)
  String get listeningNow =>
      _t(ko: '듣는 중', en: 'Listening', zh: '正在聆听', bn: 'শুনছি');
  String get translatingNow =>
      _t(ko: '번역 중', en: 'Translating', zh: '正在翻译', bn: 'অনুবাদ হচ্ছে');
  String get recognizedText =>
      _t(ko: '인식 중인 문장', en: 'Recognizing', zh: '正在识别', bn: 'শনাক্ত হচ্ছে');
  String get originalText =>
      _t(ko: '원문', en: 'Original', zh: '原文', bn: 'মূল লেখা');
  String get translatedText =>
      _t(ko: '번역', en: 'Translation', zh: '译文', bn: 'অনুবাদ');
  String get pleaseSayAgain => _t(
      ko: '다시 말해 주세요',
      en: 'Please say it again',
      zh: '请再说一遍',
      bn: 'অনুগ্রহ করে আবার বলুন');
  String get translateFailed => _t(
        ko: '번역에 실패했어요. 다시 말해 주세요.',
        en: 'Translation failed. Please say it again.',
        zh: '翻译失败，请再说一遍。',
        bn: 'অনুবাদ ব্যর্থ হয়েছে। অনুগ্রহ করে আবার বলুন।',
      );
  // [AI] [흐름:통역통화 7] AI 음성 재생 상태·실패 문구
  // P3: AI 음성 재생
  String get playingNow =>
      _t(ko: '재생 중', en: 'Playing', zh: '正在播放', bn: 'চলছে');
  String get voiceFailed => _t(
        ko: '음성 재생에 실패했어요. 자막을 확인해 주세요.',
        en: 'Could not play the voice. Please check the subtitles.',
        zh: '语音播放失败，请查看字幕。',
        bn: 'ভয়েস চালানো যায়নি। অনুগ্রহ করে সাবটাইটেল দেখুন।',
      );
  // [AI] [흐름:통역통화 4] CallViewModel._playIntro()가 AppStrings(_myLang).callIntro로 읽어 재생
  // P4 통화 연결 안내문: ko는 담당자가, en·zh·bn은 학생이 듣는 문장
  String get callIntro => _t(
        ko: 'CAIN 통역 통화입니다. 학생의 말은 한국어로, 담당자님의 말씀은 학생이 선택한 언어로 번역됩니다. 내 차례에 말하기 시작을 누르고 말씀하신 뒤 완료·전송을 눌러 주세요.',
        en: "You are connected through CAIN interpretation. Your words will be translated into Korean, and replies into English. On your turn, tap Start speaking. When finished, tap Send.",
        zh: '您已通过 CAIN AI 口译接通。您的话将翻译成韩语传达给负责人，负责人的韩语回复将翻译成中文播放给您。说完后请等待 5 秒。',
        bn: 'আপনি CAIN AI দোভাষীর মাধ্যমে সংযুক্ত হয়েছেন। আপনার কথা কোরিয়ান ভাষায় অনুবাদ করে কর্মকর্তাকে শোনানো হবে, এবং কর্মকর্তার কোরিয়ান উত্তর বাংলায় অনুবাদ করে আপনাকে শোনানো হবে। কথা শেষ করার পর ৫ সেকেন্ড অপেক্ষা করুন।',
      );
  String get startSpeaking =>
      _t(ko: '말하기 시작', en: 'Start speaking', zh: '开始说话', bn: 'কথা শুরু করুন');
  String get sendSpeech => _t(ko: '완료·전송', en: 'Send', zh: '发送', bn: 'পাঠান');
  String get yourTurn => _t(
      ko: '통화 중 · 내 차례',
      en: 'Connected · Your turn',
      zh: '已连接 · 轮到您',
      bn: 'সংযুক্ত · আপনার পালা');
  String get waitingReady => _t(
      ko: '상대 기기의 안내·마이크 준비 대기',
      en: 'Waiting for the other phone to be ready',
      zh: '等待对方设备准备',
      bn: 'অন্য ফোন প্রস্তুত হওয়ার অপেক্ষা');
  String get reconnectingCall => _t(
      ko: '서버 연결 확인 중 · 네트워크를 확인해 주세요',
      en: 'Checking connection · Check your network',
      zh: '正在检查连接，请检查网络',
      bn: 'সংযোগ পরীক্ষা হচ্ছে · নেটওয়ার্ক দেখুন');
  String get sentToPeer => _t(
      ko: '전달됨 · 상대 음성 재생 대기',
      en: 'Delivered · Waiting for playback',
      zh: '已送达 · 等待播放',
      bn: 'পৌঁছেছে · শোনানোর অপেক্ষা');
  String get playedByPeer => _t(
      ko: '상대 기기 재생 완료',
      en: 'Played on the other phone',
      zh: '对方已播放',
      bn: 'অন্য ফোনে শোনানো হয়েছে');
  String get demoCallWarning => _t(
      ko: '모의 모드 · 실제 번역·음성이 아닙니다',
      en: 'Demo mode · No real translation or audio',
      zh: '演示模式 · 无真实翻译或语音',
      bn: 'ডেমো · প্রকৃত অনুবাদ বা অডিও নয়');
  String get speechUnavailable => _t(
        ko: '음성 인식을 사용할 수 없어요. 마이크 권한을 확인해 주세요.',
        en: 'Speech recognition is unavailable. Please check the microphone permission.',
        zh: '无法使用语音识别，请检查麦克风权限。',
        bn: 'ভয়েস শনাক্তকরণ ব্যবহার করা যাচ্ছে না। মাইক্রোফোনের অনুমতি দেখুন।',
      );
  // ===== 구역: 역할 선택·가입 문구 [흐름:가입 1] [흐름:가입 2] [입력검증] =====
  // 역할 선택·가입 (장학금 통역 통화 장면 00)
  String get roleSelectTitle => _t(
        ko: '어떤 사용자로 시작할까요?',
        en: 'How will you use Cain?',
        zh: '您将以什么身份使用Cain？',
        bn: 'আপনি কীভাবে Cain ব্যবহার করবেন?',
      );
  String get roleStudent =>
      _t(ko: '학생', en: 'Student', zh: '学生', bn: 'শিক্ষার্থী');
  String get roleStudentDesc => _t(
        ko: '장학금 문의와 통역 통화를 요청해요',
        en: 'Ask about scholarships and request interpreted calls',
        zh: '咨询奖学金并请求翻译通话',
        bn: 'বৃত্তি সম্পর্কে জানুন এবং দোভাষী কল অনুরোধ করুন',
      );
  String get roleStaff =>
      _t(ko: '담당자', en: 'Staff', zh: '工作人员', bn: 'কর্মকর্তা');
  String get roleStaffDesc => _t(
        ko: '학생의 통역 통화를 받아요',
        en: 'Receive interpreted calls from students',
        zh: '接听学生的翻译通话',
        bn: 'শিক্ষার্থীদের দোভাষী কল গ্রহণ করুন',
      );
  String get signUpTitle => _t(
      ko: '학생 정보 입력',
      en: 'Student information',
      zh: '填写学生信息',
      bn: 'শিক্ষার্থীর তথ্য');
  String get staffSetupTitle => _t(
      ko: '담당자 정보 입력',
      en: 'Staff information',
      zh: '填写工作人员信息',
      bn: 'কর্মকর্তার তথ্য');
  String get fieldName => _t(ko: '이름', en: 'Name', zh: '姓名', bn: 'নাম');
  String get fieldStudentId =>
      _t(ko: '학번', en: 'Student ID', zh: '学号', bn: 'শিক্ষার্থী আইডি');
  String get fieldMajor => _t(ko: '학과', en: 'Major', zh: '专业', bn: 'বিভাগ');
  String get fieldGrade => _t(ko: '학년', en: 'Year', zh: '年级', bn: 'বর্ষ');
  String get fieldPhone => _t(ko: '연락처', en: 'Phone', zh: '联系电话', bn: 'ফোন');
  String get fieldEmail => _t(ko: '이메일', en: 'Email', zh: '电子邮箱', bn: 'ইমেইল');
  String get fieldNationality =>
      _t(ko: '국적', en: 'Nationality', zh: '国籍', bn: 'জাতীয়তা');
  String get fieldStaffDepartment =>
      _t(ko: '담당 부서', en: 'Department', zh: '所属部门', bn: 'দপ্তর');
  String get validationRequired => _t(
        ko: '필수 입력 항목이에요.',
        en: 'This field is required.',
        zh: '此项为必填项。',
        bn: 'এই ঘরটি পূরণ করা আবশ্যক।',
      );
  String get validationStudentId => _t(
        ko: '학번은 숫자 10자리로 입력해 주세요.',
        en: 'Student ID must be 10 digits.',
        zh: '学号须为10位数字。',
        bn: 'শিক্ষার্থী আইডি ১০ সংখ্যার হতে হবে।',
      );
  String get validationEmail => _t(
        ko: '이메일 형식이 올바르지 않아요.',
        en: 'Please enter a valid email address.',
        zh: '电子邮箱格式不正确。',
        bn: 'সঠিক ইমেইল ঠিকানা লিখুন।',
      );
  String get saveAndStart => _t(
      ko: '저장하고 시작하기',
      en: 'Save and start',
      zh: '保存并开始',
      bn: 'সংরক্ষণ করে শুরু করুন');
  String get profileLoadFailed => _t(
        ko: '가입 정보를 불러오지 못했어요. 인터넷 연결을 확인해 주세요.',
        en: 'Could not load your profile. Please check your internet connection.',
        zh: '无法加载注册信息，请检查网络连接。',
        bn: 'প্রোফাইল লোড করা যায়নি। ইন্টারনেট সংযোগ পরীক্ষা করুন।',
      );
  String get profileSaveFailed => _t(
        ko: '가입 정보를 저장하지 못했어요. 잠시 후 다시 시도해 주세요.',
        en: 'Could not save your profile. Please try again later.',
        zh: '无法保存注册信息，请稍后重试。',
        bn: 'প্রোফাইল সংরক্ষণ করা যায়নি। পরে আবার চেষ্টা করুন।',
      );
  String get departmentLoadFailed => _t(
        ko: '부서 목록을 불러오지 못했어요.',
        en: 'Could not load the department list.',
        zh: '无法加载部门列表。',
        bn: 'দপ্তরের তালিকা লোড করা যায়নি।',
      );

  // ===== 구역: 장학금 문의 문구 [흐름:장학금문의 2] [흐름:장학금문의 3] =====
  // 장면 01: 장학금 문의 (P4)
  String get scholarshipInquiry => _t(
      ko: '장학금 문의 (통역 통화)',
      en: 'Scholarship inquiry (interpreted call)',
      zh: '奖学金咨询（翻译通话）',
      bn: 'বৃত্তি জিজ্ঞাসা (দোভাষী কল)');
  String get scholarshipInquiryDesc => _t(
        ko: '공지 링크로 담당 부서를 찾고\nAI 통역으로 전화해요',
        en: 'Find the office from the notice link\nand call with AI interpretation',
        zh: '通过公告链接找到负责部门\n并使用AI翻译通话',
        bn: 'নোটিশ লিঙ্ক থেকে দপ্তর খুঁজুন\nএবং AI দোভাষী দিয়ে কল করুন',
      );
  String get inquiryTitle => _t(
      ko: '장학금 문의',
      en: 'Scholarship inquiry',
      zh: '奖学金咨询',
      bn: 'বৃত্তি জিজ্ঞাসা');
  String get noticeUrlLabel =>
      _t(ko: '공지 링크', en: 'Notice link', zh: '公告链接', bn: 'নোটিশ লিঙ্ক');
  String get noticeUrlHint => _t(
        ko: '비워 두면 데모 공지를 사용해요',
        en: 'Leave empty to use the demo notice',
        zh: '留空则使用演示公告',
        bn: 'খালি রাখলে ডেমো নোটিশ ব্যবহার হবে',
      );
  String get requestLabel =>
      _t(ko: '요청 내용', en: 'Your request', zh: '请求内容', bn: 'আপনার অনুরোধ');
  String get requestHint => _t(
        ko: '예: 이 장학금에 신청할 수 있는지 묻고 싶어요',
        en: 'e.g. I want to ask if I can apply for this scholarship',
        zh: '例如：我想咨询能否申请这项奖学金',
        bn: 'যেমন: আমি জানতে চাই এই বৃত্তিতে আবেদন করতে পারি কিনা',
      );
  String requestTooLong(int max) => _t(
        ko: '요청 내용은 $max자 이내로 입력해 주세요.',
        en: 'Please keep your request within $max characters.',
        zh: '请求内容请控制在$max字以内。',
        bn: 'অনুগ্রহ করে অনুরোধটি $max অক্ষরের মধ্যে লিখুন।',
      );
  String get findDepartment => _t(
      ko: '담당 부서 찾기', en: 'Find the office', zh: '查找负责部门', bn: 'দপ্তর খুঁজুন');
  String get scholarshipLabel =>
      _t(ko: '장학금', en: 'Scholarship', zh: '奖学金', bn: 'বৃত্তি');
  String get departmentLabel =>
      _t(ko: '담당 부서', en: 'Office', zh: '负责部门', bn: 'দপ্তর');
  String get deadlineLabel =>
      _t(ko: '마감', en: 'Deadline', zh: '截止', bn: 'শেষ সময়');
  String get contactSourceLabel =>
      _t(ko: '연락처 출처', en: 'Contact source', zh: '联系方式来源', bn: 'যোগাযোগের উৎস');
  String get interpretLanguage =>
      _t(ko: '통역 언어', en: 'Interpretation', zh: '翻译语言', bn: 'দোভাষী ভাষা');
  String get languagePair => languagePairFor(locale);

  String languagePairFor(String studentLang) {
    final label = kSupportedLocales
        .firstWhere(
          (language) => language.code == studentLang,
          orElse: () => kSupportedLocales[1],
        )
        .label;
    return '$label ↔ 한국어';
  }

  String get startInterpretCall => _t(
      ko: '통역 통화 시작',
      en: 'Start interpreted call',
      zh: '开始翻译通话',
      bn: 'দোভাষী কল শুরু করুন');
  String get scholarshipNotFound => _t(
        ko: '장학금 정보를 찾지 못했어요.',
        en: 'Could not find the scholarship information.',
        zh: '未找到奖学金信息。',
        bn: 'বৃত্তির তথ্য পাওয়া যায়নি।',
      );
  String get callStartFailed => _t(
        ko: '통화를 시작하지 못했어요. 인터넷 연결을 확인해 주세요.',
        en: 'Could not start the call. Please check your internet connection.',
        zh: '无法开始通话，请检查网络连接。',
        bn: 'কল শুরু করা যায়নি। ইন্টারনেট সংযোগ দেখুন।',
      );

  // ===== 구역: 담당자 대기·받기 문구 [흐름:통역통화 1] [흐름:통역통화 2] =====
  // 장면 02: 담당자 대기·받기 (P4)
  String get staffWaitingTitle => _t(
      ko: '통화 요청 대기',
      en: 'Waiting for calls',
      zh: '等待通话请求',
      bn: 'কলের অপেক্ষা');
  String get waitingForCalls => _t(
        ko: '학생의 통화 요청을 기다리고 있어요',
        en: 'Waiting for call requests from students',
        zh: '正在等待学生的通话请求',
        bn: 'শিক্ষার্থীদের কল অনুরোধের অপেক্ষা করছি',
      );
  String get incomingCallTitle => _t(
      ko: '📞 학생 통역 통화 요청',
      en: '📞 Interpreted call request',
      zh: '📞 学生翻译通话请求',
      bn: '📞 শিক্ষার্থীর দোভাষী কল অনুরোধ');
  String get acceptCall =>
      _t(ko: '받기', en: 'Accept', zh: '接听', bn: 'গ্রহণ করুন');
  String get acceptFailed => _t(
        ko: '통화를 받지 못했어요. 다시 시도해 주세요.',
        en: 'Could not accept the call. Please try again.',
        zh: '无法接听通话，请重试。',
        bn: 'কল গ্রহণ করা যায়নি। আবার চেষ্টা করুন।',
      );
  String get incomingLoadFailed => _t(
        ko: '통화 요청을 불러오지 못했어요. 인터넷 연결을 확인해 주세요.',
        en: 'Could not load call requests. Please check your internet connection.',
        zh: '无法加载通话请求，请检查网络连接。',
        bn: 'কল অনুরোধ লোড করা যায়নি। ইন্টারনেট সংযোগ দেখুন।',
      );

  // ===== 구역: 통화 화면 문구 [흐름:통역통화 3] [흐름:통역통화 8] =====
  // 통화 화면 (P4: 연결·시간·종료)
  String get callConnecting =>
      _t(ko: '연결 중', en: 'Connecting', zh: '正在连接', bn: 'সংযোগ হচ্ছে');
  String get callTalking =>
      _t(ko: '통화 중', en: 'In call', zh: '通话中', bn: 'কলে আছেন');
  String get callEnded => _t(
      ko: '통화가 종료되었어요',
      en: 'The call has ended',
      zh: '通话已结束',
      bn: 'কল শেষ হয়েছে');
  String get introPlaying => _t(
      ko: '안내 음성 재생 중',
      en: 'Playing the guide message',
      zh: '正在播放提示语音',
      bn: 'নির্দেশনা বার্তা চলছে');
  String get mute => _t(ko: '음소거', en: 'Mute', zh: '静音', bn: 'মিউট');
  String get mutedNow =>
      _t(ko: '음소거 중', en: 'Muted', zh: '已静音', bn: 'মিউট করা আছে');
  String get endCall => _t(ko: '종료', en: 'End', zh: '结束', bn: 'শেষ করুন');
  String get leaveCall => _t(ko: '나가기', en: 'Leave', zh: '离开', bn: 'বের হন');
  String get callLoadFailed => _t(
        ko: '통화 상태를 불러오지 못했어요. 인터넷 연결을 확인해 주세요.',
        en: 'Could not load the call status. Please check your internet connection.',
        zh: '无法加载通话状态，请检查网络连接。',
        bn: 'কলের অবস্থা লোড করা যায়নি। ইন্টারনেট সংযোগ দেখুন।',
      );
  String get waitingOtherTurn => _t(
      ko: '상대방 차례',
      en: "Other person's turn",
      zh: '对方发言中',
      bn: 'অপর পক্ষের পালা');
  String get playingTranslation => _t(
      ko: '번역 음성 재생 중',
      en: 'Playing translation',
      zh: '正在播放翻译语音',
      bn: 'অনুবাদ চলছে');
  String get demoLabel => _t(ko: '시연용', en: 'Demo', zh: '演示', bn: 'ডেমো');
  String get turnChangeFailed => _t(
        ko: '차례를 넘기지 못했어요. 인터넷 연결을 확인해 주세요.',
        en: 'Could not pass the turn. Please check your internet connection.',
        zh: '无法切换发言顺序，请检查网络连接。',
        bn: 'পালা বদলানো যায়নি। ইন্টারনেট সংযোগ দেখুন।',
      );
  // ===== 구역: 통화 요약 문구 [흐름:통화요약 4] =====
  // 장면 04 끝: 통화 요약 (P6)
  String get callSummaryTitle =>
      _t(ko: '통화 요약', en: 'Call summary', zh: '通话摘要', bn: 'কলের সারাংশ');
  String get summaryEligibility =>
      _t(ko: '신청 대상', en: 'Eligibility', zh: '申请资格', bn: 'যোগ্যতা');
  String get summaryDocuments => _t(
      ko: '준비 서류',
      en: 'Required documents',
      zh: '所需材料',
      bn: 'প্রয়োজনীয় কাগজপত্র');
  String get summaryFormLocation => _t(
      ko: '신청서 위치',
      en: 'Where to get the form',
      zh: '申请表获取位置',
      bn: 'আবেদনপত্র কোথায় পাবেন');
  String get summarySubmitMethod => _t(
      ko: '제출 방법', en: 'How to submit', zh: '提交方式', bn: 'জমা দেওয়ার পদ্ধতি');
  String get summaryDeadline =>
      _t(ko: '마감', en: 'Deadline', zh: '截止时间', bn: 'শেষ সময়');
  String get writeApplication => _t(
      ko: '신청서 작성하기',
      en: 'Write the application',
      zh: '填写申请表',
      bn: 'আবেদনপত্র লিখুন');
  String get viewSummary =>
      _t(ko: '요약 보기', en: 'View summary', zh: '查看摘要', bn: 'সারাংশ দেখুন');
  String get summaryFailed => _t(
        ko: '요약을 만들지 못했어요. 다시 시도해 주세요.',
        en: 'Could not create the summary. Please try again.',
        zh: '无法生成摘要，请重试。',
        bn: 'সারাংশ তৈরি করা যায়নি। আবার চেষ্টা করুন।',
      );
  // ===== 구역: 신청서 실시간 패널·AI 작업 진행 문구 [흐름:신청서작성 1] [흐름:신청서작성 2] =====
  // 장면 05: 신청서 실시간 패널·AI 작업 (P7)
  String get formPanelTitle => _t(
        ko: '📝 장학금 신청서 작성 중 (AI 작업)',
        en: '📝 Filling in the application (AI at work)',
        zh: '📝 正在填写奖学金申请表（AI 处理中）',
        bn: '📝 বৃত্তির আবেদনপত্র পূরণ হচ্ছে (AI কাজ করছে)',
      );
  String get formSourceProfile =>
      _t(ko: '가입 정보', en: 'Profile', zh: '注册信息', bn: 'প্রোফাইল');
  String get formSourceCall => _t(ko: '통화', en: 'Call', zh: '通话', bn: 'কল');
  String get formSourceStudent =>
      _t(ko: '학생 입력', en: 'Your input', zh: '学生输入', bn: 'আপনার তথ্য');
  String get formEmpty => _t(ko: '비어 있음', en: 'Empty', zh: '未填写', bn: 'খালি');
  String get fieldReason =>
      _t(ko: '신청 사유', en: 'Reason', zh: '申请理由', bn: 'আবেদনের কারণ');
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

  String get formWorkTitle => _t(
      ko: '신청서 작성 (AI 작업)',
      en: 'Application (AI at work)',
      zh: '填写申请表（AI 处理）',
      bn: 'আবেদনপত্র (AI কাজ)');
  String get formStepOpenNotice => _t(
      ko: '장학금 공지 열기',
      en: 'Open the scholarship notice',
      zh: '打开奖学金公告',
      bn: 'বৃত্তির নোটিশ খোলা');
  String get formStepFindAttachment => _t(
      ko: '신청서 첨부파일 찾기',
      en: 'Find the application attachment',
      zh: '查找申请表附件',
      bn: 'আবেদনপত্রের সংযুক্তি খোঁজা');
  String get formStepDownload => _t(
      ko: '양식 다운로드·항목 확인',
      en: 'Download the form and check fields',
      zh: '下载表格并确认项目',
      bn: 'ফর্ম ডাউনলোড ও ঘর যাচাই');
  String get openNotice => _t(
      ko: '원본 공지 보기',
      en: 'View original notice',
      zh: '查看原始公告',
      bn: 'মূল নোটিশ দেখুন');
  String get nextReviewInfo => _t(
      ko: '다음: 정보 확인',
      en: 'Next: Review information',
      zh: '下一步：确认信息',
      bn: 'পরবর্তী: তথ্য যাচাই');
  String get formLoadFailed => _t(
        ko: '신청서 정보를 불러오지 못했어요. 인터넷 연결을 확인해 주세요.',
        en: 'Could not load the application. Please check your internet connection.',
        zh: '无法加载申请表信息，请检查网络连接。',
        bn: 'আবেদনপত্রের তথ্য লোড করা যায়নি। ইন্টারনেট সংযোগ দেখুন।',
      );
  // ===== 구역: 신청 사유 받기 문구 [흐름:신청서작성 3] [흐름:신청서작성 4] [입력검증] =====
  // 장면 06: 부족한 정보(신청 사유) 받기 (P8). reasonQuestion의 en은 학생에게 재생하는 질문 음성
  String get reasonQuestion => _t(
        ko: '이 장학금에 신청하는 이유를 말씀해 주세요.',
        en: 'Please tell us why you are applying for this scholarship.',
        zh: '请告诉我们您申请这项奖学金的理由。',
        bn: 'আপনি কেন এই বৃত্তির জন্য আবেদন করছেন তা আমাদের বলুন।',
      );
  String get askingNow => _t(
      ko: '질문 재생 중',
      en: 'Playing the question',
      zh: '正在播放问题',
      bn: 'প্রশ্ন চলছে');
  String get polishingNow =>
      _t(ko: '정리 중', en: 'Organizing', zh: '正在整理', bn: 'সাজানো হচ্ছে');
  String get koreanDraftLabel => _t(
        ko: '한국어 정리본 (신청서에 들어갈 문장)',
        en: 'Korean version (goes into the form)',
        zh: '韩语整理稿（将填入申请表）',
        bn: 'কোরিয়ান সংস্করণ (আবেদনপত্রে যাবে)',
      );
  String get backTranslationLabel => _t(
        ko: '영어 역번역 (뜻 확인용)',
        en: 'English back-translation (check the meaning)',
        zh: '英语回译（确认意思）',
        bn: 'ইংরেজি পুনঃঅনুবাদ (অর্থ যাচাই করুন)',
      );
  String get confirmCorrect =>
      _t(ko: '맞아요', en: "That's right", zh: '没错', bn: 'ঠিক আছে');
  String get speakAgain =>
      _t(ko: '다시 말하기', en: 'Say it again', zh: '重新说', bn: 'আবার বলুন');
  String get reasonPolishFailed => _t(
        ko: '신청 사유를 정리하지 못했어요. 다시 시도해 주세요.',
        en: 'Could not organize your reason. Please try again.',
        zh: '无法整理申请理由，请重试。',
        bn: 'আপনার কারণ সাজানো যায়নি। আবার চেষ্টা করুন।',
      );
  String get answersSaveFailed => _t(
        ko: '신청서에 저장하지 못했어요. 인터넷 연결을 확인해 주세요.',
        en: 'Could not save to the application. Please check your internet connection.',
        zh: '无法保存到申请表，请检查网络连接。',
        bn: 'আবেদনপত্রে সংরক্ষণ করা যায়নি। ইন্টারনেট সংযোগ দেখুন।',
      );
  String get extraInfoTitle => _t(
      ko: '추가 정보 입력 (선택)',
      en: 'Additional information (optional)',
      zh: '补充信息（可选）',
      bn: 'অতিরিক্ত তথ্য (ঐচ্ছিক)');
  String extraInfoTooLong(int max) => _t(
        ko: '$max자 이내로 입력해 주세요.',
        en: 'Please keep it within $max characters.',
        zh: '请控制在$max字以内。',
        bn: 'অনুগ্রহ করে $max অক্ষরের মধ্যে লিখুন।',
      );
  String get draftCompleted => _t(
      ko: '신청서 초안이 완성됐어요',
      en: 'Your application draft is ready',
      zh: '申请表草稿已完成',
      bn: 'আপনার আবেদনপত্রের খসড়া তৈরি');
  String get nextFormReview => _t(
      ko: '다음: 신청서 검토',
      en: 'Next: Review the form',
      zh: '下一步：检查申请表',
      bn: 'পরবর্তী: আবেদনপত্র যাচাই');
  // ===== 구역: 원본 양식 검토·수정·공유 문구 [흐름:신청서작성 6] [흐름:신청서작성 7] [흐름:신청서작성 8] =====
  // 장면 07: 원본 양식 검토·수정·공유 (P9)
  String get reviewTitle => _t(
      ko: '신청서 검토',
      en: 'Review application',
      zh: '检查申请表',
      bn: 'আবেদনপত্র যাচাই');
  String get statusReadyBadge => _t(
        ko: '서류 준비 완료 · 제출 전',
        en: 'Documents ready · Not submitted',
        zh: '材料已准备 · 未提交',
        bn: 'কাগজ প্রস্তুত · জমা হয়নি',
      );
  String get buildingFile => _t(
      ko: '신청서 파일을 만드는 중',
      en: 'Creating the application file',
      zh: '正在生成申请表文件',
      bn: 'আবেদনপত্র ফাইল তৈরি হচ্ছে');
  String get fileBuildFailed => _t(
        ko: '신청서 파일을 만들지 못했어요. 다시 시도해 주세요.',
        en: 'Could not create the application file. Please try again.',
        zh: '无法生成申请表文件，请重试。',
        bn: 'আবেদনপত্র ফাইল তৈরি করা যায়নি। আবার চেষ্টা করুন।',
      );
  String get editContent =>
      _t(ko: '내용 수정', en: 'Edit content', zh: '修改内容', bn: 'তথ্য সম্পাদনা');
  String get downloadShare => _t(
      ko: '다운로드(공유·열기)',
      en: 'Download (share/open)',
      zh: '下载（分享·打开）',
      bn: 'ডাউনলোড (শেয়ার/খুলুন)');
  String get viewCallSummary =>
      _t(ko: '통화 요약', en: 'Call summary', zh: '通话摘要', bn: 'কলের সারাংশ');
  String get shareFailed => _t(
      ko: '파일을 공유하지 못했어요.',
      en: 'Could not share the file.',
      zh: '无法分享文件。',
      bn: 'ফাইল শেয়ার করা যায়নি।');
  String get checklistTitle => _t(
      ko: '제출 전 체크리스트',
      en: 'Before you submit',
      zh: '提交前检查清单',
      bn: 'জমা দেওয়ার আগে');
  String get checklistDocuments => _t(
        ko: '재학증명서·성적증명서 준비',
        en: 'Prepare the certificate of enrollment and transcript',
        zh: '准备在读证明和成绩证明',
        bn: 'ভর্তির সনদ ও ট্রান্সক্রিপ্ট প্রস্তুত করুন',
      );
  String get checklistSignature => _t(
      ko: '신청서에 서명',
      en: 'Sign the application',
      zh: '在申请表上签名',
      bn: 'আবেদনপত্রে স্বাক্ষর করুন');
  String get checklistDeadline => _t(
      ko: '마감 12/11 17:00 확인',
      en: 'Deadline: Dec 11, 17:00',
      zh: '截止：12月11日 17:00',
      bn: 'শেষ সময়: ১১ ডিসেম্বর ১৭:০০');
  String get checklistEmail => _t(
      ko: '공지에 적힌 이메일로 제출',
      en: 'Submit to the email in the notice',
      zh: '发送至公告中的邮箱',
      bn: 'নোটিশের ইমেইলে জমা দিন');
  String get editTitle => _t(
      ko: '신청서 내용 수정',
      en: 'Edit application',
      zh: '修改申请表',
      bn: 'আবেদনপত্র সম্পাদনা');
  String get saveEdit => _t(ko: '저장', en: 'Save', zh: '保存', bn: 'সংরক্ষণ');
  // ===== 구역: [AI] 통역·요약·사유 화면 AI 오류 문구 (aiBusy 429 / aiKeyInvalid 401) =====
  // CallViewModel._aiError, ApplicationViewModel._aiError 등이 사용. 아래 callEndFailed는 통화 종료 실패 문구
  // P10: 통역·요약·사유 화면의 AI 사용량 초과 (429). AI 질문 화면은 기존 aiRateLimited 그대로
  String get aiBusy => _t(
        ko: '사용량 한도를 초과했어요. 잠시 후 다시 시도해 주세요.',
        en: 'The AI is busy right now. Please try again in a moment.',
        zh: 'AI 使用量较多，请稍后再试。',
        bn: 'AI এখন ব্যস্ত। কিছুক্ষণ পরে আবার চেষ্টা করুন।',
      );
  // P10: AI 키 오류 (401). 시간 초과는 기존 aiTimeout 재사용
  String get aiKeyInvalid => _t(
        ko: 'AI 키 값이 잘못됐어요. env.json의 GEMINI_API_KEY를 확인해 주세요.',
        en: 'The AI key value is wrong. Please check GEMINI_API_KEY in env.json.',
        zh: 'AI 密钥值错误，请检查 env.json 中的 GEMINI_API_KEY。',
        bn: 'AI কী-এর মান ভুল। env.json-এর GEMINI_API_KEY দেখুন।',
      );
  // [강의 밖] AI 키 진단 문구: 키 없음 / Gemini 사용 제한 키 / 모델 이름 오류
  String get aiNoKey => _t(
        ko: 'env.json이 실행 옵션으로 전달되지 않았어요.',
        en: 'env.json was not passed as a run option.',
        zh: 'env.json 未作为运行选项传入。',
        bn: 'env.json রান অপশন হিসেবে দেওয়া হয়নি।',
      );
  String get aiKeyBlocked => _t(
        ko: '이 키는 Gemini API 사용이 제한돼 있어요(Firebase 전용 키일 수 있음).',
        en: 'This key is restricted from the Gemini API (it may be a Firebase-only key).',
        zh: '此密钥被限制使用 Gemini API（可能是 Firebase 专用密钥）。',
        bn: 'এই কী দিয়ে Gemini API ব্যবহার সীমিত (এটি Firebase-এর কী হতে পারে)।',
      );
  String get aiModelNotFound => _t(
        ko: '모델 이름이 잘못됐어요.',
        en: 'The model name is wrong.',
        zh: '模型名称错误。',
        bn: 'মডেলের নাম ভুল।',
      );
  String get callEndFailed => _t(
        ko: '통화를 종료하지 못했어요. 다시 시도해 주세요.',
        en: 'Could not end the call. Please try again.',
        zh: '无法结束通话，请重试。',
        bn: 'কল শেষ করা যায়নি। আবার চেষ্টা করুন।',
      );

  // [수업:2장 Dart] 명명된 매개변수(required) + switch: 현재 locale에 맞는 문장 하나를 고른다. 모르는 언어는 en
  String _t(
      {required String ko,
      required String en,
      required String zh,
      required String bn}) {
    switch (locale) {
      case 'ko':
        return ko;
      case 'en':
        return en;
      case 'zh':
        return zh;
      case 'bn':
        return bn;
      default:
        return en;
    }
  }
}
