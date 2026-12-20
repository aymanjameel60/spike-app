import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../app/providers.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/async_state_widgets.dart';
import '../../../models/product.dart';
import '../../../widgets/product_card.dart';

class OffersScreen extends ConsumerStatefulWidget {
  const OffersScreen({super.key});

  @override
  ConsumerState<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends ConsumerState<OffersScreen> {
  String? selectedCategory;
  String sort = 'discount_desc';
  int minDiscount = 0;
  String price = 'all';
  double minRating = 0;
  final Set<String> _favoriteBusy = {};

  int _discount(ProductModel p) {
    final original = p.originalPrice;
    final current = p.price;
    if (original == null || original <= current || current <= 0) return 0;
    return ((original - current) / original * 100).round();
  }

  List<ProductModel> _apply(List<ProductModel> all) {
    var items = all.where((p) => _discount(p) > 0).toList();
    if (minDiscount > 0) {
      items = items.where((p) => _discount(p) >= minDiscount).toList();
    }
    if (price == 'under5') {
      items = items.where((p) => p.price < 5).toList();
    }
    if (price == '5to25') {
      items = items.where((p) => p.price >= 5 && p.price <= 25).toList();
    }
    if (price == 'over25') {
      items = items.where((p) => p.price > 25).toList();
    }
    if (minRating > 0) {
      items = items.where((p) => p.rating >= minRating).toList();
    }

    if (sort == 'newest') {
      items.sort(
        (a, b) => (b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0)),
      );
    } else if (sort == 'price_asc') {
      items.sort((a, b) => a.price.compareTo(b.price));
    } else if (sort == 'price_desc') {
      items.sort((a, b) => b.price.compareTo(a.price));
    } else if (sort == 'rating_desc') {
      items.sort((a, b) => b.rating.compareTo(a.rating));
    } else {
      items.sort((a, b) => _discount(b).compareTo(_discount(a)));
    }
    return items;
  }

  Future<void> _toggleFavorite(ProductModel product) async {
    if (_favoriteBusy.contains(product.id)) return;
    setState(() => _favoriteBusy.add(product.id));
    final ids = ref.read(wishlistIdsProvider).valueOrNull ?? <String>{};
    final active = ids.contains(product.id);
    try {
      if (active) {
        await ref.read(engagementRepositoryProvider).removeWishlist(product.id);
      } else {
        await ref.read(engagementRepositoryProvider).addWishlist(product.id);
      }
      ref.invalidate(wishlistIdsProvider);
      ref.invalidate(favoritesProvider);
      if (mounted) {
        showSpikeToast(
          context,
          active ? 'تمت إزالة المنتج من المفضلة' : 'تمت إضافة المنتج إلى المفضلة',
        );
      }
    } catch (error) {
      if (mounted) showSpikeToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _favoriteBusy.remove(product.id));
    }
  }

  void _filters() {
    var localSort = sort;
    var localDiscount = minDiscount;
    var localPrice = price;
    var localRating = minRating;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setLocal) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              18,
              22,
              18,
              MediaQuery.viewInsetsOf(sheetContext).bottom + 26,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(sheetContext).dividerColor,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'فلترة وترتيب العروض',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(LucideIcons.x, size: 20),
                    ),
                    TextButton(
                      onPressed: () => setLocal(() {
                        localSort = 'discount_desc';
                        localDiscount = 0;
                        localPrice = 'all';
                        localRating = 0;
                      }),
                      child: const Text(
                        'مسح الكل',
                        style: TextStyle(fontSize: 10, color: spikeRed),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _FilterGroup(
                  title: 'الترتيب',
                  children: [
                    _Chip('أعلى خصم', localSort == 'discount_desc', () => setLocal(() => localSort = 'discount_desc')),
                    _Chip('الأحدث', localSort == 'newest', () => setLocal(() => localSort = 'newest')),
                    _Chip('السعر: الأقل أولاً', localSort == 'price_asc', () => setLocal(() => localSort = 'price_asc')),
                    _Chip('السعر: الأعلى أولاً', localSort == 'price_desc', () => setLocal(() => localSort = 'price_desc')),
                    _Chip('الأعلى تقييمًا', localSort == 'rating_desc', () => setLocal(() => localSort = 'rating_desc')),
                  ],
                ),
                _FilterGroup(
                  title: 'نسبة الخصم',
                  children: [
                    for (final value in const [0, 10, 20, 30, 40])
                      _Chip(
                        value == 0 ? 'كل العروض' : 'خصم $value% فأكثر',
                        localDiscount == value,
                        () => setLocal(() => localDiscount = value),
                      ),
                  ],
                ),
                _FilterGroup(
                  title: 'السعر بعد الخصم',
                  children: [
                    _Chip('كل الأسعار', localPrice == 'all', () => setLocal(() => localPrice = 'all')),
                    _Chip(r'أقل من $5', localPrice == 'under5', () => setLocal(() => localPrice = 'under5')),
                    _Chip(r'$5 – $25', localPrice == '5to25', () => setLocal(() => localPrice = '5to25')),
                    _Chip(r'أكثر من $25', localPrice == 'over25', () => setLocal(() => localPrice = 'over25')),
                  ],
                ),
                _FilterGroup(
                  title: 'التقييم',
                  children: [
                    _Chip('كل التقييمات', localRating == 0, () => setLocal(() => localRating = 0)),
                    _Chip('4 نجوم فأعلى', localRating == 4, () => setLocal(() => localRating = 4)),
                    _Chip('4.5 نجوم فأعلى', localRating == 4.5, () => setLocal(() => localRating = 4.5)),
                  ],
                ),
                const SizedBox(height: 5),
                SizedBox(
                  height: 39,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: spikeRed,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                    ),
                    onPressed: () {
                      setState(() {
                        sort = localSort;
                        minDiscount = localDiscount;
                        price = localPrice;
                        minRating = localRating;
                      });
                      Navigator.pop(sheetContext);
                    },
                    child: const Text(
                      'عرض النتائج',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(offersProductsProvider);
    final categories = ref.watch(categoriesProvider).valueOrNull ?? [];
    final favorites = ref.watch(wishlistIdsProvider).valueOrNull ?? <String>{};
    final dark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      child: state.when(
        loading: () => const SpikeLoading(),
        error: (error, _) => SpikeErrorState(
          message: error.toString(),
          onRetry: () => ref.invalidate(offersProductsProvider),
        ),
        data: (all) {
          final roots = categories.where((c) => c.enabled && c.isRoot && !c.showAsMore && c.actionType == 'category').toList();
          final parents = {for (final c in categories) c.id: c.parentId};
          String? rootOf(String? id) {
            final seen = <String>{};
            while (id != null && seen.add(id) && parents[id] != null) {
              id = parents[id];
            }
            return id;
          }
          final active = roots.any((c) => c.id == selectedCategory) ? selectedCategory : null;
          final list = _apply(all).where((p) => active == null || rootOf(p.categoryId) == active).toList();
          return Column(
            children: [
              SizedBox(
                height: 60,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 17),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 50,
                        height: 40,
                        child: Material(
                          color: dark ? spikeDarkPanel : const Color(0xFFE8E8E8),
                          borderRadius: BorderRadius.circular(22),
                          child: InkWell(
                            onTap: () => context.canPop() ? context.pop() : context.go('/'),
                            borderRadius: BorderRadius.circular(22),
                            child: const Icon(LucideIcons.arrowRight, size: 23),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'العروض والخصومات',
                              maxLines: 1,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 50,
                        height: 40,
                        child: Material(
                          color: dark ? spikeDarkPanel : const Color(0xFFE8E8E8),
                          borderRadius: BorderRadius.circular(22),
                          child: InkWell(
                            onTap: _filters,
                            borderRadius: BorderRadius.circular(22),
                            child: const Tooltip(
                              message: 'فلترة وترتيب',
                              child: Icon(LucideIcons.slidersHorizontal, size: 19),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (roots.isNotEmpty)
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 6),
                    children: [
                      _Chip('الكل', active == null, () => setState(() => selectedCategory = null)),
                      for (final c in roots) ...[
                        const SizedBox(width: 8),
                        _Chip(c.name, active == c.id, () => setState(() => selectedCategory = c.id)),
                      ],
                    ],
                  ),
                ),
              Expanded(
                child: list.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(LucideIcons.badgePercent, size: 34),
                              const SizedBox(height: 10),
                              const Text(
                                'لا توجد عروض فعالة حالياً',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 5),
                              const Text(
                                'سنظهر الخصومات هنا فور إضافتها.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 10, color: spikeMuted),
                              ),
                              const SizedBox(height: 15),
                              SizedBox(
                                height: 39,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(backgroundColor: spikeRed),
                                  onPressed: () => context.go('/'),
                                  child: const Text('تصفح المنتجات'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(17, 4, 17, 24),
                        itemCount: list.length,
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 11,
                          mainAxisSpacing: 11,
                          mainAxisExtent: SpikeProductCard.cardHeight,
                        ),
                        itemBuilder: (context, index) {
                          final product = list[index];
                          return SpikeProductCard(
                            product: product,
                            isFavorite: favorites.contains(product.id),
                            onTap: () => context.push('/product/${product.id}'),
                            onStore: product.storeId == null
                                ? null
                                : () => context.push('/store/${product.storeId}'),
                            onAdd: product.cheapestVariant == null
                                ? null
                                : () async {
                                    try {
                                      await ref.read(cartRepositoryProvider).add(
                                            variantId: product.cheapestVariant!.id,
                                            product: product,
                                          );
                                      ref.invalidate(cartCountProvider);
                                      if (context.mounted) {
                                        showSpikeToast(context, 'تمت إضافة المنتج إلى السلة');
                                      }
                                    } catch (error) {
                                      if (context.mounted) {
                                        showSpikeToast(context, error.toString());
                                      }
                                    }
                                  },
                            onFavorite: _favoriteBusy.contains(product.id)
                                ? null
                                : () => _toggleFavorite(product),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterGroup extends StatelessWidget {
  const _FilterGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark ? spikeDarkPanel : spikePanel,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 9),
              Wrap(spacing: 8, runSpacing: 8, children: children),
            ],
          ),
        ),
      );
}

class _Chip extends StatelessWidget {
  const _Chip(this.label, this.selected, this.onTap);

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: selected
                ? spikeRed
                : (Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF24252A)
                    : const Color(0xFFF1F1F1)),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: selected ? spikeRed : Theme.of(context).dividerColor,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: selected ? Colors.white : null,
            ),
          ),
        ),
      );
}
