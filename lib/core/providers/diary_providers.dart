import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../features/backup/data/diary_backup.dart';
import '../../features/categories/domain/category.dart';
import '../../features/memories/domain/memory.dart';
import '../../features/security/data/pin_service.dart';
import '../../features/settings/data/preferences.dart';
import '../services/photo_selection.dart';
import '../storage/photo_store.dart';

final memoryRepository = Provider<MemoryRepository>((ref) => throw UnimplementedError());
final categoryRepository = Provider<CategoryRepository>((ref) => throw UnimplementedError());
final photoStore = Provider<PhotoStore>((ref) => throw UnimplementedError());
final backupService = Provider<DiaryBackup>((ref) => throw UnimplementedError());
final pinService = Provider<PinService>((ref) => throw UnimplementedError());
final preferences = Provider<DiaryPreferences>((ref) => throw UnimplementedError());
final photoSelection = Provider<PhotoSelection>((ref) => AndroidPhotoSelection(ImagePicker()));

final categories = StreamProvider<List<DiaryCategory>>(
  (ref) => ref.watch(categoryRepository).watch(),
);
final memory = StreamProvider.autoDispose.family<DiaryMemory?, int>(
  (ref, id) => ref.watch(memoryRepository).watchOne(id),
);
final memories = StreamProvider.autoDispose.family<List<DiaryMemory>, MemoryFilter>(
  (ref, filter) => ref.watch(memoryRepository).watch(filter),
);
