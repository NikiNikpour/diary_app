import 'package:drift/drift.dart';

class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get normalizedName => text().unique()();
  TextColumn get color => text()();
  TextColumn get iconKey => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

class Memories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get memoryDate => text()();
  IntColumn get categoryId =>
      integer().nullable().references(Categories, #id, onDelete: KeyAction.setNull)();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

class MemoryImages extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get memoryId =>
      integer().references(Memories, #id, onDelete: KeyAction.cascade)();
  TextColumn get relativePath => text().unique()();
  IntColumn get sortOrder => integer()();
  DateTimeColumn get createdAt => dateTime()();
}
