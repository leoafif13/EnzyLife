import 'package:flutter/material.dart';
import '../app_color.dart';

class _NavItem {
  final IconData icon;
  final String label;
  const _NavItem({required this.icon, required this.label});
}

// ─────────────────────────────────────────────
//  Widget utama: AppBottomNavBar
//  Cara pakai:
//    AppBottomNavBar(
//      currentIndex: _selectedIndex,
//      onTap: (i) => setState(() => _selectedIndex = i),
//    )
// ─────────────────────────────────────────────
class AppBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AppBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

static const _items = [
  _NavItem(icon: Icons.home_outlined, label: 'Beranda'),
  _NavItem(icon: Icons.menu_book_outlined, label: 'Edukasi'),
  _NavItem(icon: Icons.chat_bubble_outline_rounded, label: 'AI'),
  _NavItem(icon: Icons.shopping_bag_outlined, label: 'Produk'),
  _NavItem(icon: Icons.person_outline, label: 'Akun'),
];

  static const _navBg      = Color(0xFFF0F0F0);
  static const _pillHeight = 44.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _navBg,
      child: SafeArea(
        top: false,
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            color: _navBg,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(20),
                blurRadius: 12,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              const horizontalMargin = 8.0;
              final usableWidth =
                  (constraints.maxWidth - horizontalMargin * 2).clamp(0.0, double.infinity);
              final unselectedWidth = (usableWidth * 0.16).floorToDouble();
              final selectedWidth =
                  (usableWidth - unselectedWidth * (_items.length - 1))
                      .clamp(0.0, double.infinity);

              return Stack(
                alignment: Alignment.center,
                children: [
                  // ── Sliding green pill ──────────────────
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    left: horizontalMargin + currentIndex * unselectedWidth,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      width: selectedWidth,
                      height: _pillHeight,
                      decoration: BoxDecoration(
                        color: AppColors.green500,
                        borderRadius: BorderRadius.circular(_pillHeight / 2),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.green900.withAlpha(40),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ── Nav items ───────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: horizontalMargin),
                    child: Row(
                      children: List.generate(_items.length, (i) {
                        final selected = i == currentIndex;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          width: selected ? selectedWidth : unselectedWidth,
                          height: double.infinity,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onTap(i),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              child: selected
                                  ? _SelectedItem(item: _items[i], key: ValueKey('sel_$i'))
                                  : _UnselectedItem(item: _items[i], key: ValueKey('uns_$i')),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

//  Item aktif
class _SelectedItem extends StatelessWidget {
  final _NavItem item;
  const _SelectedItem({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(item.icon, size: 20, color: Colors.white),
              const SizedBox(width: 6),
              Text(
                item.label,
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

//  Item tidak aktif
class _UnselectedItem extends StatelessWidget {
  final _NavItem item;
  const _UnselectedItem({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Icon(item.icon, size: 22, color: AppColors.text3),
    );
  }
}