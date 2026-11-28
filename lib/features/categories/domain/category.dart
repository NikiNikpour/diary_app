class DiaryCategory {
  const DiaryCategory(this.id, this.name, this.color, this.icon, this.count);
  final int id, count;
  final String name, color, icon;
}

enum CategoryFailure implements Exception { duplicate, invalid }

abstract interface class CategoryRepository {
  Stream<List<DiaryCategory>> watch();
  Future<DiaryCategory?> get(int id);
  Future<void> save(String name, String color, String icon, {int? id});
  Future<void> delete(int id);
}
