import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/domain/civil_date.dart';
import '../data/supabase_members_repository.dart';

class MemberDirectoryRow extends StatelessWidget {
  const MemberDirectoryRow({
    required this.entry,
    required this.today,
    required this.onEdit,
    this.onDelete,
    super.key,
  });
  final MemberDirectoryEntry entry;
  final CivilDate today;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;
  @override
  Widget build(BuildContext context) {
    final group = entry.membership?.groupId;
    final color = group == null
        ? const Color(0xFF79718D)
        : AppTheme.groupColors[group.name]!;
    final ink = group?.name == 'amarillo' ? const Color(0xFF846100) : color;
    final birth = DateFormat(
      'dd/MM/yyyy',
    ).format(entry.member.birthDate.toDateTime());
    final name = Tooltip(
      message: entry.member.fullName,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            entry.member.fullName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          if (entry.membership != null)
            Text(
              entry.membership!.category.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Color(0xFF79718D)),
            ),
        ],
      ),
    );
    final birthday = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          birth,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
        Text(
          '${entry.member.ageOn(today)} años',
          style: const TextStyle(fontSize: 11, color: Color(0xFF79718D)),
        ),
      ],
    );
    Widget assignment({required bool compact}) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            compact && group?.name == 'jovenes_adultos'
                ? 'Jóvenes\nAdultos'
                : group?.label ?? 'Sin grupo',
            textAlign: TextAlign.right,
            maxLines: compact && group?.name == 'jovenes_adultos' ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: ink,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (entry.membership?.role != null)
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              entry.membership?.role?.label ?? '',
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 11, color: Color(0xFF79718D)),
            ),
          ),
      ],
    );
    return InkWell(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth >= 620;
            final edit = IconButton(
              tooltip: 'Editar integrante',
              onPressed: onEdit,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 40),
              padding: EdgeInsets.zero,
              icon: const Icon(
                Icons.edit_outlined,
                size: 18,
                color: AppTheme.purple,
              ),
            );
            final actions = PopupMenuButton<String>(
              tooltip: 'Opciones del integrante',
              padding: EdgeInsets.zero,
              child: const SizedBox(
                width: 32,
                height: 40,
                child: Icon(Icons.more_vert, size: 18),
              ),
              onSelected: (value) =>
                  value == 'edit' ? onEdit() : onDelete?.call(),
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: Text('Editar integrante'),
                ),
                if (onDelete != null)
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Eliminar integrante',
                      style: TextStyle(color: Color(0xFFBA3E52)),
                    ),
                  ),
              ],
            );
            if (wide) {
              return Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: color.withValues(alpha: .12),
                          child: Text(
                            entry.member.fullName.substring(0, 1).toUpperCase(),
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: name),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Center(
                      child: Tooltip(
                        message: 'Fecha de nacimiento',
                        child: birthday,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Expanded(child: assignment(compact: false)),
                        const SizedBox(width: 8),
                        if (onDelete != null) actions else edit,
                      ],
                    ),
                  ),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: name),
                const SizedBox(width: 8),
                Expanded(
                  child: Center(
                    child: Tooltip(
                      message: 'Fecha de nacimiento',
                      child: birthday,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(child: assignment(compact: true)),
                      const SizedBox(width: 4),
                      if (onDelete != null) actions else edit,
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
