import 'dart:ui_web' as ui_web;

/// رابط الملف كما يحمّله Flutter نفسه (يشمل v/<الإصدار>/).
String sfxUrl(String asset) => Uri.base.resolve(ui_web.assetManager.getAssetUrl(asset)).toString();
