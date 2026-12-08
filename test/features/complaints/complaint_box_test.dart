import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/complaints/domain/complaint_box.dart';

class _ThrowingLoadStore extends MemoryComplaintStore {
  @override
  Future<List<Complaint>> fetchAll() async => throw Exception('offline');
}

void main() {
  group('MemoryComplaintStore', () {
    test('adds newest first with incremental ids and removes items', () async {
      final store = MemoryComplaintStore();
      final first = await store.add('First', byHand: false);
      final second = await store.add('Second', byHand: true);

      expect(first?.id, 1);
      expect(second?.id, 2);
      final all = await store.fetchAll();
      expect(all.map((c) => c.message).toList(), ['Second', 'First']);

      await store.remove(first!);
      final after = await store.fetchAll();
      expect(after.map((c) => c.message).toList(), ['Second']);
    });
  });

  group('ComplaintBox', () {
    test(
      'add, markHandled, and release update counts and notify listeners',
      () async {
        final box = ComplaintBox();
        var notifications = 0;
        box.addListener(() => notifications++);

        await box.add('Wrong flavour', byHand: true);
        expect(box.items, hasLength(1));
        expect(box.newCount, 1);
        expect(notifications, 1);

        final item = box.items.single;
        await box.markHandled(item);
        expect(item.status, ComplaintStatus.handled);
        expect(item.handledAt, isNotNull);
        expect(box.newCount, 0);
        expect(notifications, 2);

        final released = await box.release(item);
        expect(released, 'Wrong flavour');
        expect(box.items, isEmpty);
        expect(notifications, 3);
      },
    );

    test('load populates items and clears previous loadError', () async {
      final store = MemoryComplaintStore();
      await store.add('Late delivery', byHand: false);
      final box = ComplaintBox(store: store)..loadError = 'old error';

      await box.load();
      expect(box.loading, isFalse);
      expect(box.loadError, isNull);
      expect(box.items.single.message, 'Late delivery');
    });

    test('load sets loadError and stops loading when store throws', () async {
      final box = ComplaintBox(store: _ThrowingLoadStore());

      await box.load();
      expect(box.loading, isFalse);
      expect(box.loadError, contains('Could not load complaints'));
      expect(box.items, isEmpty);
    });

    test('clearLocal resets items, loading, and loadError', () async {
      final box = ComplaintBox()
        ..loading = true
        ..loadError = 'err';
      await box.add('Spoiled cake', byHand: false);

      box.clearLocal();
      expect(box.items, isEmpty);
      expect(box.loading, isFalse);
      expect(box.loadError, isNull);
    });
  });
}
