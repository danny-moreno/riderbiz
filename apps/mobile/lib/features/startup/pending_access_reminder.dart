import 'package:riderbiz_mobile/theme/riderbiz_gradient_surfaces.dart';
import 'package:flutter/material.dart';

/// A backlog reminder, not an authentication mechanism.
class PendingAccessReminder extends StatelessWidget {
  const PendingAccessReminder({super.key});

  @override
  Widget build(BuildContext context) {
    return RiderBizGradientCard(
      child: ListTile(
        leading: const Icon(Icons.fingerprint),
        title: const Text('Contraseña y huella · pendiente de validación'),
        subtitle: const Text(
          'Al abrir RiderBiz se solicitará autenticación. Gestiona estas opciones desde Administrar cuenta.',
        ),
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => RiderBizGradientAlertDialog(
            title: const Text('Configuración pendiente'),
            content: const Text(
              'El acceso se ha definido mediante contraseña y huella digital. '
              'La autenticación al abrir la app todavía no está implementada '
              'ni validada. Este aviso no activa protección. Se gestionará '
              'desde Administrar cuenta.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Entendido'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
