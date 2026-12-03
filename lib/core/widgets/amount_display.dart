import 'package:flutter/material.dart';

import '../../shared/models/transaction_type.dart';
import '../theme/app_colors.dart';
import '../utils/currency_formatter.dart';

class AmountDisplay extends StatelessWidget {
  const AmountDisplay({
    super.key,
    required this.amountPaise,
    this.type,
    this.showSign = false,
    this.showPaise = true,
    this.style,
    this.color,
    this.textAlign,
  });

  final int amountPaise;
  final TransactionType? type;
  final bool showSign;
  final bool showPaise;
  final TextStyle? style;
  final Color? color;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        color ??
        switch (type) {
          TransactionType.income => AppColors.income,
          TransactionType.expense => AppColors.expense,
          null => AppColors.textPrimary,
        };

    final prefix = showSign && type != null
        ? (type == TransactionType.income ? '+' : '-')
        : '';
    final text =
        '$prefix${AppMoney.format(amountPaise.abs(), showPaise: showPaise)}';

    return Text(
      text,
      textAlign: textAlign,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: (style ?? Theme.of(context).textTheme.titleMedium)?.copyWith(
        color: effectiveColor,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
