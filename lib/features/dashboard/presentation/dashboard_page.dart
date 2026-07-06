import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../stickers/data/sticker_entry.dart';
import '../../stickers/providers/sticker_providers.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stickers = ref.watch(stickerListProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFFFFAF5),
      body: SafeArea(
        child: stickers.when(
          data: (items) => _DashboardContent(stickers: items),
          error: (error, stackTrace) =>
              const Center(child: Text('Could not load stickers.')),
          loading: () => const Center(child: CircularProgressIndicator()),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: const _BottomNavPill(),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({required this.stickers});

  final List<StickerEntry> stickers;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monthItems = stickers
        .where(
          (item) =>
              item.createdAt.year == now.year &&
              item.createdAt.month == now.month,
        )
        .toList();
    final todayItems = monthItems
        .where((item) => item.createdAt.day == now.day)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 120),
      children: [
        Row(
          children: [
            Text(
              DateFormat.MMM().format(now),
              style: Theme.of(context).textTheme.displayMedium?.copyWith(
                color: Colors.black,
                fontWeight: FontWeight.w800,
                letterSpacing: 0,
              ),
            ),
            const Spacer(),
            _MonthPill(date: now),
          ],
        ),
        const SizedBox(height: 26),
        _CalendarCard(date: now, stickers: monthItems),
        const SizedBox(height: 26),
        FilledButton.icon(
          onPressed: () => context.go('/capture'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFA77A43),
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(68),
            textStyle: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
          ),
          icon: const Icon(Icons.add, size: 32),
          label: const Text('Add Sticker'),
        ),
        const SizedBox(height: 30),
        Text(
          "Today's Summary",
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: Colors.black,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 14),
        _SummaryCard(
          todayCount: todayItems.length,
          monthCount: monthItems.length,
        ),
        const SizedBox(height: 24),
        if (stickers.isNotEmpty)
          _RecentCard(sticker: stickers.first)
        else
          const _EmptyRecentCard(),
      ],
    );
  }
}

class _MonthPill extends StatelessWidget {
  const _MonthPill({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _CircleIcon(icon: Icons.chevron_left),
        const SizedBox(width: 8),
        DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFFF3F0EA),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Text(DateFormat('MMM yyyy').format(date)),
          ),
        ),
        const SizedBox(width: 8),
        _CircleIcon(icon: Icons.chevron_right),
      ],
    );
  }
}

class _CalendarCard extends StatelessWidget {
  const _CalendarCard({required this.date, required this.stickers});

  final DateTime date;
  final List<StickerEntry> stickers;

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateUtils.getDaysInMonth(date.year, date.month);
    final firstWeekday = DateTime(date.year, date.month).weekday % 7;
    final byDay = <int, StickerEntry>{};
    for (final sticker in stickers) {
      byDay.putIfAbsent(sticker.createdAt.day, () => sticker);
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 28,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 24),
        child: Column(
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _DayLabel('S'),
                _DayLabel('M'),
                _DayLabel('T'),
                _DayLabel('W'),
                _DayLabel('T'),
                _DayLabel('F'),
                _DayLabel('S'),
              ],
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: 35,
              itemBuilder: (context, index) {
                final day = index - firstWeekday + 1;
                if (day < 1 || day > daysInMonth) return const SizedBox();
                return _CalendarCell(day: day, sticker: byDay[day]);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CalendarCell extends StatelessWidget {
  const _CalendarCell({required this.day, required this.sticker});

  final int day;
  final StickerEntry? sticker;

  @override
  Widget build(BuildContext context) {
    final path = sticker?.thumbnailPath;
    final hasImage = path != null && File(path).existsSync();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: hasImage ? const Color(0xFFFFECEA) : const Color(0xFFF8F7F2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: hasImage
            ? Image.file(File(path), fit: BoxFit.contain)
            : Center(
                child: Text(
                  '$day',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.black,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.todayCount, required this.monthCount});

  final int todayCount;
  final int monthCount;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: _cardDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Expanded(
              child: _SummaryTile(
                icon: Icons.today,
                value: todayCount,
                label: 'Today',
              ),
            ),
            Expanded(
              child: _SummaryTile(
                icon: Icons.grid_view,
                value: monthCount,
                label: 'Month',
              ),
            ),
            const Expanded(
              child: _SummaryTile(
                icon: Icons.auto_awesome,
                value: 1,
                label: 'Latest',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentCard extends ConsumerWidget {
  const _RecentCard({required this.sticker});

  final StickerEntry sticker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = File(sticker.thumbnailPath);
    return DecoratedBox(
      decoration: _cardDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            SizedBox(
              width: 82,
              height: 82,
              child: file.existsSync()
                  ? Image.file(file, fit: BoxFit.contain)
                  : const Icon(Icons.broken_image_outlined),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sticker.title ?? 'Sticker',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.black,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    DateFormat('MMM d · h:mm a').format(sticker.createdAt),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: const Color(0xFF8D8580),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () async {
                await ref.read(stickerRepositoryProvider).delete(sticker.id);
                ref.invalidate(stickerListProvider);
              },
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyRecentCard extends StatelessWidget {
  const _EmptyRecentCard();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: _cardDecoration(),
      child: const Padding(
        padding: EdgeInsets.all(24),
        child: Text('Your first sticker will appear here.'),
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFFBFAF6),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            Icon(icon, color: const Color(0xFFA77A43)),
            const SizedBox(height: 8),
            Text(
              '$value',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: const Color(0xFFD85D49),
              ),
            ),
            Text(label, style: const TextStyle(color: Color(0xFF817A74))),
          ],
        ),
      ),
    );
  }
}

class _BottomNavPill extends StatelessWidget {
  const _BottomNavPill();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(34),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _NavIcon(icon: Icons.auto_awesome, selected: true),
            _NavIcon(icon: Icons.bar_chart_rounded, selected: false),
            _NavIcon(icon: Icons.settings, selected: false),
          ],
        ),
      ),
    );
  }
}

class _NavIcon extends StatelessWidget {
  const _NavIcon({required this.icon, required this.selected});

  final IconData icon;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 82,
      height: 52,
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFF0ECE5) : Colors.transparent,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Icon(
        icon,
        color: selected ? const Color(0xFFA77A43) : Colors.black,
      ),
    );
  }
}

class _CircleIcon extends StatelessWidget {
  const _CircleIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 20,
      backgroundColor: const Color(0xFFF3F0EA),
      child: Icon(icon, color: const Color(0xFFCEC8C1)),
    );
  }
}

class _DayLabel extends StatelessWidget {
  const _DayLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          label,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: const Color(0xFF817A74),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(28),
    boxShadow: const [
      BoxShadow(
        color: Color(0x10000000),
        blurRadius: 24,
        offset: Offset(0, 12),
      ),
    ],
  );
}
