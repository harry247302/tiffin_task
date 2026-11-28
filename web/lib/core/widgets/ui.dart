import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../theme/app_theme.dart';

import 'responsive.dart';
export 'responsive.dart';

// ------------------------------------------------------------------ feedback
void showToast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? AppColors.darkRed : AppColors.text,
    ));
}

/// Runs an API action; shows a toast and returns null on failure.
Future<T?> runAction<T>(BuildContext context, Future<T> Function() fn, {String? success}) async {
  try {
    final r = await fn();
    if (success != null && context.mounted) showToast(context, success);
    return r;
  } on ApiError catch (e) {
    if (context.mounted) showToast(context, e.message, error: true);
  } catch (e) {
    if (context.mounted) showToast(context, 'Unexpected error: $e', error: true);
  }
  return null;
}

// ------------------------------------------------------------------ buttons
class PrimaryButton extends StatelessWidget {
  final String text;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy;
  const PrimaryButton(this.text, {super.key, this.icon, this.onPressed, this.busy = false});

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: busy ? null : onPressed,
        child: busy
            ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
                Text(text),
              ]),
      );
}

class SecondaryButton extends StatelessWidget {
  final String text;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool danger;
  const SecondaryButton(this.text, {super.key, this.icon, this.onPressed, this.danger = false});

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: onPressed,
        style: danger
            ? OutlinedButton.styleFrom(foregroundColor: AppColors.red, side: const BorderSide(color: AppColors.red))
            : null,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
          Text(text),
        ]),
      );
}

// ------------------------------------------------------------------ layout bits
class FlatCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  const FlatCard({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.color});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
            color: color ?? AppColors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.border)),
        child: child,
      );
}

class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  const PageHeader({super.key, required this.title, this.subtitle, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final titleCol = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
      if (subtitle != null) ...[
        const SizedBox(height: 4),
        Text(subtitle!, style: const TextStyle(color: AppColors.muted)),
      ],
    ]);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: isMobile(context) || actions.isEmpty
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              titleCol,
              if (actions.isNotEmpty) ...[const SizedBox(height: 12), Wrap(spacing: 8, runSpacing: 8, children: actions)],
            ])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: titleCol),
              Wrap(spacing: 8, runSpacing: 8, children: actions),
            ]),
    );
  }
}

class FormSection extends StatelessWidget {
  final String title;
  final String? hint;
  final List<Widget> children;
  const FormSection({super.key, required this.title, this.hint, required this.children});

  @override
  Widget build(BuildContext context) => FlatCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          if (hint != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(hint!, style: const TextStyle(color: AppColors.muted))),
          const SizedBox(height: 16),
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: 14), children[i]],
        ]),
      );
}

/// Label / value row for detail pages.
class InfoRow extends StatelessWidget {
  final String label;
  final Widget value;
  const InfoRow(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 150, child: Text(label, style: const TextStyle(color: AppColors.muted))),
          Expanded(child: DefaultTextStyle.merge(style: const TextStyle(fontWeight: FontWeight.w500), child: value)),
        ]),
      );
}

// ------------------------------------------------------------------ status
class StatusBadge extends StatelessWidget {
  final String status;
  const StatusBadge(this.status, {super.key});

  static Color colorFor(String s) {
    switch (s) {
      case 'active':
      case 'delivered':
        return AppColors.green;
      case 'pending':
        return const Color(0xFFB8860B); // readable dark yellow
      case 'paused':
        return AppColors.orange;
      case 'cancelled':
      case 'missed':
      case 'failed':
      case 'inactive':
        return AppColors.red;
      case 'scheduled':
        return AppColors.blue;
      case 'out_for_delivery':
        return const Color(0xFF7A4FD1);
      default:
        return AppColors.muted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = colorFor(status);
    final bg = status == 'pending' ? AppColors.lightYellow : c.withValues(alpha: 0.1);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4), border: Border.all(color: c.withValues(alpha: 0.35))),
      child: Text(_label(status), style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }

  static String _label(String s) =>
      s.split('_').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
}

// ------------------------------------------------------------------ states
class LoadingIndicator extends StatelessWidget {
  const LoadingIndicator({super.key});
  @override
  Widget build(BuildContext context) =>
      const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator(strokeWidth: 3)));
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(40),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: AppColors.lightYellow, borderRadius: BorderRadius.circular(6)),
              child: Icon(icon, color: AppColors.darkRed),
            ),
            const SizedBox(height: 14),
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            if (message != null) ...[
              const SizedBox(height: 4),
              Text(message!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ]),
        ),
      );
}

class ErrorState extends StatelessWidget {
  final Object error;
  final VoidCallback? onRetry;
  const ErrorState({super.key, required this.error, this.onRetry});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(40),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.error_outline, size: 40, color: AppColors.red),
            const SizedBox(height: 12),
            Text('$error', textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              SecondaryButton('Retry', icon: Icons.refresh, onPressed: onRetry),
            ],
          ]),
        ),
      );
}

// ------------------------------------------------------------------ dialogs
Future<bool> showConfirmation(BuildContext context,
    {required String title, required String message, String confirmText = 'Confirm', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => ConfirmationDialog(title: title, message: message, confirmText: confirmText, danger: danger),
  );
  return r ?? false;
}

class ConfirmationDialog extends StatelessWidget {
  final String title, message, confirmText;
  final bool danger;
  const ConfirmationDialog(
      {super.key, required this.title, required this.message, this.confirmText = 'Confirm', this.danger = false});

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        content: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Text(message)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              style: TextButton.styleFrom(foregroundColor: AppColors.muted),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.darkRed) : null,
              child: Text(confirmText)),
        ],
      );
}

// ------------------------------------------------------------------ inputs
class SearchField extends StatefulWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final String initial;
  final double width;
  const SearchField({super.key, required this.onChanged, this.hint = 'Search', this.initial = '', this.width = 280});

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final _c = TextEditingController(text: widget.initial);
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.width,
        child: TextField(
          controller: _c,
          onChanged: (v) {
            _t?.cancel();
            _t = Timer(const Duration(milliseconds: 350), () => widget.onChanged(v));
            setState(() {});
          },
          decoration: InputDecoration(
            hintText: widget.hint,
            prefixIcon: const Icon(Icons.search, size: 20),
            suffixIcon: _c.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      _c.clear();
                      widget.onChanged('');
                      setState(() {});
                    }),
          ),
        ),
      );
}

class CustomTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final int maxLines;
  final TextInputType? keyboardType;
  final bool obscure;
  final Widget? suffix;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  const CustomTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.maxLines = 1,
    this.keyboardType,
    this.obscure = false,
    this.suffix,
    this.validator,
    this.onSubmitted,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          enabled: enabled,
          maxLines: obscure ? 1 : maxLines,
          keyboardType: keyboardType,
          obscureText: obscure,
          validator: validator,
          onFieldSubmitted: onSubmitted,
          decoration: InputDecoration(hintText: hint, suffixIcon: suffix),
        ),
      ]);
}

class CustomDropdown<T> extends StatelessWidget {
  final String? label;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? Function(T?)? validator;
  final String? hint;
  final double? width;
  const CustomDropdown(
      {super.key, this.label, required this.value, required this.items, required this.onChanged, this.validator, this.hint, this.width});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (label != null) ...[
            Text(label!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
          ],
          DropdownButtonFormField<T>(
            initialValue: value,
            isExpanded: true,
            items: items,
            onChanged: onChanged,
            validator: validator,
            hint: hint == null ? null : Text(hint!),
            decoration: const InputDecoration(),
            borderRadius: BorderRadius.circular(6),
            dropdownColor: AppColors.white,
          ),
        ]),
      );
}

class CustomDatePicker extends StatelessWidget {
  final String label;
  final DateTime? value;
  final DateTime firstDate;
  final DateTime lastDate;
  final ValueChanged<DateTime> onChanged;
  final String Function(DateTime) format;
  const CustomDatePicker({
    super.key,
    required this.label,
    required this.value,
    required this.firstDate,
    required this.lastDate,
    required this.onChanged,
    required this.format,
  });

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () async {
            final init = value ?? firstDate;
            final d = await showDatePicker(
              context: context,
              initialDate: init.isBefore(firstDate) ? firstDate : (init.isAfter(lastDate) ? lastDate : init),
              firstDate: firstDate,
              lastDate: lastDate,
            );
            if (d != null) onChanged(d);
          },
          child: InputDecorator(
            decoration: const InputDecoration(suffixIcon: Icon(Icons.calendar_today_outlined, size: 18)),
            child: Text(value == null ? 'Select date' : format(value!)),
          ),
        ),
      ]);
}

// ------------------------------------------------------------------ table
class TableCol {
  final String title;
  final bool numeric;
  const TableCol(this.title, {this.numeric = false});
}

class TableRowData {
  final List<Widget> cells;
  final VoidCallback? onTap;
  const TableRowData(this.cells, {this.onTap});
}

/// Flat bordered table with built-in client-side pagination.
class AppDataTable extends StatefulWidget {
  final List<TableCol> columns;
  final List<TableRowData> rows;
  final int pageSize;
  const AppDataTable({super.key, required this.columns, required this.rows, this.pageSize = 10});

  @override
  State<AppDataTable> createState() => _AppDataTableState();
}

class _AppDataTableState extends State<AppDataTable> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final total = widget.rows.length;
    final pages = (total / widget.pageSize).ceil().clamp(1, 1 << 30);
    if (_page >= pages) _page = pages - 1;
    final from = _page * widget.pageSize;
    final to = (from + widget.pageSize).clamp(0, total);
    final slice = widget.rows.sublist(from, to);

    return Container(
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: AppColors.border)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: c.maxWidth),
              child: DataTable(
                showCheckboxColumn: false,
                headingRowColor: WidgetStateProperty.all(AppColors.background),
                headingRowHeight: 44,
                dataRowMinHeight: 52,
                dataRowMaxHeight: 64,
                dividerThickness: 1,
                horizontalMargin: 16,
                columnSpacing: 24,
                headingTextStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: .4),
                columns: [for (final col in widget.columns) DataColumn(label: Text(col.title.toUpperCase()), numeric: col.numeric)],
                rows: [
                  for (final r in slice)
                    DataRow(onSelectChanged: r.onTap == null ? null : (_) => r.onTap!(), cells: [for (final w in r.cells) DataCell(w)]),
                ],
              ),
            ),
          ),
        ),
        const Divider(),
        Pagination(
          page: _page,
          pages: pages,
          total: total,
          from: total == 0 ? 0 : from + 1,
          to: to,
          onPage: (p) => setState(() => _page = p),
        ),
      ]),
    );
  }
}

class Pagination extends StatelessWidget {
  final int page, pages, total, from, to;
  final ValueChanged<int> onPage;
  const Pagination(
      {super.key, required this.page, required this.pages, required this.total, required this.from, required this.to, required this.onPage});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(children: [
          Expanded(child: Text('$from–$to of $total', style: const TextStyle(color: AppColors.muted))),
          IconButton(
              tooltip: 'Previous page',
              onPressed: page > 0 ? () => onPage(page - 1) : null,
              icon: const Icon(Icons.chevron_left)),
          Text('${page + 1} / $pages'),
          IconButton(
              tooltip: 'Next page',
              onPressed: page < pages - 1 ? () => onPage(page + 1) : null,
              icon: const Icon(Icons.chevron_right)),
        ]),
      );
}
