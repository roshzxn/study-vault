import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Global test configuration executed before each test suite.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Initialize SQLite FFI database factory for desktop/headless test runners
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  await testMain();
}
