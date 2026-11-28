class MemoryDraft {
  const MemoryDraft({
    required this.title,
    required this.date,
    this.description = '',
    this.categoryId,
    this.favorite = false,
    this.photos = const [],
  });

  final String title, date, description;
  final int? categoryId;
  final bool favorite;
  final List<String> photos;
}

class DiaryMemory extends MemoryDraft {
  const DiaryMemory({
    required this.id,
    required super.title,
    required super.date,
    required super.description,
    required super.categoryId,
    required super.favorite,
    required super.photos,
  });

  final int id;
}

enum MemoryScope { all, favorite, uncategorized, category }

typedef MemoryFilter = ({MemoryScope scope, int? category, String query});

abstract interface class MemoryRepository {
  Stream<List<DiaryMemory>> watch(MemoryFilter filter);
  Stream<DiaryMemory?> watchOne(int id);
  Future<DiaryMemory?> get(int id);
  Future<int> save(MemoryDraft draft, {int? id});
  Future<void> delete(int id);
  Future<void> toggleFavorite(int id);
}
