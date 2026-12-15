import 'package:flutter/material.dart';
import '../utils/listing_search_filter.dart';
import 'responsive_layout.dart';

/// İlan listeleri için sayfalama (Önceki / Sonraki ve sayfa durumu) kontrol çubuğu.
class PaginationControls extends StatelessWidget {
  const PaginationControls({
    super.key,
    required this.pagination,
    required this.onPageChanged,
  });

  final ListingPaginationResult pagination;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    if (pagination.totalItems == 0 || pagination.totalPages <= 1) {
      return const SizedBox.shrink();
    }

    final layout = ResponsiveLayout.of(context);
    final buttonStyle = OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      minimumSize: Size.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );

    final prevButton = OutlinedButton.icon(
      onPressed: pagination.hasPrevious
          ? () => onPageChanged(pagination.currentPage - 1)
          : null,
      style: buttonStyle,
      icon: const Icon(Icons.chevron_left, size: 16),
      label: const Text(
        'Önceki',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );

    final nextButton = OutlinedButton.icon(
      onPressed: pagination.hasNext
          ? () => onPageChanged(pagination.currentPage + 1)
          : null,
      style: buttonStyle,
      icon: const Icon(Icons.chevron_right, size: 16),
      label: const Text(
        'Sonraki',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );

    final summary = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Sayfa ${pagination.currentPage} / ${pagination.totalPages}',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF18181B),
          ),
          textAlign: TextAlign.center,
        ),
        Text(
          '${pagination.startItem}-${pagination.endItem} / ${pagination.totalItems} ilan',
          style: const TextStyle(fontSize: 11, color: Color(0xFF71717A)),
          textAlign: TextAlign.center,
        ),
      ],
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(layout.horizontalPadding, 8, layout.horizontalPadding, 20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked = constraints.maxWidth < 310 || layout.isLargeText;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE4E4E7)),
            ),
            child: stacked
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      summary,
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: prevButton),
                          const SizedBox(width: 8),
                          Expanded(child: nextButton),
                        ],
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      prevButton,
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: summary,
                        ),
                      ),
                      nextButton,
                    ],
                  ),
          );
        },
      ),
    );
  }
}

