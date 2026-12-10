import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/error_text.dart';
import '../core/money.dart';
import '../models/invite.dart';
import '../providers.dart';
import '../widgets/picker_field.dart';

/// Shown to a verified user who is not in a household yet. They either
/// accept a waiting invitation (spouse) or start a new household (owner).
class JoinOrCreateScreen extends ConsumerStatefulWidget {
  const JoinOrCreateScreen({super.key});

  @override
  ConsumerState<JoinOrCreateScreen> createState() => _JoinOrCreateScreenState();
}

class _JoinOrCreateScreenState extends ConsumerState<JoinOrCreateScreen> {
  final _name = TextEditingController(text: 'Our household');
  String _currencyCode = Currency.usd.code;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      // The AuthGate reacts to the updated users/{uid} document.
    } catch (e) {
      _toast(friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = ref.read(householdServiceProvider);
    // A failed read (e.g. rules not deployed yet) is treated as "no invite".
    final Invite? invite = ref.watch(pendingInviteProvider).whenOrNull(
          data: (i) => i,
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Get started'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authServiceProvider).signOut(),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (invite != null) ...[
                    Card(
                      color: theme.colorScheme.primaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "You're invited!",
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${invite.invitedByName} invited you to share '
                              '"${invite.householdName}". Your entries will '
                              'sync between your phones.',
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _run(
                                              () => service.acceptInvite(invite),
                                            ),
                                    child: const Text('Accept'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _run(
                                              () => service.declineInvite(invite),
                                            ),
                                    child: const Text('Decline'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Or start your own account instead:',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                  ] else ...[
                    Text(
                      'Set up your account',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Create your household account. You can invite your '
                      'spouse right after - up to two people can share it.',
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Account name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  PickerField<String>(
                    label: 'Currency',
                    options: [
                      for (final c in Currency.all)
                        PickOption(value: c.code, label: '${c.code} - ${c.name}'),
                    ],
                    value: _currencyCode,
                    onChanged: (v) =>
                        setState(() => _currencyCode = v ?? _currencyCode),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    onPressed: _busy
                        ? null
                        : () => _run(
                              () => service.createHousehold(
                                _name.text,
                                _currencyCode,
                              ),
                            ),
                    child: _busy
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Create account'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
