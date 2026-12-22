import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mawar_cake_house/features/ai/data/ai_service.dart';
import 'package:mawar_cake_house/features/ai/presentation/reply_page.dart';
import 'package:mawar_cake_house/features/complaints/domain/complaint_box.dart';
import 'package:mawar_cake_house/features/templates/domain/reply_template.dart';
import 'package:mawar_cake_house/features/templates/presentation/reply_templates_page.dart';

class _FailingTemplateStore extends MemoryTemplateStore {
  @override
  Future<List<ReplyTemplate>> fetchTemplates() async {
    throw Exception('offline');
  }
}

void main() {
  test('new template defaults to Unassigned', () async {
    final box = TemplateBox(MemoryTemplateStore(templates: []));
    await box.createTemplate(title: 'Hours', body: 'Open 9am to 6pm daily.');

    expect(box.templates, hasLength(1));
    expect(box.templates.single.isUnassigned, isTrue);
    expect(
      box.categoryName(box.templates.single.categoryId),
      unassignedCategoryLabel,
    );
  });

  test('deleting a category moves its templates to Unassigned', () async {
    final box = TemplateBox(MemoryTemplateStore(templates: []));
    await box.createCategory('Delivery');
    final catId = box.categories.single.id;
    await box.createTemplate(
      title: 'Pickup only',
      body: 'Self pickup at Aiman Mall.',
      categoryId: catId,
    );

    await box.deleteCategory(catId);

    expect(box.categories, isEmpty);
    expect(box.templates.single.categoryId, isNull);
    expect(box.templates.single.isUnassigned, isTrue);
  });

  test('bodiesOrFallback returns built-in templates when load fails', () async {
    final box = TemplateBox(_FailingTemplateStore());
    await box.load();

    expect(box.loadError, isNotNull);
    expect(box.bodiesOrFallback, equals(templateReplies));
  });

  testWidgets('staff cannot see edit or delete controls on templates', (
    tester,
  ) async {
    final box = TemplateBox(MemoryTemplateStore());
    await box.load();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReplyTemplatesPage(
            templates: box,
            canEdit: false,
            onUse: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('New template'), findsNothing);
    expect(find.text('New category'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);
    expect(find.text('Use'), findsWidgets);
  });

  testWidgets('owner can delete a category after warning dialog', (
    tester,
  ) async {
    final box = TemplateBox(MemoryTemplateStore(templates: []));
    await box.createCategory('Hours');
    await box.createTemplate(
      title: 'Weekend hours',
      body: 'Open until 8pm.',
      categoryId: box.categories.single.id,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ReplyTemplatesPage(templates: box, canEdit: true)),
      ),
    );
    await tester.pumpAndSettle();

    final deleteChipIcon = find.descendant(
      of: find.widgetWithText(InputChip, 'Hours'),
      matching: find.byIcon(Icons.close),
    );
    await tester.tap(
      deleteChipIcon.evaluate().isNotEmpty
          ? deleteChipIcon
          : find.byTooltip('Delete'),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Templates in this category will be moved to Unassigned.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();

    expect(box.categories, isEmpty);
    expect(box.templates.single.isUnassigned, isTrue);
  });

  testWidgets('ReplyPage falls back to built-in templates on AI error', (
    tester,
  ) async {
    final box = TemplateBox(_FailingTemplateStore());
    await box.load();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReplyPage(
            draft: (_) async => throw const AiUnavailable('network'),
            complaints: ComplaintBox(),
            message: TextEditingController(text: 'Any cakes today?'),
            released: false,
            onChecked: () {},
            templates: box,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Draft reply'));
    await tester.pumpAndSettle();

    expect(find.text(templateReplies.first), findsOneWidget);
  });
}
