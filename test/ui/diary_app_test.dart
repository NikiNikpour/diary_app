import 'dart:io';

import 'package:diary_app/app/app.dart';
import 'package:diary_app/app/router/diary_router.dart';
import 'package:diary_app/core/database/app_database.dart';
import 'package:diary_app/core/providers/diary_providers.dart';
import 'package:diary_app/core/services/photo_selection.dart';
import 'package:diary_app/core/storage/photo_store.dart';
import 'package:diary_app/features/categories/data/local_categories.dart';
import 'package:diary_app/features/memories/data/local_memories.dart';
import 'package:diary_app/features/memories/domain/memory.dart';
import 'package:diary_app/features/security/data/pin_service.dart';
import 'package:diary_app/features/settings/data/preferences.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:synchronized/synchronized.dart';

import '../support/test_credentials.dart';

class TestPhotoSelection implements PhotoSelection {
  TestPhotoSelection(this.photo);
  final File photo;
  PhotoSource? lastSource;

  @override
  Future<List<File>> recover() async => [];

  @override
  Future<List<File>> select(PhotoSource source) async {
    lastSource = source;
    return [photo];
  }
}

void main() {
  late Directory directory;
  late AppDatabase db;
  late DiaryPreferences prefs;
  late PinService pin;
  late LocalMemories memories;
  late LocalCategories categories;
  late PhotoStore photos;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = DiaryPreferences(await SharedPreferences.getInstance());
    directory = await Directory.systemTemp.createTemp('diary_ui_');
    db = AppDatabase(NativeDatabase.memory());
    photos = PhotoStore(directory);
    final lock = Lock();
    memories = LocalMemories(db, photos, lock);
    categories = LocalCategories(db, lock);
    pin = PinService(TestCredentials());
  });

  tearDown(() async {
    await db.close();
    await directory.delete(recursive: true);
  });

  Future<DiaryGate> launch(
    WidgetTester tester, {
    bool onboarded = true,
    bool locked = false,
    PhotoSelection? selection,
  }) async {
    final gate = DiaryGate(onboarded: onboarded, enabled: locked, initializationError: false);
    addTearDown(gate.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        preferences.overrideWithValue(prefs),
        memoryRepository.overrideWithValue(memories),
        categoryRepository.overrideWithValue(categories),
        pinService.overrideWithValue(pin),
        photoStore.overrideWithValue(photos),
        if (selection != null) photoSelection.overrideWithValue(selection),
      ],
      child: DiaryApp(gate: gate, pin: pin),
    ));
    await settle(tester);
    return gate;
  }

  testWidgets('first launch persists onboarding and opens Persian RTL navigation', (tester) async {
    await launch(tester, onboarded: false);
    final start = find.text('شروع ثبت خاطره');
    expect(start, findsOneWidget);
    expect(Directionality.of(tester.element(start)), TextDirection.rtl);
    await tester.tap(start);
    await settle(tester);
    expect(prefs.onboarded, isTrue);
    expect(find.text('هنوز خاطره‌ای ثبت نکرده‌اید.'), findsOneWidget);
    await tester.tap(find.widgetWithText(NavigationDestination, 'دسته‌بندی‌ها'));
    await settle(tester);
    expect(find.text('خانواده'), findsOneWidget);
    await tester.tap(find.widgetWithText(NavigationDestination, 'تنظیمات'));
    await settle(tester);
    expect(find.text('راهنمای برنامه'), findsOneWidget);
  });

  testWidgets('validates the create form, opens details and edit, and confirms deletion', (tester) async {
    await tester.runAsync(() => memories.save(const MemoryDraft(
      title: 'یادداشت آزمایشی', description: 'متن نمونه', date: '2025-03-20',
    )));
    await launch(tester);
    await tester.tap(find.byTooltip('افزودن خاطره'));
    await settle(tester);
    final save = find.text('ذخیرهٔ خاطره');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await settle(tester);
    expect(find.text('عنوان خاطره را وارد کنید.'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    await tester.tap(find.text('یادداشت آزمایشی'));
    await settle(tester);
    expect(find.text('متن نمونه'), findsOneWidget);
    await tester.tap(find.byTooltip('ویرایش'));
    await settle(tester);
    expect(find.text('ویرایش خاطره'), findsOneWidget);
    expect(find.text('یادداشت آزمایشی'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    await tester.tap(find.byTooltip('حذف'));
    await settle(tester);
    expect(find.text('آیا از حذف این خاطره مطمئن هستید؟'), findsOneWidget);
    await tester.tap(find.text('حذف'));
    await settle(tester);
    expect(find.text('هنوز خاطره‌ای ثبت نکرده‌اید.'), findsOneWidget);
  });

  testWidgets('startup and background locks hide navigation until unlocked', (tester) async {
    final gate = await launch(tester, locked: true);
    expect(find.text('ورود'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    gate.unlock();
    await settle(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    gate.lifecycle(AppLifecycleState.paused);
    gate.lifecycle(AppLifecycleState.resumed);
    await settle(tester);
    expect(find.text('ورود'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('discarding an edit removes picked staging files and preserves saved photos', (tester) async {
    final setup = await tester.runAsync(() async {
      final source = File('${directory.path}/picked.jpg');
      await source.writeAsBytes([1, 2, 3]);
      final original = await photos.stage(source);
      final id = await memories.save(MemoryDraft(
        title: 'خاطره با عکس', date: '2025-03-20', photos: [original],
      ));
      return (source, original, id);
    });
    final (source, original, id) = setup!;
    final selection = TestPhotoSelection(source);
    await launch(tester, selection: selection);
    await tester.tap(find.text('خاطره با عکس'));
    await settle(tester);
    await tester.tap(find.byTooltip('ویرایش'));
    await settle(tester);
    final add = find.text('افزودن تصاویر');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await settle(tester);
    await tester.tap(find.text('انتخاب از گالری'));
    await settle(tester);
    expect(selection.lastSource, PhotoSource.gallery);
    await tester.pageBack();
    await settle(tester);
    expect(find.text('خروج از ویرایش'), findsOneWidget);
    await tester.tap(find.text('خروج'));
    await settle(tester);
    await tester.runAsync(() async {
      expect((await memories.get(id))?.photos, [original]);
      expect(await photos.file(original).exists(), isTrue);
      expect(await photos.staging.list().isEmpty, isTrue);
    });
  });
}

Future<void> settle(WidgetTester tester) async {
  // Flush native database stream callbacks between rendered frames.
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}
