import 'package:flutter/material.dart';

import '../../theme/riderbiz_gradients.dart';
import '../../theme/riderbiz_palette.dart';
import '../workspace/accounts_screen.dart';
import '../workspace/accounts_snapshot.dart';
import '../workspace/team_accounts.dart';
import '../workspace/workspace_finance.dart';
import 'team_vehicle_icon.dart';

String _searchText(String text) {
  var value = text.toLowerCase();
  for (final entry in const {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n'}.entries) {
    value = value.replaceAll(entry.key, entry.value);
  }
  return value.replaceAll(RegExp(r'[\s\-]'), '');
}

class TeamRoster extends StatefulWidget {
  const TeamRoster({required this.team, required this.date, this.enabled = true, super.key});
  final TeamAccounts team;
  final DateTime date;
  final bool enabled;
  @override
  State<TeamRoster> createState() => _TeamRosterState();
}
class _TeamRosterState extends State<TeamRoster> {
  final _search = TextEditingController();
  @override
  void dispose() { _search.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final query = _searchText(_search.text);
    final members = widget.team.members.where((member) => _searchText(
      '${member.name} ${member.vehicleName ?? ''} ${member.vehiclePlate ?? ''}').contains(query)).toList();
    final vehicles = {for (final member in widget.team.members)
      ?(member.vehicleId ?? member.vehiclePlate)};
    final count = widget.team.members.length;
    final palette = RiderBizPalette.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(color: palette.soft, borderRadius: BorderRadius.circular(20)),
        child: Text(widget.team.available ? '$count ${count == 1 ? 'repartidor' : 'repartidores'} · '
          '${vehicles.length} ${vehicles.length == 1 ? 'furgoneta' : 'furgonetas'}' : 'Vinculación entre cuentas pendiente',
          key: const Key('team-roster-summary'), textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, height: 1.3)))),
      const SizedBox(height: 12),
      TextField(key: const Key('team-search'), controller: _search, enabled: widget.enabled,
        textInputAction: TextInputAction.search, onChanged: (_) => setState(() {}),
        onSubmitted: (_) => FocusScope.of(context).unfocus(),
        decoration: InputDecoration(hintText: 'Buscar repartidor o matrícula', hintMaxLines: 2,
          hintStyle: TextStyle(fontSize: 12, height: 1.3, color: palette.muted),
          isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          filled: true, fillColor: palette.soft.withValues(alpha: .35),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: palette.border)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: RiderBizColors.of(context).finance, width: 2)),
          prefixIcon: Icon(Icons.search, color: palette.foreground, size: 21), suffixIcon: _search.text.isEmpty ? null
            : IconButton(tooltip: 'Limpiar búsqueda', onPressed: widget.enabled ? () => setState(_search.clear) : null, icon: const Icon(Icons.close)))),
      const SizedBox(height: 12),
      if (!widget.team.available) const _RosterNotice(
        text: 'El equipo aparecerá aquí cuando se active la conexión entre cuentas reales.'),
      if (widget.team.available && widget.team.members.isEmpty) const _RosterNotice(
        text: 'Todavía no hay repartidores vinculados. Añade el primero mediante su QR.'),
      if (widget.team.available && members.isEmpty && widget.team.members.isNotEmpty) const _RosterNotice(
        text: 'No hay coincidencias. Prueba otro nombre o matrícula.'),
      for (final member in members) _TeamMemberCard(member: member, date: widget.date, enabled: widget.enabled),
      if (members.isNotEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('Pulsa una tarjeta para ver su cuenta.', textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, height: 1.3))),
    ]);
  }
}

class _TeamMemberCard extends StatelessWidget {
  const _TeamMemberCard({required this.member, required this.date, required this.enabled});
  final TeamMemberAccount member;
  final DateTime date;
  final bool enabled;
  @override
  Widget build(BuildContext context) {
    final palette = RiderBizPalette.of(context);
    final colors = RiderBizColors.of(context);
    final projection = member.project();
    late final AccountsSnapshot data;
    try { data = AccountsSnapshot.read(projection, AccountsRange(AccountsPeriod.day, date), employee: false); }
    finally { projection.dispose(); }
    String amount(int minor, String currency) => currency == 'EUR' ? euro(minor)
      : '${minor ~/ 100},${(minor % 100).toString().padLeft(2, '0')} $currency';
    final total = !member.received ? 'Pendiente de datos'
      : data.incomeByCurrency.isEmpty ? euro(0)
      : data.incomeByCurrency.entries.map((e) => amount(e.value, e.key)).join(' · ');
    final initial = member.name.trim().isEmpty ? '?' : String.fromCharCode(member.name.trim().runes.first).toUpperCase();
    final scale = (MediaQuery.textScalerOf(context).scale(12) / 12).clamp(1.0, 2.0).toDouble();
    final compactStyle = TextStyle(fontSize: 12, height: 1.3, color: palette.foreground);
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: DecoratedBox(
      decoration: BoxDecoration(gradient: RiderBizGradients.teamCard(palette),
        border: Border.all(color: palette.border), borderRadius: BorderRadius.circular(14)),
      child: Material(color: Colors.transparent, child: InkWell(key: ValueKey('team-member-${member.id}'),
        borderRadius: BorderRadius.circular(14), onTap: enabled ? () {
          FocusScope.of(context).unfocus();
          openTeamAccount(context, member: member, date: date);
        } : null,
        child: Padding(padding: const EdgeInsets.all(12), child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              CircleAvatar(radius: (22 * scale).clamp(22.0, 32.0).toDouble(),
                backgroundColor: palette == RiderBizPalette.dark ? palette.soft : colors.finance.withValues(alpha: .14),
                foregroundColor: palette.foreground,
                child: Text(initial, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
              const SizedBox(width: 12),
              Container(width: 1, height: 72 * scale, color: palette.border),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(member.name, style: compactStyle.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
                Text('Repartidor', style: compactStyle), const SizedBox(height: 7),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  TeamVehicleIcon(color: palette.foreground), const SizedBox(width: 6),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(member.vehicleName ?? 'Sin furgoneta asignada',
                      style: compactStyle.copyWith(fontWeight: FontWeight.w600)),
                    if (member.vehiclePlate case final plate?) Text(plate, style: compactStyle.copyWith(fontSize: 11)),
                  ])),
                ]),
              ])),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, color: palette.foreground, size: 20),
            ]),
            Divider(height: 14, color: palette.border),
            LayoutBuilder(builder: (context, box) {
              final label = Text('Ingresos de hoy', style: compactStyle.copyWith(fontSize: 11));
              final value = Text(total, textAlign: TextAlign.right,
                style: TextStyle(fontSize: 17, height: 1.2, color: colors.finance, fontWeight: FontWeight.w700));
              if (box.maxWidth < 240 || scale > 1.4) {
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [label, const SizedBox(height: 4), value]);
              }
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: label),
                const SizedBox(width: 8), Flexible(child: Align(alignment: Alignment.centerRight, child: value))]);
            }),
            if (member.receivedAt case final received?)
              if (!DateUtils.isSameDay(received.toLocal(), date.toLocal()))
                Text('Resumen recibido: ${dayLabel(received.toLocal())}', style: compactStyle.copyWith(fontSize: 10)),
            if (data.unpriced > 0) Text('${data.unpriced} servicios sin tarifa', style: compactStyle.copyWith(fontSize: 10)),
            Align(alignment: Alignment.centerRight, child: Text('Ver cuenta ›', style: compactStyle.copyWith(fontSize: 11))),
          ])),
      ))));
  }
}

class _RosterNotice extends StatelessWidget {
  const _RosterNotice({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 18),
    child: Text(text, textAlign: TextAlign.center));
}
