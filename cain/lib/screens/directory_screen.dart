// ===== [구조] directory_screen.dart =====
// 역할: 전화번호부 화면. ContactRepository로 부서 연락처를 읽고, 검색·전화 걸기(url_launcher)·번호 복사를 한다.
// 계층: View
// 누가 나를 쓰나: 현재 앱 안에서 이 화면을 여는 코드 없음 (어느 파일도 DirectoryScreen을 import/생성하지 않음)
// 내가 쓰는 것: ContactRepository(context.read), LocaleProvider(context.watch), Contact, AppStrings, url_launcher(canLaunchUrl/launchUrl), Clipboard
// 관련 흐름: 없음
// 수업 개념: [수업:3장 레이아웃], [수업:4장 상태관리], [수업:6장 비동기HTTP], [수업:7장 Provider MVVM]
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_theme.dart';
import '../app_strings.dart';
import '../viewmodels/locale_provider.dart';
import '../models/contact.dart';
import '../repositories/contact_repository.dart';

/// [구조] 전화번호부 화면 (현재 앱에서 열리지 않는 화면). 생성자 인자 없음
class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({super.key});

  @override
  State<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends State<DirectoryScreen> {
  // [입력검증] 검색어 입력 컨트롤러 (dispose에서 정리)
  final _searchCtrl = TextEditingController();
  // [상태관리] 화면 상태 변수: 표시할 연락처 목록, 로딩/오류 플래그
  List<Contact> _results = [];
  bool _isLoading = true;
  bool _hasError = false;

  // [비동기] [수업:4장 상태관리] initState에서 전체 연락처 로드 시작
  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  /// [비동기] [수업:6장 비동기HTTP] [수업:4장 상태관리]
  /// ContactRepository.getAll → mounted 확인 → setState / catch → _hasError / finally → 로딩 해제
  Future<void> _loadAll() async {
    try {
      // [상태관리] [수업:7장 Provider MVVM] MultiProvider에 등록된 ContactRepository를 context.read로 가져온다
      final results = await context.read<ContactRepository>().getAll();
      if (!mounted) return;
      setState(() {
        _results = results;
        _hasError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _hasError = true);
    } finally {
      // [비동기] 성공·실패와 상관없이 로딩 해제
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// [비동기] [상태관리] 검색어가 바뀔 때마다 ContactRepository.search 결과로 setState (finally 없음: 로딩 표시를 쓰지 않음)
  Future<void> _search(String query, String locale) async {
    try {
      final results = await context.read<ContactRepository>().search(query, locale);
      if (!mounted) return;
      setState(() {
        _results = results;
        _hasError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _hasError = true);
    }
  }

  // [수업:4장 상태관리] dispose: TextEditingController 정리
  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // [수업:3장 레이아웃] 위젯 트리 요약
  // Scaffold > AppBar(directoryTitle) + Column
  //   ├ Padding > TextField(검색, 지우기 IconButton)
  //   └ Expanded > 로딩 / 오류 / noData / ListView.builder(_ContactCard)
  // _ContactCard: Container > Column(부서, 업무, Row(전화번호 + Spacer + _ActionButton 전화·복사))
  @override
  Widget build(BuildContext context) {
    // [상태관리] context.watch로 언어 구독 → 언어 변경 시 재빌드
    final locale = context.watch<LocaleProvider>().locale;
    final strings = AppStrings(locale);

    return Scaffold(
      appBar: AppBar(title: Text(strings.directoryTitle)),
      backgroundColor: AppTheme.background,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: TextField(
              controller: _searchCtrl,
              // [상태관리] 입력할 때마다 _search 호출
              onChanged: (v) => _search(v, locale),
              decoration: InputDecoration(
                hintText: strings.searchDept,
                prefixIcon: const Icon(Icons.search, color: AppTheme.textSecondary),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          _loadAll();
                        },
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _hasError
                    ? Center(child: Text(strings.error))
                : _results.isEmpty
                    ? Center(child: Text(strings.noData))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: _results.length,
                        itemBuilder: (ctx, i) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _ContactCard(
                            contact: _results[i],
                            locale: locale,
                            strings: strings,
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  final Contact contact;
  final String locale;
  final AppStrings strings;

  const _ContactCard({required this.contact, required this.locale, required this.strings});

  @override
  Widget build(BuildContext context) {
    final hasPhone = contact.phone.isNotEmpty && !contact.phone.startsWith('TODO');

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
          Text(
            contact.department.resolve(locale),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            contact.duty.resolve(locale),
            style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.phone, size: 16, color: AppTheme.textSecondary),
              const SizedBox(width: 6),
              Text(
                hasPhone ? contact.phone : strings.noPhone,
                style: TextStyle(
                  fontSize: 13,
                  color: hasPhone ? AppTheme.textPrimary : AppTheme.textSecondary,
                ),
              ),
              const Spacer(),
              if (hasPhone) ...[
                _ActionButton(
                  icon: Icons.call,
                  label: strings.call,
                  onTap: () => _call(contact.phone),
                ),
                const SizedBox(width: 8),
                _ActionButton(
                  icon: Icons.copy,
                  label: strings.copy,
                  onTap: () => _copyPhone(context, contact.phone, strings),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// [비동기] url_launcher로 tel: 주소를 열어 전화 앱 실행 (열 수 있을 때만)
  Future<void> _call(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  /// 전화번호를 클립보드에 복사하고 SnackBar로 알린다
  void _copyPhone(BuildContext context, String phone, AppStrings strings) {
    Clipboard.setData(ClipboardData(text: phone));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(strings.copied), duration: const Duration(seconds: 1)),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.primary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AppTheme.primary),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}
