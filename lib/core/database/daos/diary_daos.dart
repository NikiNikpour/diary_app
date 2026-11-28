part of '../app_database.dart';

class MemoryDao {
  MemoryDao(this.db);
  final AppDatabase db;

  SimpleSelectStatement<$MemoriesTable, Memory> rows({
    int? id,
    int? category,
    bool favorite = false,
    bool uncategorized = false,
  }) {
    final query = db.select(db.memories);
    if (id != null) query.where((row) => row.id.equals(id));
    if (category != null) query.where((row) => row.categoryId.equals(category));
    if (favorite) query.where((row) => row.isFavorite.equals(true));
    if (uncategorized) query.where((row) => row.categoryId.isNull());
    return query..orderBy([
      (row) => OrderingTerm.desc(row.memoryDate),
      (row) => OrderingTerm.desc(row.id),
    ]);
  }

  Selectable<TypedResult> withImages({
    int? id,
    int? category,
    bool favorite = false,
    bool uncategorized = false,
  }) {
    final query = db.select(db.memories).join([
      leftOuterJoin(db.memoryImages, db.memoryImages.memoryId.equalsExp(db.memories.id)),
    ]);
    if (id != null) query.where(db.memories.id.equals(id));
    if (category != null) query.where(db.memories.categoryId.equals(category));
    if (favorite) query.where(db.memories.isFavorite.equals(true));
    if (uncategorized) query.where(db.memories.categoryId.isNull());
    return query..orderBy([
      OrderingTerm.desc(db.memories.memoryDate),
      OrderingTerm.desc(db.memories.id),
      OrderingTerm.asc(db.memoryImages.sortOrder),
      OrderingTerm.asc(db.memoryImages.id),
    ]);
  }
}

class CategoryDao {
  CategoryDao(this.db);
  final AppDatabase db;

  Selectable<QueryRow> counts() => db.customSelect(
    'SELECT c.*, COUNT(m.id) AS memory_count FROM categories c '
    'LEFT JOIN memories m ON c.id = m.category_id '
    'GROUP BY c.id ORDER BY c.id',
    readsFrom: {db.categories, db.memories},
  );
}

class ImageDao {
  ImageDao(this.db);
  final AppDatabase db;

  SimpleSelectStatement<$MemoryImagesTable, MemoryImage> rows(int memoryId) =>
      db.select(db.memoryImages)
        ..where((row) => row.memoryId.equals(memoryId))
        ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]);
}
