import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// A reusable lazy-loading list widget that renders items incrementally in
/// pages as the user scrolls near the bottom, avoiding upfront widget/image
/// allocation for large directories.
class LazyPaginatedListView<T> extends StatefulWidget {
  final List<T> items;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final int pageSize;
  final EdgeInsetsGeometry? padding;
  final double separatorHeight;
  final Future<void> Function()? onRefresh;
  final Color? refreshColor;
  final ScrollPhysics? physics;

  const LazyPaginatedListView({
    super.key,
    required this.items,
    required this.itemBuilder,
    this.pageSize = 15,
    this.padding,
    this.separatorHeight = 10,
    this.onRefresh,
    this.refreshColor,
    this.physics,
  });

  @override
  State<LazyPaginatedListView<T>> createState() =>
      _LazyPaginatedListViewState<T>();
}

class _LazyPaginatedListViewState<T> extends State<LazyPaginatedListView<T>> {
  final ScrollController _scrollController = ScrollController();
  late int _visibleCount;

  @override
  void initState() {
    super.initState();
    _visibleCount = widget.items.length < widget.pageSize
        ? widget.items.length
        : widget.pageSize;
    _scrollController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant LazyPaginatedListView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items.length != oldWidget.items.length) {
      if (widget.items.length <= widget.pageSize) {
        _visibleCount = widget.items.length;
      } else if (_visibleCount < widget.pageSize) {
        _visibleCount = widget.pageSize;
      } else if (_visibleCount > widget.items.length) {
        _visibleCount = widget.items.length;
      }
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 260 &&
        _visibleCount < widget.items.length) {
      setState(() {
        final next = _visibleCount + widget.pageSize;
        _visibleCount =
            next > widget.items.length ? widget.items.length : next;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasMore = _visibleCount < widget.items.length;
    final itemCount = _visibleCount + (hasMore ? 1 : 0);

    final list = ListView.separated(
      controller: _scrollController,
      cacheExtent: 600,
      physics: widget.physics ??
          const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
      padding: widget.padding,
      itemCount: itemCount,
      separatorBuilder: (_, _) => SizedBox(height: widget.separatorHeight),
      itemBuilder: (context, index) {
        if (index >= _visibleCount) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: AppTheme.primaryBlue,
                ),
              ),
            ),
          );
        }
        return widget.itemBuilder(context, widget.items[index], index);
      },
    );

    if (widget.onRefresh != null) {
      return RefreshIndicator(
        onRefresh: widget.onRefresh!,
        color: widget.refreshColor ?? AppTheme.royalBlue,
        child: list,
      );
    }
    return list;
  }
}
