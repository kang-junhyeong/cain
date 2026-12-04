// ===== [구조] service_list_screen.dart =====
// 역할: 서비스 목록 화면. categoryId가 있으면 그 카테고리만, 없으면 전체 서비스를 보여 준다.
// 계층: View
// 누가 나를 쓰나: screens/home_screen.dart _HomeTab (카테고리 '서류 발급' 버튼, '전체 보기')
// 내가 쓰는 것: repositories/service_repository.dart ServiceRepository(context.read), widgets/service_card.dart ServiceCard, screens/service_detail_screen.dart ServiceDetailScreen, viewmodels/locale_provider.dart LocaleProvider
// 관련 흐름: [흐름:서비스안내 1], [흐름:서비스안내 2], [흐름:서비스안내 6]
// 수업 개념: [수업:4장 상태관리] (initState, setState, push<T>/pop<T>), [수업:6장 비동기HTTP] (async/await), [수업:3장 레이아웃] (Column, Expanded, ListView)
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../app_strings.dart';
import '../viewmodels/locale_provider.dart';
import '../models/service.dart';
import '../repositories/service_repository.dart';
import '../widgets/service_card.dart';
import 'service_detail_screen.dart';

/// [구조] 서비스 목록 화면.
/// [화면이동] 생성자로 categoryId(선택)를 받는다. HomeScreen _HomeTab이 'documents' 또는 null을 넘긴다.
/// [화면이동] 상세에서 'home'을 돌려받으면 자신도 Navigator.pop(context, 'home')으로 위로 전달한다.
class ServiceListScreen extends StatefulWidget {
  final String? categoryId;

  const ServiceListScreen({super.key, this.categoryId});

  @override
  State<ServiceListScreen> createState() => _ServiceListScreenState();
}

class _ServiceListScreenState extends State<ServiceListScreen> {
  // [상태관리] setState로 바꾸는 화면 상태: 서비스 목록, 로딩 여부, 오류 여부
  List<ServiceModel> _services = [];
  bool _isLoading = true;
  bool _hasError = false;

  // [수업:4장 상태관리] initState에서 목록 로드를 시작한다.
  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [흐름:서비스안내 2] setState 로드: ServiceRepository에서 목록을 가져온다.
  /// 이전 단계: HomeScreen _HomeTab의 Navigator.push(ServiceListScreen) → 다음 단계: _openDetail()
  /// [비동기] [수업:4장 상태관리] try(await → mounted 확인 → setState) / catch(_hasError) / finally(로딩 해제)
  Future<void> _load() async {
    try {
      // [상태관리] Repository는 context.read로만 가져온다(직접 생성 금지).
      final repo = context.read<ServiceRepository>();
      // [비동기] categoryId 유무에 따라 getByCategory() 또는 getAll()을 await
      final services = widget.categoryId != null
          ? await repo.getByCategory(widget.categoryId!)
          : await repo.getAll();
      // [비동기] await 뒤 화면이 닫혔으면 setState하지 않는다.
      if (!mounted) return;
      // [상태관리] 받은 목록으로 다시 그린다.
      setState(() => _services = services);
    } catch (_) {
      if (!mounted) return;
      // [비동기] 실패 시 오류 상태 → strings.error 표시
      setState(() => _hasError = true);
    } finally {
      // [비동기] 성공·실패 모두 로딩 해제
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // [수업:3장 레이아웃] 위젯 트리 요약:
  // Scaffold(AppBar 제목: 카테고리명 또는 주요 서비스)
  //   body: 로딩 → CircularProgressIndicator / 오류 → Text(strings.error)
  //         정상 → Column ├ Padding > Container > Row(안내 아이콘 + Text)
  //                       └ Expanded > ListView.builder > ServiceCard
  @override
  Widget build(BuildContext context) {
    // [상태관리] context.watch: 언어가 바뀌면 제목·카드 문구를 다시 그린다.
    final locale = context.watch<LocaleProvider>().locale;
    final strings = AppStrings(locale);

    String title;
    if (widget.categoryId == 'documents') {
      title = strings.categoryDocuments;
    } else {
      title = strings.featuredServices;
    }

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      backgroundColor: AppTheme.background,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _hasError
              ? Center(child: Text(strings.error))
              : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.07),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.touch_app, color: AppTheme.primary, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          strings.selectService,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    itemCount: _services.length,
                    itemBuilder: (ctx, i) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ServiceCard(
                        service: _services[i],
                        locale: locale,
                        // [수업:2장 Dart] 콜백: 카드 탭 시 해당 서비스 id로 _openDetail 호출
                        onTap: () => _openDetail(_services[i].id),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  /// [흐름:서비스안내 2] 카드 탭 → 상세 화면으로 이동하고 결과를 기다린다.
  /// 이전 단계: _load() → 다음 단계: _ServiceDetailScreenState._load() ([흐름:서비스안내 3])
  /// [흐름:서비스안내 6] 상세에서 'home'을 돌려받으면 위로 'home' 전달.
  Future<void> _openDetail(String serviceId) async {
    // [화면이동] [수업:4장 상태관리] await Navigator.push<String>: 생성자로 serviceId를 넘기고, pop 결과(String?)를 돌려받는다.
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => ServiceDetailScreen(serviceId: serviceId)),
    );
    // [비동기] await 뒤 mounted 확인 후 context 사용
    if (!mounted) return;
    // [화면이동] 'home'이면 이 화면도 pop(context, 'home')으로 HomeScreen까지 돌아간다.
    if (result == 'home') Navigator.pop(context, 'home');
  }
}
