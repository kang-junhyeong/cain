// ===== [구조] step_nav_button.dart =====
// 역할: 단계 안내 화면 하단의 이전 / 다음(마지막이면 완료) 버튼 묶음 공용 위젯 StepNavButtons.
// 계층: 공용 위젯
// 누가 나를 쓰나: guide_step_screen.dart(_GuideStepViewState.build)
// 내가 쓰는 것: AppTheme
// 관련 흐름: [흐름:서비스안내 5]
// 수업 개념: [수업:2장 Dart], [수업:3장 레이아웃]
import 'package:flutter/material.dart';
import '../app_theme.dart';

/// [구조] 이전/다음 버튼. 상태가 없어 StatelessWidget
/// [수업:2장 Dart] 콜백(VoidCallback?)을 받아 누를 때 부모의 함수를 부른다. null이면 버튼이 비활성화된다
/// [상태관리] 부모(GuideStepScreen)가 onPrev=vm.prev, onNext=vm.next 또는 _complete를 넘긴다
class StepNavButtons extends StatelessWidget {
  final bool hasPrev;
  final bool hasNext;
  final bool isLast;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final String prevLabel;
  final String nextLabel;
  final String completeLabel;

  const StepNavButtons({
    super.key,
    required this.hasPrev,
    required this.hasNext,
    required this.isLast,
    this.onPrev,
    this.onNext,
    required this.prevLabel,
    required this.nextLabel,
    required this.completeLabel,
  });

  // [수업:3장 레이아웃] 위젯 트리 요약
  // Padding > Row
  //   ├ (hasPrev면) Expanded > OutlinedButton(이전)
  //   └ Expanded(flex: 2) > ElevatedButton > Row(다음/완료 Text + 화살표/체크 Icon)
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          if (hasPrev) ...[
            Expanded(
              child: OutlinedButton(
                onPressed: onPrev,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 52),
                ),
                child: Text(prevLabel),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            flex: 2,
            child: ElevatedButton(
              onPressed: onNext,
              style: ElevatedButton.styleFrom(
                backgroundColor: isLast ? AppTheme.success : AppTheme.primary,
                minimumSize: const Size(0, 52),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(isLast ? completeLabel : nextLabel),
                  const SizedBox(width: 4),
                  Icon(
                    isLast ? Icons.check : Icons.arrow_forward,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
