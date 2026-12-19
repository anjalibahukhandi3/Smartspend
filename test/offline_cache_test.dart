import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:spendsmart/core/services/offline_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('caches mutations for one account without leaking to another', () async {
    await OfflineCache.upsertRow('expenses', 'user-a', {
      'id': 'expense-1',
      'title': 'Lunch',
      'amount': 12.5,
    });
    await OfflineCache.updateRow('expenses', 'user-a', 'expense-1', {
      'amount': 15.0,
    });

    expect(await OfflineCache.readRows('expenses', 'user-a'), [
      {'id': 'expense-1', 'title': 'Lunch', 'amount': 15.0},
    ]);
    expect(await OfflineCache.readRows('expenses', 'user-b'), isEmpty);

    await OfflineCache.deleteRow('expenses', 'user-a', 'expense-1');
    expect(await OfflineCache.readRows('expenses', 'user-a'), isEmpty);
  });

  test('replaces cached rows after a successful remote refresh', () async {
    await OfflineCache.upsertRow('goals', 'user-a', {
      'id': 'old-goal',
      'name': 'Old goal',
    });

    await OfflineCache.replaceRows('goals', 'user-a', [
      {'id': 'remote-goal', 'name': 'Remote goal'},
    ]);

    expect(await OfflineCache.readRows('goals', 'user-a'), [
      {'id': 'remote-goal', 'name': 'Remote goal'},
    ]);
  });
}
