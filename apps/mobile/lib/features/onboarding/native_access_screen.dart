import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/riderbiz_logo.dart';

/// Presentation only: real authentication keeps its existing pending state.
class NativeAccessScreen extends StatelessWidget {
  const NativeAccessScreen({
    required this.localReview,
    required this.onReview,
    super.key,
  });
  final bool localReview;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, bounds) => SingleChildScrollView(
          key: const Key('native-access-scroll'),
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0, bounds.maxHeight - 48),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: RiderBizLogo(width: 210, height: 48)),
                    const SizedBox(height: 28),
                    const Text(
                      'Acceso a RiderBiz',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Contraseña y huella digital',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Autenticación pendiente de conexión.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 20),
                    const FilledButton(
                      key: Key('access-password'),
                      onPressed: null,
                      child: Text(
                        'Acceder con contraseña · sin conectar',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const OutlinedButton(
                      key: Key('access-fingerprint'),
                      onPressed: null,
                      child: Text(
                        'Huella digital · pendiente de validación',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    if (localReview) ...[
                      const SizedBox(height: 20),
                      FilledButton(
                        key: const Key('access-local-review'),
                        onPressed: onReview,
                        child: const Text(
                          'Entrar en revisión local',
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Sin autenticación, cuentas ni cobros reales.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
