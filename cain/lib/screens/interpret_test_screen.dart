// TEMP(P2): P5에서 삭제
// 한 폰에서 듣기 → 5초 침묵 → 번역 흐름을 시험하는 임시 화면. 홈의 디버그 버튼으로만 들어온다.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../repositories/translation_repository.dart';
import '../repositories/voice_repository.dart';
import '../viewmodels/interpret_test_view_model.dart';
import '../viewmodels/locale_provider.dart';

class InterpretTestScreen extends StatelessWidget {
  const InterpretTestScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // 7장: ChangeNotifierProvider(create:)로 ViewModel 수명을 화면에 맞춤
    return ChangeNotifierProvider(
      create: (context) => InterpretTestViewModel(
        translation: context.read<TranslationRepository>(),
        voice: context.read<VoiceRepository>(),
        locale: context.read<LocaleProvider>().locale,
      ),
      child: const _InterpretTestBody(),
    );
  }
}

class _InterpretTestBody extends StatelessWidget {
  const _InterpretTestBody();

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(context.watch<LocaleProvider>().locale);
    final vm = context.watch<InterpretTestViewModel>();
    final busy = vm.isBusy;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(strings.interpretTest)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // 화자/언어 전환
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ChoiceChip(
                label: Text(strings.speakerStudent),
                selected: vm.isStudent,
                onSelected: busy || vm.isStudent ? null : (_) => vm.toggleLanguage(),
              ),
              const SizedBox(width: 12),
              ChoiceChip(
                label: Text(strings.speakerStaff),
                selected: !vm.isStudent,
                onSelected: busy || !vm.isStudent ? null : (_) => vm.toggleLanguage(),
              ),
            ],
          ),
          const SizedBox(height: 32),

          // 큰 🎤 버튼: 듣는 중·재생 중이면 중단, 번역 중이면 비활성
          Center(
            child: IconButton.filled(
              iconSize: 56,
              padding: const EdgeInsets.all(24),
              onPressed: vm.state == InterpretState.translating ? null : (busy ? vm.cancel : vm.start),
              icon: Icon(busy ? Icons.stop : Icons.mic),
            ),
          ),
          const SizedBox(height: 16),

          // 상태 표시
          Center(
            child: Text(
              _stateLabel(strings, vm.state),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.primary),
            ),
          ),
          if (vm.state == InterpretState.translating) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],

          // 오류 문구 (다시 말해 주세요, 번역 실패 등)
          if (vm.error != null) ...[
            const SizedBox(height: 16),
            Text(
              vm.error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),

          // 인식 중에는 '인식 중인 문장', 끝나면 '원문'
          if (vm.currentText.isNotEmpty)
            _TextCard(
              title: vm.state == InterpretState.listening ? strings.recognizedText : strings.originalText,
              text: vm.currentText,
            ),
          if (vm.translated.isNotEmpty)
            _TextCard(title: strings.translatedText, text: vm.translated),
        ],
      ),
    );
  }

  String _stateLabel(AppStrings strings, InterpretState state) {
    switch (state) {
      case InterpretState.idle:
        return strings.tapToSpeak;
      case InterpretState.listening:
        return '🎤 ${strings.listeningNow}';
      case InterpretState.translating:
        return '⏳ ${strings.translatingNow}';
      case InterpretState.playing:
        return '🔊 ${strings.playingNow}';
      case InterpretState.done:
        return '✅ ${strings.translateDone}';
    }
  }
}

class _TextCard extends StatelessWidget {
  final String title;
  final String text;

  const _TextCard({required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            const SizedBox(height: 6),
            Text(text, style: const TextStyle(fontSize: 17)),
          ],
        ),
      ),
    );
  }
}
