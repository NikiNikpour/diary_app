import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

class PhotoStore {
  PhotoStore(this.root);
  final Directory root;
  Directory get staging => Directory(p.join(root.path, 'staging'));
  Directory get managed => Directory(p.join(root.path, 'memory_images'));

  static bool validName(String name) =>
      RegExp(r'^[a-zA-Z0-9_-]{1,100}\.[a-zA-Z0-9]{1,8}$').hasMatch(name);

  File file(String name, {bool staged = false}) {
    if (!validName(name)) throw const FormatException('Invalid image name');
    return File(p.join(staged ? staging.path : managed.path, name));
  }

  Future<String> stage(File source) async {
    await staging.create(recursive: true);
    final extension = p.extension(source.path).toLowerCase();
    final suffix = RegExp(r'^\.[a-z0-9]{1,8}$').hasMatch(extension)
        ? extension
        : '.img';
    final name = '${const Uuid().v4()}$suffix';
    try {
      await source.copy(file(name, staged: true).path);
      return name;
    } catch (_) {
      await remove(name, staged: true);
      rethrow;
    }
  }

  Future<void> promote(String name) async {
    await managed.create(recursive: true);
    final destination = file(name);
    if (await destination.exists()) throw StateError('Image collision');
    try {
      await file(name, staged: true).copy(destination.path);
    } catch (_) {
      await remove(name);
      rethrow;
    }
  }

  Future<void> remove(String name, {bool staged = false}) async {
    try {
      await file(name, staged: staged).delete();
    } on FileSystemException {
      // Startup reconciliation retries files that could not be removed.
    }
  }

  Future<void> reconcile(Set<String> referenced) async {
    for (final directory in [staging, managed]) {
      if (!await directory.exists()) continue;
      await for (final entry in directory.list(followLinks: false)) {
        final name = p.basename(entry.path);
        if (entry is File && validName(name) &&
            (directory.path == staging.path || !referenced.contains(name))) {
          await remove(name, staged: directory.path == staging.path);
        }
      }
    }
  }
}
