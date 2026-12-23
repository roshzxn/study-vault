import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Global test configuration executed before each test suite.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Initialize SQLite FFI database factory for desktop/headless test runners
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  // Mock OS keystore storage for headless test runs
  FlutterSecureStorage.setMockInitialValues({});

  // Silence unmocked connectivity_plus platform channel exceptions during widget teardown
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/connectivity'),
    (call) async => ['none'],
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
    (call) async => null,
  );

  await testMain();
}
