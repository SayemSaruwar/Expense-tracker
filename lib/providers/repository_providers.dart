import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local/database.dart';
import '../data/local/local_grocery_repository.dart';
import '../domain/grocery_repository.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final groceryRepositoryProvider = Provider<GroceryRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return LocalGroceryRepository(db);
});
