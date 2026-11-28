import 'package:drift/drift.dart';
import 'package:synchronized/synchronized.dart';

import '../../../core/database/app_database.dart';
import '../../../core/storage/photo_store.dart';
import '../../../core/utils/persian.dart';
import '../domain/memory.dart';

class LocalMemories implements MemoryRepository {
  LocalMemories(this.db, this.photos, this.lock);
  final AppDatabase db;
  final PhotoStore photos;
  final Lock lock;

  List<DiaryMemory> _map(List<TypedResult> rows, String search) {
    final results = <int, DiaryMemory>{};
    for (final row in rows) {
      final item = row.readTable(db.memories);
      if (!normalize(item.title).contains(search) &&
          !normalize(item.description).contains(search)) {
        continue;
      }
      final memory = results.putIfAbsent(item.id, () => DiaryMemory(
        id: item.id,
        title: item.title,
        date: item.memoryDate,
        description: item.description,
        categoryId: item.categoryId,
        favorite: item.isFavorite,
        photos: [],
      ));
      final photo = row.readTableOrNull(db.memoryImages);
      if (photo != null) memory.photos.add(photo.relativePath);
    }
    return results.values.toList();
  }

  @override
  Stream<List<DiaryMemory>> watch(MemoryFilter filter) => db.memoryDao.withImages(
    category: filter.scope == MemoryScope.category ? filter.category : null,
    favorite: filter.scope == MemoryScope.favorite,
    uncategorized: filter.scope == MemoryScope.uncategorized,
  ).watch().map((rows) => _map(rows, normalize(filter.query)));

  @override
  Stream<DiaryMemory?> watchOne(int id) => db.memoryDao.withImages(id: id)
      .watch().map((rows) => _map(rows, '').firstOrNull);

  @override
  Future<DiaryMemory?> get(int id) async =>
      _map(await db.memoryDao.withImages(id: id).get(), '').firstOrNull;

  @override
  Future<int> save(MemoryDraft draft, {int? id}) => lock.synchronized(() async {
    if (draft.title.trim().isEmpty || !validDate(draft.date) ||
        draft.photos.toSet().length != draft.photos.length) {
      throw const FormatException('Invalid memory');
    }
    final previous = id == null ? null : await get(id);
    if (id != null && previous == null) throw StateError('Memory missing');
    final old = previous?.photos.toSet() ?? <String>{};
    final added = draft.photos.toSet().difference(old);
    final promoted = <String>[];
    final now = DateTime.now().toUtc();
    late final int savedId;
    try {
      for (final name in added) {
        await photos.promote(name);
        promoted.add(name);
      }
      savedId = await db.transaction(() async {
        final values = MemoriesCompanion(
          title: Value(draft.title.trim()),
          description: Value(draft.description.trim()),
          memoryDate: Value(draft.date),
          categoryId: Value(draft.categoryId),
          isFavorite: Value(draft.favorite),
          createdAt: id == null ? Value(now) : const Value.absent(),
          updatedAt: Value(now),
        );
        final int key;
        if (id == null) {
          key = await db.into(db.memories).insert(values);
        } else {
          key = id;
          await (db.update(db.memories)..where((row) => row.id.equals(key))).write(values);
        }
        final existing = {
          for (final photo in await db.imageDao.rows(key).get())
            photo.relativePath: photo,
        };
        for (final name in old.difference(draft.photos.toSet())) {
          await (db.delete(db.memoryImages)..where((row) => row.relativePath.equals(name))).go();
        }
        for (final (index, name) in draft.photos.indexed) {
          final entry = existing[name];
          if (entry == null) {
            await db.into(db.memoryImages).insert(MemoryImagesCompanion.insert(
              memoryId: key,
              relativePath: name,
              sortOrder: index,
              createdAt: now,
            ));
          } else if (entry.sortOrder != index) {
            await (db.update(db.memoryImages)..where((row) => row.id.equals(entry.id)))
                .write(MemoryImagesCompanion(sortOrder: Value(index)));
          }
        }
        return key;
      });
    } catch (_) {
      for (final name in promoted) {
        await photos.remove(name);
      }
      rethrow;
    }
    for (final name in added) {
      await photos.remove(name, staged: true);
    }
    for (final name in old.difference(draft.photos.toSet())) {
      await photos.remove(name);
    }
    return savedId;
  });

  @override
  Future<void> delete(int id) => lock.synchronized(() async {
    final names = await db.transaction(() async {
      final images = await db.imageDao.rows(id).get();
      await (db.delete(db.memories)..where((row) => row.id.equals(id))).go();
      return images.map((row) => row.relativePath).toList();
    });
    for (final name in names) {
      await photos.remove(name);
    }
  });

  @override
  Future<void> toggleFavorite(int id) => lock.synchronized(() => db.transaction(() async {
    final item = await db.memoryDao.rows(id: id).getSingleOrNull();
    if (item == null) return;
    await (db.update(db.memories)..where((row) => row.id.equals(id))).write(
      MemoriesCompanion(
        isFavorite: Value(!item.isFavorite),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }));
}
