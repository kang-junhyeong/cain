import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/call_message.dart';
import '../repositories/call_repository.dart';
import '../repositories/translation_repository.dart';
import '../repositories/voice_repository.dart';
import '../viewmodels/call_view_model.dart';
import '../viewmodels/locale_provider.dart';

/// 장면 02~04 통화 화면: 연결 → 차례대로 듣기·번역·재생 → 종료
class CallScreen extends StatelessWidget {
  final String callId;
  final String role; // 'student' | 'staff'

  const CallScreen({super.key, required this.callId, required this.role});

  @override
  Widget build(BuildContext context) {
    // 7장: ChangeNotifierProvider(create:)로 ViewModel 수명을 화면에 맞춤
    return ChangeNotifierProvider(
      create: (context) => CallViewModel(
        callRepo: context.read<CallRepository>(),
        translation: context.read<TranslationRepository>(),
        voice: context.read<VoiceRepository>(),
        callId: callId,
        role: role,
        locale: context.read<LocaleProvider>().locale,
      )..start(),
      child: const _CallBody(),
    );
  }
}

class _CallBody extends StatelessWidget {
  const _CallBody();

  String _duration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _stateLabel(AppStrings strings, CallViewModel vm) {
    if (vm.introPlaying) return '🔊 ${strings.introPlaying}';
    switch (vm.state) {
      case CallState.connecting:
        return strings.callConnecting;
      case CallState.listening:
        return '🎤 ${strings.listeningNow}';
      case CallState.translating:
        return '⏳ ${strings.translatingNow}';
      case CallState.waitingOther:
        return '🔊 ${strings.waitingOtherTurn}';
      case CallState.playing:
        return '🔊 ${strings.playingTranslation}';
      case CallState.ended:
        return strings.callEnded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(context.watch<LocaleProvider>().locale);
    final vm = context.watch<CallViewModel>();
    final ended = vm.state == CallState.ended;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text(strings.languagePair),
        actions: [
          if (vm.state != CallState.connecting)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(child: Text(_duration(vm.seconds), style: const TextStyle(fontSize: 16))),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // 상태 표시
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
              child: Column(
                children: [
                  Text(_stateLabel(strings, vm),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppTheme.primary)),
                  if (vm.state == CallState.connecting || vm.state == CallState.translating) ...[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(),
                  ],
                  if (vm.muted && !ended) ...[
                    const SizedBox(height: 6),
                    Text(strings.mutedNow, style: const TextStyle(color: AppTheme.warning)),
                  ],
                  if (vm.error != null) ...[
                    const SizedBox(height: 6),
                    Text(vm.error!,
                        textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ],
                ],
              ),
            ),

            // 메시지 목록: 화자 구분, 원문 + 번역 자막 (시나리오 03 앱 화면)
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final m in vm.messages) _MessageBubble(message: m, isMine: m.speaker == vm.role, strings: strings),
                  // 인식 중인 문장
                  if (vm.state == CallState.listening && vm.currentText.isNotEmpty)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppTheme.primary),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text('${strings.recognizedText}: ${vm.currentText}',
                            style: const TextStyle(color: AppTheme.textSecondary)),
                      ),
                    ),
                ],
              ),
            ),

            // 음소거·종료
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: ended
                  ? SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(strings.leaveCall),
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Column(
                          children: [
                            IconButton.filledTonal(
                              iconSize: 32,
                              onPressed: vm.toggleMute,
                              icon: Icon(vm.muted ? Icons.mic_off : Icons.mic),
                            ),
                            Text(strings.mute),
                          ],
                        ),
                        Column(
                          children: [
                            IconButton.filled(
                              iconSize: 32,
                              style: IconButton.styleFrom(backgroundColor: Colors.red),
                              onPressed: vm.isEnding ? null : vm.end,
                              icon: const Icon(Icons.call_end),
                            ),
                            Text(strings.endCall),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 발화 1개: 화자, 원문, 번역 자막
class _MessageBubble extends StatelessWidget {
  final CallMessage message;
  final bool isMine;
  final AppStrings strings;

  const _MessageBubble({required this.message, required this.isMine, required this.strings});

  @override
  Widget build(BuildContext context) {
    final speaker = message.speaker == 'student' ? strings.roleStudent : strings.roleStaff;
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isMine ? AppTheme.primary.withValues(alpha: 0.08) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(speaker, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textSecondary)),
            const SizedBox(height: 4),
            Text(message.original, style: const TextStyle(fontSize: 15, color: AppTheme.textPrimary)),
            const SizedBox(height: 6),
            Text(message.translated, style: const TextStyle(fontSize: 14, color: AppTheme.primary)),
          ],
        ),
      ),
    );
  }
}
