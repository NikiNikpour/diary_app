import 'package:drift/drift.dart';

import '../utils/persian.dart';
import 'tables/diary_tables.dart';

part 'app_database.g.dart';
part 'daos/diary_daos.dart';

@DriftDatabase(tables: [Categories, Memories, MemoryImages])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  late final MemoryDao memoryDao = MemoryDao(this);
  late final CategoryDao categoryDao = CategoryDao(this);
  late final ImageDao imageDao = ImageDao(this);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await customStatement(
        'CREATE INDEX memory_date_idx ON memories(memory_date DESC, id DESC)',
      );
      await customStatement('CREATE INDEX memory_category_idx ON memories(category_id)');
      await customStatement('CREATE INDEX memory_favorite_idx ON memories(is_favorite)');
      await customStatement(
        'CREATE INDEX image_order_idx ON memory_images(memory_id, sort_order)',
      );
      final now = DateTime.now().toUtc();
      const defaults = [
        ('خانواده', '803DA5', 'family'),
        ('سفر و گردش', '426B91', 'travel'),
        ('دوستان', 'A64F73', 'friends'),
        ('موفقیت‌های خاص', '976027', 'star'),
        ('روزهای مهم', '596BB2', 'calendar'),
        ('مطالعه و یادگیری', '427D65', 'book'),
      ];
      await batch((batch) {
        batch.insertAll(categories, defaults.map((item) => CategoriesCompanion.insert(
          name: item.$1,
          normalizedName: normalize(item.$1),
          color: item.$2,
          iconKey: item.$3,
          createdAt: now,
          updatedAt: now,
        )).toList());
      });
    },
    onUpgrade: (migrator, from, to) async {
      throw UnsupportedError('Missing migration from $from to $to');
    },
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );
}
