import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/local/postal_configuration_database.dart';
import 'postal_configuration_store.dart';
import 'postal_navarra_catalog.dart';
import 'postal_resolver.dart';
import 'postal_route_context.dart';
import 'postal_route_editor.dart';

typedef PostalScopeBuilder = Widget Function(
  BuildContext context,
  PostalCatalog catalog,
  PostalRouteContext profile,
  Future<void> Function(PostalRouteContext) save,
);

/// Only builds the camera/configuration after the complete reference and the
/// saved profile have been read successfully from the shared phone database.
class PersistentPostalScope extends StatefulWidget {
  const PersistentPostalScope({
    super.key,
    required this.builder,
    this.database,
    this.initial,
  });
  final PostalScopeBuilder builder;
  final PostalConfigurationDatabase? database;
  final PostalRouteContext? initial;
  @override
  State<PersistentPostalScope> createState() => _PersistentPostalScopeState();
}

class _PersistentPostalScopeState extends State<PersistentPostalScope> {
  late final PostalConfigurationDatabase _database;
  late final PostalConfigurationStore _store;
  late Future<(PostalCatalog, PostalRouteContext)> _loading;
  @override
  void initState() {
    super.initState();
    _database = widget.database ?? PostalConfigurationDatabase();
    _store = PostalConfigurationStore(
      database: _database,
      reference: riderbizNavarraPostalCatalog,
      metadata: navarraPostalMetadata,
    );
    _loading = _load();
  }

  Future<(PostalCatalog, PostalRouteContext)> _load() async {
    final catalog = await _store.prepare();
    final profile = await _store.loadOrCreate(initial: widget.initial);
    return (catalog, profile);
  }

  void _retryLoad() {
    final next = _load();
    setState(() {
      _loading = next;
    });
  }

  @override
  void dispose() {
    if (widget.database == null) unawaited(_database.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<(PostalCatalog, PostalRouteContext)>(
        future: _loading,
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            final (catalog, profile) = snapshot.data!;
            return widget.builder(context, catalog, profile, _store.save);
          }
          return Scaffold(
            appBar: AppBar(title: const Text('Localidades del recorrido')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: snapshot.hasError
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'No se pudo recuperar la configuración postal. La selección guardada se conserva. Revisa la configuración antes de continuar.',
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _retryLoad,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      )
                    : const CircularProgressIndicator(),
              ),
            ),
          );
        },
      );
}

class PostalSettingsScreen extends StatelessWidget {
  const PostalSettingsScreen({super.key, this.database});
  final PostalConfigurationDatabase? database;
  @override
  Widget build(BuildContext context) => PersistentPostalScope(
    database: database,
    builder: (context, catalog, profile, save) => PostalRouteEditor(
      catalog: catalog,
      initial: profile,
      persist: save,
      returnSelection: false,
    ),
  );
}
