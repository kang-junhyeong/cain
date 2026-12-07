// ===== [구조] service_card.dart =====
// 역할: 서비스 1건을 카드(아이콘·제목·인증 배지·요약·위치)로 보여주는 공용 위젯. 탭 동작은 부모가 onTap 콜백으로 넘긴다.
// 계층: 공용 위젯
// 누가 나를 쓰나: home_screen.dart(_HomeTab 주요 서비스·검색 결과, _SearchTab 검색 결과)
// 내가 쓰는 것: ServiceModel, AppStrings(verifiedBadge), AppTheme
// 관련 흐름: [흐름:서비스검색 3]
// 수업 개념: [수업:2장 Dart], [수업:3장 레이아웃]
import 'package:flutter/material.dart';
import '../app_theme.dart';
import '../app_strings.dart';
import '../models/service.dart';

/// [구조] 서비스 카드. 상태가 없어 StatelessWidget
/// [수업:2장 Dart] 명명된 매개변수(required)로 service·locale·onTap(VoidCallback 콜백)을 받는다
/// 카드 자체는 화면을 열지 않고 부모가 넘긴 onTap을 부른다 ([시연 고정] 홈에서는 빈 함수)
class ServiceCard extends StatelessWidget {
  /// 카드에 보여 줄 서비스 1건 (services.json)
  final ServiceModel service;
  /// 제목·요약을 고를 언어 코드
  final String locale;
  /// 카드를 눌렀을 때 부모가 정한 동작 ([시연 고정] 홈에서는 빈 함수)
  final VoidCallback onTap;

  const ServiceCard({
    super.key,
    required this.service,
    required this.locale,
    required this.onTap,
  });

  // [수업:3장 레이아웃] 위젯 트리 요약
  // GestureDetector(onTap) > Container > Row
  //   ├ _buildIcon (아이콘 Container)
  //   ├ Expanded > Column
  //   │   ├ Row(제목 Expanded Text + 인증 배지 Container)
  //   │   ├ 요약 Text(최대 2줄)
  //   │   └ Row(위치 아이콘 + Expanded 위치 Text)
  //   └ chevron_right 아이콘
  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(locale);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.divider),
        ),
        child: Row(
          children: [
            _buildIcon(),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          service.title.resolve(locale),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      if (service.isVerified)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.success.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_circle, size: 12, color: AppTheme.success),
                              const SizedBox(width: 3),
                              Text(
                                strings.verifiedBadge,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.success,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    service.summary.resolve(locale),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.location_on, size: 13, color: AppTheme.textSecondary),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          service.location.resolve(locale),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: AppTheme.textSecondary, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildIcon() {
    final iconData = _iconFromName(service.iconName);
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: AppTheme.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(iconData, color: AppTheme.primary, size: 24),
    );
  }

  /// [수업:2장 Dart] services.json의 iconName 문자열을 switch로 IconData로 바꾼다 (없으면 info_outline)
  IconData _iconFromName(String name) {
    switch (name) {
      case 'school': return Icons.school;
      case 'grade': return Icons.grade;
      case 'workspace_premium': return Icons.workspace_premium;
      case 'restaurant': return Icons.restaurant;
      case 'laptop': return Icons.laptop;
      case 'description': return Icons.description;
      default: return Icons.info_outline;
    }
  }
}
