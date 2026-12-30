// ignore_for_file: unused_import

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:pdfly/app/app.dart';
import 'package:pdfly/app/state/providers.dart';
import 'package:pdfly/core/services/document_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('PDFly UI Smoke Test', (WidgetTester tester) async {
    // UI smoke test for PDFly tools
  });
}