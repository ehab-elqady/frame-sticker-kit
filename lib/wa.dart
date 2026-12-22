import 'dart:io';

import 'package:flutter/services.dart';

/// الجسر لواتساب: ContentProvider بتاعنا + إنستنت الإضافة.
class WhatsApp {
  static const _ch = MethodChannel('laqta/whatsapp');
  static const authoritySuffix = '.stickercontentprovider';

  static Future<void> setRoot(String path) async {
    await _ch.invokeMethod('setRoot', {'path': path});
  }

  /// 0 = مش متثبت، 1 = واتساب، 2 = واتساب بزنس
  static Future<int> installed() async {
    try {
      return await _ch.invokeMethod<int>('installed') ?? 0;
    } on PlatformException {
      return 0;
    }
  }

  /// فتح واتساب وطلب إضافة الحزمة. النتيجة true معناها إن واتساب رد إنه اتضاف.
  static Future<bool> addPack({required String id, required String name}) async {
    try {
      final ok = await _ch.invokeMethod<bool>('addPack', {'id': id, 'name': name});
      return ok ?? false;
    } on PlatformException catch (e) {
      if (e.code == 'no_whatsapp') return false;
      rethrow;
    }
  }

  static Future<bool> isWhitelisted(String id) async {
    try {
      return await _ch.invokeMethod<bool>('isWhitelisted', {'id': id}) ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> isAndroid() async => Platform.isAndroid;
}
