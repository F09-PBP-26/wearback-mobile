import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class WearBackTopBarPalette {
  static const Color surface = Colors.white;
  static const Color border = Color(0xFFE5EBE6);
  static const Color searchFill = Color(0xFFE4EAE5);
  static const Color searchBorder = Color(0xFFBFC7C1);
  static const Color searchHint = Color(0xFF777675);
  static const Color primary = Color(0xFF28392F);
  static const Color ink = Color(0xFF263D30);
  static const Color muted = Color(0xFF69756B);
}

class WearBackTopBar extends StatelessWidget {
  final List<Widget> actions;
  final TextEditingController? searchController;
  final String? searchHint;
  final ValueChanged<String>? onSearchChanged;
  final ValueChanged<String>? onSearchSubmitted;
  final VoidCallback? onSearchPressed;
  final VoidCallback? onSearchClear;
  final bool showSearchClear;

  const WearBackTopBar({
    super.key,
    this.actions = const [],
    this.searchController,
    this.searchHint,
    this.onSearchChanged,
    this.onSearchSubmitted,
    this.onSearchPressed,
    this.onSearchClear,
    this.showSearchClear = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: WearBackTopBarPalette.surface,
        border: Border(bottom: BorderSide(color: WearBackTopBarPalette.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SvgPicture.asset(
                'assets/img/brand.svg',
                height: 28,
                alignment: Alignment.centerLeft,
                semanticsLabel: 'WearBack',
              ),
              const Spacer(),
              ...actions,
            ],
          ),
          if (searchHint != null) ...[
            const SizedBox(height: 12),
            Container(
              height: 40,
              decoration: BoxDecoration(
                color: WearBackTopBarPalette.searchFill,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: WearBackTopBarPalette.searchBorder),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: searchController,
                      textInputAction: TextInputAction.search,
                      onChanged: onSearchChanged,
                      onSubmitted: onSearchSubmitted,
                      style: const TextStyle(color: WearBackTopBarPalette.ink, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: searchHint,
                        hintStyle: const TextStyle(color: WearBackTopBarPalette.searchHint, fontSize: 13),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.only(left: 14, right: 6, top: 10, bottom: 10),
                      ),
                    ),
                  ),
                  if (showSearchClear && onSearchClear != null)
                    IconButton(
                      tooltip: 'Hapus pencarian',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: onSearchClear,
                      icon: const Icon(Icons.clear, size: 16, color: WearBackTopBarPalette.muted),
                    ),
                  IconButton(
                    tooltip: 'Cari',
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.only(right: 6),
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    onPressed: onSearchPressed ?? () => onSearchSubmitted?.call(searchController?.text ?? ''),
                    icon: SvgPicture.asset(
                      'assets/img/search.svg',
                      width: 15,
                      height: 15,
                      colorFilter: const ColorFilter.mode(WearBackTopBarPalette.ink, BlendMode.srcIn),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
