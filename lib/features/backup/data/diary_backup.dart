import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:synchronized/synchronized.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/storage/photo_store.dart';
import '../../../core/utils/persian.dart';
import '../../categories/domain/category_options.dart';
import 'zip_guard.dart';

class BackupSnapshot {
  BackupSnapshot._(this._categories, this._memories, this._images, this._files);

  final List<Category> _categories;
  final List<Memory> _memories;
  final List<MemoryImage> _images;
  final Map<String, List<int>> _files;
}

class DiaryBackup {
  DiaryBackup(this.db, this.photos, this.lock);
  final AppDatabase db;
  final PhotoStore photos;
  final Lock lock;

  Future<Uint8List> export() => lock.synchronized(() async {
    final categories = await db.select(db.categories).get();
    final memories = await db.select(db.memories).get();
    final images = await db.select(db.memoryImages).get();
    if (images.length + 2 > backupEntryLimit) throw const FormatException('Backup too large');
    final zip = Archive();
    var total = 22;
    void add(String name, List<int> bytes) {
      total += bytes.length + 100 + 2 * name.length;
      if (total > backupLimit) throw const FormatException('Backup too large');
      final content = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
      zip.addFile(ArchiveFile.noCompress(name, content.length, content));
    }

    add('manifest.json', utf8.encode(jsonEncode({
      'version': 1,
      'schema': db.schemaVersion,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    })));
    add('data.json', utf8.encode(jsonEncode({
      'categories': categories.map((row) => row.toJson()).toList(),
      'memories': memories.map((row) => row.toJson()).toList(),
      'images': images.map((row) => row.toJson()).toList(),
    })));
    for (final image in images) {
      final file = photos.file(image.relativePath);
      if (await file.length() > backupLimit - total) {
        throw const FormatException('Backup too large');
      }
      add('images/${image.relativePath}', await file.readAsBytes());
    }
    final bytes = Uint8List.fromList(ZipEncoder().encode(zip)!);
    validateZipEnvelope(bytes);
    return bytes;
  });

  Future<BackupSnapshot> inspect(File file) async {
    if (await file.length() > backupLimit) throw const FormatException('Backup too large');
    final bytes = await file.readAsBytes();
    validateZipEnvelope(bytes);
    final zip = ZipDecoder().decodeBytes(bytes, verify: true);
    final entries = <String, List<int>>{};
    for (final entry in zip.files) {
      final name = entry.name;
      if (!entry.isFile || entry.isSymbolicLink ||
          (name != 'manifest.json' && name != 'data.json' &&
              (!name.startsWith('images/') || !PhotoStore.validName(name.substring(7)))) ||
          entries.containsKey(name)) {
        throw const FormatException('Invalid backup entry');
      }
      entries[name] = entry.content as List<int>;
    }

    Map<String, dynamic> json(String name) =>
        jsonDecode(utf8.decode(entries.remove(name)!)) as Map<String, dynamic>;
    final manifest = json('manifest.json');
    if (manifest['version'] != 1 || manifest['schema'] != db.schemaVersion ||
        DateTime.tryParse(manifest['createdAt'] as String)?.isUtc != true) {
      throw const FormatException('Unsupported backup');
    }
    final payload = json('data.json');
    List<T> rows<T>(String key, T Function(Map<String, dynamic>) parse) =>
        (payload[key] as List).map((row) => parse(row as Map<String, dynamic>)).toList();
    final categories = rows('categories', (row) => Category.fromJson(row));
    final memories = rows('memories', (row) => Memory.fromJson(row));
    final images = rows('images', (row) => MemoryImage.fromJson(row));

    final categoryIds = <int>{};
    final categoryNames = <String>{};
    final memoryIds = <int>{};
    final imageIds = <int>{};
    final orders = <(int, int)>{};
    final files = <String, List<int>>{};
    for (final category in categories) {
      if (category.id <= 0 || !categoryIds.add(category.id) ||
          category.normalizedName.isEmpty ||
          normalize(category.name) != category.normalizedName ||
          !categoryNames.add(category.normalizedName) ||
          !categoryColors.contains(category.color) ||
          !categoryIcons.contains(category.iconKey)) {
        throw const FormatException('Invalid category');
      }
    }
    for (final memory in memories) {
      if (memory.id <= 0 || !memoryIds.add(memory.id) ||
          memory.title.trim().isEmpty || !validDate(memory.memoryDate) ||
          (memory.categoryId != null && !categoryIds.contains(memory.categoryId))) {
        throw const FormatException('Invalid memory');
      }
    }
    for (final image in images) {
      final content = entries.remove('images/${image.relativePath}');
      if (image.id <= 0 || !imageIds.add(image.id) ||
          !memoryIds.contains(image.memoryId) || image.sortOrder < 0 ||
          !orders.add((image.memoryId, image.sortOrder)) ||
          content == null || content.isEmpty) {
        throw const FormatException('Invalid image metadata');
      }
      files[image.relativePath] = content;
    }
    if (entries.isNotEmpty) throw const FormatException('Extra backup files');
    return BackupSnapshot._(categories, memories, images, files);
  }

  Future<void> restore(BackupSnapshot snapshot) => lock.synchronized(() async {
    final previous = await db.select(db.memoryImages).get();
    final staged = <String>[];
    final promoted = <String>[];
    final entries = <MemoryImage>[];
    try {
      for (final image in snapshot._images) {
        final name = '${const Uuid().v4()}${p.extension(image.relativePath)}';
        await photos.staging.create(recursive: true);
        staged.add(name);
        await photos.file(name, staged: true).writeAsBytes(snapshot._files[image.relativePath]!, flush: true);
        await photos.promote(name);
        promoted.add(name);
        entries.add(image.copyWith(relativePath: name));
      }
      await db.transaction(() async {
        await db.delete(db.memoryImages).go();
        await db.delete(db.memories).go();
        await db.delete(db.categories).go();
        await db.batch((batch) {
          batch.insertAll(db.categories, snapshot._categories);
          batch.insertAll(db.memories, snapshot._memories);
          batch.insertAll(db.memoryImages, entries);
        });
      });
    } catch (_) {
      for (final name in promoted) {
        await photos.remove(name);
      }
      rethrow;
    } finally {
      for (final name in staged) {
        await photos.remove(name, staged: true);
      }
    }
    for (final image in previous) {
      await photos.remove(image.relativePath);
    }
  });
}
