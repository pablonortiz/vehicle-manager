import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_update_provider.dart';
import 'update_dialog.dart';

/// Al abrir la app, si hay una versión más nueva publicada, ofrece instalarla.
class UpdateGate extends ConsumerStatefulWidget {
  final Widget child;

  const UpdateGate({super.key, required this.child});

  @override
  ConsumerState<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends ConsumerState<UpdateGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerUpdate());
  }

  Future<void> _offerUpdate() async {
    final update = await ref.read(availableUpdateProvider.future);
    if (update != null && mounted) await showUpdateDialog(context, update);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
