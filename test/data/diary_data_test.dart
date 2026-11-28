import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:diary_app/core/database/app_database.dart';
import 'package:diary_app/core/storage/photo_store.dart';
import 'package:diary_app/features/backup/data/diary_backup.dart';
import 'package:diary_app/features/categories/data/local_categories.dart';
import 'package:diary_app/features/categories/domain/category.dart';
import 'package:diary_app/features/memories/data/local_memories.dart';
import 'package:diary_app/features/memories/domain/memory.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:synchronized/synchronized.dart';

void main() {
  late Directory root;
  late AppDatabase db;
  late PhotoStore photos;
  late LocalMemories memories;
  late LocalCategories categories;
  late DiaryBackup backup;

  void connect() {
    db = AppDatabase(NativeDatabase(File(p.join(root.path, 'diary.sqlite'))));
    photos = PhotoStore(root);
    final lock = Lock();
    memories = LocalMemories(db, photos, lock);
    categories = LocalCategories(db, lock);
    backup = DiaryBackup(db, photos, lock);
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('diary_test_');
    connect();
  });

  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  Future<List<DiaryMemory>> query({
    MemoryScope scope = MemoryScope.all,
    int? category,
    String query = '',
  }) => memories.watch((scope: scope, category: category, query: query)).first;

  Future<String> picture() async {
    final source = File(p.join(root.path, 'source.jpg'));
    await source.writeAsBytes([1, 2, 3]);
    return photos.stage(source);
  }

  test('seeds categories and persists dates, edits, and favorites across reopen', () async {
    expect(await categories.watch().first, hasLength(6));
    final first = await memories.save(const MemoryDraft(title: ' اولین ', date: '2025-03-20'));
    final second = await memories.save(const MemoryDraft(title: 'دوم', date: '2025-03-20'));
    expect((await query()).map((row) => row.id), [second, first]);
    expect((await memories.get(first))?.title, 'اولین');
    await memories.save(const MemoryDraft(title: 'ویرایش', date: '2025-03-21'), id: first);
    await memories.toggleFavorite(first);
    await db.close();
    connect();
    expect((await query(scope: MemoryScope.favorite)).single.title, 'ویرایش');
    expect((await memories.get(first))?.date, '2025-03-21');
    await memories.delete(first);
    expect(await memories.get(first), isNull);
    expect(await categories.watch().first, hasLength(6));
  });

  test('normalizes Persian search and category names, filters, and preserves uncategorized memories', () async {
    await categories.save('يك دسته', '803DA5', 'family');
    final category = (await categories.watch().first).last;
    await expectLater(categories.save('یک دسته', '803DA5', 'book'),
      throwsA(CategoryFailure.duplicate));
    await categories.save('یادداشت', '427D65', 'book', id: category.id);
    expect((await categories.get(category.id))!.icon, 'book');
    final key = await memories.save(MemoryDraft(
      title: 'تعطیلات', description: 'يك خاطره', date: '2025-03-20', categoryId: category.id,
    ));
    await memories.save(const MemoryDraft(title: 'یک خاطره', date: '2025-03-21'));
    expect((await query(query: 'یک')).length, 2);
    expect((await query(scope: MemoryScope.category, category: category.id, query: 'یک')).single.id, key);
    expect((await categories.get(category.id))!.count, 1);
    await categories.delete(category.id);
    expect((await memories.get(key))!.categoryId, isNull);
    expect(await query(scope: MemoryScope.uncategorized), hasLength(2));
  });

  test('stages unique images, saves their order, and removes files after commit', () async {
    final first = await picture();
    final second = await picture();
    final canceled = await picture();
    expect({first, second, canceled}, hasLength(3));
    final key = await memories.save(MemoryDraft(
      title: 'عکس‌ها', date: '2025-03-20', photos: [first, second],
    ));
    expect(await photos.file(first, staged: true).exists(), isFalse);
    await photos.remove(canceled, staged: true);
    expect(await photos.file(canceled, staged: true).exists(), isFalse);
    expect(await photos.file(second).exists(), isTrue);
    await memories.save(MemoryDraft(
      title: 'عکس‌ها', date: '2025-03-20', photos: [second, first],
    ), id: key);
    expect((await memories.get(key))!.photos, [second, first]);
    await memories.save(MemoryDraft(
      title: 'عکس‌ها', date: '2025-03-20', photos: [second],
    ), id: key);
    expect(await photos.file(first).exists(), isFalse);
    await memories.delete(key);
    expect(await db.imageDao.rows(key).get(), isEmpty);
    expect(await photos.file(second).exists(), isFalse);
  });

  test('failed save removes only promoted copies and can retry', () async {
    final original = await picture();
    final key = await memories.save(MemoryDraft(
      title: 'قدیمی', date: '2025-03-20', photos: [original],
    ));
    final staged = await picture();
    await expectLater(memories.save(MemoryDraft(
      title: 'تغییر', date: '2025-03-20', categoryId: 999, photos: [staged],
    ), id: key), throwsA(anything));
    expect(await photos.file(original).exists(), isTrue);
    expect(await photos.file(staged).exists(), isFalse);
    expect(await photos.file(staged, staged: true).exists(), isTrue);
    expect((await memories.get(key))!.photos, [original]);
  });

  test('exports and restores original image bytes into fresh managed files', () async {
    final photo = await picture();
    final key = await memories.save(MemoryDraft(
      title: 'پشتیبان', date: '2025-03-20', categoryId: 1, photos: [photo],
    ));
    final file = File(p.join(root.path, 'backup.zip'));
    await file.writeAsBytes(await backup.export());
    final snapshot = await backup.inspect(file);
    await memories.delete(key);
    await backup.restore(snapshot);
    final restored = (await memories.get(key))!;
    expect(restored.title, 'پشتیبان');
    expect(restored.categoryId, 1);
    expect(restored.photos.single, isNot(photo));
    expect(await photos.file(restored.photos.single).readAsBytes(), [1, 2, 3]);
  });

  Future<File> archive({required int version, String? unsafe}) async {
    final zip = Archive();
    void add(String name, Object content) {
      final bytes = Uint8List.fromList(utf8.encode(jsonEncode(content)));
      zip.addFile(ArchiveFile.noCompress(name, bytes.length, bytes));
    }
    add('manifest.json', {'version': version, 'schema': 1, 'createdAt': '2025-03-20T00:00:00Z'});
    add('data.json', {'categories': [], 'memories': [], 'images': []});
    if (unsafe != null) add(unsafe, {});
    return File(p.join(root.path, 'invalid.zip')).writeAsBytes(ZipEncoder().encode(zip)!);
  }

  test('invalid, unsupported and unsafe backups leave current data intact', () async {
    final key = await memories.save(const MemoryDraft(title: 'حفظ شود', date: '2025-03-20'));
    final corrupt = await File(p.join(root.path, 'corrupt.zip')).writeAsString('invalid');
    await expectLater(backup.inspect(corrupt), throwsFormatException);
    await expectLater(backup.inspect(await archive(version: 99)), throwsFormatException);
    await expectLater(backup.inspect(await archive(version: 1, unsafe: '../outside')), throwsFormatException);
    expect((await memories.get(key))!.title, 'حفظ شود');
  });

  test('restore failure preserves database and existing managed photos', () async {
    final photo = await picture();
    final key = await memories.save(MemoryDraft(
      title: 'حفظ شود', date: '2025-03-20', photos: [photo],
    ));
    final file = File(p.join(root.path, 'backup.zip'));
    await file.writeAsBytes(await backup.export());
    final snapshot = await backup.inspect(file);
    await db.customStatement(
      "CREATE TRIGGER reject_restore BEFORE INSERT ON memories "
      "BEGIN SELECT RAISE(ABORT, 'restore failure'); END",
    );
    await expectLater(backup.restore(snapshot), throwsA(anything));
    expect((await memories.get(key))!.photos, [photo]);
    expect(await photos.file(photo).exists(), isTrue);
    expect(await photos.managed.list().length, 1);
    expect(await photos.staging.list().isEmpty, isTrue);
  });
}
