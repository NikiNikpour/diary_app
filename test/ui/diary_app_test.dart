import 'dart:io';

import 'package:diary_app/app/app.dart';
import 'package:diary_app/app/router/diary_router.dart';
import 'package:diary_app/app/theme/diary_theme.dart';
import 'package:diary_app/core/database/app_database.dart';
import 'package:diary_app/core/providers/diary_providers.dart';
import 'package:diary_app/core/services/photo_selection.dart';
import 'package:diary_app/core/storage/photo_store.dart';
import 'package:diary_app/features/categories/data/local_categories.dart';
import 'package:diary_app/features/memories/data/local_memories.dart';
import 'package:diary_app/features/memories/domain/memory.dart';
import 'package:diary_app/features/security/data/pin_service.dart';
import 'package:diary_app/features/settings/data/preferences.dart';
import 'package:diary_app/shared/widgets/app_background.dart';
import 'package:diary_app/shared/widgets/diary_widgets.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:synchronized/synchronized.dart';

import '../support/test_credentials.dart';

class TestPinService extends PinService {
  TestPinService() : super(TestCredentials());

  @override
  Future<bool> verify(String pin) async => pin == '1234';
}

Finder coverImage(String path) => find.byWidgetPredicate(
  (widget) =>
      widget is Image &&
      widget.fit == BoxFit.cover &&
      widget.image is AssetImage &&
      (widget.image as AssetImage).assetName == path,
);

void expectSharedBackground(WidgetTester tester) {
  expect(coverImage('assets/images/app_background.webp'), findsOneWidget);
  final scaffolds = tester.widgetList<Scaffold>(find.byType(Scaffold));
  expect(scaffolds, isNotEmpty);
  for (final element in find.byType(Scaffold).evaluate()) {
    final scaffold = element.widget as Scaffold;
    final theme = Theme.of(element);
    expect(scaffold.backgroundColor ?? theme.scaffoldBackgroundColor, Colors.transparent);
    final appBar = scaffold.appBar;
    if (appBar is AppBar) {
      expect(appBar.backgroundColor ?? theme.appBarTheme.backgroundColor, Colors.transparent);
    }
  }
}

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

// Keep tiny local fixture operations in the widget test zone. The data tests
// exercise the production asynchronous filesystem operations.
class TestPhotoStore extends PhotoStore {
  TestPhotoStore(super.root);

  var _nextImage = 0;

  @override
  Future<String> stage(File source) async {
    staging.createSync(recursive: true);
    final name = 'fixture-${++_nextImage}.jpg';
    source.copySync(file(name, staged: true).path);
    return name;
  }

  @override
  Future<void> promote(String name) async {
    managed.createSync(recursive: true);
    file(name, staged: true).copySync(file(name).path);
  }

  @override
  Future<void> remove(String name, {bool staged = false}) async {
    final target = file(name, staged: staged);
    if (target.existsSync()) target.deleteSync();
  }
}

void main() {
  late AppDatabase db;
  late DiaryPreferences prefs;
  late PinService pin;
  late LocalMemories memories;
  late LocalCategories categories;
  late PhotoStore photos;

  void diaryWidgetTest(String description, WidgetTesterCallback exercise) {
    testWidgets(description, (tester) async {
      final directory = Directory.systemTemp.createTempSync('diary_ui_');
      db = AppDatabase(DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ));
      try {
        SharedPreferences.setMockInitialValues({});
        prefs = DiaryPreferences(await SharedPreferences.getInstance());
        photos = TestPhotoStore(directory);
        final lock = Lock();
        memories = LocalMemories(db, photos, lock);
        categories = LocalCategories(db, lock);
        pin = PinService(TestCredentials());
        await exercise(tester);
      } finally {
        try {
          // ProviderScope cancels query subscriptions while fake time is active.
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(Duration.zero);
        } finally {
          try {
            await db.close();
          } finally {
            directory.deleteSync(recursive: true);
          }
        }
      }
    }, timeout: const Timeout(Duration(seconds: 30)));
  }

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

  diaryWidgetTest('first launch persists onboarding and opens Persian RTL navigation', (tester) async {
    await launch(tester, onboarded: false);
    final start = find.text('شروع ثبت خاطره');
    expect(start, findsOneWidget);
    expect(coverImage('assets/images/welcome_background.webp'), findsOneWidget);
    expect(find.byType(AppBackground), findsNothing);
    expect(Directionality.of(tester.element(start)), TextDirection.rtl);
    await tester.tap(start);
    await settle(tester);
    expect(prefs.onboarded, isTrue);
    expect(coverImage('assets/images/welcome_background.webp'), findsNothing);
    final navigation = find.byType(NavigationBar);
    expect(tester.widget<NavigationBar>(navigation).selectedIndex, 0);
    expect(Directionality.of(tester.element(navigation)), TextDirection.rtl);
    expect(find.text('هنوز خاطره‌ای ثبت نکرده‌اید.'), findsOneWidget);
    expectSharedBackground(tester);
    final context = tester.element(find.text(diaryTitle));
    final theme = Theme.of(context).textTheme;
    expect(theme.headlineMedium?.fontFamily, 'Vazirmatn');
    expect(theme.headlineMedium?.fontWeight, FontWeight.w700);
    expect(theme.titleMedium?.fontWeight, FontWeight.w600);
    expect(theme.titleSmall?.fontWeight, FontWeight.w500);
    expect(theme.bodyLarge?.fontWeight, FontWeight.w400);
    await tester.tap(find.widgetWithText(NavigationDestination, 'دسته‌بندی‌ها'));
    await settle(tester);
    expect(find.text('خانواده'), findsOneWidget);
    expectSharedBackground(tester);
    await tester.tap(find.text('خانواده'));
    await settle(tester);
    expectSharedBackground(tester);
    await tester.pageBack();
    await settle(tester);
    await tester.tap(find.widgetWithText(NavigationDestination, 'تنظیمات'));
    await settle(tester);
    expect(find.text('راهنمای برنامه'), findsOneWidget);
    expectSharedBackground(tester);
    for (final label in ['ایجاد نسخه پشتیبان', 'بازگردانی نسخه پشتیبان']) {
      await tester.tap(find.text(label));
      await settle(tester);
      expectSharedBackground(tester);
      await tester.pageBack();
      await settle(tester);
    }
  });

  diaryWidgetTest('retained tabs can push and pop a root page without Hero conflicts', (tester) async {
    await launch(tester);
    final navigation = find.byType(NavigationBar);

    await tester.tap(find.widgetWithText(NavigationDestination, 'دسته‌بندی‌ها'));
    await settle(tester);
    expect(tester.widget<NavigationBar>(navigation).selectedIndex, 1);
    expect(find.byTooltip('افزودن دسته‌بندی'), findsOneWidget);

    await tester.tap(find.widgetWithText(NavigationDestination, 'تنظیمات'));
    await settle(tester);
    expect(tester.widget<NavigationBar>(navigation).selectedIndex, 2);
    // Both previous branches stay mounted while Settings opens a root route.
    expect(find.byType(FloatingActionButton, skipOffstage: false), findsNWidgets(2));
    await tester.tap(find.text('ایجاد نسخه پشتیبان'));
    await settle(tester);
    expect(navigation, findsNothing);
    expectSharedBackground(tester);
    await tester.pageBack();
    await settle(tester);
    expect(tester.widget<NavigationBar>(navigation).selectedIndex, 2);

    await tester.tap(find.widgetWithText(NavigationDestination, 'خاطره‌ها'));
    await settle(tester);
    expect(tester.widget<NavigationBar>(navigation).selectedIndex, 0);
    expect(find.byTooltip('افزودن خاطره'), findsOneWidget);
  });

  diaryWidgetTest('validates the create form, opens details and edit, and confirms deletion', (tester) async {
    await memories.save(const MemoryDraft(
      title: 'یادداشت آزمایشی', description: 'متن نمونه', date: '2025-03-20',
    ));
    await launch(tester);
    await tester.tap(find.byTooltip('افزودن خاطره'));
    await settle(tester);
    expectSharedBackground(tester);
    await tester.tap(find.textContaining('تاریخ خاطره •'));
    await settle(tester);
    final pickerTheme = Theme.of(tester.element(find.byType(Dialog))).datePickerTheme;
    expect(pickerTheme.dayStyle?.fontFamily, 'Vazirmatn');
    expect(pickerTheme.yearStyle?.fontFamily, 'Vazirmatn');
    expect(pickerTheme.dayStyle?.fontFeatures, isNotEmpty);
    await tester.binding.handlePopRoute();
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
    expectSharedBackground(tester);
    await tester.tap(find.byTooltip('ویرایش'));
    await settle(tester);
    expect(find.text('ویرایش خاطره'), findsOneWidget);
    expectSharedBackground(tester);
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

  diaryWidgetTest('startup and background locks hide navigation until unlocked', (tester) async {
    pin = TestPinService();
    await memories.save(
      const MemoryDraft(title: 'خاطره خصوصی', date: '2025-03-20'),
    );
    final gate = await launch(tester, locked: true);
    final enter = find.widgetWithText(FilledButton, 'ورود');
    final input = find.byType(TextField);
    expect(enter, findsOneWidget);
    expect(coverImage('assets/images/welcome_background.webp'), findsOneWidget);
    expect(find.byType(AppBackground), findsNothing);
    expect(find.text('لطفاً رمز ورود خود را وارد کنید'), findsOneWidget);
    expect(tester.widget<TextField>(input).obscureText, isTrue);
    expect(tester.widget<TextField>(input).style?.fontWeight, FontWeight.w600);
    expect(tester.widget<TextField>(input).style?.fontFamily, 'Vazirmatn');
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('خاطره خصوصی'), findsNothing);
    await tester.enterText(input, '۰۰۰۰');
    await tester.tap(enter);
    await settle(tester);
    expect(find.text('رمز ورود درست نیست.'), findsOneWidget);
    expect(find.text('خاطره خصوصی'), findsNothing);
    await tester.enterText(input, '۱۲۳۴');
    await tester.tap(enter);
    await settle(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('خاطره خصوصی'), findsOneWidget);
    gate.lifecycle(AppLifecycleState.paused);
    gate.lifecycle(AppLifecycleState.resumed);
    await settle(tester);
    expect(enter, findsOneWidget);
    expect(coverImage('assets/images/welcome_background.webp'), findsOneWidget);
    expect(find.text('خاطره خصوصی'), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
  });

  diaryWidgetTest('discarding an edit removes picked staging files and preserves saved photos', (tester) async {
    final source = File('${photos.root.path}/picked.jpg')..writeAsBytesSync([1, 2, 3]);
    final original = await photos.stage(source);
    final id = await memories.save(MemoryDraft(
      title: 'خاطره با عکس', date: '2025-03-20', photos: [original],
    ));
    final selection = TestPhotoSelection(source);
    await launch(tester, selection: selection);
    await tester.tap(find.text('خاطره با عکس'));
    await settle(tester);
    await tester.tap(find.byType(PhotoView));
    await settle(tester);
    expect(find.byType(AppBackground), findsNothing);
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, Colors.black);
    await tester.pageBack();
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
    expect(photos.staging.listSync(), hasLength(1));
    await tester.pageBack();
    await settle(tester);
    expect(find.text('خروج از ویرایش'), findsOneWidget);
    await tester.tap(find.text('خروج'));
    await settle(tester);
    expect((await memories.get(id))?.photos, [original]);
    expect(photos.file(original).existsSync(), isTrue);
    expect(photos.staging.listSync(), isEmpty);
  });
}

Future<void> settle(WidgetTester tester) async {
  await tester.pumpAndSettle(
    const Duration(milliseconds: 50),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 2),
  );
}
