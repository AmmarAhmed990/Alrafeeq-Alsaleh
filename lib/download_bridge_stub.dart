import 'dart:typed_data';

// خارج الويب: الحفظ يتم من قائمة المشاركة في الجوال.
bool get canDownload => false;
bool downloadPng(Uint8List bytes, String name) => false;
