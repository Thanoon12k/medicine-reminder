import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/palette.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../models/models.dart';
import '../widgets/common.dart';

class ListsScreen extends StatelessWidget {
  const ListsScreen({super.key, this.firstRun = false});

  final bool firstRun;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (BuildContext context, Widget? _) {
        final List<ReminderCategory> categories = appState.categories;
        return AppBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              automaticallyImplyLeading: !firstRun,
              title: Text(firstRun ? 'أهلاً بك في ذكرني' : 'القوائم'),
            ),
            body: SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: <Widget>[
                  if (firstRun) ...<Widget>[
                    const SoftCard(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        children: <Widget>[
                          Icon(
                            Icons.edit_note_rounded,
                            size: 64,
                            color: AppColors.primary,
                          ),
                          SizedBox(height: 14),
                          Text(
                            'ذكرني — تذكيراتك اليومية',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 10),
                          Text(
                            'يعمل بدون إنترنت نهائياً.\n'
                            'ابدأ بإنشاء قائمة (مثل: البيت أو العمل)، ثم أضف تذكيراتك '
                            'وأوقاتها، وكل تذكير تنجزه ينزل كشارة في جرّة الإنجاز.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 18,
                              color: AppColors.muted,
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                  ...categories.map(
                    (ReminderCategory p) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _CategoryCard(category: p),
                    ),
                  ),
                  const SizedBox(height: 8),
                  BigButton(
                    label: categories.isEmpty ? 'إنشاء أول قائمة' : 'قائمة جديدة',
                    icon: Icons.playlist_add_rounded,
                    onPressed: () => _editCategory(context, null),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category});
  final ReminderCategory category;

  @override
  Widget build(BuildContext context) {
    final bool selected = appState.currentCategory?.id == category.id;
    final int count = appState.reminders
        .where((Reminder m) => m.categoryId == category.id)
        .length;
    final List<Occurrence> today = appState.occurrencesForDay(
      DateTime.now(),
      categoryId: category.id,
    );
    final int done = today.where((Occurrence o) => o.isDone).length;

    return SoftCard(
      borderColor: selected ? AppColors.primary : AppColors.line,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: () async {
        await appState.setCurrentCategory(category.id!);
        if (context.mounted) Navigator.maybePop(context);
      },
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 28,
            backgroundColor: categoryColorAt(category.colorIndex),
            child: Text(
              category.name.isEmpty ? '؟' : category.name.substring(0, 1),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  category.name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  today.isEmpty
                      ? '${Fmt.n(count)} تذكير'
                      : '${Fmt.n(count)} تذكير • اليوم ${Fmt.n(done)} من ${Fmt.n(today.length)}',
                  style: const TextStyle(fontSize: 16, color: AppColors.muted),
                ),
              ],
            ),
          ),
          if (selected)
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Icon(
                Icons.check_circle,
                color: AppColors.primary,
                size: 28,
              ),
            ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 28),
            onSelected: (String value) async {
              if (value == 'edit') {
                await _editCategory(context, category);
              } else if (value == 'delete') {
                final bool ok = await confirmAr(
                  context,
                  title: 'حذف القائمة',
                  message:
                      'ستُحذف قائمة «${category.name}» مع كل تذكيراتها وسجل إنجازها. هل أنت متأكد؟',
                  yes: 'حذف',
                  danger: true,
                );
                if (ok) await appState.deleteCategory(category.id!);
              }
            },
            itemBuilder: (BuildContext context) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'edit',
                child: Text('تعديل الاسم', style: TextStyle(fontSize: 18)),
              ),
              PopupMenuItem<String>(
                value: 'delete',
                child: Text(
                  'حذف',
                  style: TextStyle(fontSize: 18, color: AppColors.red),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _editCategory(BuildContext context, ReminderCategory? existing) async {
  final TextEditingController controller = TextEditingController(
    text: existing?.name ?? '',
  );
  int colorIndex = existing?.colorIndex ?? appState.categories.length;

  final bool? saved = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) => StatefulBuilder(
      builder: (BuildContext context, StateSetter setState) => AlertDialog(
        title: Text(existing == null ? 'قائمة جديدة' : 'تعديل القائمة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: controller,
              autofocus: true,
              textInputAction: TextInputAction.done,
              style: const TextStyle(fontSize: 20),
              decoration: const InputDecoration(
                hintText: 'اسم القائمة (مثال: البيت)',
                prefixIcon: Icon(Icons.list_alt_rounded),
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: List<Widget>.generate(kCategoryColors.length, (int i) {
                final bool sel = i == colorIndex % kCategoryColors.length;
                return GestureDetector(
                  onTap: () => setState(() => colorIndex = i),
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: kCategoryColors[i],
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: sel ? AppColors.ink : Colors.transparent,
                        width: 3,
                      ),
                    ),
                    child: sel
                        ? const Icon(Icons.check, color: Colors.white, size: 26)
                        : null,
                  ),
                );
              }),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(120, 52)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    ),
  );

  if (saved == true) {
    final String name = controller.text.trim();
    if (name.isEmpty) return;
    if (existing == null) {
      final int id = await appState.addCategory(name, colorIndex);
      await appState.setCurrentCategory(id);
    } else {
      await appState.updateCategory(
        existing.copyWith(name: name, colorIndex: colorIndex),
      );
    }
  }
  controller.dispose();
}
