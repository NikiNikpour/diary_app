import 'dart:typed_data';

const backupLimit = 100 * 1024 * 1024;
const backupEntryLimit = 2000;

// Version 1 uses single-disk, non-ZIP64 archives with stored entries.
void validateZipEnvelope(Uint8List bytes) {
  Never invalid() => throw const FormatException('Invalid ZIP envelope');
  if (bytes.length < 22 || bytes.length > backupLimit) invalid();
  final data = ByteData.sublistView(bytes);
  int u16(int offset) => data.getUint16(offset, Endian.little);
  int u32(int offset) => data.getUint32(offset, Endian.little);
  final end = bytes.length - 22;
  if (u32(end) != 0x06054b50 || u16(end + 4) != 0 ||
      u16(end + 6) != 0 || u16(end + 20) != 0) {
    invalid();
  }
  final count = u16(end + 10);
  final start = u32(end + 16);
  if (count < 2 || count > backupEntryLimit || count != u16(end + 8) ||
      start + u32(end + 12) != end) {
    invalid();
  }
  var cursor = start;
  var nextLocal = 0;
  final names = <String>{};
  for (var i = 0; i < count; i++) {
    if (cursor + 46 > end || u32(cursor) != 0x02014b50) invalid();
    final flags = u16(cursor + 8);
    final size = u32(cursor + 24);
    final nameLength = u16(cursor + 28);
    final local = u32(cursor + 42);
    final next = cursor + 46 + nameLength;
    if (next > end || local != nextLocal || local + 30 > start ||
        nameLength == 0 || nameLength > 116 ||
        u16(cursor + 30) != 0 || u16(cursor + 32) != 0 ||
        (flags & ~0x800) != 0 || u16(cursor + 10) != 0 ||
        u16(cursor + 34) != 0 || u32(cursor + 20) != size ||
        u32(local) != 0x04034b50 || u16(local + 6) != flags ||
        u16(local + 8) != 0 || u32(local + 14) != u32(cursor + 16) ||
        u32(local + 18) != size || u32(local + 22) != size ||
        u16(local + 26) != nameLength || u16(local + 28) != 0) {
      invalid();
    }
    nextLocal = local + 30 + nameLength + size;
    if (nextLocal > start) invalid();
    final name = String.fromCharCodes(bytes, cursor + 46, next);
    if (!names.add(name) || !RegExp(r'^[a-zA-Z0-9_./-]+$').hasMatch(name)) {
      invalid();
    }
    for (var j = 0; j < nameLength; j++) {
      if (bytes[local + 30 + j] != bytes[cursor + 46 + j]) invalid();
    }
    cursor = next;
  }
  if (cursor != end || nextLocal != start) invalid();
}
