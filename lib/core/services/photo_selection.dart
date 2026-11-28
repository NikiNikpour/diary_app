import 'dart:io';

import 'package:image_picker/image_picker.dart';

enum PhotoSource { gallery, camera }

abstract interface class PhotoSelection {
  Future<List<File>> select(PhotoSource source);
  Future<List<File>> recover();
}

class AndroidPhotoSelection implements PhotoSelection {
  AndroidPhotoSelection(this.picker);
  final ImagePicker picker;

  @override
  Future<List<File>> select(PhotoSource source) async {
    if (source == PhotoSource.gallery) {
      return (await picker.pickMultiImage()).map((photo) => File(photo.path)).toList();
    }
    final photo = await picker.pickImage(source: ImageSource.camera);
    return [if (photo != null) File(photo.path)];
  }

  @override
  Future<List<File>> recover() async {
    if (!Platform.isAndroid) return [];
    final response = await picker.retrieveLostData();
    if (response.exception != null) throw response.exception!;
    return (response.files ?? []).map((photo) => File(photo.path)).toList();
  }
}
