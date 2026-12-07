// ===== [구조] home_screen.dart =====
// 역할: 학생용 홈 화면. 하단 탭 3개(홈/검색/설정)를 IndexedStack으로 바꿔 보여 주고, 장학금 문의로 들어가는 시작점이다.
//       [시연 고정] 서비스 안내·AI 도우미·언어 변경은 화면 모양만 남기고 누르면 아무 동작도 하지 않는다.
// 계층: View
// 누가 나를 쓰나: main.dart _StartScreen.build() (학생 역할일 때 return const HomeScreen())
// 내가 쓰는 것: viewmodels/home_view_model.dart HomeViewModel, repositories/service_repository.dart ServiceRepository(context.read),
//              widgets/service_card.dart ServiceCard, scholarship_inquiry_screen.dart
// 관련 흐름: [흐름:서비스검색 1], [흐름:장학금문의 1]
// 수업 개념: [수업:4장 상태관리] (StatefulWidget, setState, dispose, push<T>/pop<T>), [수업:7장 Provider MVVM] (ChangeNotifierProvider, Consumer, watch/read), [수업:3장 레이아웃] (IndexedStack, CustomScrollView, Row/Column, Expanded, ListView)
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../app_strings.dart';
import '../repositories/service_repository.dart';
import '../widgets/service_card.dart';
import 'scholarship_inquiry_screen.dart';
import '../viewmodels/home_view_model.dart';

/// [구조] 홈 화면(탭 3개). MaterialApp의 home 자리에서 _StartScreen이 그린다.
/// [화면이동] Navigator.push로 열리지 않으므로 생성자 인자·pop 결과가 없다.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // [상태관리] 현재 하단 탭 index (0 홈, 1 검색, 2 설정). setState로 바꾼다.
  int _currentTab = 0;
  // [입력검증] 홈 탭과 검색 탭이 같이 쓰는 검색어 TextEditingController (두 탭에 생성자로 넘김)
  final TextEditingController _searchCtrl = TextEditingController();

  // [수업:4장 상태관리] dispose: 검색 컨트롤러 정리
  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // [수업:3장 레이아웃] 위젯 트리 요약:
  // ChangeNotifierProvider(HomeViewModel)
  //   └ Scaffold
  //       ├ body: IndexedStack(index: _currentTab) [ _HomeTab, _SearchTab, _SettingsTab ]
  //       └ bottomNavigationBar: BottomNavigationBar(홈/검색/설정)
  // IndexedStack은 세 탭을 모두 만들어 두고 index 하나만 보여 주므로, 탭을 바꿔도 각 탭의 상태가 유지된다.
  /// HomeViewModel을 만들고 loadFeatured()로 주요 서비스를 불러온다.
  @override
  Widget build(BuildContext context) {
    // [상태관리] [수업:7장 Provider MVVM] ChangeNotifierProvider(create): HomeViewModel은 이 화면 수명과 같다.
    // create에서 context.read<ServiceRepository>()로 Repository를 주입하고 ..loadFeatured()로 첫 로드를 시작한다.
    // [시험:Q43] ChangeNotifierProvider(create)로 HomeViewModel 수명 관리 + context.read로 MultiProvider의 Repository를 꺼낸다
    return ChangeNotifierProvider(
      create: (context) => HomeViewModel(repository: context.read<ServiceRepository>())..loadFeatured(),
      child: Scaffold(
        backgroundColor: AppTheme.background,
        body: IndexedStack(
          index: _currentTab,
          children: [
            _HomeTab(searchCtrl: _searchCtrl),
            _SearchTab(searchCtrl: _searchCtrl),
            const _SettingsTab(),
          ],
        ),
        bottomNavigationBar: _buildBottomNav(),
      ),
    );
  }

  Widget _buildBottomNav() {
    const strings = AppStrings(kAppLang); // [시연 고정] 학생 폰은 영어
    return BottomNavigationBar(
      currentIndex: _currentTab,
      // [상태관리] [수업:4장 상태관리] 탭 누름 → setState로 _currentTab 변경 → IndexedStack이 다른 탭을 보여 준다.
      onTap: (i) => setState(() => _currentTab = i),
      items: [
        BottomNavigationBarItem(icon: const Icon(Icons.home_outlined), activeIcon: const Icon(Icons.home), label: strings.tabHome),
        BottomNavigationBarItem(icon: const Icon(Icons.search), label: strings.tabSearch),
        BottomNavigationBarItem(icon: const Icon(Icons.settings_outlined), activeIcon: const Icon(Icons.settings), label: strings.tabSettings),
      ],
    );
  }
}

// ───────────────────── 홈 탭 ─────────────────────
/// [구조] 홈 탭: 검색바, 카테고리 버튼, 주요 서비스 목록, AI 도우미 카드, 장학금 문의 카드.
class _HomeTab extends StatelessWidget {
  final TextEditingController searchCtrl;

  const _HomeTab({required this.searchCtrl});

  // [수업:3장 레이아웃] 위젯 트리 요약:
  // SafeArea > CustomScrollView(slivers)
  //   ├ 앱바 Row(Column(앱 이름, 부제), Spacer, _LocaleSwitcher)
  //   ├ 배너 ClipRRect > Container
  //   ├ 검색바 TextField
  //   ├ 카테고리 Row(Expanded(_CategoryButton 서류), Expanded(_CategoryButton 캠퍼스))
  //   ├ 주요 서비스 제목 Row(Text, '전체 보기')
  //   ├ Consumer<HomeViewModel> → 로딩 / 검색 결과 SliverList / 주요 서비스 SliverList(ServiceCard)
  //   ├ 도움 기능 제목
  //   ├ _AiAssistantCard
  //   └ _ScholarshipCallCard
  @override
  Widget build(BuildContext context) {
    const locale = kAppLang; // [시연 고정] 학생 폰은 영어
    final strings = AppStrings(locale);

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          // 앱바
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.appName,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primary,
                        ),
                      ),
                      Text(
                        strings.appSubtitle,
                        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                  const Spacer(),
                  // 언어 전환 버튼
                  _LocaleSwitcher(),
                ],
              ),
            ),
          ),

          // 배너 이미지
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  height: 140,
                  color: AppTheme.primary.withOpacity(0.15),
                  child: const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.account_balance, size: 48, color: AppTheme.primary),
                        SizedBox(height: 8),
                        Text('한국기술교육대학교', style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 검색바
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: TextField(
                controller: searchCtrl,
                // [흐름:서비스검색 1] 글자가 바뀔 때마다 context.read<HomeViewModel>().search(v, locale)
                // 다음 단계: HomeViewModel.search() ([흐름:서비스검색 2])
                onChanged: (v) => context.read<HomeViewModel>().search(v, locale),
                decoration: InputDecoration(
                  hintText: strings.searchHint,
                  prefixIcon: const Icon(Icons.search, color: AppTheme.textSecondary),
                  suffixIcon: searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            searchCtrl.clear();
                            // [흐름:서비스검색 2] 지우기 버튼 → HomeViewModel.clearSearch()
                            context.read<HomeViewModel>().clearSearch();
                          },
                        )
                      : null,
                ),
              ),
            ),
          ),

          // 카테고리 버튼
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: _CategoryButton(
                      icon: Icons.description,
                      label: strings.categoryDocuments,
                      onTap: () {}, // [시연 고정] 화면 모양만 남김. 연결된 기능은 삭제
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _CategoryButton(
                      icon: Icons.map_outlined,
                      label: strings.categoryCampus,
                      onTap: () {
                        // TODO(지도 보류): 지도 화면 구현 후 라우트 연결
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(strings.mapComingSoon)),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 주요 서비스
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    strings.featuredServices,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                  ),
                  GestureDetector(
                    onTap: () {}, // [시연 고정] 화면 모양만 남김. 연결된 기능은 삭제
                    child: Text(
                      strings.viewAll,
                      style: const TextStyle(fontSize: 13, color: AppTheme.primary, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 서비스 카드 목록
          // [상태관리] [흐름:서비스검색 3] Consumer<HomeViewModel>: notifyListeners마다 이 부분만 다시 그린다(context.watch와 같은 역할).
          // isLoading → 로딩, isSearching → 검색 결과, 그 외 → 주요 서비스(featured)
          Consumer<HomeViewModel>(
            builder: (context, vm, _) {
              if (vm.isLoading) {
                return const SliverToBoxAdapter(
                  child: Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
                );
              }
              if (vm.isSearching) {
                return SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) => Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                      child: ServiceCard(
                        service: vm.searchResults[i],
                        locale: locale,
                        onTap: () {}, // [시연 고정] 화면 모양만 남김. 연결된 기능은 삭제
                      ),
                    ),
                    childCount: vm.searchResults.length,
                  ),
                );
              }
              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (ctx, i) => Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                    child: ServiceCard(
                      service: vm.featured[i],
                      locale: locale,
                      onTap: () {}, // [시연 고정] 화면 모양만 남김. 연결된 기능은 삭제
                    ),
                  ),
                  childCount: vm.featured.length,
                ),
              );
            },
          ),

          // 도움 기능
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Text(
                strings.helpSection,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: _AiAssistantCard(strings: strings),
            ),
          ),

          // 장면 01: 장학금 문의(통역 통화) 진입 카드 (AI 질문 카드와 같은 모양)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              child: _ScholarshipCallCard(strings: strings),
            ),
          ),
        ],
      ),
    );
  }

}

// 홈 탭의 카테고리 버튼(아이콘 + 라벨). 탭 동작은 onTap 콜백으로 받는다.
class _CategoryButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _CategoryButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.divider),
        ),
        child: Column(
          children: [
            Icon(icon, color: AppTheme.primary, size: 28),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}

/// [구조] AI 도우미 카드. [시연 고정] 모양만 남김 (AI 도우미 기능 삭제)
class _AiAssistantCard extends StatelessWidget {
  final AppStrings strings;

  const _AiAssistantCard({required this.strings});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {}, // [시연 고정] 화면 모양만 남김. 연결된 기능은 삭제
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.divider),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppTheme.accent.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.smart_toy, color: AppTheme.accent, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.aiAssistant,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.aiAssistantDesc,
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary, height: 1.4),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// [구조] 장학금 문의(통역 통화) 진입 카드.
/// [흐름:장학금문의 1] 카드 탭 → Navigator.push(ScholarshipInquiryScreen) → 다음 단계: ScholarshipInquiryScreen ([흐름:장학금문의 2])
class _ScholarshipCallCard extends StatelessWidget {
  final AppStrings strings;

  const _ScholarshipCallCard({required this.strings});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      // [흐름:장학금문의 1] [화면이동] 생성자 인자 없이 ScholarshipInquiryScreen을 연다. 결과를 기다리지 않는다.
      // [시험:Q07] _ScholarshipCallCard의 onTap → Navigator.push(context, MaterialPageRoute(builder: (_) => const ScholarshipInquiryScreen()))
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ScholarshipInquiryScreen()),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.divider),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.support_agent, color: AppTheme.primary, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.scholarshipInquiry,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.scholarshipInquiryDesc,
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary, height: 1.4),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
          ],
        ),
      ),
    );
  }
}

// ───────────────────── 검색 탭 ─────────────────────
/// [구조] 검색 탭: 검색어 입력과 결과 목록.
class _SearchTab extends StatelessWidget {
  final TextEditingController searchCtrl;

  const _SearchTab({required this.searchCtrl});

  // [수업:3장 레이아웃] 위젯 트리 요약:
  // SafeArea > Column
  //   ├ Padding > TextField(검색어)
  //   └ Expanded > Consumer<HomeViewModel> → 안내 Text / 결과 없음 Text / ListView.builder(ServiceCard)
  @override
  Widget build(BuildContext context) {
    const locale = kAppLang; // [시연 고정] 학생 폰은 영어
    final strings = AppStrings(locale);

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: TextField(
              controller: searchCtrl,
              autofocus: false,
              // [흐름:서비스검색 1] 글자 변경 → context.read<HomeViewModel>().search(v, locale) → HomeViewModel.search() ([흐름:서비스검색 2])
              onChanged: (v) => context.read<HomeViewModel>().search(v, locale),
              decoration: InputDecoration(
                hintText: strings.searchHint,
                prefixIcon: const Icon(Icons.search, color: AppTheme.textSecondary),
                suffixIcon: searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          searchCtrl.clear();
                          // [흐름:서비스검색 2] 지우기 → HomeViewModel.clearSearch()
                          context.read<HomeViewModel>().clearSearch();
                        },
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            // [상태관리] [흐름:서비스검색 3] Consumer<HomeViewModel>: search()의 notifyListeners 뒤 결과 목록을 다시 그린다.
            child: Consumer<HomeViewModel>(
              builder: (context, vm, _) {
                if (!vm.isSearching) {
                  return Center(
                    child: Text(strings.searchHint, style: const TextStyle(color: AppTheme.textSecondary)),
                  );
                }
                if (vm.searchResults.isEmpty) {
                  return Center(
                    child: Text(strings.noData, style: const TextStyle(color: AppTheme.textSecondary)),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: vm.searchResults.length,
                  itemBuilder: (ctx, i) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ServiceCard(
                      service: vm.searchResults[i],
                      locale: locale,
                      onTap: () {}, // [시연 고정] 화면 모양만 남김. 연결된 기능은 삭제
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────── 설정 탭 ─────────────────────
/// [구조] 설정 탭: 언어 목록과 데이터 버전 표시.
class _SettingsTab extends StatelessWidget {
  const _SettingsTab();

  // [수업:3장 레이아웃] 위젯 트리 요약:
  // SafeArea > Column
  //   ├ 제목 Text
  //   ├ _SettingsSectionHeader(언어) + Column(kSupportedLocales → ListTile)
  //   ├ Divider
  //   └ _SettingsSectionHeader(데이터 버전) + Text
  @override
  Widget build(BuildContext context) {
    const locale = kAppLang; // [시연 고정] 학생 폰은 영어
    final strings = AppStrings(locale);

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Text(strings.settingsTitle,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
          ),
          // 언어 섹션
          _SettingsSectionHeader(title: strings.languageSection),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: kSupportedLocales.map((loc) {
                final isSelected = locale == loc.code;
                return ListTile(
                  leading: Text(loc.flag, style: const TextStyle(fontSize: 24)),
                  title: Text(loc.label, style: TextStyle(fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400)),
                  trailing: isSelected ? const Icon(Icons.check_circle, color: AppTheme.primary) : null,
                  onTap: () {}, // [시연 고정] 화면 모양만 남김. 연결된 기능은 삭제
                );
              }).toList(),
            ),
          ),
          const Divider(),
          _SettingsSectionHeader(title: strings.dataVersion),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Text('2026.11.03.1', style: TextStyle(color: AppTheme.textSecondary)),
          ),
        ],
      ),
    );
  }
}

class _SettingsSectionHeader extends StatelessWidget {
  final String title;
  const _SettingsSectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Text(
        title,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
      ),
    );
  }
}

// ───────────────────── 언어 전환 위젯 ─────────────────────
/// [구조] 홈 탭 앱바 오른쪽의 언어 표시 버튼. [시연 고정] 현재 언어(kAppLang)만 보여 주고 바꾸지 않는다.
class _LocaleSwitcher extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final current = kSupportedLocales.firstWhere((l) => l.code == kAppLang);

    return GestureDetector(
      onTap: () {}, // [시연 고정] 화면 모양만 남김. 연결된 기능은 삭제
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: AppTheme.divider),
          borderRadius: BorderRadius.circular(20),
          color: Colors.white,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(current.flag),
            const SizedBox(width: 6),
            Text(
              current.label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppTheme.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}
