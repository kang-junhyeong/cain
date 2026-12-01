import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/call_room.dart';
import '../repositories/call_repository.dart';
import '../repositories/contact_repository.dart';
import '../viewmodels/locale_provider.dart';
import '../viewmodels/staff_waiting_view_model.dart';
import 'call_screen.dart';

/// 장면 02: 담당자 홈. 내 부서로 들어오는 통화 요청을 기다린다.
class StaffWaitingScreen extends StatelessWidget {
  final String departmentId;

  const StaffWaitingScreen({super.key, required this.departmentId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => StaffWaitingViewModel(
        calls: context.read<CallRepository>(),
        contacts: context.read<ContactRepository>(),
        departmentId: departmentId,
      )..start(context.read<LocaleProvider>().locale),
      child: const _WaitingBody(),
    );
  }
}

class _WaitingBody extends StatelessWidget {
  const _WaitingBody();

  Future<void> _accept(BuildContext context, CallRoom request) async {
    final locale = context.read<LocaleProvider>().locale;
    final accepted = await context.read<StaffWaitingViewModel>().accept(request.id, locale);
    if (!context.mounted || !accepted) return; // await 뒤 mounted 확인
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CallScreen(callId: request.id, role: 'staff')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<LocaleProvider>().locale;
    final strings = AppStrings(locale);
    final vm = context.watch<StaffWaitingViewModel>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text(strings.staffWaitingTitle),
        bottom: vm.department == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(24),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    vm.department!.department.resolve(locale),
                    style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                  ),
                ),
              ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (vm.isAccepting) const LinearProgressIndicator(),
          if (vm.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(vm.errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (vm.requests.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 80),
              child: Column(
                children: [
                  const Icon(Icons.phone_in_talk_outlined, size: 56, color: AppTheme.textSecondary),
                  const SizedBox(height: 12),
                  Text(strings.waitingForCalls, style: const TextStyle(color: AppTheme.textSecondary)),
                ],
              ),
            ),
          for (final request in vm.requests)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                title: Text(strings.incomingCallTitle, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(strings.languagePair),
                trailing: FilledButton(
                  onPressed: vm.isAccepting ? null : () => _accept(context, request),
                  child: Text(strings.acceptCall),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
