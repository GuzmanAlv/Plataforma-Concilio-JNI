import 'package:flutter/material.dart';
import '../domain/treasury.dart';

class ExpenseStatusSwitch extends StatelessWidget {
  const ExpenseStatusSwitch({
    required this.value,
    required this.onChanged,
    this.compact = false,
    super.key,
  });
  final ExpenseStatus value;
  final ValueChanged<ExpenseStatus>? onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final paid = value == ExpenseStatus.pagado;
    final color = paid ? const Color(0xFF218259) : const Color(0xFFBA3E52);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 16,
        vertical: compact ? 4 : 12,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: .22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  value.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
              ),
              Switch(
                value: paid,
                activeThumbColor: Colors.white,
                activeTrackColor: const Color(0xFF218259),
                inactiveThumbColor: Colors.white,
                inactiveTrackColor: const Color(0xFFBA3E52),
                onChanged: onChanged == null
                    ? null
                    : (paid) => onChanged!(
                        paid ? ExpenseStatus.pagado : ExpenseStatus.deuda,
                      ),
              ),
            ],
          ),
          if (!compact)
            Text(
              paid
                  ? 'Se descuenta del saldo de caja.'
                  : 'Pendiente de devolver. Aún no se descuenta de caja.',
              style: TextStyle(fontSize: 12, color: color),
            ),
        ],
      ),
    );
  }
}
