import 'package:drift/drift.dart';
import 'package:synchronized/synchronized.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/persian.dart';
import '../domain/category.dart';
import '../domain/category_options.dart';

class LocalCategories implements CategoryRepository {
  LocalCategories(this.db, this.lock);
  final AppDatabase db;
  final Lock lock;

  List<DiaryCategory> _map(List<QueryRow> rows) => rows.map((row) => DiaryCategory(
    row.read<int>('id'),
    row.read<String>('name'),
    row.read<String>('color'),
    row.read<String>('icon_key'),
    row.read<int>('memory_count'),
  )).toList();

  @override
  Stream<List<DiaryCategory>> watch() => db.categoryDao.counts().watch().map(_map);

  @override
  Future<DiaryCategory?> get(int id) async =>
      _map(await db.categoryDao.counts().get()).where((row) => row.id == id).firstOrNull;

  @override
  Future<void> save(String name, String color, String icon, {int? id}) =>
      lock.synchronized(() async {
    final normalized = normalize(name);
    if (normalized.isEmpty || !categoryColors.contains(color) ||
        !categoryIcons.contains(icon) || const [
          'همه خاطره‌ها', 'خاطره‌های ویژه', 'بدون دسته‌بندی',
        ].map(normalize).contains(normalized)) {
      throw CategoryFailure.invalid;
    }
    final match = await (db.select(db.categories)
          ..where((row) => row.normalizedName.equals(normalized)))
        .getSingleOrNull();
    if (match != null && match.id != id) throw CategoryFailure.duplicate;
    final now = DateTime.now().toUtc();
    final values = CategoriesCompanion(
      name: Value(name.trim()),
      normalizedName: Value(normalized),
      color: Value(color),
      iconKey: Value(icon),
      createdAt: id == null ? Value(now) : const Value.absent(),
      updatedAt: Value(now),
    );
    if (id == null) {
      await db.into(db.categories).insert(values);
    } else {
      await (db.update(db.categories)..where((row) => row.id.equals(id))).write(values);
    }
  });

  @override
  Future<void> delete(int id) => lock.synchronized(() => db.transaction(() async {
    await (db.update(db.memories)..where((row) => row.categoryId.equals(id))).write(
      MemoriesCompanion(
        categoryId: const Value(null),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    await (db.delete(db.categories)..where((row) => row.id.equals(id))).go();
  }));
}
