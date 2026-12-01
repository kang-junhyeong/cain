import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../repositories/call_repository.dart';
import '../repositories/voice_repository.dart';
import '../viewmodels/call_view_model.dart';
import '../viewmodels/locale_provider.dart';

/// 장면 02~04 통화 화면 (P4: 뼈대 — 연결·통화 시간·안내 음성·종료. 통역은 P5)
class CallScreen extends StatelessWidget {
  final String callId;
  final String role; // 'student' | 'staff'

  const CallScreen({super.key, required this.callId, required this.role});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => CallViewModel(
        callRepo: context.read<CallRepository>(),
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

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(context.watch<LocaleProvider>().locale);
    final vm = context.watch<CallViewModel>();
    final ended = vm.state == CallState.ended;

    final String statusText;
    switch (vm.state) {
      case CallState.connecting:
        statusText = strings.callConnecting;
      case CallState.talking:
        statusText = strings.callTalking;
      case CallState.ended:
        statusText = strings.callEnded;
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(strings.languagePair)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 24),
              Icon(
                ended ? Icons.call_end : Icons.phone_in_talk,
                size: 72,
                color: ended ? AppTheme.textSecondary : AppTheme.primary,
              ),
              const SizedBox(height: 16),
              Text(statusText, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text('${strings.interpretLanguage}: ${strings.languagePair}',
                  style: const TextStyle(color: AppTheme.textSecondary)),
              if (vm.state != CallState.connecting) ...[
                const SizedBox(height: 8),
                Text(_duration(vm.seconds), style: const TextStyle(fontSize: 18)),
              ],
              if (vm.state == CallState.connecting) ...[
                const SizedBox(height: 24),
                const CircularProgressIndicator(),
              ],
              if (vm.introPlaying) ...[
                const SizedBox(height: 16),
                Text('🔊 ${strings.introPlaying}', style: const TextStyle(color: AppTheme.primary)),
              ],
              if (vm.muted && !ended) ...[
                const SizedBox(height: 8),
                Text(strings.mutedNow, style: const TextStyle(color: AppTheme.warning)),
              ],
              if (vm.errorMessage != null) ...[
                const SizedBox(height: 16),
                Text(vm.errorMessage!,
                    textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const Spacer(),
              if (ended)
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(strings.leaveCall),
                )
              else
                Row(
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
            ],
          ),
        ),
      ),
    );
  }
}
