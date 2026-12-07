// ===== [구조] form_review_screen.dart =====
// 역할: 원본 양식(PDF)에 채운 신청서를 미리보기하고, 내용 수정·공유·원본 공지·통화 요약·제출 전 체크리스트를 제공한다(장면 07).
// 계층: View
// 누가 나를 쓰나: FormWorkScreen _FormWorkBodyState._openReview()
// 내가 쓰는 것: FormRepository(buildFile, watchForm, saveStudentAnswers), CallRepository(watchCall), ScholarshipRepository(getAll), kStudentLang(영어 고정), ApplicationForm(kFormFieldKeys), Scholarship, FormEditScreen, CallSummaryScreen, share_plus, syncfusion_flutter_pdfviewer, url_launcher
// 관련 흐름: [흐름:신청서작성 6] [흐름:신청서작성 7] [흐름:신청서작성 8]
// 수업 개념: [수업:3장 레이아웃] [수업:4장 상태관리] [수업:6장 비동기HTTP]
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/application_form.dart';
import '../models/scholarship.dart';
import '../repositories/call_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/scholarship_repository.dart';
import 'call_summary_screen.dart';
import 'form_edit_screen.dart';

/// 장면 07: 원본 양식에 채운 결과 미리보기 · 수정 · 공유 · 제출 전 체크리스트
/// [구조] StatefulWidget(setState 구조, ViewModel 없음). 생성자로 callId를 받는다
/// 결과: 통화 요약 화면에서 'home'이 돌아오면 pop(context, 'home')
/// [시험:Q13][시험:Q35] ViewModel 없이 StatefulWidget + setState만 쓰는 화면 ②. PDF 미리보기(SfPdfViewer.file)·공유(_share)
class FormReviewScreen extends StatefulWidget {
  final String callId;

  const FormReviewScreen({super.key, required this.callId});

  @override
  State<FormReviewScreen> createState() => _FormReviewScreenState();
}

class _FormReviewScreenState extends State<FormReviewScreen> {
  // [상태관리] setState로 바꾸는 상태: 파일 경로, 칸 값, 장학금, 로딩·오류, 미리보기 버전, 체크리스트
  String? _path;
  Map<String, String> _values = {};
  Scholarship? _scholarship;
  bool _isLoading = true;
  String? _errorMessage;
  int _version = 0; // 같은 경로에 다시 만들었을 때 미리보기를 새로 그리기 위한 값
  final Set<int> _checked = {};

  /// [흐름:신청서작성 6] [수업:4장 상태관리] initState에서 _load()로 파일 생성 시작
  @override
  void initState() {
    super.initState();
    _load();
  }

  // CLAUDE.md 비동기 로드 규칙: try { … if (!mounted) return; setState } catch { 오류 문구 } finally { 로딩 해제 }
  /// [흐름:신청서작성 6] [비동기] 원본 양식에 값을 채운 파일 생성 → 미리보기용 setState
  /// 이전 단계: [흐름:신청서작성 5] _FormWorkBodyState._openReview() → 다음 단계: [흐름:신청서작성 7] _edit() / [흐름:신청서작성 8] _share()
  Future<void> _load() async {
    final forms = context.read<FormRepository>();
    final calls = context.read<CallRepository>();
    final scholarships = context.read<ScholarshipRepository>();
    const locale = kStudentLang; // [시연 고정] 앱 언어 대신 영어
    try {
      // [비동기] [흐름:신청서작성 6] FormRepository.buildFile: DemoFormRepository 구현(ApiFormRepository도 물려받아 같음)이 FormFillService로 원본 PDF를 채워 저장하고 경로를 돌려준다
      // [시험:Q34] buildFile 안에서 FormFillService.fillBytes(form_map.json 좌표에 drawString) → saveFile(문서 폴더에 저장)
      final path = await forms.buildFile(widget.callId); // 원본 양식에서 새로 채움 → status ready
      // [통신] 스트림의 첫 값(.first)만 받아 현재 칸 값 읽기 (통화방도 같은 방식)
      // [강의 밖] Stream.first: 스트림의 첫 값 하나만 Future로 받는다. 이유: 10장은 한 번 읽기를 get(), 계속 받기를 snapshots().listen으로만 다룬다. Repository 계약에 한 번 읽기 함수가 없어 기존 watch 스트림의 첫 값을 쓴다.
      final form = await forms.watchForm(widget.callId).first;
      final room = await calls.watchCall(widget.callId).first;
      final all = await scholarships.getAll();
      if (!mounted) return;
      // [상태관리] 성공: 경로·칸 값·장학금 저장, _version++로 미리보기를 새로 그림
      setState(() {
        _path = path;
        _values = {for (final key in kFormFieldKeys) key: form.fields[key]?.value ?? ''};
        for (final s in all) {
          if (s.id == room.scholarshipId) _scholarship = s;
        }
        _version++;
      });
    } catch (_) {
      if (!mounted) return;
      // [비동기] 실패: 파일 생성 실패 문구
      setState(() => _errorMessage = const AppStrings(locale).fileBuildFailed);
    } finally {
      // [비동기] finally: 로딩 해제
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// [상태관리] [다시 시도]: setState로 로딩 표시 → _load()
  void _retry() {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    _load();
  }

  /// [내용 수정]: 4주차 데이터 왕복 — 현재 값 전달 → pop(수정값) → update 후 파일 다시 생성
  /// [흐름:신청서작성 7] [화면이동] [수업:4장 상태관리] push<Map<String, String>>로 FormEditScreen(values)을 열고, pop<Map>으로 바뀐 칸만 돌려받는다
  /// 이전 단계: [흐름:신청서작성 6] _load() 미리보기 → 다음 단계: saveStudentAnswers → _load()로 파일 다시 생성
  /// [시험:Q11] _FormReviewScreenState._edit(): push<Map<String, String>>(FormEditScreen(values: _values)) → saveStudentAnswers → _load()
  Future<void> _edit() async {
    final forms = context.read<FormRepository>();
    const locale = kStudentLang; // [시연 고정] 앱 언어 대신 영어
    // [화면이동] 생성자로 현재 칸 값 Map(_values) 전달. 뒤로 가기로 닫으면 null
    // [시험:Q11] Navigator.push<Map<String, String>>: FormEditScreen의 pop 결과(바뀐 칸 Map)를 await로 받는다
    final changed = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(builder: (_) => FormEditScreen(values: _values)),
    );
    // [비동기] mounted 확인 + 취소(null)·변경 없음이면 아무것도 하지 않는다
    if (!mounted || changed == null || changed.isEmpty) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      // [비동기] [통신] 바뀐 칸을 신청서에 저장
      // [시험:Q11] 돌아온 값 저장: FormRepository.saveStudentAnswers
      await forms.saveStudentAnswers(widget.callId, changed);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = const AppStrings(locale).answersSaveFailed;
        _isLoading = false;
      });
      return;
    }
    // [흐름:신청서작성 7] 저장 후 _load()로 파일 다시 생성
    // [시험:Q11] 저장 뒤 _load()로 PDF를 다시 만든다
    await _load();
  }

  /// [다운로드(공유·열기)] [강의 밖] share_plus 공유 시트 (이메일 첨부·파일 앱 저장·다른 앱으로 열기)
  /// [흐름:신청서작성 8] [비동기] 실패하면 SnackBar 문구
  Future<void> _share() async {
    final path = _path;
    if (path == null) return;
    const strings = AppStrings(kStudentLang);
    try {
      // [시험:Q35] 공유: SharePlus.instance.share(ShareParams(files: [XFile(path)]))
      await SharePlus.instance.share(ShareParams(files: [XFile(path)], subject: path.split('/').last));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings.shareFailed)));
    }
  }

  /// [비동기] 원본 공지 URL을 외부 브라우저로 연다 (url_launcher)
  Future<void> _openNotice() async {
    final url = _scholarship?.noticeUrl;
    if (url == null) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// [통화 요약]: 'home'이면 위로 전달
  /// [흐름:신청서작성 8] [화면이동] 생성자로 callId 전달 → CallSummaryScreen. pop으로 String('home')을 돌려받는다
  Future<void> _openSummary() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => CallSummaryScreen(callId: widget.callId)),
    );
    if (!mounted) return;
    // [화면이동] [흐름:신청서작성 8] 'home'이면 위(FormWorkScreen)로 pop(context, 'home') 전달
    if (result == 'home') Navigator.pop(context, 'home');
  }

  /// [수업:3장 레이아웃] 위젯 트리: Scaffold(AppBar) > ListView[상태 배지, 미리보기 Container(로딩 / 다시 시도 / SfPdfViewer), 오류 Text, Row[내용 수정, 다운로드], Row[원본 공지, 통화 요약], 체크리스트 Container(CheckboxListTile x4)]
  /// 상태별 표시: _isLoading → 로딩 + "파일 만드는 중" / path 없음 → [다시 시도] / 경로 있음 → PDF 미리보기. 로딩 중에는 수정·다운로드 비활성화
  @override
  Widget build(BuildContext context) {
    const strings = AppStrings(kStudentLang);
    final path = _path;
    final checklist = [
      strings.checklistDocuments,
      strings.checklistSignature,
      strings.checklistDeadline,
      strings.checklistEmail,
    ];

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(strings.reviewTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 상태 배지
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.success.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(strings.statusReadyBadge,
                  style: const TextStyle(color: AppTheme.success, fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 12),

          // 미리보기
          Container(
            height: 460,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.divider),
            ),
            clipBehavior: Clip.antiAlias,
            child: _isLoading
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(strings.buildingFile),
                      ],
                    ),
                  )
                : path == null
                    ? Center(child: OutlinedButton(onPressed: _retry, child: Text(strings.retry)))
                    // [강의 밖] syncfusion_flutter_pdfviewer (Syncfusion Community License 필요)
                    // [시험:Q35] PDF 미리보기: SfPdfViewer.file(File(path))
                    : SfPdfViewer.file(File(path), key: ValueKey(_version)),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 8),
            Text(_errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 12),

          // [내용 수정] / [다운로드(공유·열기)] / [원본 공지] / [통화 요약]
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  // [흐름:신청서작성 7] [내용 수정] → _edit()
                  onPressed: _isLoading || path == null ? null : _edit,
                  icon: const Icon(Icons.edit),
                  label: Text(strings.editContent),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  // [흐름:신청서작성 8] [다운로드(공유·열기)] → _share()
                  onPressed: _isLoading || path == null ? null : _share,
                  icon: const Icon(Icons.download),
                  label: Text(strings.downloadShare),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _scholarship == null ? null : _openNotice,
                  icon: const Icon(Icons.open_in_new),
                  label: Text(strings.openNotice),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  // [흐름:신청서작성 8] [통화 요약] → _openSummary()
                  onPressed: _openSummary,
                  icon: const Icon(Icons.summarize),
                  label: Text(strings.viewCallSummary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 제출 전 체크리스트 (화면 표시용)
          // Container(흰 배경) 대신 Material: CheckboxListTile은 가장 가까운 Material에 배경·물결을 그리므로
          // 흰 배경 Container 안에 두면 디버그 빌드에서 'ListTile background … may be invisible' 오류가 난다 (모양은 같다)
          Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppTheme.divider),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(strings.checklistTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                for (var i = 0; i < checklist.length; i++)
                  CheckboxListTile(
                    dense: true,
                    value: _checked.contains(i),
                    // [상태관리] 체크 → setState로 _checked Set 갱신 (화면 표시용, 저장하지 않음)
                    onChanged: (v) => setState(() => v == true ? _checked.add(i) : _checked.remove(i)),
                    title: Text(checklist[i]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
