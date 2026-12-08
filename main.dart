// A2R-SAT — تطبيق الريسيفر لوحده
// ملف واحد (الـ workflow بينقله لـ lib/main.dart). المكتبة أوفلاين جوه الموبايل،
// والاتصال بالريسيفر على شبكة البيت بس — مفيش سيرفر، مفيش حساب، مفيش نت.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:io' as dio;
import 'dart:math';

import 'package:archive/archive_io.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:media_kit/media_kit.dart' as mk;
import 'package:media_kit_video/media_kit_video.dart' as mkv;
import 'package:url_launcher/url_launcher.dart';
import 'package:xml/xml.dart';
import 'package:video_player/video_player.dart';
import 'package:share_plus/share_plus.dart';

const String appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0');

// ================= الألوان (نفس A2R Home) =================

/// لوحة ألوان: الأكسنت + النسخة الفاتحة (للخطوط والإطارات)
class A2RPal {
  final String id, name;
  final int accent, light;
  const A2RPal(this.id, this.name, this.accent, this.light);
  Color get a => Color(accent);
  Color get l => Color(light);
}

/// كل اللوحات المتاحة في الإعدادات — الافتراضي أحمر
const List<A2RPal> kPals = <A2RPal>[
  A2RPal('red', 'أحمر', 0xFFFF5C6C, 0xFFFFAFB4),
  A2RPal('blue', 'أزرق', 0xFF4C8DFF, 0xFFA9C8FF),
  A2RPal('teal', 'فيروزي', 0xFF2ED3C6, 0xFF9BEDE5),
  A2RPal('green', 'زمردي', 0xFF3ECF7B, 0xFFA3E9C1),
  A2RPal('violet', 'بنفسجي', 0xFFA47BFF, 0xFFD2C1FF),
  A2RPal('gold', 'ذهبي', 0xFFE6B24A, 0xFFF2D28C),
];

/// اللوحة الحالية — متغيّرة (مش const) عشان الإعدادات تقدر تبدّلها والتطبيق كله يتلوّن
String kPalId = 'red';
Color kGold = const Color(0xFFFF5C6C);
Color kGoldLight = const Color(0xFFFFAFB4);

/// بيتغيّر لما اللوحة تتغيّر → الجذر يعيد بناء التطبيق كله
final ValueNotifier<int> kThemeRev = ValueNotifier<int>(0);

A2RPal get kPal => kPals.firstWhere((p) => p.id == kPalId, orElse: () => kPals.first);

void applyPal(String id) {
  final p = kPals.firstWhere((x) => x.id == id, orElse: () => kPals.first);
  kPalId = p.id;
  kGold = p.a;
  kGoldLight = p.l;
}

/// بيتنادى مرة عند التشغيل قبل runApp
void loadPal() {
  try {
    final id = Store.p.getString('palette');
    if (id != null && id.isNotEmpty) applyPal(id);
  } catch (_) {}
}

/// من الإعدادات: يتلوّن فوراً ويتحفظ
void setPal(String id) {
  applyPal(id);
  try {
    Store.p.setString('palette', id);
  } catch (_) {}
  kThemeRev.value++;
}

/// أحمر القفل/التحذير — ثابت مهما كانت اللوحة، عشان القفل يفضل مقروء كتحذير
const Color kLock = Color(0xFFE53935);

ThemeData a2rTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: kGold,
    brightness: Brightness.dark,
    primary: kGold,
    onPrimary: const Color(0xFF1A1405),
    surface: kSurface,
  );
  final round = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: kBg,
    appBarTheme: const AppBarTheme(
      backgroundColor: kBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Colors.white),
    ),
    cardTheme: CardThemeData(
      color: kSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: kLine)),
    ),
    listTileTheme: ListTileThemeData(iconColor: kGold, contentPadding: EdgeInsets.symmetric(horizontal: 14)),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: round, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: round, foregroundColor: kGoldLight, side: BorderSide(color: kGold.withValues(alpha: 0.55), width: 1))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: round)),
    chipTheme: ChipThemeData(
      backgroundColor: kSurface2,
      selectedColor: kGold.withValues(alpha: 0.22),
      side: const BorderSide(color: kLine),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: kSurface2,
      hintStyle: const TextStyle(color: Color(0xFF7D8595), fontSize: 12.5),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kLine)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: kGold)),
    ),
    dialogTheme: DialogThemeData(backgroundColor: kSurface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: kSurface2,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dividerTheme: const DividerThemeData(color: kLine, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: kGold),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? const Color(0xFF1A1405) : const Color(0xFF7D8595)),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? kGold.withValues(alpha: 0.85) : kSurface2),
    ),
  );
}

const Color kBg = Color(0xFF0E1015);

const Color kSurface = Color(0xFF181B22);

const Color kSurface2 = Color(0xFF20242D);

const Color kLine = Color(0x1FFFFFFF);

const Color kMuted = Color(0xFFBFC5D0);

const Color kOk = Color(0xFF4CD08A);

const Color kBad = Color(0xFFFF6B6B);

const Color kInfo = Color(0xFF7FB3FF);

void buzz() {
  if (Settings.i.haptics) HapticFeedback.lightImpact();
}

void snack(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// 351106580 -> "351 ميجا"

String sizeAr(int bytes) {
  if (bytes <= 0) return '0';
  if (bytes < 1024) return '$bytes بايت';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} كيلو';
  final mb = bytes / (1024 * 1024);
  if (mb < 10) return '${mb.toStringAsFixed(1)} ميجا';
  return '${mb.round()} ميجا';
}

String dateAr(String iso) {
  if (iso.isEmpty) return '';
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  const months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

/// القسم المفتوح حالياً (أي صفحة تقدر تنقل)

final ValueNotifier<String> kSection = ValueNotifier<String>('home');

// ================= الإعدادات =================

class Settings extends ChangeNotifier {
  static final Settings i = Settings._();
  Settings._();

  SharedPreferences? _p;
  bool haptics = true;
  bool showFileName = true;

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    haptics = _p!.getBool('haptics') ?? true;
    showFileName = _p!.getBool('show_file_name') ?? true;
  }

  void setHaptics(bool v) {
    haptics = v;
    _p?.setBool('haptics', v);
    notifyListeners();
  }

  void setShowFileName(bool v) {
    showFileName = v;
    _p?.setBool('show_file_name', v);
    notifyListeners();
  }
}

// ================= المكتبة =================

class LibError implements Exception {
  final String msg;
  const LibError(this.msg);
  @override
  String toString() => msg;
}

/// ملف واحد جوه المكتبة (سطر من الفهرس)

class LibFile {
  final String id;
  final String file;
  final String kind;
  final String displayName;
  final String labelAr;
  final String chipsetGroup;
  final List<String> models;
  final List<String> chips;
  final int sizeBytes;
  final String sats;
  final String language;
  final String religion;
  final String checkStatus;
  final String date;
  final String sha256;

  LibFile({
    required this.id,
    required this.file,
    required this.kind,
    required this.displayName,
    required this.labelAr,
    required this.chipsetGroup,
    required this.models,
    required this.chips,
    required this.sizeBytes,
    required this.sats,
    required this.language,
    required this.religion,
    required this.checkStatus,
    required this.date,
    required this.sha256,
  });

  bool get isChannels => kind == 'channels';

  static String _s(Object? v) => v == null ? '' : '$v';

  factory LibFile.fromJson(Map<String, dynamic> j) {
    List<String> list(Object? v) => v is List ? v.map((e) => '$e').toList() : const <String>[];
    return LibFile(
      id: _s(j['id']),
      file: _s(j['file']),
      kind: _s(j['kind']),
      displayName: _s(j['display_name']),
      labelAr: _s(j['label_ar']),
      chipsetGroup: _s(j['chipset_group']),
      models: list(j['models']),
      chips: list(j['chips']),
      sizeBytes: (j['size_bytes'] is num) ? (j['size_bytes'] as num).toInt() : 0,
      sats: _s(j['sats']),
      language: _s(j['language']),
      religion: _s(j['religion']),
      checkStatus: _s(j['check_status']),
      date: _s(j['date']),
      sha256: _s(j['sha256']),
    );
  }

  /// كل اللي البحث بيدور فيه: الموديل، المعالج، اسم الملف
  String get searchBlob => [
        displayName,
        file,
        labelAr,
        chipsetGroup,
        models.join(' '),
        chips.join(' '),
      ].join(' ').toLowerCase();

  String get satsAr => switch (sats) {
        'nilesat' => 'نايل سات',
        'motor' => 'موتور',
        'other' => 'قمر تاني',
        _ => '',
      };

  String get langAr => switch (language) {
        'ar' => 'عربي',
        'en' => 'إنجليزي',
        _ => '',
      };

  String get religionAr => switch (religion) {
        'islamic' => 'إسلامي',
        'christian' => 'مسيحي',
        _ => '',
      };
}

class Library extends ChangeNotifier {
  static final Library i = Library._();
  Library._();

  List<LibFile> files = <LibFile>[];
  List<Map<String, dynamic>> _raw = <Map<String, dynamic>>[];
  Map<String, String> imports = <String, String>{};
  String generated = '';
  String sourceApp = '';
  bool loading = true;
  bool busy = false;

  /// للاختبار: مجلد بدل مجلد التطبيق
  Directory? baseOverride;
  String stage = '';
  double? frac;

  int get channelCount => files.where((f) => f.isChannels).length;
  int get firmwareCount => files.where((f) => !f.isChannels).length;
  int get totalBytes => files.fold<int>(0, (a, f) => a + f.sizeBytes);
  bool get isEmpty => files.isEmpty;

  String get importedAt {
    if (imports.isEmpty) return '';
    final v = imports.values.toList()..sort();
    return v.last;
  }

  Future<Directory> _base() async => baseOverride ?? await getApplicationSupportDirectory();

  Future<Directory> _libDir() async {
    final s = await _base();
    return Directory('${s.path}/library');
  }

  Future<void> load() async {
    try {
      final d = await _libDir();
      final idx = File('${d.path}/index.json');
      if (await idx.exists()) {
        final j = jsonDecode(await idx.readAsString()) as Map<String, dynamic>;
        _apply(j, d);
      }
    } catch (_) {
      files = <LibFile>[];
      _raw = <Map<String, dynamic>>[];
    }
    loading = false;
    notifyListeners();
  }

  void _apply(Map<String, dynamic> j, Directory d) {
    generated = '${j['generated'] ?? ''}';
    final src = j['source'];
    sourceApp = (src is Map) ? '${src['app'] ?? ''}' : '';
    final im = j['imports'];
    final m = <String, String>{};
    if (im is Map) {
      for (final e in im.entries) {
        m['${e.key}'] = '${e.value}';
      }
    }
    imports = m;
    _raw = j['files'] is List
        ? (j['files'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    files = [
      for (final r in _raw)
        if (File('${d.path}/files/${r['file']}').existsSync()) LibFile.fromJson(r),
    ];
  }

  String? _validate(Map<String, dynamic> j) {
    final s = j['schema'];
    if (s is! int || s != 1) return 'فهرس المكتبة بنسخة مش معروفة (schema: $s). التطبيق بيقرا نسخة 1.';
    final list = j['files'];
    if (list is! List || list.isEmpty) return 'فهرس المكتبة فاضي، مفيش ملفات جواه.';
    for (final e in list) {
      if (e is! Map) return 'فهرس المكتبة فيه سطر مش مفهوم.';
      final kind = '${e['kind'] ?? ''}';
      if (kind != 'channels' && kind != 'firmware') return 'فهرس المكتبة فيه نوع ملف مش معروف ($kind).';
      if ('${e['file'] ?? ''}'.isEmpty) return 'فهرس المكتبة فيه سطر من غير اسم ملف.';
    }
    return null;
  }

  Future<void> importZip(PlatformFile picked, void Function(String, double?) onProgress) async {
    busy = true;
    stage = 'بنبدأ';
    frac = null;
    notifyListeners();
    final support = await _base();
    final tmpZip = File('${support.path}/a2r-import.zip');
    final newDir = Directory('${support.path}/library.new');
    try {
      if (await tmpZip.exists()) await tmpZip.delete();
      final total = await picked.length() ?? 0;
      final sink = tmpZip.openWrite();
      var got = 0;
      await for (final chunk in picked.readAsByteStream()) {
        sink.add(chunk);
        got += chunk.length;
        final f = total > 0 ? got / total : 0.0;
        onProgress('بننسخ الملف على الموبايل', 0.03 + 0.12 * f);
      }
      await sink.flush();
      await sink.close();

      onProgress('بنفتح الملف ونقرا الفهرس', null);
      final input = InputFileStream(tmpZip.path);
      Archive ar;
      try {
        ar = ZipDecoder().decodeStream(input);
      } catch (_) {
        input.closeSync();
        throw const LibError('الملف ده مش ZIP سليم.');
      }

      final byBase = <String, ArchiveFile>{};
      for (final e in ar.files) {
        if (e.name.endsWith('/')) continue;
        byBase[e.name.split('/').last] = e;
      }
      final idxEntry = byBase['library-index.json'];
      if (idxEntry == null) {
        input.closeSync();
        throw const LibError('مفيش library-index.json جوه الملف، يعني ده مش ملف مكتبة A2R-SAT.');
      }
      Map<String, dynamic> idx;
      try {
        idx = jsonDecode(utf8.decode(idxEntry.readBytes() ?? Uint8List(0))) as Map<String, dynamic>;
      } catch (_) {
        input.closeSync();
        throw const LibError('فهرس المكتبة جواه تلف، مش JSON سليم.');
      }
      final err = _validate(idx);
      if (err != null) {
        input.closeSync();
        throw LibError(err);
      }

      final newRaw = <Map<String, dynamic>>[];
      final newFiles = <LibFile>[];
      final targets = <LibFile, ArchiveFile>{};
      var skipped = 0;
      for (final e in (idx['files'] as List)) {
        final r = Map<String, dynamic>.from(e as Map);
        final f = LibFile.fromJson(r);
        final zipEntry = byBase[f.file];
        if (zipEntry == null) {
          skipped++;
          continue;
        }
        newRaw.add(r);
        newFiles.add(f);
        targets[f] = zipEntry;
      }
      if (targets.isEmpty) {
        input.closeSync();
        throw const LibError('الفهرس بيشاور على ملفات مش موجودة جوه الـ zip.');
      }

      final newKinds = newFiles.map((f) => f.kind).toSet();
      final oldDir = await _libDir();
      final keptRaw = <Map<String, dynamic>>[];
      final keptFiles = <String>[];
      for (final r in _raw) {
        final kind = '${r['kind'] ?? ''}';
        if (newKinds.contains(kind)) continue;
        final name = '${r['file'] ?? ''}';
        final src = File('${oldDir.path}/files/$name');
        if (await src.exists()) {
          keptRaw.add(r);
          keptFiles.add(name);
        }
      }

      onProgress('بنفك الضغط', 0.16);
      if (await newDir.exists()) await newDir.delete(recursive: true);
      final filesDir = Directory('${newDir.path}/files');
      await filesDir.create(recursive: true);

      var done = 0;
      for (final n in keptFiles) {
        await File('${oldDir.path}/files/$n').copy('${filesDir.path}/$n');
        done++;
      }
      final totalSteps = keptFiles.length + targets.length;
      for (final entry in targets.entries) {
        final bytes = entry.value.readBytes() ?? Uint8List(0);
        await File('${filesDir.path}/${entry.key.file}').writeAsBytes(bytes);
        done++;
        onProgress('بنفك الضغط', 0.16 + 0.78 * (done / totalSteps));
      }
      input.closeSync();

      final mergedRaw = <Map<String, dynamic>>[...keptRaw, ...newRaw];
      final chCount = mergedRaw.where((r) => '${r['kind']}' == 'channels').length;
      final fwCount = mergedRaw.where((r) => '${r['kind']}' == 'firmware').length;
      var chBytes = 0;
      var fwBytes = 0;
      for (final r in mergedRaw) {
        final b = (r['size_bytes'] is num) ? (r['size_bytes'] as num).toInt() : 0;
        if ('${r['kind']}' == 'channels') {
          chBytes += b;
        } else {
          fwBytes += b;
        }
      }
      final now = DateTime.now().toIso8601String();
      final im = <String, String>{...imports};
      for (final k in newKinds) {
        im[k] = now;
      }
      final out = <String, dynamic>{
        'schema': 1,
        'generated': '${idx['generated'] ?? ''}',
        'source': idx['source'] ?? <String, dynamic>{},
        'imports': im,
        'skipped': skipped,
        'counts': <String, dynamic>{
          'channels': chCount,
          'firmware': fwCount,
          'total': mergedRaw.length,
          'channels_bytes': chBytes,
          'firmware_bytes': fwBytes,
          'total_bytes': chBytes + fwBytes,
        },
        'files': mergedRaw,
      };
      await File('${newDir.path}/index.json').writeAsString(jsonEncode(out));

      onProgress('بنرتّب المكتبة', 0.97);
      if (await oldDir.exists()) await oldDir.delete(recursive: true);
      await newDir.rename(oldDir.path);

      final saved = jsonDecode(await File('${oldDir.path}/index.json').readAsString()) as Map<String, dynamic>;
      _apply(saved, oldDir);
      stage = 'خلص';
      frac = 1;
      busy = false;
      notifyListeners();
    } finally {
      if (await tmpZip.exists()) await tmpZip.delete();
      if (await newDir.exists()) await newDir.delete(recursive: true);
      busy = false;
    }
  }

  Future<void> clear() async {
    final d = await _libDir();
    if (await d.exists()) await d.delete(recursive: true);
    files = <LibFile>[];
    _raw = <Map<String, dynamic>>[];
    imports = <String, String>{};
    generated = '';
    sourceApp = '';
    notifyListeners();
  }

  /// بايتات ملف جوه المكتبة — المحرر بيقرا منها بس، مش بيكتب فيها.
  Future<Uint8List> readFile(LibFile f) async {
    final d = await _libDir();
    final src = File('${d.path}/files/${f.file}');
    if (!await src.exists()) throw const LibError('الملف مش موجود جوه المكتبة.');
    return src.readAsBytes();
  }

  Future<void> saveOut(LibFile f) async {
    final d = await _libDir();
    final src = File('${d.path}/files/${f.file}');
    if (!await src.exists()) throw const LibError('الملف مش موجود جوه المكتبة.');
    final bytes = await src.readAsBytes();
    await FilePicker.saveFile(
      fileName: f.file,
      bytes: bytes,
      mimeType: 'application/octet-stream',
      dialogTitle: 'حفظ ${f.file}',
    );
  }
}

// ================= التطبيق =================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.init();
  await Settings.i.load();
  await Library.i.load();
  loadPal();
  runApp(A2RSat());
}

class A2RSat extends StatelessWidget {
  A2RSat({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: kThemeRev,
      builder: (context, _, __) => MaterialApp(
      title: 'A2R-SAT',
      debugShowCheckedModeBanner: false,
      locale: Locale('ar', 'EG'),
      supportedLocales: [Locale('ar', 'EG')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      theme: a2rTheme(),
      home: const Shell(),
      ),
    );
  }
}

// ================= أدوات الواجهة =================

class A2RBar extends StatelessWidget {
  final String title;
  final String sub;
  final VoidCallback? onAction;
  final IconData actionIcon;
  const A2RBar({super.key, required this.title, required this.sub, this.onAction, this.actionIcon = Icons.settings_rounded});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 9),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              gradient: LinearGradient(colors: [kGold, Color.lerp(kGold, Colors.black, 0.42)!], begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            alignment: Alignment.center,
            child: const Text('A2R', style: TextStyle(color: Color(0xFF1A1405), fontWeight: FontWeight.w800, fontSize: 11)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: Colors.white, height: 1.15)),
                const SizedBox(height: 1),
                Text(sub, style: const TextStyle(fontSize: 10, color: kMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          if (onAction != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                onTap: onAction,
                borderRadius: BorderRadius.circular(11),
                child: Container(
                  width: 33,
                  height: 33,
                  decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(11), border: Border.all(color: kLine)),
                  child: Icon(actionIcon, size: 17, color: kGold),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class Card2 extends StatelessWidget {
  final Widget child;
  final EdgeInsets pad;
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const Card2({super.key, required this.child, this.pad = const EdgeInsets.symmetric(horizontal: 12, vertical: 11), this.color, this.onTap, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final body = Container(
      padding: pad,
      decoration: BoxDecoration(
        color: color ?? kSurface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: kLine),
      ),
      child: child,
    );
    if (onTap == null && onLongPress == null) return body;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(borderRadius: BorderRadius.circular(17), onTap: onTap, onLongPress: onLongPress, child: body),
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final bool on;
  final VoidCallback? onTap;
  final Color? tint;
  const Pill(this.text, {super.key, this.on = false, this.onTap, this.tint});

  @override
  Widget build(BuildContext context) {
    final c = tint ?? kGold;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: on ? c.withValues(alpha: 0.14) : kSurface2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: on ? c.withValues(alpha: 0.45) : Colors.white.withValues(alpha: 0.08)),
        ),
        child: Text(text, style: TextStyle(fontSize: 10.5, color: on ? Color.lerp(c, Colors.white, 0.35) : kMuted, fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
      ),
    );
  }
}

class Hdr extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const Hdr(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 0),
      child: Row(
        children: [
          Text(text, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF8B93A1))),
          const Spacer(),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// كارت بيشرح إن الحاجة دي في مرحلة جاية (من غير أي بيانات وهمية)

// ================= التخزين والسجل (اللي كود الريسيفر بيستخدمه) =================
class Store {
  static late SharedPreferences p;
  static Future<void> init() async {
    if (!_ready) {
      p = await SharedPreferences.getInstance();
      _ready = true;
    }
  }

  static bool _ready = false;

  /// معرّف الموبايل اللي بيتبعت للريسيفر وقت الدخول — ثابت لكل موبايل
  static String get clientUuid {
    var v = p.getString('client_uuid');
    if (v == null || v.length < 8) {
      final r = Random.secure();
      String h(int n) => List.generate(n, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      v = '${h(4)}-${h(2)}-${h(2)}-${h(2)}-${h(6)}';
      p.setString('client_uuid', v);
    }
    return v;
  }

  /// آخر IP لريسيفر اتصلت بيه (بيستخدمه محرك النسخ من ملف القنوات)
  static String get receiverIp => p.getString('receiver_ip') ?? '';
  static set receiverIp(String v) => p.setString('receiver_ip', v);
}

class AppLog {
  static const int max = 400;
  static final List<String> lines = [];

  static void add(String tag, String msg) {
    final t = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    lines.insert(0, '${two(t.hour)}:${two(t.minute)}:${two(t.second)} [$tag] $msg');
    if (lines.length > max) lines.removeLast();
  }

  /// بيكتب السجل على ملف في مجلد التطبيق (أفضل جهد، ومش بيوقف أي حاجة لو فشل)
  static Future<void> flush({bool sync = false}) async {
    try {
      final d = await getApplicationDocumentsDirectory();
      await File('${d.path}/a2r-sat.log').writeAsString(lines.join('\n'));
    } catch (_) {}
  }
}

// ================= الريسيفر =================
class RxSaved {
  final String ip, name, model, serial;
  const RxSaved({required this.ip, this.name = '', this.model = '', this.serial = ''});
  Map<String, dynamic> toJson() => {'ip': ip, 'name': name, 'model': model, 'serial': serial};
  static RxSaved fromJson(Map m) => RxSaved(
        ip: '${m['ip'] ?? ''}',
        name: '${m['name'] ?? ''}',
        model: '${m['model'] ?? ''}',
        serial: '${m['serial'] ?? ''}',
      );
  String get label => name.isNotEmpty ? name : (model.isNotEmpty ? model : ip);
}

/// الاتصال بالريسيفر وحالة القايمة — كله من كود A2R Home (GmClient) من غير أي تغيير في البروتوكول
class Rx extends ChangeNotifier {
  static final Rx i = Rx._();
  Rx._();

  GmClient? _c;
  String ip = '';
  bool connecting = false;
  bool loadingList = false;
  String? error;
  List<StbChannel> chans = const [];
  List<StbSat> sats = const [];
  List<StbTp> tps = const [];
  Map<String, dynamic> st = const {};
  String playing = '';
  int listAt = 0;
  int writes = 0;
  List<RxSaved> saved = const [];

  GmClient? get client => _c;

  /// true لما الحالة تكون متعبّية من الاختبارات بدل اتصال حقيقي
  bool seeded = false;
  StbInfo? _fakeInfo;

  bool get ok => _c?.connected == true || seeded;
  StbInfo? get info => _c?.info ?? _fakeInfo;

  /// للاختبارات ولصور الشاشات بس — مفيش اتصال حقيقي ورا ده
  void debugSeed({
    List<StbChannel>? chans,
    List<StbSat>? sats,
    List<StbTp>? tps,
    String playing = '',
    Map<String, dynamic>? st,
    StbInfo? info,
  }) {
    seeded = true;
    if (chans != null) this.chans = chans;
    if (sats != null) this.sats = sats;
    if (tps != null) this.tps = tps;
    if (st != null) this.st = st;
    if (info != null) _fakeInfo = info;
    this.playing = playing;
    listAt = DateTime.now().millisecondsSinceEpoch;
    notifyListeners();
  }
  String get listNote => _c?.listNote ?? '';

  List<StbChannel> get tvList => [for (final c in chans) if (!c.radio) c];
  List<StbChannel> get radioList => [for (final c in chans) if (c.radio) c];

  int numOf(StbChannel ch) {
    final same = ch.radio ? radioList : tvList;
    final k = same.indexWhere((x) => x.id == ch.id);
    return k < 0 ? 0 : k + 1;
  }

  StbChannel? get current {
    if (playing.isEmpty) return null;
    for (final c in chans) {
      if (c.id == playing) return c;
    }
    return null;
  }

  int satChannels(int sat) {
    var n = 0;
    for (final c in chans) {
      if (gmSatOf(c.id) == sat) n++;
    }
    return n;
  }

  // ---- الحفظ ----
  Future<void> loadSaved() async {
    try {
      final raw = Store.p.getString('rx_saved');
      final d = raw == null ? const [] : jsonDecode(raw);
      saved = [for (final e in (d as List)) if (e is Map) RxSaved.fromJson(e)];
    } catch (_) {
      saved = const [];
    }
    notifyListeners();
  }

  Future<void> _remember(String host, StbInfo? inf) async {
    final list = [for (final s in saved) if (s.ip != host) s];
    list.insert(0, RxSaved(ip: host, model: inf?.model ?? '', serial: inf?.serial ?? ''));
    saved = list.take(12).toList();
    await Store.p.setString('rx_saved', jsonEncode([for (final s in saved) s.toJson()]));
  }

  Future<void> forget(String host) async {
    saved = [for (final s in saved) if (s.ip != host) s];
    await Store.p.setString('rx_saved', jsonEncode([for (final s in saved) s.toJson()]));
    notifyListeners();
  }

  // ---- نبضة الاتصال (تخلي الجلسة مفتوحة طول ما التطبيق مفتوح) ----
  Timer? _ka;
  int _kaFails = 0;
  bool reconnecting = false;

  bool get keepaliveOn => _ka != null;

  void startKeepalive() {
    _ka?.cancel();
    _kaFails = 0;
    _ka = Timer.periodic(const Duration(seconds: 20), (_) => _kaTick());
  }

  void stopKeepalive() {
    _ka?.cancel();
    _ka = null;
    _kaFails = 0;
  }

  Future<void> _kaTick() async {
    final cl = _c;
    if (cl == null) return;
    if (connecting || loadingList || reconnecting) return; // مش بنزاحم طلب شغال
    try {
      await cl.playingId(); // طلب خفيف موجود في البروتوكول أصلاً
      if (_kaFails > 0) AppLog.add('APP', 'الاتصال رجع طبيعي');
      _kaFails = 0;
    } catch (e) {
      _kaFails++;
      AppLog.add('APP', 'نبضة الاتصال فشلت ($_kaFails): ${errText(e)}');
      if (_kaFails >= 2) await reconnectNow();
    }
  }

  /// بيعيد الاتصال لوحده بعد ما الاتصال يقع. لو الريسيفر مشغول بموبايل تاني
  /// بنقف فوراً — مش بنلف حول قاعدة إن الريسيفر بيقبل موبايل واحد بس.
  Future<void> reconnectNow() async {
    final h = ip;
    if (h.isEmpty || reconnecting || connecting) return;
    reconnecting = true;
    notifyListeners();
    final wasKa = keepaliveOn;
    stopKeepalive();
    try {
      final old = _c;
      _c = null;
      if (old != null) {
        try {
          await old.disconnect();
        } catch (_) {}
      }
      for (var i = 0; i < 3; i++) {
        await Future.delayed(Duration(seconds: 2 + i * 3));
        final e = await connect(h);
        if (e == null) {
          AppLog.add('APP', 'الاتصال بالريسيفر رجع لوحده');
          break;
        }
        if (e.contains('مشغول') || e.contains('اتصال قديم')) {
          AppLog.add('APP', 'الريسيفر مشغول بموبايل تاني — بطلت المحاولة');
          break;
        }
      }
    } finally {
      reconnecting = false;
      if (wasKa && _c != null) startKeepalive();
      notifyListeners();
    }
  }

  // ---- الاتصال ----
  Future<String?> connect(String host) async {
    final h = host.trim();
    if (h.isEmpty) return 'اكتب IP الريسيفر';
    if (connecting) return 'في محاولة اتصال شغالة';
    connecting = true;
    error = null;
    ip = h;
    notifyListeners();
    try {
      final old = _c;
      _c = null;
      if (old != null) {
        try {
          await old.disconnect();
        } catch (_) {}
      }
      final cl = GmClient(h);
      final inf = await cl.connect();
      _c = cl;
      chans = const [];
      sats = const [];
      tps = const [];
      playing = '';
      AppLog.add('APP', 'اتصال بـ $h — ${inf.model} / ${inf.serial}');
      await _remember(h, inf);
      connecting = false;
      notifyListeners();
      await refresh();
      startKeepalive();
      return null;
    } catch (e) {
      error = errText(e);
      AppLog.add('APP', 'فشل الاتصال بـ $h: $error');
      _c = null;
      connecting = false;
      notifyListeners();
      return error;
    }
  }

  Future<void> disconnect() async {
    stopKeepalive();
    final old = _c;
    _c = null;
    chans = const [];
    sats = const [];
    tps = const [];
    playing = '';
    st = const {};
    listAt = 0;
    notifyListeners();
    if (old != null) {
      try {
        await old.disconnect();
      } catch (_) {}
    }
  }

  /// يدوّر على الريسيفرات في الشبكة (بث UDP على 25860)
  Future<Map<String, StbInfo>> discover({int seconds = 6}) async {
    try {
      return await discoverReceivers(wait: Duration(seconds: seconds));
    } catch (e) {
      AppLog.add('APP', 'البحث في الشبكة فشل: ${errText(e)}');
      return const {};
    }
  }

  // ---- قراية ----
  Future<void> refresh({bool silent = false}) async {
    final cl = _c;
    if (cl == null || loadingList) return;
    if (!silent) {
      loadingList = true;
      error = null;
      notifyListeners();
    }
    try {
      chans = await cl.channels();
      try {
        st = await cl.state();
      } catch (_) {}
      try {
        playing = await cl.playingId() ?? '';
      } catch (_) {}
      listAt = DateTime.now().millisecondsSinceEpoch;
    } catch (e) {
      error = 'مقدرتش أقرا القايمة: ${errText(e)}';
      AppLog.add('APP', error!);
    }
    loadingList = false;
    notifyListeners();
  }

  Future<void> loadSats() async {
    final cl = _c;
    if (cl == null) return;
    try {
      sats = await cl.satellites();
    } catch (e) {
      AppLog.add('APP', 'الأقمار: ${errText(e)}');
    }
    try {
      tps = await cl.transponders();
    } catch (e) {
      AppLog.add('APP', 'الترددات: ${errText(e)}');
    }
    notifyListeners();
  }

  // ---- كتابة (كل واحدة لازم تكون بعد شاشة تأكيد) ----
  Future<void> key(int code) async {
    final cl = _c;
    if (cl == null) return;
    await cl.key(code);
  }

  Future<void> zap(StbChannel ch) async {
    final cl = _c;
    if (cl == null) return;
    await cl.zap(ch);
    playing = ch.id;
    notifyListeners();
  }

  Future<void> rename(StbChannel ch, String name) async {
    await _c!.renameChannel(ch, name);
    writes++;
    final i = chans.indexWhere((x) => x.id == ch.id);
    if (i >= 0) {
      final old = chans[i];
      chans = [...chans]..[i] = StbChannel(old.id, name, old.radio, old.index, {...old.raw, 'Name': name});
      notifyListeners();
    }
  }

  Future<void> remove(List<StbChannel> list) async {
    if (list.isEmpty) return;
    await _c!.deleteChannels(list);
    writes++;
    final ids = {for (final c in list) c.id};
    chans = [for (final c in chans) if (!ids.contains(c.id)) c];
    notifyListeners();
  }

  Future<void> setLock(List<StbChannel> list) async {
    if (list.isEmpty) return;
    await _c!.lockChannels(list);
    writes++;
  }

  Future<void> move(StbChannel ch, StbChannel target) async {
    await _c!.moveChannel(ch, target);
    writes++;
  }

  Future<void> sort(int index, bool radio) async {
    await _c!.sortBy(index, radio);
    writes++;
  }

  Future<(List<String>, int)> sortTypes() async => _c!.sortTypes();

  Future<bool> passwordOk(String pwd) async {
    try {
      return await _c!.passwordOk(pwd);
    } catch (_) {
      return false;
    }
  }

  Future<void> setSleep(int minutes) async {
    await _c!.setSleep(minutes);
    writes++;
  }

  Future<String?> streamUrl(StbChannel ch) => _c!.streamUrl(ch);
  Future<void> stopStream() async => _c!.stopStream();

  Future<void> finderStart() async => _c!.finderStart();
  Future<void> finderLock(FinderCfg cfg) async => _c!.finderLock(cfg);
  Future<SignalReading> finderSq() async => _c!.finderSq();
  Future<void> finderEnd() async => _c!.finderEnd();

  Future<Map<String, dynamic>> controlState() async => _c!.controlState();
  Future<void> saveLocks(Map<String, dynamic> s) async {
    await _c!.saveLocks(s);
    writes++;
  }

  Future<void> screenLock(bool on, {String pwd = ''}) async {
    await _c!.screenLock(on, pwd: pwd);
    writes++;
  }

  Future<void> changePassword(String o, String n) async {
    await _c!.changePassword(o, n);
    writes++;
  }

  Future<void> factoryReset(int req) async {
    await _c!.factoryReset(req);
    writes++;
  }

  Future<List<GmTimer>> timers() async => _c!.timers();
  Future<void> deleteTimer(GmTimer t) async {
    await _c!.deleteTimer(t);
    writes++;
  }

  Future<DateTime?> stbTime() async => _c!.stbTime();

  Future<GmCastInfo?> castInfo() async {
    try {
      return await _c!.castInfo();
    } catch (_) {
      return null;
    }
  }

  Future<void> castSend(int mediaType, int action, String url, {int seekMs = 0}) async {
    await _c!.castSend(mediaType, action, url, seekMs: seekMs);
  }
}

String errText(Object e) {
  var s = '$e';
  for (final p in ['Exception: ', 'Bad state: ', 'SocketException: ', 'StateError: ']) {
    if (s.startsWith(p)) s = s.substring(p.length);
  }
  if (s.contains('Connection refused')) s = 'الريسيفر رفض الاتصال — اتأكد إنه على نفس الشبكة وإن التحكم من الموبايل مفتوح';
  if (s.contains('timed out') || s.contains('TimeoutException')) s = 'الريسيفر مبيردش — اتأكد إنه شغال وعلى نفس الشبكة';
  return s.length > 160 ? '${s.substring(0, 160)}…' : s;
}

String fmtAgo(int ms) {
  if (ms <= 0) return 'لسه';
  final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
  if (d.inSeconds < 20) return 'دلوقتي';
  if (d.inMinutes < 1) return 'من ${d.inSeconds} ثانية';
  if (d.inMinutes < 60) return 'من ${d.inMinutes} دقيقة';
  return 'من ${d.inHours} ساعة';
}

/// شاشة التأكيد اللي بيعدي عليها أي كتابة على الريسيفر.
/// أول كتابة في الجلسة بتزيد عليها تحذير إن التغيير بيروح للريسيفر نفسه.
Future<bool> confirmWrite(
  BuildContext context, {
  required String title,
  required String summary,
  List<String> changes = const [],
  String ok = 'نفّذ على الريسيفر',
  bool danger = false,
  String? extra,
}) async {
  final first = Rx.i.writes == 0;
  final r = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: kSurface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 14),
            Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white)),
            const SizedBox(height: 6),
            Text(summary, style: const TextStyle(fontSize: 11.5, color: kMuted, height: 1.5)),
            if (first) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: kGold.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: kGold.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 15, color: kGold),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'أول تعديل في الجلسة دي — التغيير بيتكتب على الريسيفر نفسه (${Rx.i.info?.model ?? Rx.i.ip})، مش على الموبايل.',
                        style: TextStyle(fontSize: 10.5, color: kGoldLight, height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (extra != null) ...[
              const SizedBox(height: 8),
              Text(extra, style: const TextStyle(fontSize: 10.5, color: kBad, height: 1.45)),
            ],
            if (changes.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                constraints: const BoxConstraints(maxHeight: 190),
                decoration: BoxDecoration(color: kBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: kLine)),
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  children: [
                    for (final s in changes)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2.5),
                        child: Text(s, style: const TextStyle(fontSize: 10.5, color: Colors.white, height: 1.35)),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(c).pop(false),
                    child: const Text('إلغاء'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: danger ? kBad : kGold),
                    onPressed: () => Navigator.of(c).pop(true),
                    child: Text(ok, style: TextStyle(color: danger ? Colors.white : const Color(0xFF1A1405), fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return r == true;
}

/// خانة باسورد الريسيفر (بيتأكد منها قبل أي قفل)
Future<String?> askPassword(BuildContext context, String title) async {
  final ctl = TextEditingController();
  final r = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      content: TextField(
        controller: ctl,
        autofocus: true,
        obscureText: true,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        decoration: const InputDecoration(hintText: 'باسورد الريسيفر'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.of(c).pop(ctl.text.trim()), child: const Text('تأكيد')),
      ],
    ),
  );
  return r;
}

// ================= جسر أندرويد (نفس قناة A2R Home) =================
class Native {
  static const _ch = MethodChannel('a2r/native');
  static int _locks = 0;

  /// أندرويد بيرمي باكتات multicast/broadcast إلا لو في MulticastLock.
  /// لو القناة مش متوصلة في التطبيق، البحث في الشبكة بيشتغل عادي بس ممكن بعض الموبايلات
  /// تحتاج تكتب IP الريسيفر بنفسك.
  static Future<void> multicastLock(bool on) async {
    _locks += on ? 1 : -1;
    if (_locks < 0) _locks = 0;
    try {
      await _ch.invokeMethod('multicastLock', {'on': _locks > 0});
    } catch (_) {}
  }

  static Future<bool> openVideo(String url) async {
    try {
      return await _ch.invokeMethod('openVideo', {'url': url}) == true;
    } catch (_) {
      return false;
    }
  }
}

/// لو الريسيفر رجّع رابط بث بعنوان IP تاني، نصلحه لعنوان الريسيفر اللي متوصلين بيه
String fixStbStreamUrl(String url, String host) {
  if (url.startsWith('file://') || host.isEmpty || url.contains(host)) return url;
  return url.replaceFirst(RegExp(r'\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}'), host);
}

String xmlEsc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');

class SignalReading {
  final double? strength, quality, snr;
  final bool? locked;
  const SignalReading({this.strength, this.quality, this.snr, this.locked});
  bool get empty => strength == null && quality == null;
}

double? _pct(dynamic v) {
  final d = double.tryParse('$v'.replaceAll('%', '').trim());
  if (d == null || d.isNaN) return null;
  if (d > 100 && d <= 255) return d / 255 * 100;
  if (d > 255 && d <= 1000) return d / 10;
  return d.clamp(0, 100).toDouble();
}

const int kStbPort = 20000;
const int kStbDiscoveryPort = 25860;
const String kLoginMagic = '39WwijOog54a';

/// "Start" + طول البودي (7 أرقام) + "End" + البودي
List<int> gmFrame(List<int> body) =>
    [...ascii.encode('Start${body.length.toString().padLeft(7, '0')}End'), ...body];

/// عكس البلوك و XOR بـ 0x5B
List<int> gmDeobfuscate(List<int> b) => [for (final x in b.reversed) x ^ 0x5B];

class StbInfo {
  final String serial, model, ip;
  final int platform, swVersion, swSub, flags;
  /// البايت 85 من بلوك الدخول: bit0 = SatFinder، bit1 = DLNA، bit2 = OTT (GsMobileLoginInfo في G-MScreen)
  final int flags2;
  StbInfo(this.serial, this.model, this.ip, this.platform, this.swVersion, this.swSub, this.flags, [this.flags2 = -1]);
  /// null = مش معروف (ريسيفر اتلقط من البث بس)
  bool? get satFinder => flags2 < 0 ? null : (flags2 & 0x01) != 0;
  bool get spectrum => (flags & 0x80) != 0;
  bool get noFreeSlot => flags & 0x01 != 0;
  bool get useJson => flags & 0x40 != 0;
  bool get satMenu => flags & 0x04 != 0;
  int get sat2ip => (flags >> 3) & 0x03;
}

StbInfo? gmParseLoginBlock(List<int> raw) {
  if (raw.length != 108) return null;
  final p = gmDeobfuscate(raw);
  if (ascii.decode(p.sublist(0, 12), allowInvalid: true) != kLoginMagic) return null;
  int be(int a, int n) {
    var v = 0;
    for (var i = 0; i < n; i++) {
      v = (v << 8) | p[a + i];
    }
    return v;
  }

  int le(int a, int n) {
    var v = 0;
    for (var i = n - 1; i >= 0; i--) {
      v = (v << 8) | p[a + i];
    }
    return v;
  }

  final serial = '${be(12, 3).toString().padLeft(6, '0')}${be(15, 3).toString().padLeft(6, '0')}';
  var mEnd = 20;
  while (mEnd < 52 && p[mEnd] != 0) {
    mEnd++;
  }
  final model = ascii.decode(p.sublist(20, mEnd), allowInvalid: true).trim();
  final ip = '${p[71]}.${p[70]}.${p[69]}.${p[68]}';
  return StbInfo(serial, model, ip, p[72], be(73, 2), le(80, 4), p[84], p[85]);
}

/// تحويل الطلب لـ JSON (كل القيم نصوص) أو XML حسب الريسيفر
/// رقم يتبعت رقم (مش نص) في JSON — G-MScreen بيبعت طلبات الـSatFinder (402) كده
class GmNum {
  final int v;
  const GmNum(this.v);
  @override
  String toString() => '$v';
}

String gmEncode(int request, Map<String, dynamic> fields, {required bool json}) {
  if (json) {
    final m = <String, dynamic>{'request': '$request'};
    fields.forEach((k, v) {
      if (v is GmNum) {
        m[k] = v.v;
      } else if (v is List) {
        m[k] = [for (final e in v) (e as Map).map((a, b) => MapEntry('$a', '$b'))];
      } else {
        m[k] = '$v';
      }
    });
    return jsonEncode(m);
  }
  final b = StringBuffer();
  fields.forEach((k, v) {
    if (k == 'array' && v is List) {
      for (final e in v) {
        b.write('<parm>');
        (e as Map).forEach((a, c) => b.write('<$a>${xmlEsc('$c')}</$a>'));
        b.write('</parm>');
      }
    } else {
      b.write('<$k>${xmlEsc('$v')}</$k>');
    }
  });
  const decl = "<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>";
  return b.isEmpty ? '$decl<Command request="$request" />' : '$decl<Command request="$request">$b</Command>';
}

String gmLoginXml(String name, String uuid) =>
    "<?xml version='1.0' encoding='UTF-8' standalone='yes' ?><Command request=\"998\"><data>${xmlEsc(name)}</data><uuid>${xmlEsc(uuid)}</uuid></Command>";

class GmPacket {
  final int type, status;
  final List<int> body; // بعد فك zlib
  /// chapply: اتعمل من notify 2002 (مش رد حقيقي من الريسيفر)
  final bool viaNotify;
  GmPacket(this.type, this.status, this.body, {this.viaNotify = false});
}

int _u32(List<int> b, int o) => b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24);

/// بيقطّع الداتا اللي جاية لباكتات GCDH؛ بيرجع اللي اتقرا ويسيب الباقي في buf
List<GmPacket> gmTakePackets(List<int> buf) {
  final out = <GmPacket>[];
  while (true) {
    // دوّر على "GCDH"
    var i = -1;
    for (var k = 0; k + 4 <= buf.length; k++) {
      if (buf[k] == 0x47 && buf[k + 1] == 0x43 && buf[k + 2] == 0x44 && buf[k + 3] == 0x48) {
        i = k;
        break;
      }
    }
    if (i < 0) {
      if (buf.length > 3) buf.removeRange(0, buf.length - 3);
      return out;
    }
    if (i > 0) buf.removeRange(0, i);
    if (buf.length < 16) return out;
    final len = _u32(buf, 4), type = _u32(buf, 8), status = _u32(buf, 12);
    if (len > 20 * 1024 * 1024) {
      buf.removeRange(0, 4);
      continue;
    }
    if (buf.length < 16 + len) return out;
    final raw = buf.sublist(16, 16 + len);
    buf.removeRange(0, 16 + len);
    List<int> body = raw;
    if (raw.length >= 2 && raw[0] == 0x78) {
      try {
        body = zlib.decode(raw);
      } catch (_) {}
    }
    out.add(GmPacket(type, status, body));
  }
}

/// تنضيف الحروف الغريبة اللي الريسيفر بيحطها قبل الأسماء
dynamic gmClean(dynamic v) {
  if (v is String) return v.replaceAll(RegExp(r'^[\x00-\x1F]+|[\x00-\x1F]+$'), '').trim();
  if (v is List) return v.map(gmClean).toList();
  if (v is Map) return v.map((k, e) => MapEntry('$k', gmClean(e)));
  return v;
}

// ---------- chapply: أسامي بحروف مش UTF-8 (Salik H1: الاسم بيبدأ بـ \u0006 وبعده بايتات كود صفحة عربي) ----------
const List<int> _kCp1256Hi = [
  0x20AC, 0x067E, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, 0x02C6, 0x2030, 0x0679, 0x2039, 0x0152, 0x0686, 0x0698, 0x0688, //
  0x06AF, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014, 0x06A9, 0x2122, 0x0691, 0x203A, 0x0153, 0x200C, 0x200D, 0x06BA, //
  0x00A0, 0x060C, 0x00A2, 0x00A3, 0x00A4, 0x00A5, 0x00A6, 0x00A7, 0x00A8, 0x00A9, 0x06BE, 0x00AB, 0x00AC, 0x00AD, 0x00AE, 0x00AF, //
  0x00B0, 0x00B1, 0x00B2, 0x00B3, 0x00B4, 0x00B5, 0x00B6, 0x00B7, 0x00B8, 0x00B9, 0x061B, 0x00BB, 0x00BC, 0x00BD, 0x00BE, 0x061F, //
  0x06C1, 0x0621, 0x0622, 0x0623, 0x0624, 0x0625, 0x0626, 0x0627, 0x0628, 0x0629, 0x062A, 0x062B, 0x062C, 0x062D, 0x062E, 0x062F, //
  0x0630, 0x0631, 0x0632, 0x0633, 0x0634, 0x0635, 0x0636, 0x00D7, 0x0637, 0x0638, 0x0639, 0x063A, 0x0640, 0x0641, 0x0642, 0x0643, //
  0x00E0, 0x0644, 0x00E2, 0x0645, 0x0646, 0x0647, 0x0648, 0x00E7, 0x00E8, 0x00E9, 0x00EA, 0x00EB, 0x0649, 0x064A, 0x00EE, 0x00EF, //
  0x064B, 0x064C, 0x064D, 0x064E, 0x00F4, 0x064F, 0x0650, 0x00F7, 0x0651, 0x00F9, 0x0652, 0x00FB, 0x00FC, 0x200E, 0x200F, 0x06D2,
];

String gmCp1256(List<int> b) => String.fromCharCodes([for (final x in b) x < 0x80 ? x : _kCp1256Hi[x - 0x80]]);

/// ISO-8859-6 — null لو فيه بايت مش متعرّف فيه
String? gmIso88596(List<int> b) {
  final out = <int>[];
  for (final x in b) {
    if (x < 0xA0) {
      if (x >= 0x80) return null;
      out.add(x);
    } else if (x == 0xA0 || x == 0xA4 || x == 0xAD) {
      out.add(x);
    } else if (x == 0xAC) {
      out.add(0x060C);
    } else if (x == 0xBB) {
      out.add(0x061B);
    } else if (x == 0xBF) {
      out.add(0x061F);
    } else if (x >= 0xC1 && x <= 0xDA) {
      out.add(0x0621 + x - 0xC1);
    } else if (x >= 0xE0 && x <= 0xF2) {
      out.add(0x0640 + x - 0xE0);
    } else {
      return null;
    }
  }
  return String.fromCharCodes(out);
}

int _arScore(String s) {
  var n = 0;
  for (final r in s.runes) {
    if ((r >= 0x0621 && r <= 0x064A) || r == 0x20 || (r >= 0x30 && r <= 0x39) || (r >= 0x41 && r <= 0x5A) || (r >= 0x61 && r <= 0x7A)) n++;
  }
  return n;
}

/// اسم جاي كبايتات: بنشيل حروف التحكم اللي في الأول (علامة الكود في DVB)، ولو UTF-8 سليم بنسيبه زي ما هو،
/// غير كده بنجرب ISO-8859-6 وwindows-1256 وناخد اللي فيه حروف عربي أكتر
String gmDecodeName(List<int> bytes) {
  var b = bytes;
  int? marker;
  var k = 0;
  while (k < b.length && b[k] < 0x20) {
    marker ??= b[k];
    k++;
  }
  b = b.sublist(k);
  try {
    return utf8.decode(b);
  } catch (_) {}
  final iso = gmIso88596(b);
  if (marker == 0x02 && iso != null) return iso;
  final cp = gmCp1256(b);
  if (iso != null && _arScore(iso) > _arScore(cp)) return iso;
  return cp;
}

int _gmOddLogged = 0;

/// بيصلّح كل النصوص في JSON اتقرا كـ latin1 (كل بايت حرف) — بيرجعها بايتات ويفكها صح
dynamic gmFixLatin1Strings(dynamic v) {
  if (v is String) {
    final cu = v.codeUnits;
    if (cu.every((c) => c < 0x80)) {
      var k = 0;
      while (k < v.length && cu[k] < 0x20) {
        k++;
      }
      return k == 0 ? v : v.substring(k);
    }
    if (cu.any((c) => c > 0xFF)) return v;
    final out = gmDecodeName(cu);
    if (_gmOddLogged < 5) {
      _gmOddLogged++;
      AppLog.add('STB', 'اسم مش UTF-8: ${cu.take(24).map((c) => c.toRadixString(16).padLeft(2, '0')).join(' ')} → «$out»');
    }
    return out;
  }
  if (v is List) return [for (final x in v) gmFixLatin1Strings(x)];
  if (v is Map) return {for (final e in v.entries) e.key: gmFixLatin1Strings(e.value)};
  return v;
}

dynamic gmDecodeBody(List<int> body, bool json) {
  if (body.isEmpty) return null;
  final txt = utf8.decode(body, allowMalformed: true);
  // chapply: الجسم مش UTF-8 سليم (H1) → نقراه بايت بايت ونفك كل اسم لوحده (الـUTF-8 السليم بيفضل زي ما هو بالظبط)
  if (txt.contains('\uFFFD') && (json || txt.trimLeft().startsWith('[') || txt.trimLeft().startsWith('{'))) {
    var ok = true;
    try {
      utf8.decode(body);
    } catch (_) {
      ok = false;
    }
    if (!ok) {
      final l1 = latin1.decode(body);
      for (final t in [l1, l1.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')]) {
        try {
          return gmClean(gmFixLatin1Strings(jsonDecode(t)));
        } catch (_) {}
      }
    }
  }
  if (json || txt.trimLeft().startsWith('[') || txt.trimLeft().startsWith('{')) {
    try {
      return gmClean(jsonDecode(txt));
    } catch (_) {
      // بعض الفيرموير بيحط حروف تحكم خام جوه الأسماء — نشيلها ونجرب تاني
      try {
        return gmClean(jsonDecode(txt.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')));
      } catch (_) {}
    }
  }
  try {
    final doc = XmlDocument.parse(txt);
    final parms = doc.findAllElements('parm').toList();
    Map<String, String> rec(XmlElement e) => {
          for (final c in e.childElements) c.name.local: c.innerText,
        };
    if (parms.isNotEmpty) return gmClean(parms.map(rec).toList());
    return gmClean([rec(doc.rootElement)]);
  } catch (_) {
    return txt;
  }
}

class StbChannel {
  final String id, name;
  final bool radio;
  final int index;
  final Map<String, dynamic> raw;
  StbChannel(this.id, this.name, this.radio, this.index, this.raw);
  bool _flag(String k) {
    final v = '${raw[k] ?? ''}'.trim();
    return v.isNotEmpty && v != '0' && v.toLowerCase() != 'false';
  }

  // الحقول دي جاية من رد الريسيفر نفسه (طلب 0) — شفناها في سجل Qmax H8
  bool get hd => _flag('HD');
  bool get scrambled => _flag('Scramble');
  bool get locked => _flag('Lock');
  bool get fav => _flag('FavBit');
  bool get hasEpg => _flag('EPG');
}

/// v-ch: قمر من الريسيفر (طلب 22)
class StbSat {
  final int index;
  final String name;
  final int angle; // × 10
  final int dir; // 0 = شرق، 1 = غرب
  const StbSat(this.index, this.name, this.angle, this.dir);
  String get pos => angle <= 0 ? '' : '${angle ~/ 10}.${angle % 10}°${dir == 0 ? 'E' : 'W'}';
}

List<StbSat> gmParseSats(dynamic d) {
  if (d is! List) return [];
  final out = <StbSat>[];
  for (final e in d) {
    if (e is! Map) continue;
    final idx = int.tryParse('${e['SatIndex'] ?? e['SatNo'] ?? ''}');
    final name = '${e['SatName'] ?? ''}'.trim();
    if (idx == null || name.isEmpty) continue;
    out.add(StbSat(idx, name, int.tryParse('${e['SatAngle'] ?? ''}') ?? 0, int.tryParse('${e['SatDir'] ?? ''}') ?? 0));
  }
  return out;
}

/// رقم القمر جوه رقم القناة: ServiceID 14 رقم، أول 4 = القمر، بعدهم 5 = الترددة (زي G-MScreen)
int? gmSatOf(String id) => id.length == 14 || (id.length > 14 && id[14] == '~') ? int.tryParse(id.substring(0, 4)) : null;

/// v-ch2: رقم الترددة جوه رقم القناة (الـ5 أرقام اللي بعد القمر)
int? gmTpOf(String id) => id.length == 14 || (id.length > 14 && id[14] == '~') ? int.tryParse(id.substring(4, 9)) : null;

/// v-ch2: ترددة (طلب 24 — قراية بس). pol: H/V/L/R
class StbTp {
  final int index, sat, freq, sym, channels;
  final String pol;
  const StbTp(this.index, this.sat, this.freq, this.sym, this.pol, {this.channels = 0});
  String get label => freq <= 0 ? 'ترددة ${index + 1}' : '$freq ${pol.isEmpty ? '' : '$pol '}${sym > 0 ? sym : ''}'.trim();
}

String _polOf(dynamic v) {
  final s = '${v ?? ''}'.trim().toUpperCase();
  if (s.isEmpty) return '';
  if (s == '0' || s.startsWith('H')) return 'H';
  if (s == '1' || s.startsWith('V')) return 'V';
  if (s == '2' || s.startsWith('L')) return 'L';
  if (s == '3' || s.startsWith('R')) return 'R';
  return '';
}

/// رد طلب 24 — زي G-MScreen: [{TPIndex|TpIndex, SatIndex, SR|SystemRate, POL|Pol, FEC|Fec, Freq}]
List<StbTp> gmParseTps(dynamic d) {
  if (d is! List) return [];
  final out = <StbTp>[];
  for (final e in d) {
    if (e is! Map) continue;
    int i(List<String> ks) {
      for (final k in ks) {
        final v = int.tryParse('${e[k] ?? ''}'.trim());
        if (v != null) return v;
      }
      return -1;
    }

    final sat = i(['SatIndex']);
    final freq = i(['Freq', 'Frequency']);
    if (sat < 0 || freq <= 0) continue;
    out.add(StbTp(i(['TPIndex', 'TpIndex']), sat, freq, max(0, i(['SR', 'SystemRate', 'SymbolRate'])), _polOf(e['POL'] ?? e['Pol'] ?? e['Polar'])));
  }
  return out;
}

/// لو الريسيفر مردش على 24: الترددات من القنوات نفسها (رقم الترددة من ServiceID + التردد لو موجود في القناة)
List<StbTp> chTpsFromChannels(List<StbChannel> list, int sat) {
  final by = <int, (int, int, String, int)>{};
  for (final c in list) {
    if (gmSatOf(c.id) != sat) continue;
    final tp = gmTpOf(c.id);
    if (tp == null) continue;
    final f = int.tryParse('${c.raw['Frequency'] ?? c.raw['Freq'] ?? ''}'.trim()) ?? 0;
    final sr = int.tryParse('${c.raw['SymbolRate'] ?? c.raw['SR'] ?? ''}'.trim()) ?? 0;
    final p = _polOf(c.raw['Polar'] ?? c.raw['POL']);
    final o = by[tp];
    by[tp] = (o == null || o.$1 <= 0 ? f : o.$1, o == null || o.$2 <= 0 ? sr : o.$2, o == null || o.$3.isEmpty ? p : o.$3, (o?.$4 ?? 0) + 1);
  }
  final keys = by.keys.toList()..sort();
  return [for (final k in keys) StbTp(k, sat, by[k]!.$1, by[k]!.$2, by[k]!.$3, channels: by[k]!.$4)];
}

/// الأقمار اللي عليها قنوات في [list] — مع عدد القنوات. اللي مالوش اسم من الريسيفر بيتسمى «قمر N»
// ---------- sortfix: أقمار مفضلة + أسامي أقمار (التطبيق بس) ----------
// المفتاح = S/N الريسيفر، ولو مش متسجل يبقى IP — نفس مفتاح ChListCache.satSel تقريباً (cur.sn == info.serial)
String stbSnKey(GmClient g) => (g.info?.serial ?? '').isNotEmpty ? g.info!.serial : 'ip_${g.host}';
String satFavKey(String sn) => 'stb_satfav_$sn';
List<int> satFavsRead(String sn) => [for (final v in Store.p.getStringList(satFavKey(sn)) ?? []) int.tryParse(v) ?? -1]..removeWhere((x) => x < 0);
Future<void> satFavsSave(String sn, List<int> favs) => Store.p.setStringList(satFavKey(sn), [for (final x in favs) '$x']);

/// أسماء الأقمار اللي سمّاها أحمد في التطبيق بس — مبتتبعتش للريسيفر أبداً (مفيش أمر شبكة لتسمية قمر)
String satNamesKey(String sn) => 'stb_satnames_$sn';
Map<int, String> satNamesRead(String sn) {
  try {
    final m = jsonDecode(Store.p.getString(satNamesKey(sn)) ?? '{}') as Map;
    return {for (final e in m.entries) int.parse('${e.key}'): '${e.value}'.trim()}..removeWhere((_, v) => v.isEmpty);
  } catch (_) {
    return {};
  }
}

Future<void> satNamesSave(String sn, Map<int, String> names) =>
    Store.p.setString(satNamesKey(sn), jsonEncode({for (final e in names.entries) '${e.key}': e.value}));
String satDisplay(Map<int, String> names, StbSat s) => names[s.index] ?? s.name;

List<(StbSat, int)> chSatCounts(List<StbChannel> list, List<StbSat> sats) {
  final cnt = <int, int>{};
  for (final c in list) {
    final i = gmSatOf(c.id);
    if (i != null) cnt[i] = (cnt[i] ?? 0) + 1;
  }
  // كل أقمار الريسيفر بترتيبه (حتى اللي مفيهاش قنوات)، وبعدهم أي رقم قمر في القنوات مش في القايمة
  final known = {for (final x in sats) x.index};
  final extra = cnt.keys.where((k) => !known.contains(k)).toList()..sort();
  return [
    for (final x in sats) (x, cnt[x.index] ?? 0),
    for (final k in extra) (StbSat(k, 'قمر ${k + 1}', 0, 0), cnt[k]!),
  ];
}

List<StbChannel> gmParseChannels(dynamic d, int startIndex) {
  if (d is! List) return [];
  final out = <StbChannel>[];
  var i = startIndex;
  for (final e in d) {
    if (e is! Map) continue;
    final m = Map<String, dynamic>.from(e);
    final id = '${m['ServiceID'] ?? m['ProgramId'] ?? ''}';
    final name = '${m['ServiceName'] ?? m['Name'] ?? ''}';
    // v12: الرد الفاضي [{"Command":""}] مش قناة (قبل كده كان بيتعدّ قناة بلا اسم)
    if (id.trim().isEmpty && name.trim().isEmpty) continue;
    final radio = '${m['Radio'] ?? '0'}' == '1';
    final idx = int.tryParse('${m['ServiceIndex'] ?? ''}') ?? i;
    out.add(StbChannel(id, name.isEmpty ? 'قناة $id' : name, radio, idx, m));
    i++;
  }
  return out;
}

const Map<int, String> kStbStatus = {
  1: 'فشل', 2: 'صيغة غلط', 3: 'الريسيفر مفيهوش ذاكرة', 5: 'الريسيفر مردش', 9: 'باسورد غلط',
  16: 'القناة بتتسجل', 17: 'في قايمة مفتوحة على التلفزيون — اقفلها الأول',
};

/// أكواد زراير الريموت
class K {
  static const up = 1, down = 2, left = 3, right = 4, ok = 5, menu = 6, exit = 7;
  static const red = 8, green = 9, yellow = 10, blue = 11;
  static int digit(int n) => 12 + n;
  // المصدر: G-MScreen 1.0.22176 (GsRemoteControlFragment — الجدول العادي لكل الأجهزة غير platform 30،
  // والريسيفر بتاعك platform 101) + أوامر الصوت فيه (util/y) + ha-viark (متجرب على جهاز حقيقي).
  static const tvRadio = 22, mute = 23, resolution = 24, timer = 26, recall = 29, sat = 30,
      subtitle = 31, epg = 32, fav = 33, teletext = 34, volUp = 35, volDown = 36,
      pageUp = 37, pageDown = 38, find = 39, sleep = 41, power = 42, usb = 43, f1 = 44, f2 = 45,
      audio = 54, pauseLive = 55, info = 57, record = 58, rew = 59, ff = 60, play = 61,
      stop = 62, pause = 63, prev = 64, next = 65, chUp = 69, chDown = 70, home = 82;

  /// اسم كل زرار (للسجل)
  static String name(int k) {
    if (k >= 12 && k <= 21) return 'رقم ${k - 12}';
    return const {
          1: 'UP', 2: 'DOWN', 3: 'LEFT', 4: 'RIGHT', 5: 'OK', 6: 'MENU', 7: 'EXIT', 8: 'RED', 9: 'GREEN', 10: 'YELLOW', 11: 'BLUE',
          22: 'TV/R', 23: 'MUTE', 24: 'RES', 26: 'TIMER', 29: 'RECALL', 30: 'SAT', 31: 'SUBTITLE', 32: 'EPG', 33: 'FAV', 34: 'TXT',
          35: 'VOL+', 36: 'VOL-', 37: 'PAGE UP', 38: 'PAGE DOWN', 39: 'FIND', 41: 'SLEEP', 42: 'POWER', 43: 'USB', 44: 'F1', 45: 'F2',
          54: 'AUDIO', 55: 'PAUSE LIVE', 57: 'INFO', 58: 'REC', 59: 'REW', 60: 'FF', 61: 'PLAY', 62: 'STOP', 63: 'PAUSE',
          64: 'PREV', 65: 'NEXT', 69: 'CH+', 70: 'CH-', 82: 'HOME',
        }[k] ??
        '?';
  }

  /// مصدر كل كود: gm = زرار في ريموت G-MScreen نفسه، gmVoice = في أوامر الصوت بتاعته بس، viark = متجرب على جهاز حقيقي من نفس العيلة
  static const Map<int, String> source = {
    1: 'gm', 2: 'gm', 3: 'gm', 4: 'gm', 5: 'gm', 6: 'gm', 7: 'gm', 8: 'gm', 9: 'gm', 10: 'gm', 11: 'gm',
    12: 'gm', 13: 'gm', 14: 'gm', 15: 'gm', 16: 'gm', 17: 'gm', 18: 'gm', 19: 'gm', 20: 'gm', 21: 'gm',
    22: 'gm', 23: 'gm', 24: 'viark', 26: 'viark', 29: 'gm', 30: 'gmVoice', 31: 'gm', 32: 'gm', 33: 'gmVoice', 34: 'gm',
    35: 'gm', 36: 'gm', 37: 'gm', 38: 'gm', 39: 'gmVoice', 41: 'gmVoice', 42: 'gm', 43: 'gm', 44: 'viark', 45: 'viark',
    54: 'gmVoice', 55: 'gmVoice', 57: 'gmVoice', 58: 'gm', 59: 'gm', 60: 'gm', 61: 'gm', 62: 'gm', 63: 'gm', 64: 'gm', 65: 'gm',
    69: 'viark', 70: 'viark', 82: 'gm',
  };
}

class GmClient extends ChangeNotifier {
  String host;
  GmClient(this.host);
  /// chedit9: بيتنده بعد كل صفحة (100 قناة) وقت قراية القايمة — علشان القمر المختار يظهر أول ما قنواته توصل
  void Function(List<StbChannel> soFar)? onListPage;
  /// الاتصال المفتوح حاليًا من تبويب الريسيفر (الريسيفر بيقبل موبايل واحد بس، فالكاست بيستخدم نفس الاتصال)
  static GmClient? active;

  /// hd1: الريسيفر بيقبل دخول واحد: فتح الاتصالات بقى واحد ورا التاني (مفيش دخولين في نفس اللحظة)
  static Future<void>? _connecting;
  /// hd1: آخر مرة اتصال من التطبيق اتقفل/اتقطع أو اتفتح (الريسيفر بياخد ثواني لحد ما يفضّي المكان)
  static int _ownLostMs = 0, _ownOpenMs = 0;
  /// hd1: المشغّل بيغيّر القناة/بيطلب الرابط دلوقتي → قراية القايمة في الخلفية تستنى
  static int playerOps = 0;
  /// hd1: صفحة المشغّل مفتوحة → تحديث القايمة الهادي في الخلفية مايبدأش
  static int playerOpen = 0;

  /// hd1: الاتصال المفتوح التاني لنفس الريسيفر (لو صفحة لسه ماسكة اتصال قديم اتقفل — زي المشغّل بعد ما التطبيق رجع من الخلفية)
  GmClient? get _peer {
    final a = active;
    return gmPickSession(selfConnected: connected, activeIsOther: a != null && !identical(a, this), activeConnected: a?.connected ?? false, sameHost: a?.host == host) == 'peer' ? a : null;
  }

  /// hd1: بيرجّع الاتصال اللي هيتبعت عليه: ده لو مفتوح، أو المفتوح التاني لنفس الريسيفر، أو بيفتح واحد (بعد ما أي فتح تاني يخلص)
  Future<GmClient> _session() async {
    if (connected) return this;
    while (_connecting != null) {
      try {
        await _connecting;
      } catch (_) {}
    }
    if (connected) return this;
    final p = _peer;
    if (p != null) {
      AppLog.add('STB', 'الاتصال ده اتقفل — بستخدم الاتصال المفتوح بالريسيفر (مش هفتح دخول تاني)');
      return p;
    }
    await connect();
    return this;
  }
  Socket? _s;
  StreamSubscription? _sub;
  Timer? _keep;
  final List<int> _buf = [];
  final Map<int, Completer<GmPacket>> _wait = {};
  Completer<List<int>>? _loginWait;
  StbInfo? info;
  bool json = true;
  bool get connected => _s != null;
  void Function(int type)? onNotify;

  static String hexPreview(List<int> b, [int n = 48]) =>
      b.take(n).map((e) => e.toRadixString(16).padLeft(2, '0')).join(' ') + (b.length > n ? ' …(${b.length})' : '');

  Future<StbInfo> connect() async {
    while (_connecting != null) {
      try {
        await _connecting;
      } catch (_) {}
    }
    final gate = Completer<void>();
    _connecting = gate.future;
    try {
      for (var tries = 0;; tries++) {
        try {
          return await _connect0();
        } on SocketException catch (e) {
          if (e.message != _kBusy) rethrow;
          final now = DateTime.now().millisecondsSinceEpoch;
          final a = active;
          final ownRecent = (a != null && !identical(a, this) && a.connected) || now - _ownLostMs < 15000 || now - _ownOpenMs < 15000 || playerOps > 0;
          final act = gmBusyAction(ownRecent: ownRecent, tries: tries);
          if (act == 'retry') {
            final wait = 1500 * (tries + 1);
            AppLog.add('STB', 'الريسيفر قال مشغول — غالبًا اتصال التطبيق نفسه لسه مقفلش عنده • هجرب تاني بعد ${wait}ms (محاولة ${tries + 2})');
            await Future.delayed(Duration(milliseconds: wait));
            continue;
          }
          if (act == 'own') throw const SocketException('الريسيفر لسه شايف اتصال قديم من التطبيق ده — استنى ثواني وجرب تاني');
          throw const SocketException('الريسيفر مشغول — اقفل تطبيق G-MScreen من على أي موبايل تاني وجرب');
        }
      }
    } finally {
      gate.complete();
      if (identical(_connecting, gate.future)) _connecting = null;
    }
  }

  static const String _kBusy = 'busy-no-free-slot';

  Future<StbInfo> _connect0() async {
    await disconnect();
    _ownOpenMs = DateTime.now().millisecondsSinceEpoch;
    AppLog.add('STB', 'connect $host:$kStbPort');
    final s = await Socket.connect(host, kStbPort, timeout: const Duration(seconds: 6));
    _s = s;
    s.setOption(SocketOption.tcpNoDelay, true);
    _loginWait = Completer<List<int>>();
    _sub = s.listen(_onData, onError: (e) {
      AppLog.add('STB', 'socket error $e');
      _lost();
    }, onDone: () {
      AppLog.add('STB', 'socket closed by receiver');
      _lost();
    });
    final login = utf8.encode(gmLoginXml('A2R Home', Store.clientUuid));
    AppLog.add('STB', '→ 998 login');
    s.add(gmFrame(login));
    final raw = await _loginWait!.future.timeout(const Duration(seconds: 8), onTimeout: () {
      throw TimeoutException('الريسيفر مردّش على الدخول');
    });
    final i = gmParseLoginBlock(raw);
    if (i == null) {
      await disconnect();
      throw const FormatException('الرد مش من ريسيفر G-MScreen (ابعت السجل)');
    }
    if (i.noFreeSlot) {
      await disconnect();
      throw const SocketException(_kBusy);
    }
    info = i;
    json = i.useJson;
    AppLog.add('STB', 'login ok model=${i.model} sn=${i.serial} platform=${i.platform} sw=${i.swVersion}.${i.swSub} flags=0x${i.flags.toRadixString(16)} flags2=0x${i.flags2.toRadixString(16)} satfinder=${i.satFinder} ${json ? 'JSON' : 'XML'}');
    _keep = Timer.periodic(const Duration(seconds: 10), (_) => send(26, {}, reply: false).catchError((_) => null));
    GmClient.active = this;
    notifyListeners();
    return i;
  }

  void _onData(List<int> d) {
    AppLog.add('STB', '← ${d.length}B ${hexPreview(d)}');
    _buf.addAll(d);
    if (_loginWait != null && !_loginWait!.isCompleted) {
      if (_buf.length >= 108) {
        final b = _buf.sublist(0, 108);
        _buf.removeRange(0, 108);
        _loginWait!.complete(b);
      } else {
        return;
      }
    }
    for (final p in gmTakePackets(_buf)) {
      AppLog.add('STB', '← type=${p.type} status=${p.status} body=${p.body.length}B ${p.body.isEmpty ? '' : utf8.decode(p.body.take(300).toList(), allowMalformed: true)}');
      if (p.type >= 2000 && p.type < 3000) {
        _looseNotify(p.type);
        onNotify?.call(p.type);
        continue;
      }
      final c = _wait.remove(p.type);
      if (c != null && !c.isCompleted) c.complete(p);
    }
  }

  void _lost() {
    if (_s != null) _ownLostMs = DateTime.now().millisecondsSinceEpoch;
    _keep?.cancel();
    _keep = null;
    _s?.destroy();
    _s = null;
    for (final c in _wait.values) {
      if (!c.isCompleted) c.completeError(const SocketException('الاتصال بالريسيفر اتقطع'));
    }
    _wait.clear();
    if (_loginWait != null && !_loginWait!.isCompleted) {
      _loginWait!.completeError(const SocketException('الريسيفر قفل الاتصال'));
    }
    notifyListeners();
  }

  Future<void> disconnect() async {
    if (_s != null) _ownLostMs = DateTime.now().millisecondsSinceEpoch;
    if (GmClient.active == this) GmClient.active = null;
    _keep?.cancel();
    _keep = null;
    await _sub?.cancel();
    _sub = null;
    _s?.destroy();
    _s = null;
    _buf.clear();
    _wait.clear();
  }

  /// chedit8: طلبين من نفس النوع في نفس الوقت (زي قراية القايمة مرتين — واحدة من notify 2002 وواحدة بعد الترتيب)
  /// كانوا بيسرقوا ردود بعض (صفحة 0-99 كانت بتاخد رد صفحة 300) → القايمة تبان متلخبطة و«أول حركة مطابقتش».
  /// دلوقتي كل نوع طلب بيستنى اللي قبله يخلص.
  final Map<int, Future<void>> _reqLock = {};
  /// chedit8: > 0 وقت الترتيب/التعديل → notify 2002 مبيعملش قراية قايمة كاملة (هتتقري مرة واحدة في الآخر)
  int quiet = 0;
  /// sortfix: لحد الوقت ده notify 2002 جاية من الترتيب اللي إحنا عملناه (القايمة اتسلمت خلاص) — منقراش القايمة كلها تاني
  int ownUntil = 0;

  Future<dynamic> send(int request, Map<String, dynamic> fields, {bool reply = true, Duration timeout = const Duration(seconds: 12), bool viaNotifyTag = false}) async {
    if (!connected) {
      final g = await _session();
      if (!identical(g, this)) return g.send(request, fields, reply: reply, timeout: timeout, viaNotifyTag: viaNotifyTag);
    }
    if (!reply) return _send0(request, fields, reply: false, timeout: timeout);
    final prev = _reqLock[request];
    final gate = Completer<void>();
    _reqLock[request] = gate.future;
    try {
      if (prev != null) await prev;
      return await _send0(request, fields, reply: true, timeout: timeout, viaNotifyTag: viaNotifyTag);
    } finally {
      gate.complete();
      if (identical(_reqLock[request], gate.future)) _reqLock.remove(request);
    }
  }

  Future<dynamic> _send0(int request, Map<String, dynamic> fields, {bool reply = true, Duration timeout = const Duration(seconds: 12), bool viaNotifyTag = false}) async {
    if (_s == null) await connect();
    final body = gmEncode(request, fields, json: json);
    // v-ch5: طلبات الباسورد (1056 فحص، 1008 فتح الشاشة، 1052 تغيير) مبتتكتبش بالباسورد في السجل
    if (request != 26) AppLog.add('STB', '→ $request ${const {1056, 1008, 1052}.contains(request) ? '(الباسورد مخفي)' : body}');
    Completer<GmPacket>? c;
    if (reply) {
      _wait.remove(request);
      c = _wait[request] = Completer<GmPacket>();
    }
    _s!.add(gmFrame(utf8.encode(body)));
    if (c == null) return null;
    final p = await c.future.timeout(timeout, onTimeout: () {
      _wait.remove(request);
      throw TimeoutException('الريسيفر مردش على طلب $request');
    });
    if (p.viaNotify) return viaNotifyTag ? kGmViaNotify : null;
    if (p.status != 0) throw StateError(kStbStatus[p.status] ?? 'خطأ ${p.status}');
    return gmDecodeBody(p.body, json);
  }

  static Map<String, dynamic> first(dynamic r) {
    if (r is List && r.isNotEmpty && r.first is Map) return Map<String, dynamic>.from(r.first as Map);
    if (r is Map) return Map<String, dynamic>.from(r);
    return {};
  }

  Future<Map<String, dynamic>> state() async {
    try {
      final m = first(await send(14, {}));
      if (m.isNotEmpty) return m;
    } catch (_) {}
    return first(await send(15, {}));
  }

  /// v12: آخر ملاحظة عن تحميل القايمة (بتظهر للمستخدم لو القايمة فاضية)
  String listNote = '';

  static const List<String> _listVariants = ['default', 'TvState0', 'array', 'xml'];

  Map<String, dynamic> _listFields(String v, int from, int to) {
    final base = {'FromIndex': '$from', 'ToIndex': '$to'};
    switch (v) {
      case 'TvState0':
        return {...base, 'TvState': '0'};
      case 'array':
        return {
          'array': [
            {...base, 'TvState': '0'}
          ]
        };
      default:
        return base;
    }
  }

  Future<List<StbChannel>> _listPage(String v, int from, int to, Duration timeout) async {
    final oldJson = json;
    if (v == 'xml') json = false;
    try {
      final page = await send(0, _listFields(v, from, to), timeout: timeout);
      final ch = gmParseChannels(page, from);
      var pv = '';
      try {
        pv = jsonEncode(page);
      } catch (_) {
        pv = '$page';
      }
      AppLog.add('STB', 'LIST $v $from-$to → ${ch.length} قناة • ${pv.length > 400 ? pv.substring(0, 400) : pv}');
      return ch;
    } finally {
      json = oldJson;
    }
  }

  /// sortfix: قراية صفحة واحدة بس من القايمة (FromIndex/ToIndex) بنفس الطريقة اللي نجحت قبل كده
  Future<List<StbChannel>> channelsRange(int from, int to) async {
    final v = Store.p.getString('stb_lv_${info?.serial ?? ''}');
    final use = v != null && _listVariants.contains(v) ? v : _listVariants.first;
    for (var w = 0; playerOps > 0 && w < 100; w++) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    return _listPage(use, from, to, const Duration(seconds: 20));
  }

  Future<List<StbChannel>> channels({void Function(int got)? progress}) async {
    listNote = '';
    final sn = info?.serial ?? '';
    AppLog.add('STB', 'LIST الريسيفر $host S/N $sn ${info?.model ?? ''}');
    // chapply: ريسيفرات زي Salik H1 مبتديش القايمة غير بعد سلسلة الفتح بتاعة G-MScreen (23،16،20،22،24،15،12)
    final seqKey = 'stb_seq_$sn';
    var seqDone = false;
    Map<String, dynamic> seqSt = {};
    if (sn.isNotEmpty && Store.p.getString(seqKey) == '1') {
      seqSt = await openSequence();
      seqDone = true;
    }
    var total = gmChannelNum(seqSt['15']);
    if (total <= 0) total = await _num15(sn);
    if (total <= 0) {
      final st = await state();
      total = int.tryParse('${st['ChannelNum'] ?? ''}') ?? 0;
      AppLog.add('STB', 'LIST حالة: ${st.keys.take(12).join(',')} • ChannelNum=${total > 0 ? total : 'مش جاي'}');
    } else {
      AppLog.add('STB', 'LIST ChannelNum=$total (من طلب 15)');
    }
    var end = total > 0 ? total - 1 : 4999;
    // الطريقة اللي نجحت قبل كده للريسيفر ده نجرّبها الأول، وبعدها باقي الطرق (قراية بس)
    final saved = Store.p.getString('stb_lv_$sn');
    final order = [if (saved != null && _listVariants.contains(saved)) saved, ..._listVariants.where((v) => v != saved)];
    String? use;
    var first = <StbChannel>[];
    for (final v in order) {
      try {
        first = await _listPage(v, 0, min(99, end), Duration(seconds: v == order.first ? 15 : 8));
      } catch (e) {
        AppLog.add('STB', 'LIST $v ✗ $e');
        first = [];
      }
      if (first.isNotEmpty) {
        use = v;
        break;
      }
    }
    if (use == null && !seqDone) {
      // chapply: نجرب سلسلة الفتح (قراية بس) وبعدين طلب 0 تاني
      AppLog.add('STB', 'LIST كل الطرق رجعت فاضي — بجرب سلسلة الفتح بتاعة G-MScreen');
      seqSt = await openSequence();
      seqDone = true;
      final n = gmChannelNum(seqSt['15']);
      if (n > 0) {
        total = n;
        end = n - 1;
      }
      for (final v in order) {
        try {
          first = await _listPage(v, 0, min(99, end), const Duration(seconds: 8));
        } catch (e) {
          AppLog.add('STB', 'LIST $v ✗ $e');
          first = [];
        }
        if (first.isNotEmpty) {
          use = v;
          if (sn.isNotEmpty) await Store.p.setString(seqKey, '1');
          AppLog.add('STB', 'LIST نفع بعد سلسلة الفتح — هبدأ بيها المرة الجاية للريسيفر ده');
          break;
        }
      }
    }
    if (use == null) {
      final fav = gmFavListType(seqSt['16']);
      listNote = fav
          ? 'الريسيفر فاتح على قايمة مفضلة فاضية — افتح قايمة كل القنوات على التلفزيون'
          : 'الريسيفر ($host) رد على كل طرق طلب القايمة برد فاضي';
      AppLog.add('STB', 'LIST $listNote');
      return [];
    }
    if (use != saved && sn.isNotEmpty) await Store.p.setString('stb_lv_$sn', use);
    AppLog.add('STB', 'LIST الطريقة اللي نفعت: $use');
    final out = <StbChannel>[...first];
    progress?.call(out.length);
    onListPage?.call(out);
    var from = min(99, end) + 1;
    var lastFirst = first.first.id;
    while (from <= end) {
      // hd1: المشغّل بيغيّر القناة → نستنى لحد ما يخلص (لحد 20 ثانية) علشان مانتخانقش على الريسيفر
      for (var w = 0; playerOps > 0 && w < 100; w++) {
        if (w == 0) AppLog.add('STB', 'LIST مستني المشغّل يخلص تغيير القناة…');
        await Future.delayed(const Duration(milliseconds: 200));
      }
      final to = (from + 99).clamp(0, end);
      final ch = await _listPage(use, from, to, const Duration(seconds: 20));
      if (ch.isEmpty) break;
      if (ch.first.id == lastFirst && ch.first.name == out.first.name) break; // الريسيفر بيتجاهل المدى ويكرر نفس القايمة
      lastFirst = ch.first.id;
      out.addAll(ch);
      progress?.call(out.length);
      onListPage?.call(out);
      from = to + 1;
    }
    return out;
  }

  /// chapply: سلسلة فتح القنوات بتاعة G-MScreen (GsChannelListFragment) — كلها طلبات قراية، واحد ورا التاني.
  /// بترجع ردودها بالرقم ('15' → ChannelNum، '16' → cur_channel_list_type). مفيش 1007 ولا أي طلب بيغيّر حاجة.
  Future<Map<String, dynamic>> openSequence() async {
    final out = <String, dynamic>{};
    for (final r in kGmOpenSeq) {
      try {
        final v = await send(r, {}, timeout: const Duration(seconds: 4));
        out['$r'] = v;
        var pv = '';
        try {
          pv = jsonEncode(v);
        } catch (_) {
          pv = '$v';
        }
        AppLog.add('STB', 'H1 seq $r → ${pv.length > 300 ? pv.substring(0, 300) : pv}');
      } catch (e) {
        AppLog.add('STB', 'H1 seq $r ✗ $e');
      }
    }
    return out;
  }

  /// chapply: عدد القنوات من طلب 15 الأول (H1)، ولو الريسيفر ده مبيردش عليه (زي ما ممكن H8) بنفتكر ومنسألوش تاني
  Future<int> _num15(String sn) async {
    final k = 'stb_n15_$sn';
    if (Store.p.getString(k) == 'no') return 0;
    try {
      final n = gmChannelNum(await send(15, {}, timeout: const Duration(seconds: 3)));
      if (sn.isNotEmpty) await Store.p.setString(k, n > 0 ? 'ok' : 'no');
      return n;
    } catch (_) {
      if (sn.isNotEmpty) await Store.p.setString(k, 'no');
      return 0;
    }
  }

  Future<String?> playingId() async {
    try {
      final v = first(await send(3, {}))['Data'];
      return v == null || '$v'.isEmpty ? null : '$v';
    } catch (_) {
      return null;
    }
  }

  Future<void> key(int code) {
    AppLog.add('STB', 'KEY ${K.name(code)} = $code (${K.source[code] ?? 'مش معروف'})');
    return send(1040, {
        'array': [
          {'KeyValue': '$code'}
        ]
      }, reply: false);
  }

  Future<void> zap(StbChannel c) => send(1000, {
        'array': [
          {'TvState': c.radio ? '1' : '0', 'ProgramId': c.id}
        ]
      });

  Future<void> power() => send(1041, {}, reply: false);

  /// رابط البث للموبايل (مش بيغير القناة على التلفزيون) — طلب 1009 زي G-MScreen (LivePlayActivity.J0/h0)
  Future<String?> streamUrl(StbChannel c) async {
    final r = await send(1009, {
      'array': [
        {'TvState': c.radio ? '1' : '0', 'ProgramId': c.id}
      ]
    });
    AppLog.add('STB', '1009 reply ${jsonEncode(r).length > 600 ? jsonEncode(r).substring(0, 600) : jsonEncode(r)}');
    final res = gmStreamFromReply(r, host);
    if (res.err != null) throw StateError(res.err!);
    return res.url;
  }

  Future<void> stopStream() => send(1012, {}, reply: false);

  // ---------- ضبط الطبق (SatFinder) — من G-MScreen 1.0.22176: mktvsmart.screen.satfinder.l ----------
  /// 401 = ابدأ وضع الـSatFinder (الرد status 0 = تمام)
  Future<void> finderStart() => send(401, {}, timeout: const Duration(seconds: 8));

  /// 402 = اقفل على ترددة (الريسيفر بيعمل tune عليها)
  Future<void> finderLock(FinderCfg c) => send(402, gmFinderLockFields(c), timeout: const Duration(seconds: 10));

  /// 403 = اقرا القوة والجودة: [{"strength":N,"quality":N}] من 0 لـ 100
  Future<SignalReading> finderSq() async => gmParseSq(await send(403, {}, timeout: const Duration(seconds: 4)));

  /// 405 = اخرج من وضع الـSatFinder
  Future<void> finderEnd() => send(405, {}, reply: false);

  // ---------- تعديل القنوات — من GsChannelListFragment + JsonParser.serialize ----------
  /// 1001 = تغيير اسم قناة
  Future<void> renameChannel(StbChannel c, String name) => _sendLoose(1001, gmRenameFields(c, name));

  /// 1002 = مسح قنوات (نهائي من على الريسيفر)
  Future<void> deleteChannels(List<StbChannel> list) => _sendLoose(1002, gmDeleteFields(list));

  /// 1050 = مؤقت النوم (0 = اقفله) — من GsParentControlActivity
  Future<void> setSleep(int minutes) => _sendLoose(1050, gmSleepFields(minutes));

  // ---------- باب الريسيفر المتقدم (تجريبي — من GsParentControlActivity / GsChannelListFragment) ----------
  /// 1056 = فحص الباسورد. الرد [{"Data":"N"}] — صفر يعني غلط
  Future<bool> passwordOk(String pwd) async {
    try {
      final r = first(await send(1056, {'data': pwd}, timeout: const Duration(seconds: 6)));
      final v = int.tryParse('${r['Data'] ?? r['data'] ?? ''}');
      return v == null ? true : v != 0;
    } on StateError {
      return false;
    }
  }

  /// 1005 = نقل قناة لمكان قناة تانية (MoveToPosition = ProgramId القناة الهدف)
  Future<void> moveChannel(StbChannel c, StbChannel target) => _sendLoose(1005, {
        'array': [
          {'TvState': c.radio ? '1' : '0', 'MoveToPosition': target.id, 'ProgramId': c.id}
        ],
        'TotalNum': '1',
      });

  /// 18 = أنواع الترتيب المتاحة + الحالي
  Future<(List<String>, int)> sortTypes() async {
    final m = first(await send(18, {}, timeout: const Duration(seconds: 6)));
    final l = '${m['SortTypeList'] ?? ''}'.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    return (l, int.tryParse('${m['SortType'] ?? ''}') ?? -1);
  }

  /// 22 = الأقمار اللي على الريسيفر — قراية بس. G-MScreen بيبعته لما يفتح قايمة القنوات
  /// (لو الريسيفر sat enable)، والرد [{SatName, SatIndex أو SatNo, SatAngle, SatDir}]
  Future<List<StbSat>> satellites() async => gmParseSats(await send(22, {}, timeout: const Duration(seconds: 8)));

  /// v-ch2: 24 = الترددات اللي على الريسيفر — قراية بس. G-MScreen بيبعته لما يفتح قايمة القنوات
  Future<List<StbTp>> transponders() async => gmParseTps(await send(24, {}, timeout: const Duration(seconds: 10)));

  /// 1006 = رتّب القنوات (SortType = ترتيبه في القايمة اللي فوق)
  Future<void> sortBy(int index, bool radio) => _sendLoose(1006, {'SortType': '$index', 'TvState': radio ? '1' : '0'});

  /// 1003 = قفل/فتح قناة (بعد فحص الباسورد)
  Future<void> lockChannels(List<StbChannel> list) => _sendLoose(1003, gmLockFields(list));

  /// 13 + 20 = حالة الرقابة الأبوية (قفل الشاشة + أقفال القوايم)
  Future<Map<String, dynamic>> controlState() async {
    final out = <String, dynamic>{};
    out.addAll(first(await send(13, {}, timeout: const Duration(seconds: 6))));
    out.addAll(first(await send(20, {}, timeout: const Duration(seconds: 6))));
    return out;
  }

  /// 1051 = احفظ أقفال القوايم
  Future<void> saveLocks(Map<String, dynamic> s) => _sendLoose(1051, {
        'array': [
          {
            'PasswordLock': '${s['PasswordLock'] ?? 0}',
            'ServiceLock': '${s['ServiceLock'] ?? 0}',
            'InstallLock': '${s['InstallationLock'] ?? 0}',
            'EditLock': '${s['EditChannelLock'] ?? 0}',
            'SettingsLock': '${s['SettingsLock'] ?? 0}',
            'NetworkLock': '${s['NetworkLock'] ?? 0}',
            'AgeRating': '${s['AgeRating'] ?? 0}',
          }
        ]
      });

  /// 1053 = اقفل الشاشة. 1008 {data: باسورد} = افتحها
  Future<void> screenLock(bool on, {String pwd = ''}) => on ? send(1053, {}, reply: false) : _sendLoose(1008, {'data': pwd});

  /// 1052 = غيّر الباسورد
  Future<void> changePassword(String oldP, String newP) => _sendLoose(1052, {'OldPassword': oldP, 'NewPassword': newP});

  /// 1030 كله، 1031 قنوات التلفزيون، 1032 الراديو، 1033 المشفرة بس — مفيش تراجع
  Future<void> factoryReset(int req) => _sendLoose(req, {});

  // ---- العرض على الريسيفر بطريقة G-MScreen نفسه (1063 + 31) ----
  // من BaseCastViewModel / UrlLinkViewModel / LiveScreenActivity: 1063 = {mediaType, actionCode, url, seekTime}
  // mediaType: 0 فيديو، 1 صورة، 2 صوت. actionCode: 0 تشغيل، 1 كمّل، 2 إيقاف مؤقت، 3 وقف، 4 تقديم (seekTime بالملي ثانية)
  Future<void> castSend(int mediaType, int action, String url, {int seekMs = 0}) =>
      _sendLoose(1063, gmCastFields(mediaType, action, url, seekMs));

  /// 31 = حالة التشغيل (stateCode 0 شغال، 1 متوقف مؤقت، 2 واقف، 3 فاضي؛ الأوقات بالملي ثانية)
  Future<GmCastInfo?> castInfo() async {
    try {
      return gmParseCastInfo(await send(31, {}, timeout: const Duration(seconds: 4)));
    } catch (e) {
      AppLog.add('STB', 'cast info ✗ $e');
      return null;
    }
  }

  // ---- المؤقتات (SubEventTimerDispFragment / SubTimerAddTimerActivity) ----
  /// 1 = قايمة المؤقتات
  Future<List<GmTimer>> timers() async => gmParseTimers(await send(1, {}, timeout: const Duration(seconds: 8)));

  /// 11 = وقت الريسيفر
  Future<DateTime?> stbTime() async {
    try {
      return gmParseStbTime(await send(11, {}, timeout: const Duration(seconds: 5)));
    } catch (_) {
      return null;
    }
  }

  /// 1021 إضافة / 1022 تعديل. لو الريسيفر رد بـ 15 يبقى في تعارض مع مؤقت تاني ورقمه في Data
  Future<int?> saveTimer(GmTimer t, {required bool edit}) async {
    final req = edit ? 1022 : 1021;
    final p = await sendPacket(req, {'array': [gmTimerFields(t)]});
    if (p == null || p.status == 0) return null;
    if (p.status == 15) {
      final d = gmDecodeBody(p.body, json);
      final m = GmClient.first(d);
      return int.tryParse('${m['Data'] ?? ''}') ?? -1;
    }
    throw StateError(kStbStatus[p.status] ?? 'الريسيفر رفض المؤقت (${p.status})');
  }

  /// 1023 = استبدال المؤقت اللي متعارض (رقمه من رد 15)
  Future<void> replaceTimer(GmTimer t, int conflictIndex) =>
      _sendLoose(1023, {'array': [gmTimerFields(t.copyWithIndex(conflictIndex))]});

  /// 1020 = مسح مؤقت (TimerIndex = ترتيبه في القايمة)
  Future<void> deleteTimer(GmTimer t) => _sendLoose(1020, {'array': [gmTimerFields(t)]});

  /// زي send بس بيرجّع الرد كله من غير ما يرمي خطأ لو الحالة مش 0 (null لو مفيش رد)
  Future<GmPacket?> sendPacket(int request, Map<String, dynamic> fields, {Duration timeout = const Duration(seconds: 6)}) async {
    if (_s == null) await connect();
    final body = gmEncode(request, fields, json: json);
    AppLog.add('STB', '→ $request $body');
    _wait.remove(request);
    final c = _wait[request] = Completer<GmPacket>();
    _s!.add(gmFrame(utf8.encode(body)));
    try {
      return await c.future.timeout(timeout);
    } on TimeoutException {
      _wait.remove(request);
      AppLog.add('STB', 'no reply to $request');
      return null;
    }
  }

  /// G-MScreen نفسه مش بيستنى رد على الطلبات دي — بنستنى شوية، ولو مفيش رد نكمّل
  /// chapply: الانتظار بقى على قد الريسيفر: لو بيرد بسرعة (0.1–1.3 ثانية في السجلات) بنستنى ×3 من أبطأ رد بس،
  /// ولو نوع الطلب ده مبيردش خالص (مرتين ورا بعض) بنستنى 1.2 ثانية بدل 5. ولو notify 2002 جت قبل الرد نكمّل على طول.
  final Map<int, List<int>> _looseLat = {};
  final Map<int, int> _looseSilent = {};
  final Map<int, int> _looseSentAt = {};
  Duration looseWaitFor(int req) => gmLooseWait(lat: _looseLat[req] ?? const [], silent: _looseSilent[req] ?? 0);

  /// chapply: notify 2002 (القايمة اتغيرت) — لو في طلب تعديل مستني رد، نعتبره وصل ونكمّل
  void _looseNotify(int type) {
    if (type != 2002) return;
    for (final r in kGmListEditReqs) {
      final c = _wait[r];
      if (c != null && !c.isCompleted && _looseSentAt.containsKey(r)) {
        _wait.remove(r);
        AppLog.add('STB', 'notify 2002 قبل رد $r — بكمّل على طول');
        c.complete(GmPacket(r, 0, const [], viaNotify: true));
      }
    }
  }

  Future<void> _sendLoose(int req, Map<String, dynamic> f) async {
    final w = looseWaitFor(req);
    final sw = Stopwatch()..start();
    _looseSentAt[req] = DateTime.now().millisecondsSinceEpoch;
    try {
      final r = await send(req, f, timeout: w, viaNotifyTag: true);
      if (r != kGmViaNotify) {
        final l = _looseLat[req] ??= [];
        l.add(sw.elapsedMilliseconds);
        if (l.length > 10) l.removeAt(0);
        _looseSilent[req] = 0;
      }
    } on TimeoutException {
      _looseSilent[req] = (_looseSilent[req] ?? 0) + 1;
      AppLog.add('STB', 'no reply to $req بعد ${w.inMilliseconds}ms (normal for G-MScreen) — continuing');
    } finally {
      _looseSentAt.remove(req);
    }
  }
}

/// chapply: سلسلة الفتح بتاعة G-MScreen لما تبويب القنوات يتفتح (قراية بس)
const List<int> kGmOpenSeq = [23, 16, 20, 22, 24, 15, 12];

/// ChannelNum من رد (15 أو 14). 0 = مش جاي
int gmChannelNum(dynamic r) {
  final m = GmClient.first(r);
  return int.tryParse('${m['ChannelNum'] ?? ''}') ?? 0;
}

/// رد 16: cur_channel_list_type > 0 = الريسيفر فاتح على قايمة مفضلة (0 = كل القنوات)
bool gmFavListType(dynamic r) {
  final m = GmClient.first(r);
  final v = int.tryParse('${m['cur_channel_list_type'] ?? ''}');
  return v != null && v > 0;
}

/// chapply: الطلبات اللي بتغيّر قايمة القنوات (أسامي، مسح، قفل، نقل) — 2002 بتيجي بعدها
const Set<int> kGmListEditReqs = {1001, 1002, 1003, 1005};
const Object kGmViaNotify = Object();

/// chapply: مدة الانتظار لطلب «loose»: ×3 من أبطأ رد اتشاف + 0.4 ثانية (بين 1.5 و5 ثواني)،
/// ولو الطلب ده مبيردش (مرتين ورا بعض ومفيش رد قبل كده) 1.2 ثانية، وأول مرة خالص 5 ثواني زي الأول
Duration gmLooseWait({required List<int> lat, required int silent}) {
  if (lat.isNotEmpty) {
    final mx = lat.reduce(max);
    return Duration(milliseconds: (mx * 3 + 400).clamp(1500, 5000));
  }
  if (silent >= 2) return const Duration(milliseconds: 1200);
  return const Duration(seconds: 5);
}

/// إعدادات الترددة اللي بنقيس عليها (نفس حقول DataConvertLockTpSettingInfo)
class FinderCfg {
  final String satName;
  final double angle; // بالدرجات
  final int dir; // 0 = شرق، 1 = غرب
  final int freq; // MHz
  final int sym; // kS/s
  final int pol; // 0 = H، 1 = V
  final int lnbType, lnbPower, k22, diseqc; // أرقام من القوايم اللي تحت
  const FinderCfg({this.satName = 'Nilesat', this.angle = 7.0, this.dir = 1, this.freq = 0, this.sym = 27500, this.pol = 0, this.lnbType = 0, this.lnbPower = 0, this.k22 = 0, this.diseqc = 0});
  FinderCfg copyWith({String? satName, double? angle, int? dir, int? freq, int? sym, int? pol, int? lnbType, int? lnbPower, int? k22, int? diseqc}) => FinderCfg(
      satName: satName ?? this.satName, angle: angle ?? this.angle, dir: dir ?? this.dir, freq: freq ?? this.freq, sym: sym ?? this.sym, pol: pol ?? this.pol,
      lnbType: lnbType ?? this.lnbType, lnbPower: lnbPower ?? this.lnbPower, k22: k22 ?? this.k22, diseqc: diseqc ?? this.diseqc);
  Map<String, dynamic> toJson() => {'satName': satName, 'angle': angle, 'dir': dir, 'freq': freq, 'sym': sym, 'pol': pol, 'lnbType': lnbType, 'lnbPower': lnbPower, 'k22': k22, 'diseqc': diseqc};
  static FinderCfg fromJson(Map m) {
    int i(String k, int d) => int.tryParse('${m[k] ?? ''}') ?? d;
    return FinderCfg(satName: '${m['satName'] ?? 'Nilesat'}', angle: double.tryParse('${m['angle'] ?? ''}') ?? 7.0, dir: i('dir', 1), freq: i('freq', 0), sym: i('sym', 27500), pol: i('pol', 0),
        lnbType: i('lnbType', 0), lnbPower: i('lnbPower', 0), k22: i('k22', 0), diseqc: i('diseqc', 0));
  }
}

// نفس القوايم اللي في G-MScreen (res/values/arrays.xml) — الريسيفر بياخد النص والرقم الاتنين
const kLnbTypes = ['Universal', '9750/10750', '5150/5750', '5750/5150', 'Unicable A', 'Unicable B', 'Unicable C', 'Unicable D', '05150', '05750', '09750', '10600', '10700', '10750'];
const kLnbPowers = ['13V/18V', '13V', '18V', '0V'];
const k22kModes = ['Off', 'On', 'Auto'];
const kDiseqcModes = ['None', 'LNB1', 'LNB2', 'LNB3', 'LNB4', 'Burst A', 'Burst B', 'Auto'];

/// أشهر الأقمار اللي بتتشاف من مصر (الزاوية + الاتجاه)
const kSatPresets = <(String, double, int)>[
  ('Nilesat 7°W', 7.0, 1),
  ('Eutelsat 8°W', 8.0, 1),
  ('Badr / Arabsat 26°E', 26.0, 0),
  ('Es\'hailSat 25.5°E', 25.5, 0),
  ('Arabsat 30.5°E', 30.5, 0),
  ('Hotbird 13°E', 13.0, 0),
  ('Turksat 42°E', 42.0, 0),
  ('Yahsat 52.5°E', 52.5, 0),
];

String _idx(List<String> l, int i) => l[i.clamp(0, l.length - 1)];

Map<String, dynamic> gmFinderLockFields(FinderCfg c) => {
      'sat_angle': GmNum((c.angle * 10).round()),
      'sat_direction': GmNum(c.dir),
      'cur_tuned_freq': GmNum(c.freq),
      'request_sym': GmNum(c.sym),
      'vertical_polor': GmNum(c.pol),
      'lnb_type_string': _idx(kLnbTypes, c.lnbType),
      'lnb_type_index': GmNum(c.lnbType.clamp(0, kLnbTypes.length - 1)),
      'lnb_power_string': _idx(kLnbPowers, c.lnbPower),
      'lnb_power_index': GmNum(c.lnbPower.clamp(0, kLnbPowers.length - 1)),
      '22K_string': _idx(k22kModes, c.k22),
      '22K_index': GmNum(c.k22.clamp(0, k22kModes.length - 1)),
      'diseqc10_string': _idx(kDiseqcModes, c.diseqc),
      'diseqc10_index': GmNum(c.diseqc.clamp(0, kDiseqcModes.length - 1)),
    };

/// رد 403: G-MScreen بيقرا "strength" و"quality" (0–100) ويعرضهم %
SignalReading gmParseSq(dynamic r) {
  Map? m;
  if (r is List && r.isNotEmpty && r.first is Map) m = r.first as Map;
  if (r is Map) m = r;
  if (m == null) return const SignalReading();
  double? v(String k) {
    final d = double.tryParse('${m![k] ?? ''}');
    return d?.clamp(0, 100).toDouble();
  }

  return SignalReading(strength: v('strength'), quality: v('quality'));
}

/// الترددة من بيانات القناة (لو الريسيفر بيبعتها في قايمة القنوات)
FinderCfg? finderFromChannel(FinderCfg base, Map<String, dynamic> raw) {
  int? n(List<String> ks) {
    for (final k in ks) {
      final x = int.tryParse('${raw[k] ?? ''}'.trim());
      if (x != null && x > 0) return x;
    }
    return null;
  }

  final f = n(['Freq', 'Frequency', 'TpFreq']);
  if (f == null) return null;
  var sr = n(['SR', 'SymbolRate', 'Sym']) ?? base.sym;
  if (sr > 100000) sr = sr ~/ 1000; // لو جاي بالـS/s
  final pv = '${raw['POL'] ?? raw['Polar'] ?? raw['Pol'] ?? ''}'.trim().toUpperCase();
  final pol = pv.startsWith('V') || pv == '1' ? 1 : (pv.startsWith('H') || pv == '0' ? 0 : base.pol);
  return base.copyWith(freq: f > 100000 ? f ~/ 1000 : f, sym: sr, pol: pol);
}

/// 1003 = قفل/فتح (بيقلب الحالة) — زي G-MScreen: TvState في أول عنصر بس
Map<String, dynamic> gmLockFields(List<StbChannel> list) => {
      'array': [
        for (var k = 0; k < list.length; k++) {if (k == 0) 'TvState': list.first.radio ? '1' : '0', 'ProgramId': list[k].id}
      ],
      'TotalNum': '${list.length}',
    };

Map<String, dynamic> gmRenameFields(StbChannel c, String name) => {
      'array': [
        {'TvState': c.radio ? '1' : '0', 'ProgramId': c.id, 'ProgramName': name}
      ]
    };

Map<String, dynamic> gmDeleteFields(List<StbChannel> list) => {
      'TvState': list.isNotEmpty && list.first.radio ? '1' : '0',
      'array': [
        for (final c in list) {'ProgramId': c.id}
      ],
      'TotalNum': '${list.length}',
    };

Map<String, dynamic> gmSleepFields(int minutes) => minutes <= 0 ? {'SleepSwitch': '0'} : {'SleepSwitch': '1', 'SleepTime': '$minutes'};

/// بيسمع إعلانات الريسيفرات على UDP 25860 (الريسيفر هو اللي بيبعت، مش إحنا)
Future<Map<String, StbInfo>> discoverReceivers({Duration wait = const Duration(seconds: 6)}) async {
  final found = <String, StbInfo>{};
  RawDatagramSocket? s;
  try {
    await Native.multicastLock(true);
    s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, kStbDiscoveryPort, reuseAddress: true);
    s.broadcastEnabled = true;
    final sub = s.listen((e) {
      if (e != RawSocketEvent.read) return;
      final d = s!.receive();
      if (d == null) return;
      AppLog.add('STB', 'udp ${d.address.address} ${d.data.length}B');
      final i = gmParseLoginBlock(d.data);
      if (i != null) found[d.address.address] = i;
    });
    await Future.delayed(wait);
    await sub.cancel();
  } catch (e) {
    AppLog.add('STB', 'discovery error $e');
  } finally {
    s?.close();
    await Native.multicastLock(false);
  }
  return found;
}


// ======== كاست + مؤقتات بطريقة G-MScreen (من قراءة كود التطبيق الرسمي 1.0.22176) ========
int gmMediaTypeFor(String mime) => mime.startsWith('image') ? 1 : mime.startsWith('audio') ? 2 : 0;

/// JsonParser.serialize حالة 1063 (DataConvertCastPlayModel): الأرقام بتتبعت أرقام مش نص
Map<String, dynamic> gmCastFields(int mediaType, int action, String url, int seekMs) => {
      'mediaType': GmNum(mediaType),
      'actionCode': GmNum(action),
      'url': url,
      'seekTime': GmNum(seekMs),
    };

class GmCastInfo {
  final int mediaType, state, currentMs, totalMs;
  final String title, url;
  GmCastInfo(this.mediaType, this.state, this.currentMs, this.totalMs, this.title, this.url);
  String get stateName => const {0: 'PLAYING', 1: 'PAUSED_PLAYBACK', 2: 'STOPPED', 3: 'NO_MEDIA_PRESENT'}[state] ?? '$state';
}

/// JsonParser.parse النوع 35 (رد طلب 31)
GmCastInfo? gmParseCastInfo(dynamic r) {
  final m = GmClient.first(r);
  if (m.isEmpty) return null;
  int i(String k, int d) => int.tryParse('${m[k] ?? ''}') ?? d;
  return GmCastInfo(i('mediaType', -1), i('stateCode', 3), i('currentTime', 0), i('totalTime', 0), '${m['title'] ?? ''}', '${m['url'] ?? ''}');
}

class GmTimer {
  final int index; // ترتيبه في قايمة الريسيفر
  final String programId, programName;
  final int month, day, startH, startM, endH, endM; // endH ممكن تبقى 24+ لو بيخلص تاني يوم
  final int repeat; // 0 مرة، 1 يومي، 2 أسبوعي، 3 أيام الشغل، 4 الويك إند
  final int status; // bit 2 = تسجيل، bit 8 = يقفل الريسيفر بعده
  final int eventId;
  const GmTimer({this.index = 0, required this.programId, this.programName = '', required this.month, required this.day, required this.startH, required this.startM, required this.endH, required this.endM, this.repeat = 0, this.status = 0, this.eventId = 0});
  bool get record => status & 2 == 2;
  bool get standby => status & 8 == 8;
  GmTimer copyWithIndex(int i) => GmTimer(index: i, programId: programId, programName: programName, month: month, day: day, startH: startH, startM: startM, endH: endH, endM: endM, repeat: repeat, status: status, eventId: eventId);
}

const kTimerRepeats = ['مرة واحدة', 'يومي', 'أسبوعي', 'أيام الشغل', 'الويك إند'];

/// JsonParser.serialize حالة 1020-1023 (DataConvertTimeModel) — كله نص
Map<String, String> gmTimerFields(GmTimer t) => {
      'TimerIndex': '${t.index}',
      'TimerProgramId': t.programId,
      'TimerMonth': '${t.month}',
      'TimerDay': '${t.day}',
      'TimerStartHour': '${t.startH}',
      'TimerStartMin': '${t.startM}',
      'TimerEndHour': '${t.endH}',
      'TimerEndMin': '${t.endM}',
      'TimerRepeat': '${t.repeat}',
      'TimerStatus': '${t.status}',
      'TimerEventID': '${t.eventId}',
    };

/// JsonParser.parse النوع 1 (رد طلب 1) — الترتيب هو رقم المؤقت
List<GmTimer> gmParseTimers(dynamic r) {
  final out = <GmTimer>[];
  if (r is! List) return out;
  var k = 0;
  for (final e in r) {
    if (e is! Map) continue;
    int i(String key) => int.tryParse('${e[key] ?? ''}') ?? 0;
    out.add(GmTimer(
        index: k++,
        programId: '${e['TimerProgramSatTpId'] ?? e['TimerProgramId'] ?? ''}',
        programName: '${e['TimerProgramName'] ?? ''}',
        month: i('TimerMonth'),
        day: i('TimerDay'),
        startH: i('TimerStartHour'),
        startM: i('TimerStartMin'),
        endH: i('TimerEndHour'),
        endM: i('TimerEndMin'),
        repeat: i('TimerRepeat'),
        status: i('TimerStatus'),
        eventId: i('TimerEventID')));
  }
  return out;
}

/// JsonParser.parse النوع 9 (رد طلب 11)
DateTime? gmParseStbTime(dynamic r) {
  final m = GmClient.first(r);
  int? i(String k) => int.tryParse('${m[k] ?? ''}');
  final y = i('StbYear'), mo = i('StbMonth'), d = i('StbDay');
  if (y == null || mo == null || d == null || y < 2000) return null;
  return DateTime(y, mo, d, i('StbHour') ?? 0, i('StbMin') ?? 0);
}


// ---------------- المؤقتات ----------------
({String? url, String? err}) gmStreamFromReply(dynamic r, String host) {
  Map m = const {};
  if (r is List && r.isNotEmpty && r.first is Map) m = r.first as Map;
  if (r is Map) m = r;
  String? url;
  if (m['url'] != null && '${m['url']}'.trim().isNotEmpty) url = '${m['url']}'.trim();
  final succ = int.tryParse('${m['success'] ?? ''}');
  if (url == null) {
    for (final v in m.values) {
      final t = '$v';
      if (t.startsWith('rtsp://') || t.startsWith('http')) {
        url = t;
        break;
      }
    }
  }
  url ??= RegExp(r'(rtsp|https?)://[^"\s<]+').firstMatch(r is String ? r : jsonEncode(r))?.group(0);
  if (succ != null && succ != 1 && url == null) {
    final em = '${m['errormsg'] ?? ''}'.trim();
    return (url: null, err: em.isEmpty ? 'الريسيفر رفض يدي رابط البث (كود $succ)' : 'الريسيفر قال: $em');
  }
  if (url == null) return (url: null, err: null);
  return (url: fixStbStreamUrl(url, host), err: null);
}

/// hd1: قرار الاتصال بالريسيفر — الريسيفر بيقبل اتصال واحد بس من الموبايل
/// 'self' = الاتصال ده مفتوح • 'peer' = استخدم الاتصال المفتوح التاني (نفس الريسيفر) • 'connect' = افتح اتصال جديد
String gmPickSession({required bool selfConnected, required bool activeIsOther, required bool activeConnected, required bool sameHost}) {
  if (selfConnected) return 'self';
  if (activeIsOther && activeConnected && sameHost) return 'peer';
  return 'connect';
}

/// hd1: الريسيفر قال «مشغول» وقت الدخول → 'retry' (جرب تاني) • 'own' (اتصال قديم من التطبيق ده) • 'other' (موبايل/تطبيق تاني)
/// ownRecent = التطبيق كان عنده اتصال مفتوح أو اتقفل من قريب (الريسيفر بياخد ثواني لحد ما يفضّي المكان) أو عملية شغالة
String gmBusyAction({required bool ownRecent, required int tries, int maxTries = 3}) {
  if (ownRecent && tries < maxTries) return 'retry';
  return ownRecent ? 'own' : 'other';
}

class EmptyCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;
  const EmptyCard({super.key, required this.icon, required this.title, required this.body, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Card2(
      pad: const EdgeInsets.fromLTRB(16, 20, 16, 18),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: kGold.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kGold.withValues(alpha: 0.28)),
            ),
            child: Icon(icon, size: 25, color: kGold),
          ),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white), textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(body, style: const TextStyle(fontSize: 11.5, color: kMuted, height: 1.5), textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(action!, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ================= الهيكل =================

class RemoteKey extends StatefulWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback onTap;
  final Color? color;
  final Color? fg;
  final double size;
  final double? width;
  final bool repeat;
  final bool circle;
  final VoidCallback? onLong;
  final String? sub;
  final double? fs;
  const RemoteKey({
    super.key,
    this.label,
    this.icon,
    required this.onTap,
    this.color,
    this.fg,
    this.size = 54,
    this.width,
    this.repeat = false,
    this.circle = true,
    this.onLong,
    this.sub,
    this.fs,
  });
  @override
  State<RemoteKey> createState() => _RemoteKeyState();
}

class _RemoteKeyState extends State<RemoteKey> {
  bool down = false;
  Timer? _rep;

  void _fire() {
    buzz();
    widget.onTap();
  }

  void _start() {
    setState(() => down = true);
    _fire();
    if (widget.repeat) {
      _rep = Timer(const Duration(milliseconds: 450), () {
        _rep = Timer.periodic(const Duration(milliseconds: 160), (_) => _fire());
      });
    }
  }

  void _end() {
    _rep?.cancel();
    _rep = null;
    if (mounted) setState(() => down = false);
  }

  @override
  void dispose() {
    _rep?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bg = widget.color ?? kSurface2;
    final w = widget.width ?? widget.size;
    return Padding(
      padding: const EdgeInsets.all(4),
      child: GestureDetector(
        onTapDown: (_) => widget.onLong == null ? _start() : setState(() => down = true),
        onTapUp: (_) {
          if (widget.onLong != null) _fire();
          _end();
        },
        onTapCancel: _end,
        onLongPress: widget.onLong == null
            ? null
            : () {
                if (Settings.i.haptics) HapticFeedback.mediumImpact();
                widget.onLong!();
              },
        child: AnimatedScale(
          scale: down ? 0.90 : 1,
          duration: const Duration(milliseconds: 80),
          child: Container(
            width: w,
            height: widget.size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: down ? Color.lerp(bg, Colors.white, 0.15) : bg,
              shape: widget.circle && widget.width == null ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: widget.circle && widget.width == null ? null : BorderRadius.circular(widget.size / 2),
              border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
              boxShadow: down ? const [] : const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 3))],
            ),
            child: widget.icon != null
                ? Icon(widget.icon, color: widget.fg ?? Colors.white, size: widget.size * 0.44)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(widget.label ?? '', style: TextStyle(color: widget.fg ?? Colors.white, fontWeight: FontWeight.w700, fontSize: widget.fs ?? widget.size * 0.26)),
                      if (widget.sub != null) Text(widget.sub!, style: const TextStyle(color: Colors.white60, fontSize: 8, height: 1)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class DPad extends StatelessWidget {
  final void Function(int key) onKey;
  final double size;
  const DPad({super.key, required this.onKey, this.size = 236});

  Widget _arrow(IconData i, int k, Alignment a) => Align(
        alignment: a,
        child: RemoteKey(icon: i, onTap: () => onKey(k), color: Colors.transparent, size: size * 0.27, repeat: true),
      );

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(colors: [Color(0xFF2A2F39), Color(0xFF1A1D24)], radius: 0.75),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1.5),
              boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 18, offset: Offset(0, 8))],
            ),
          ),
          _arrow(Icons.keyboard_arrow_up_rounded, K.up, Alignment.topCenter),
          _arrow(Icons.keyboard_arrow_down_rounded, K.down, Alignment.bottomCenter),
          _arrow(Icons.keyboard_arrow_left_rounded, K.left, Alignment.centerLeft),
          _arrow(Icons.keyboard_arrow_right_rounded, K.right, Alignment.centerRight),
          Center(
            child: RemoteKey(
              label: 'OK',
              onTap: () => onKey(K.ok),
              size: size * 0.38,
              color: kGold,
              fg: const Color(0xFF1A1405),
            ),
          ),
        ],
      ),
    );
  }
}

class RemoteControl extends StatefulWidget {
  final void Function(int key) onKey;
  final VoidCallback? onRecallLong;
  const RemoteControl({super.key, required this.onKey, this.onRecallLong});
  @override
  State<RemoteControl> createState() => _RemoteControlState();
}

class _RemoteControlState extends State<RemoteControl> {
  bool more = false;
  bool nums = false;

  void Function(int) get onKey => widget.onKey;

  Widget _k(String t, int k,
          {IconData? icon, Color? color, Color? fg, double h = 32, double w = 64, double? fs, VoidCallback? onLong, String? sub, bool repeat = false}) =>
      RemoteKey(label: t, icon: icon, onTap: () => onKey(k), onLong: onLong, color: color, fg: fg, size: h, width: w, fs: fs, sub: sub, repeat: repeat);

  Widget _row(List<Widget> c, {MainAxisAlignment a = MainAxisAlignment.spaceEvenly}) => Row(mainAxisAlignment: a, children: c);

  Widget _tall(Widget top, Widget bottom) => Container(
        decoration: BoxDecoration(color: kSurface2, borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.white.withValues(alpha: 0.07))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [top, bottom]),
      );

  @override
  Widget build(BuildContext context) {
    const dark = Colors.transparent;
    return LayoutBuilder(
      builder: (context, box) => SizedBox(
        width: box.maxWidth,
        height: box.maxHeight,
        child: FittedBox(
          fit: BoxFit.contain,
          child: Container(
            width: 320,
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF1C2028), Color(0xFF121419)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
              borderRadius: BorderRadius.circular(34),
              border: Border.all(color: kLine),
              boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 20, offset: Offset(0, 8))],
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _row([
                    _k('', K.power, icon: Icons.power_settings_new_rounded, color: const Color(0xFF8E2B2B), w: 66),
                    _k('', K.mute, icon: Icons.volume_off_rounded, w: 66),
                  ], a: MainAxisAlignment.spaceBetween),
                  _row([
                    RemoteKey(icon: Icons.play_arrow_rounded, onTap: () => onKey(K.pause), onLong: () => onKey(K.play), size: 38, width: 64),
                    RemoteKey(label: 'USB/■', onTap: () => onKey(K.usb), onLong: () => onKey(K.stop), size: 38, width: 64, fs: 9),
                    _k('', K.record, icon: Icons.fiber_manual_record_rounded, fg: kBad, h: 38, w: 64),
                    _k('INFO', K.info, h: 38, w: 64, fs: 9),
                  ]),
                  _row([
                    _k('', K.prev, icon: Icons.skip_previous_rounded, color: const Color(0xFFD64545), fg: Colors.white, h: 38, w: 64),
                    _k('', K.next, icon: Icons.skip_next_rounded, color: const Color(0xFF3FAE5A), fg: Colors.white, h: 38, w: 64),
                    _k('', K.rew, icon: Icons.fast_rewind_rounded, color: const Color(0xFFE2B33C), fg: Colors.white, h: 38, w: 64),
                    _k('', K.ff, icon: Icons.fast_forward_rounded, color: const Color(0xFF3F7FD6), fg: Colors.white, h: 38, w: 64),
                  ]),
                  _row([
                    _k('FAV', K.fav, fg: kGold, h: 36, w: 62, fs: 9),
                    _k('SAT', K.sat, h: 36, w: 62, fs: 9),
                  ], a: MainAxisAlignment.spaceBetween),
                  DPad(onKey: onKey, size: 190),
                  _row([
                    _k('MENU', K.menu, h: 36, w: 62, fs: 8),
                    _k('EXIT', K.exit, h: 36, w: 62, fs: 8),
                  ], a: MainAxisAlignment.spaceBetween),
                  _row([
                    _tall(
                      RemoteKey(label: 'SUBTITLE', onTap: () => onKey(K.subtitle), color: dark, size: 38, width: 66, fs: 7),
                      RemoteKey(label: 'TXT', onTap: () => onKey(K.teletext), color: dark, size: 38, width: 66, fs: 9),
                    ),
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      RemoteKey(label: 'RECALL', onTap: () => onKey(K.recall), onLong: widget.onRecallLong, size: 46, width: 84, fs: 9),
                      _k('AUDIO', K.audio, h: 38, w: 84, fs: 9),
                    ]),
                    _tall(
                      RemoteKey(icon: Icons.add_rounded, onTap: () => onKey(K.pageUp), color: dark, size: 38, width: 62, repeat: true),
                      RemoteKey(icon: Icons.remove_rounded, onTap: () => onKey(K.pageDown), color: dark, size: 38, width: 62, repeat: true),
                    ),
                  ]),
                  if (nums) ...[
                    for (final r in const [
                      [1, 2, 3],
                      [4, 5, 6],
                      [7, 8, 9],
                    ])
                      _row([for (final n in r) _k('$n', K.digit(n), h: 38, w: 80, fs: 14)]),
                    _row([
                      _k('EPG', K.epg, h: 38, w: 80, fs: 10),
                      _k('0', K.digit(0), h: 38, w: 80, fs: 14),
                      _k('TV/RADIO', K.tvRadio, h: 38, w: 80, fs: 8),
                    ]),
                  ],
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => nums = !nums),
                            child: Container(
                              height: 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: nums ? kGold : kLine)),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(nums ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 20, color: nums ? kGold : kMuted),
                                  Text(' 123', style: TextStyle(color: nums ? kGold : kMuted, fontSize: 13, fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => more = !more),
                            child: Container(
                              height: 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: more ? kGold : kLine)),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(more ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 20, color: more ? kGold : kMuted),
                                  Text(' MORE', style: TextStyle(color: more ? kGold : kMuted, fontSize: 13, fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (more)
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        _k('VOL−', K.volDown, h: 36, w: 66, fs: 9, repeat: true),
                        _k('VOL+', K.volUp, h: 36, w: 66, fs: 9, repeat: true),
                        _k('CH−', K.chDown, h: 36, w: 66, fs: 9),
                        _k('CH+', K.chUp, h: 36, w: 66, fs: 9),
                        _k('SLEEP', K.sleep, h: 36, w: 66, fs: 8),
                        _k('TIMER', K.timer, h: 36, w: 66, fs: 8),
                        _k('RES', K.resolution, h: 36, w: 66, fs: 9),
                        _k('F1', K.f1, h: 36, w: 66, fs: 9),
                        _k('F2', K.f2, h: 36, w: 66, fs: 9),
                        _k('LIVE', K.pauseLive, h: 36, w: 66, fs: 9),
                        _k('FIND', K.find, h: 36, w: 66, fs: 9),
                        _k('HOME', K.home, h: 36, w: 66, fs: 9),
                        _k('', K.red, color: const Color(0xFFD64545), h: 30, w: 66),
                        _k('', K.green, color: const Color(0xFF3FAE5A), h: 30, w: 66),
                        _k('', K.yellow, color: const Color(0xFFE2B33C), h: 30, w: 66),
                        _k('', K.blue, color: const Color(0xFF3F7FD6), h: 30, w: 66),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String libSub(LibFile f) {
  final p = <String>[if (Settings.i.showFileName) f.file];
  if (f.isChannels) {
    if (f.chips.isNotEmpty) p.add(f.chips.first.replaceFirst('معالج ', ''));
    if (f.satsAr.isNotEmpty) p.add(f.satsAr);
    if (f.langAr.isNotEmpty) p.add(f.langAr);
    if (f.religionAr.isNotEmpty) p.add(f.religionAr);
  } else {
    if (f.chipsetGroup.isNotEmpty) p.add(f.chipsetGroup);
    p.add(sizeAr(f.sizeBytes));
  }
  return p.join(' · ');
}

Widget libRow(BuildContext context, LibFile f, {VoidCallback? onTap}) {
  final col = f.isChannels ? kGold : kInfo;
  return Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Material(
      color: kSurface,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap ?? () => openLibSheet(context, f),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(13), border: Border.all(color: Colors.white.withValues(alpha: 0.06))),
          child: Row(
            children: [
              Container(
                width: 29,
                height: 29,
                decoration: BoxDecoration(color: col.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(9), border: Border.all(color: Colors.white.withValues(alpha: 0.05))),
                child: Icon(f.isChannels ? Icons.insert_drive_file_rounded : Icons.memory_rounded, size: 15, color: col),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.displayName.isEmpty ? f.file : f.displayName,
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 1),
                    Text(libSub(f), style: const TextStyle(fontSize: 8.5, color: kMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(color: col.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(5)),
                child: Text(f.isChannels ? 'قنوات' : 'سوفت', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: col)),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_left_rounded, size: 14, color: kGold),
            ],
          ),
        ),
      ),
    ),
  );
}

/// أول بايت مش فراغ = {  → ملف JSON (sdx/chl)
bool _libIsJson(Uint8List b) {
  var i = 0;
  while (i < b.length && (b[i] == 0x20 || b[i] == 0x0A || b[i] == 0x0D || b[i] == 0x09)) {
    i++;
  }
  return i < b.length && b[i] == 0x7B;
}

String _libFileName(LibFile f) => f.file.isNotEmpty ? f.file : (f.displayName.isEmpty ? 'a2r-file' : f.displayName);

/// يفتح الملف في المحرر المناسب: LG TLL • محرر ملفات القنوات (.sdx/.chl) • محرر db15.
/// لو النوع مالوش محرر بيقول كده بصراحة بدل زرار فاضي.
Future<void> openLibInEditor(BuildContext c, LibFile f) async {
  final Uint8List bytes;
  try {
    bytes = await Library.i.readFile(f);
  } on LibError catch (e) {
    if (c.mounted) snack(c, e.msg);
    return;
  } catch (e) {
    if (c.mounted) snack(c, 'مش قادر أقرا الملف: $e');
    return;
  }
  if (!c.mounted) return;
  final name = _libFileName(f);
  if (name.toUpperCase().endsWith('.TLL') || TllFile.looksLike(bytes)) {
    await Navigator.push(c, MaterialPageRoute(builder: (_) => TllPage(initialBytes: bytes, initialName: name)));
    return;
  }
  var binOk = false;
  try {
    binOk = BinFile.open(bytes).ok;
  } catch (_) {
    binOk = false;
  }
  var cdxOk = false;
  try {
    cdxOk = CdxFile.open(bytes).file != null;
  } catch (_) {
    cdxOk = false;
  }
  if (!_libIsJson(bytes) && !binOk && !cdxOk) {
    snack(c, 'النوع ده مفيش له محرر في النسخة دي (${f.isChannels ? 'قنوات' : 'سوفت'}) — تقدر تحفظه على الموبايل أو تشاركه.');
    return;
  }
  EditorHandoff.open(bytes, name);
  await Navigator.push(c, MaterialPageRoute(builder: (_) => const EditorPage()));
}

/// مشاركة الملف نفسه (البايتات) على واتساب أو أي تطبيق تاني
Future<void> shareLibFile(BuildContext c, LibFile f) async {
  final Uint8List bytes;
  try {
    bytes = await Library.i.readFile(f);
  } on LibError catch (e) {
    if (c.mounted) snack(c, e.msg);
    return;
  } catch (e) {
    if (c.mounted) snack(c, 'مش قادر أقرا الملف: $e');
    return;
  }
  final name = _libFileName(f);
  try {
    final dir = await getTemporaryDirectory();
    final out = File('${dir.path}/$name');
    await out.writeAsBytes(bytes);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(out.path, mimeType: 'application/octet-stream', name: name)],
      subject: name,
    ));
  } catch (e) {
    if (c.mounted) snack(c, 'المشاركة مش شغالة: $e');
  }
}

void openLibSheet(BuildContext context, LibFile f) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: kSurface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: Text(f.displayName.isEmpty ? f.file : f.displayName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white))),
                Pill(f.isChannels ? 'قنوات' : 'سوفت', on: true, tint: f.isChannels ? kGold : kInfo),
              ],
            ),
            if (f.labelAr.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(f.labelAr, style: const TextStyle(fontSize: 11.5, color: kMuted)),
            ],
            const SizedBox(height: 12),
            if (f.models.isNotEmpty) ...[
              const Hdr('الموديلات'),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final m in f.models) Pill(m)]),
              const SizedBox(height: 10),
            ],
            if (f.chips.isNotEmpty) ...[
              const Hdr('المعالجات والبوارد'),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final m in f.chips) Pill(m)]),
              const SizedBox(height: 10),
            ],
            Card2(
              color: kSurface2,
              child: Column(
                children: [
                  _kv('اسم الملف', f.file, ltr: true),
                  _kv('الحجم', sizeAr(f.sizeBytes)),
                  if (f.date.isNotEmpty) _kv('التاريخ', f.date, ltr: true),
                  if (f.satsAr.isNotEmpty) _kv('القمر', f.satsAr),
                  if (f.religionAr.isNotEmpty) _kv('المحتوى', f.religionAr),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Hdr('بصمة الملف (sha256)'),
            const SizedBox(height: 4),
            SelectableText(
              f.sha256.isEmpty ? 'مش مسجل' : f.sha256,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 9, color: kMuted, fontFamily: 'monospace', height: 1.4),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => openLibInEditor(c, f),
                    child: const Text('المحرر', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () async {
                      try {
                        await Library.i.saveOut(f);
                        if (c.mounted) snack(c, 'الملف اتحفظ');
                      } on LibError catch (e) {
                        if (c.mounted) snack(c, e.msg);
                      } catch (e) {
                        if (c.mounted) snack(c, 'مش عارف أحفظ الملف: $e');
                      }
                    },
                    child: const Text('حفظ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => shareLibFile(c, f),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.share_rounded, size: 15),
                        SizedBox(width: 5),
                        Text('مشاركة', style: TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _kv(String k, String v, {bool ltr = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(k, style: const TextStyle(fontSize: 10.5, color: kMuted)),
          const Spacer(),
          Text(v, textDirection: ltr ? TextDirection.ltr : TextDirection.rtl, style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600)),
        ],
      ),
    );

// ================= المكتبة =================

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final TextEditingController _q = TextEditingController();
  String _kind = 'all';
  final Set<String> _chips = <String>{};
  String _err = '';
  String _stage = '';
  double? _frac;
  bool _busy = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    if (_busy) return;
    setState(() => _err = '');
    PlatformFile? picked;
    try {
      picked = await FilePicker.pickFile(
        dialogTitle: 'اختار ملف مكتبة A2R-SAT (zip)',
        type: FileType.custom,
        allowedExtensions: const ['zip'],
      );
    } catch (e) {
      setState(() => _err = 'مش عارف أفتح مستعرض الملفات: $e');
      return;
    }
    if (picked == null) return;
    setState(() {
      _busy = true;
      _stage = 'بنبدأ';
      _frac = null;
    });
    try {
      await Library.i.importZip(picked, (s, f) {
        if (mounted) {
          setState(() {
            _stage = s;
            _frac = f;
          });
        }
      });
      if (mounted) {
        snack(context, 'تم الاستيراد: ${Library.i.files.length} ملف (${sizeAr(Library.i.totalBytes)})');
      }
    } on LibError catch (e) {
      if (mounted) setState(() => _err = e.msg);
    } catch (e) {
      if (mounted) setState(() => _err = 'حصلت مشكلة وأنا بستورد: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<LibFile> _shown() {
    final q = _q.text.trim().toLowerCase();
    return Library.i.files.where((f) {
      if (_kind == 'channels' && !f.isChannels) return false;
      if (_kind == 'firmware' && f.isChannels) return false;
      for (final c in _chips) {
        final ok = switch (c) {
          'nilesat' => f.sats == 'nilesat',
          'motor' => f.sats == 'motor',
          'other' => f.sats == 'other',
          'ar' => f.language == 'ar',
          'en' => f.language == 'en',
          'islamic' => f.religion == 'islamic',
          'christian' => f.religion == 'christian',
          _ => true,
        };
        if (!ok) return false;
      }
      if (q.isEmpty) return true;
      return f.searchBlob.contains(q);
    }).toList();
  }

  Widget _importCard() {
    final lib = Library.i;
    return Card2(
      pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Row(
        children: [
          Icon(lib.isEmpty ? Icons.folder_off_rounded : Icons.check_circle_rounded, size: 16, color: lib.isEmpty ? kMuted : kOk),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              lib.isEmpty ? 'المكتبة فاضية · استورد ملف zip من الموبايل' : 'المكتبة مستوردة وشغالة أوفلاين · مفيش نت مطلوب',
              style: const TextStyle(fontSize: 10.5, color: kMuted, height: 1.35),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 32,
            child: FilledButton(
              onPressed: _busy ? null : _import,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12)),
              child: const Text('استيراد مكتبة', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressCard() {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Card2(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 9),
                Expanded(child: Text(_stage, style: const TextStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w600))),
                if (_frac != null) Text('${(_frac! * 100).round()}%', style: TextStyle(fontSize: 11, color: kGold, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: _frac, minHeight: 6, backgroundColor: kSurface2),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Library.i,
      builder: (context, _) {
        final lib = Library.i;
        if (lib.loading) return const Center(child: CircularProgressIndicator());
        final shown = _shown();
        final chipDefs = <(String, String)>[
          ('nilesat', 'نايل سات'),
          ('motor', 'موتور'),
          ('other', 'قمر تاني'),
          ('ar', 'عربي'),
          ('en', 'إنجليزي'),
          ('islamic', 'إسلامي'),
          ('christian', 'مسيحي'),
        ];
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
                child: Column(
                  children: [
                    _importCard(),
                    if (_busy) _progressCard(),
                    if (_err.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Card2(
                          color: const Color(0xFF2A1717),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline_rounded, size: 16, color: kBad),
                              const SizedBox(width: 8),
                              Expanded(child: Text(_err, style: const TextStyle(fontSize: 11, color: Color(0xFFFFC9C9), height: 1.4))),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (lib.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      EmptyCard(
                        icon: Icons.video_library_rounded,
                        title: 'مكتبة الملفات لسه فاضية',
                        body: 'نزّل ملف المكتبة على الموبايل (a2r-sat-channels.zip للقنوات، أو a2r-sat-firmware.zip للسوفت، أو الاتنين مع بعض)، وبعدين استورده من هنا. الملفات بتتفك جوه التطبيق وبتشتغل من غير نت.',
                        action: 'استيراد مكتبة',
                        onAction: _busy ? null : _import,
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 9, 14, 0),
                  child: Row(
                    children: [
                      Pill('الكل ${lib.files.length}', on: _kind == 'all', onTap: () => setState(() => _kind = 'all')),
                      const SizedBox(width: 6),
                      Pill('قنوات ${lib.channelCount}', on: _kind == 'channels', onTap: () => setState(() => _kind = 'channels')),
                      const SizedBox(width: 6),
                      Pill('سوفت ${lib.firmwareCount}', on: _kind == 'firmware', onTap: () => setState(() => _kind = 'firmware')),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                  child: TextField(
                    controller: _q,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 12),
                    decoration: InputDecoration(
                      hintText: 'دوّر بالموديل أو المعالج أو اسم الملف',
                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      suffixIcon: _q.text.isEmpty
                          ? null
                          : IconButton(icon: const Icon(Icons.close_rounded, size: 16), onPressed: () => setState(() => _q.clear())),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                  child: SizedBox(
                    height: 26,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final c in chipDefs)
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: Pill(
                              c.$2,
                              on: _chips.contains(c.$1),
                              onTap: () => setState(() {
                                if (!_chips.remove(c.$1)) _chips.add(c.$1);
                              }),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 9, 16, 7),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${shown.length} ملف من ${lib.files.length} · ${sizeAr(lib.totalBytes)}',
                          style: const TextStyle(fontSize: 9.5, color: kMuted),
                        ),
                      ),
                      if (lib.importedAt.isNotEmpty)
                        Text('آخر استيراد: ${dateAr(lib.importedAt)}', style: TextStyle(fontSize: 9.5, color: kGold)),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
                sliver: shown.isEmpty
                    ? SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: Text('مفيش ملفات بالبحث ده', style: const TextStyle(fontSize: 12, color: kMuted), textAlign: TextAlign.center),
                        ),
                      )
                    : SliverList.builder(itemCount: shown.length, itemBuilder: (c, i) => libRow(c, shown[i])),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 14)),
            ],
          ],
        );
      },
    );
  }
}

// ================= السوفتوير =================

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('مسح المكتبة؟', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: const Text('هيتشال كل الملفات المستوردة من جوه التطبيق. تقدر تستوردها تاني في أي وقت من نفس الـ zip.',
            style: TextStyle(fontSize: 12.5, color: kMuted, height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.of(c).pop(true),
            style: FilledButton.styleFrom(backgroundColor: kBad, foregroundColor: Colors.white),
            child: const Text('امسح'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await Library.i.clear();
    if (context.mounted) snack(context, 'المكتبة اتمسحت');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[Settings.i, Library.i]),
      builder: (context, _) {
        final lib = Library.i;
        final s = Settings.i;
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 16),
          children: [
            const Hdr('السجل'),
            Card2(
              child: Column(
                children: [
                  const Text('لو حاجة مش شغالة (زي قناة مش بتشتغل)، انسخ السجل وابعته — فيه رد الريسيفر على طلب البث.',
                      style: TextStyle(fontSize: 11, color: kMuted, height: 1.5)),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await AppLog.flush();
                        final txt = AppLog.lines.isEmpty ? '(السجل فاضي)' : AppLog.lines.join('\n');
                        await Clipboard.setData(ClipboardData(text: txt));
                        if (context.mounted) snack(context, 'السجل اتنسخ (${AppLog.lines.length} سطر)');
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('انسخ السجل', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Hdr('المكتبة'),
            Card2(
              child: Column(
                children: [
                  _kv('ملفات القنوات', '${lib.channelCount} ملف'),
                  _kv('ملفات السوفتوير', '${lib.firmwareCount} ملف'),
                  _kv('الحجم على الموبايل', sizeAr(lib.totalBytes)),
                  _kv('آخر استيراد', lib.importedAt.isEmpty ? 'لسه مستوردتش' : dateAr(lib.importedAt)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => kSection.value = 'library',
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('استيراد مكتبة', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: lib.isEmpty ? null : () => _confirmClear(context),
                    icon: const Icon(Icons.delete_outline_rounded, size: 17),
                    label: const Text('مسح المكتبة', style: TextStyle(fontSize: 12)),
                    style: OutlinedButton.styleFrom(foregroundColor: kBad, side: BorderSide(color: kBad.withValues(alpha: 0.5))),
                  ),
                ),
              ],
            ),
            const Hdr('ملفات الأجهزة التانية'),
            Card2(
              pad: EdgeInsets.zero,
              child: Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: Icon(Icons.live_tv_rounded, color: kGold),
                  title: const Text('محرر LG (TLL)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
                  subtitle: Text('أسماء وترتيب وإخفاء قنوات ملف LG — بيحفظ نسخة جديدة', style: TextStyle(fontSize: 10.5, color: kMuted)),
                  trailing: const Icon(Icons.chevron_left_rounded, size: 20, color: kMuted),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TllPage())),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Hdr('الصوت'),
            Card2(
              pad: EdgeInsets.zero,
              child: Material(
                color: Colors.transparent,
                child: ListTile(
                leading: Icon(Icons.record_voice_over_rounded, color: kGold),
                title: const Text('أصوات خارجية', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
                subtitle: Text('أصوات من النت تشتغل فوق صورة الريسيفر (زي تعليق مباراة)', style: TextStyle(fontSize: 10.5, color: kMuted)),
                trailing: const Icon(Icons.chevron_left_rounded, size: 20, color: kMuted),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ExtAudioPage())),
              ),
              ),
            ),
            const SizedBox(height: 8),
            const Hdr('الألوان'),
            Card2(
              pad: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('ألوان التطبيق', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
                  const SizedBox(height: 2),
                  const Text('اللون بيتغيّر على طول في كل الشاشات وبيفضل محفوظ بعد ما تقفل التطبيق.', style: TextStyle(fontSize: 10.5, color: kMuted, height: 1.4)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final p in kPals)
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              setPal(p.id);
                              buzz();
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
                              child: Column(
                                children: [
                                  Container(
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: p.a,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: kPalId == p.id ? Colors.white : Colors.transparent, width: 2),
                                    ),
                                    child: kPalId == p.id ? const Icon(Icons.check_rounded, size: 16, color: Colors.black) : null,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(p.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.visible,
                                      style: TextStyle(fontSize: 9.5, fontWeight: kPalId == p.id ? FontWeight.w800 : FontWeight.w500, color: kPalId == p.id ? Colors.white : kMuted)),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Hdr('الريموت'),
            Card2(
              pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: Material(
                color: Colors.transparent,
                child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: s.haptics,
                onChanged: (v) {
                  s.setHaptics(v);
                  buzz();
                },
                title: const Text('اهتزاز عند الضغط', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
                subtitle: const Text('كل زرار في الريموت بيهزّ خفيف', style: TextStyle(fontSize: 10, color: kMuted)),
              ),
              ),
            ),
            const Hdr('العرض'),
            Card2(
              pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: Material(
                color: Colors.transparent,
                child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: s.showFileName,
                onChanged: s.setShowFileName,
                title: const Text('إظهار اسم الملف', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
                subtitle: const Text('تحت اسم الملف في لستة المكتبة', style: TextStyle(fontSize: 10, color: kMuted)),
              ),
              ),
            ),
            const Hdr('عن التطبيق'),
            Card2(
              child: Column(
                children: [
                  _kv('الاسم', 'A2R-SAT'),
                  _kv('الإصدار', appVersion, ltr: true),
                  _kv('الشغل', 'أوفلاين بالكامل'),
                  _kv('حساب أو سيرفر', 'مفيش'),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'المكتبة اللي جوه التطبيق هي اللي انت استوردتها من الموبايل. مفيش أي اتصال بمكتبة حد تاني ولا بسيرفر.',
                style: TextStyle(fontSize: 10.5, color: kMuted, height: 1.5),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        );
      },
    );
  }
}

// ================= قنوات اتفتحت قريب (لزرار RECALL المطوّل) =================
class Recent {
  static List<({String id, String name, bool radio})> get all {
    try {
      final d = jsonDecode(Store.p.getString('rx_recent') ?? '[]');
      return [
        for (final e in (d as List))
          if (e is Map) (id: '${e['id'] ?? ''}', name: '${e['name'] ?? ''}', radio: e['radio'] == true)
      ];
    } catch (_) {
      return const [];
    }
  }

  static void add(StbChannel c) {
    final l = [ (id: c.id, name: c.name, radio: c.radio), for (final e in all) if (e.id != c.id) e ];
    Store.p.setString('rx_recent', jsonEncode([for (final e in l.take(20)) {'id': e.id, 'name': e.name, 'radio': e.radio}]));
  }
}

// ================= الرئيسية =================
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Rx.i, Library.i]),
      builder: (context, _) {
        final rx = Rx.i;
        final w = (MediaQuery.of(context).size.width - 28 - 9) / 2;
        final tiles = <(IconData, String, String, String)>[
          (Icons.settings_remote_rounded, 'الريموت', 'كل زراير الريسيفر', 'remote'),
          (Icons.tv_rounded, 'القنوات', 'قايمة الريسيفر · بحث', 'channels'),
          (Icons.cleaning_services_rounded, 'تنضيف', 'مكرر وتسمية وترتيب', 'cleanup'),
          (Icons.tune_rounded, 'المنظم', 'ترتيب · تصنيف · قواميس', 'organizer'),
          (Icons.satellite_alt_rounded, 'الأقمار', 'ترددات · ضبط الطبق', 'sats'),
          (Icons.lock_rounded, 'الأمان والرقابة', 'قفل وكلمة سر', 'security'),
          (Icons.play_circle_fill_rounded, 'المشاهدة', 'بث القناة على الموبايل', 'playback'),
        ];
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
          children: [
            _rxCard(context, rx),
            const Hdr('المكتبة'),
            _libCard(context),
            const Hdr('الأقسام'),
            const SizedBox(height: 4),
            Wrap(
              spacing: 9,
              runSpacing: 9,
              children: [
                for (final t in tiles)
                  SizedBox(
                    width: w,
                    child: Material(
                      color: kSurface,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          buzz();
                          kSection.value = t.$4;
                        },
                        child: Container(
                          height: 70,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: kLine)),
                          child: Row(
                            children: [
                              Container(
                                width: 31,
                                height: 31,
                                decoration: BoxDecoration(
                                  color: kGold.withValues(alpha: 0.13),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: kGold.withValues(alpha: 0.28)),
                                ),
                                child: Icon(t.$1, size: 16, color: kGold),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(t.$2, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white)),
                                    const SizedBox(height: 2),
                                    Text(t.$3, style: const TextStyle(fontSize: 8.5, color: kMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Card2(
              child: Row(
                children: [
                  const Icon(Icons.wifi_off_rounded, size: 16, color: kMuted),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('الاتصال بالريسيفر على شبكة البيت بس. المكتبة جوه الموبايل، مفيش سيرفر ولا حساب.',
                        style: TextStyle(fontSize: 10.5, color: kMuted, height: 1.4)),
                  ),
                  if (Library.i.isEmpty)
                    TextButton(onPressed: () => kSection.value = 'library', child: const Text('استيراد', style: TextStyle(fontSize: 11.5))),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _rxCard(BuildContext context, Rx rx) {
    final inf = rx.info;
    final cur = rx.current;
    final dot = rx.connecting ? kGold : (rx.ok ? kOk : const Color(0xFF7D8595));
    return Card2(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rx.connecting ? 'بيدور على الريسيفر…' : (rx.ok ? (inf?.model.isNotEmpty == true ? inf!.model : 'ريسيفر متصل') : 'مش متصل بالريسيفر'),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      rx.ok
                          ? '${rx.ip}${inf != null && inf.serial.isNotEmpty ? ' · S/N ${inf.serial}' : ''}'
                          : (rx.error ?? 'اتصل عشان تفتح القنوات والريموت'),
                      style: TextStyle(fontSize: 10, color: rx.ok ? kMuted : (rx.error != null ? kBad : kMuted)),
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
              if (rx.connecting)
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              else if (rx.ok)
                Pill(cur == null ? 'متصل' : 'قناة ${rx.numOf(cur)}', on: true)
              else
                FilledButton(
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), minimumSize: const Size(0, 32)),
                  onPressed: () => openConnect(context),
                  child: const Text('اتصال', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                ),
            ],
          ),
          if (rx.ok) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(color: kSurface2, borderRadius: BorderRadius.circular(12), border: Border.all(color: kLine)),
              child: Row(
                children: [
                  Icon(Icons.live_tv_rounded, size: 15, color: kGold),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      cur == null ? 'مفيش قناة شغالة' : 'شغالة دلوقتي: ${cur.name}',
                      style: const TextStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (cur != null) Text('${rx.numOf(cur)}', style: TextStyle(fontSize: 12, color: kGold, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 8), minimumSize: const Size(0, 34)),
                    onPressed: rx.loadingList ? null : () => Rx.i.refresh(),
                    icon: const Icon(Icons.refresh_rounded, size: 15),
                    label: Text(rx.loadingList ? 'بيقرا…' : 'حدّث القايمة', style: const TextStyle(fontSize: 11)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 8), minimumSize: const Size(0, 34)),
                    onPressed: () async {
                      await Rx.i.disconnect();
                      if (context.mounted) openConnect(context);
                    },
                    icon: const Icon(Icons.link_off_rounded, size: 15),
                    label: const Text('اقفل الاتصال', style: TextStyle(fontSize: 11)),
                  ),
                ),
              ],
            ),
            if (rx.chans.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('${rx.tvList.length} قناة تلفزيون · ${rx.radioList.length} راديو · اتقرت ${fmtAgo(rx.listAt)}',
                    style: const TextStyle(fontSize: 9.5, color: kMuted)),
              ),
          ],
        ],
      ),
    );
  }

  Widget _libCard(BuildContext context) {
    final lib = Library.i;
    final sub = lib.isEmpty
        ? 'المكتبة فاضية · استوردها الأول'
        : '${lib.channelCount} ملف قنوات · ${lib.firmwareCount} سوفتوير';
    return Card2(
      pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      onTap: () => kSection.value = 'library',
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: kGold.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: kGold.withValues(alpha: 0.28)),
            ),
            child: Icon(Icons.video_library_rounded, size: 17, color: kGold),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('مكتبة الملفات', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
                const SizedBox(height: 2),
                Text(sub, style: const TextStyle(fontSize: 9.5, color: kMuted)),
              ],
            ),
          ),
          Icon(Icons.chevron_left_rounded, size: 18, color: kGold),
        ],
      ),
    );
  }
}

// ================= شاشة الاتصال =================
Future<void> openConnect(BuildContext context) async {
  await Rx.i.loadSaved();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: kSurface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => const _ConnectSheet(),
  );
}

class _ConnectSheet extends StatefulWidget {
  const _ConnectSheet();
  @override
  State<_ConnectSheet> createState() => _ConnectSheetState();
}

class _ConnectSheetState extends State<_ConnectSheet> {
  final ip = TextEditingController();
  bool scanning = false;
  bool busy = false;
  String? msg;
  Map<String, StbInfo> found = const {};

  @override
  void initState() {
    super.initState();
    ip.text = Rx.i.ip.isNotEmpty ? Rx.i.ip : (Rx.i.saved.isNotEmpty ? Rx.i.saved.first.ip : '192.168.1.');
  }

  Future<void> _scan() async {
    setState(() {
      scanning = true;
      msg = null;
      found = const {};
    });
    final r = await Rx.i.discover();
    if (!mounted) return;
    setState(() {
      scanning = false;
      found = r;
      if (r.isEmpty) msg = 'مفيش ريسيفر رد. اتأكد إن الموبايل على نفس شبكة الريسيفر، أو اكتب الـ IP بنفسك.';
    });
  }

  Future<void> _go(String host) async {
    setState(() {
      busy = true;
      msg = null;
    });
    final err = await Rx.i.connect(host);
    if (!mounted) return;
    if (err == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      busy = false;
      msg = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final saved = Rx.i.saved;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 14),
            const Text('الاتصال بالريسيفر', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white)),
            const SizedBox(height: 4),
            const Text('الريسيفر والموبايل لازم يكونوا على نفس شبكة الواي فاي.', style: TextStyle(fontSize: 10.5, color: kMuted)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: scanning || busy ? null : _scan,
                    icon: scanning
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.wifi_find_rounded, size: 16),
                    label: Text(scanning ? 'بيدور… (٦ ثواني)' : 'دوّر في الشبكة', style: const TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
            if (found.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final e in found.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: kSurface2,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: busy ? null : () => _go(e.key),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                        child: Row(
                          children: [
                            const Icon(Icons.router_rounded, size: 16, color: kOk),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(e.value.model.isEmpty ? 'ريسيفر' : e.value.model,
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
                                  Text('${e.key}${e.value.serial.isEmpty ? '' : ' · S/N ${e.value.serial}'}',
                                      style: const TextStyle(fontSize: 9.5, color: kMuted)),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_left_rounded, size: 16, color: kGold),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: ip,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(hintText: '192.168.1.50', labelText: 'IP الريسيفر'),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: busy ? null : () => _go(ip.text),
                  child: busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF1A1405)))
                      : const Text('اتصل', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            if (saved.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Hdr('ريسيفرات اتصلت بيها قبل كده'),
              for (final s in saved)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: kSurface2,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: busy ? null : () => _go(s.ip),
                      onLongPress: () async {
                        await Rx.i.forget(s.ip);
                        if (mounted) setState(() {});
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                        child: Row(
                          children: [
                            const Icon(Icons.history_rounded, size: 15, color: kMuted),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text('${s.label} · ${s.ip}', style: const TextStyle(fontSize: 11.5, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                            Text(s.serial, style: const TextStyle(fontSize: 9, color: kMuted)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
            if (msg != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(color: kBad.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12), border: Border.all(color: kBad.withValues(alpha: 0.35))),
                child: Text(msg!, style: const TextStyle(fontSize: 10.5, color: Color(0xFFFFB4B4), height: 1.45)),
              ),
            ],
          ],
          ),
        ),
      ),
    );
  }
}

// ================= الريموت =================
class RemotePage extends StatefulWidget {
  const RemotePage({super.key});
  @override
  State<RemotePage> createState() => _RemotePageState();
}

class _RemotePageState extends State<RemotePage> {
  String last = '';

  Future<void> _send(int k) async {
    final rx = Rx.i;
    if (!rx.ok) {
      snack(context, 'اتصل بالريسيفر الأول');
      openConnect(context);
      return;
    }
    if (k == K.power) {
      final go = await confirmWrite(context,
          title: 'أقفل/أفتح الريسيفر؟',
          summary: 'الزرار ده بيطفي الريسيفر أو يفتحه — نفس زرار الباور في الريموت.',
          ok: 'ابعت الزرار');
      if (!go) return;
    }
    setState(() => last = K.name(k));
    try {
      await rx.key(k);
    } catch (e) {
      if (mounted) snack(context, errText(e));
    }
  }

  void _recent() {
    final list = Recent.all;
    if (list.isEmpty) {
      snack(context, 'مفيش قنوات اتفتحت لسه');
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 6), child: Hdr('آخر القنوات')),
            for (final e in list)
              ListTile(
                dense: true,
                leading: Icon(e.radio ? Icons.radio_rounded : Icons.live_tv_rounded, size: 18, color: kGold),
                title: Text(e.name, style: const TextStyle(fontSize: 12.5, color: Colors.white)),
                onTap: () async {
                  Navigator.of(c).pop();
                  final ch = Rx.i.chans.where((x) => x.id == e.id).firstOrNull;
                  if (ch == null) {
                    snack(context, 'القناة دي مش موجودة في القايمة الحالية');
                    return;
                  }
                  await Rx.i.zap(ch);
                  if (mounted) snack(context, 'فتحت: ${ch.name}');
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Rx.i,
      builder: (context, _) {
        final rx = Rx.i;
        final cur = rx.current;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: Card2(
                pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                onTap: rx.ok ? null : () => openConnect(context),
                child: Row(
                  children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: rx.ok ? kOk : const Color(0xFF7D8595), shape: BoxShape.circle)),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        rx.ok ? (cur == null ? (rx.info?.model ?? 'متصل') : '${rx.numOf(cur)} · ${cur.name}') : 'مفيش ريسيفر متوصل — دوس هنا',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(last.isEmpty ? '' : '↑ $last', style: TextStyle(fontSize: 9.5, color: kGold)),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
                child: RemoteControl(onKey: _send, onRecallLong: _recent),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 2, 16, 8),
              child: Text(
                'الأرقام ورا 123 · الباقي (فوليم وتشغيل ومؤقتات والألوان) ورا MORE · RECALL مطوّل = آخر القنوات',
                style: TextStyle(fontSize: 9.5, color: kMuted),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        );
      },
    );
  }
}

// ================= القنوات =================
class ChannelsPage extends StatefulWidget {
  const ChannelsPage({super.key});
  @override
  State<ChannelsPage> createState() => _ChannelsPageState();
}

class _ChannelsPageState extends State<ChannelsPage> {
  String q = '';
  int filter = 0;
  int satSel = -1; // -1 = كل الأقمار
  Timer? _bg;

  @override
  void initState() {
    super.initState();
    satSel = Store.p.getInt('ch_sat') ?? -1;
    // تحديث في الخلفية طول ما الشاشة مفتوحة — من غير سبينر ومن غير ما نزاحم طلب شغال
    _bg = Timer.periodic(const Duration(seconds: 40), (_) {
      final rx = Rx.i;
      if (!mounted || !rx.ok || rx.loadingList) return;
      rx.refresh(silent: true);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final rx = Rx.i;
      if (!mounted || !rx.ok) return;
      if (rx.sats.isEmpty) rx.loadSats();
      if (!rx.loadingList) rx.refresh(silent: true);
    });
  }

  @override
  void dispose() {
    _bg?.cancel();
    super.dispose();
  }

  static const _filters = ['الكل', 'تلفزيون', 'راديو', 'HD', 'مقفول', 'مفضلة'];

  List<StbChannel> _list(Rx rx) {
    var l = rx.chans;
    if (satSel >= 0) l = [for (final c in l) if (gmSatOf(c.id) == satSel) c];
    switch (filter) {
      case 1:
        l = [for (final c in l) if (!c.radio) c];
      case 2:
        l = [for (final c in l) if (c.radio) c];
      case 3:
        l = [for (final c in l) if (c.hd) c];
      case 4:
        l = [for (final c in l) if (c.locked) c];
      case 5:
        l = [for (final c in l) if (c.fav) c];
    }
    final s = q.trim().toLowerCase();
    if (s.isNotEmpty) l = [for (final c in l) if (c.name.toLowerCase().contains(s)) c];
    return l;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Rx.i,
      builder: (context, _) {
        final rx = Rx.i;
        if (!rx.ok) return _needRx(context);
        final list = _list(rx);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
              child: TextField(
                onChanged: (v) => setState(() => q = v),
                decoration: const InputDecoration(hintText: 'دوّر على قناة بالاسم', prefixIcon: Icon(Icons.search_rounded, size: 18)),
              ),
            ),
            SizedBox(
              height: 34,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (var i = 0; i < _filters.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: Text(_filters[i], style: const TextStyle(fontSize: 11)),
                        selected: filter == i,
                        onSelected: (_) => setState(() => filter = i),
                      ),
                    ),
                ],
              ),
            ),
            if (rx.sats.isNotEmpty)
              SizedBox(
                height: 32,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: const Text('كل الأقمار', style: TextStyle(fontSize: 11)),
                        selected: satSel < 0,
                        onSelected: (_) {
                          setState(() => satSel = -1);
                          Store.p.setInt('ch_sat', -1);
                        },
                      ),
                    ),
                    for (final st in rx.sats)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(st.name, style: const TextStyle(fontSize: 11)),
                          selected: satSel == st.index,
                          onSelected: (_) {
                            setState(() => satSel = st.index);
                            Store.p.setInt('ch_sat', st.index);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              child: Row(
                children: [
                  Text('${list.length} قناة', style: const TextStyle(fontSize: 10, color: kMuted)),
                  const Spacer(),
                  Text('اتقرت ${fmtAgo(rx.listAt)}', style: const TextStyle(fontSize: 10, color: kMuted)),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: rx.loadingList ? null : () => Rx.i.refresh(),
                    child: rx.loadingList
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(Icons.refresh_rounded, size: 16, color: kGold),
                  ),
                ],
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          rx.chans.isEmpty
                              ? 'القايمة فاضية${rx.listNote.isEmpty ? '' : '\n${rx.listNote}'}'
                              : 'مفيش قناة بالفلتر ده',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12, color: kMuted, height: 1.6),
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      itemCount: list.length,
                      itemBuilder: (c, i) => _row(context, rx, list[i]),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _row(BuildContext context, Rx rx, StbChannel ch) {
    final on = ch.id == rx.playing;
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Material(
        color: on ? kGold.withValues(alpha: 0.13) : kSurface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _actions(context, ch),
          onLongPress: () => _actions(context, ch),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? kGold.withValues(alpha: 0.4) : kLine)),
            child: Row(
              children: [
                SizedBox(
                  width: 34,
                  child: Text('${rx.numOf(ch)}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: on ? kGold : kMuted)),
                ),
                Icon(ch.radio ? Icons.radio_rounded : Icons.live_tv_rounded, size: 14, color: on ? kGold : const Color(0xFF7D8595)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ch.name.isEmpty ? '(بدون اسم)' : ch.name,
                    style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (ch.hd) _badge('HD', kInfo),
                if (ch.locked) _badge('مقفول', kBad),
                if (ch.fav) _badge('★', kGold),
                if (ch.scrambled) _badge('مشفر', const Color(0xFFB98CFF)),
                if (on) Icon(Icons.volume_up_rounded, size: 14, color: kGold),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _badge(String t, Color c) => Container(
        margin: const EdgeInsets.only(right: 4),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(5)),
        child: Text(t, style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: c)),
      );

  /// تشغيل القناة جوه التطبيق: بنجيب رابط البث من الريسيفر وبعدين بنفتح المشغل
  /// بالقايمة كلها، فالتنقل بين القنوات بيتم جوه المشغل (نفس A2R-Home).
  Future<void> _watch(BuildContext context, StbChannel ch) async {
    if (!Rx.i.ok) {
      snack(context, 'مش متصل بالريسيفر — وصّل من الرئيسية الأول');
      return;
    }
    final list = Rx.i.chans.where((c) => c.radio == ch.radio).toList();
    var i = list.indexWhere((c) => c.id == ch.id);
    if (i < 0) {
      list.insert(0, ch);
      i = 0;
    }
    try {
      final u = await Rx.i.streamUrl(ch);
      if (!context.mounted) return;
      if (u == null) {
        snack(context, 'الريسيفر مردّش برابط بث للقناة دي');
        return;
      }
      Recent.add(ch);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => StbPlayerPage(gm: Rx.i.client!, list: list, index: i),
        ),
      );
    } catch (e) {
      if (context.mounted) snack(context, errText(e));
    }
  }

  void _actions(BuildContext context, StbChannel ch) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
              child: Text(ch.name.isEmpty ? '(بدون اسم)' : ch.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('قناة ${Rx.i.numOf(ch)} · ${ch.radio ? 'راديو' : 'تلفزيون'}${ch.hd ? ' · HD' : ''}',
                  style: const TextStyle(fontSize: 10, color: kMuted)),
            ),
            _act(c, Icons.play_circle_outline_rounded, 'شغّل على الموبايل', () {
              Navigator.of(c).pop();
              _watch(context, ch);
            }),
            _act(c, Icons.live_tv_rounded, 'شغّل على الريسيفر', () async {
              Navigator.of(c).pop();
              try {
                await Rx.i.zap(ch);
                Recent.add(ch);
                if (context.mounted) snack(context, 'فتحت: ${ch.name}');
              } catch (e) {
                if (context.mounted) snack(context, errText(e));
              }
            }),
            _act(c, Icons.drive_file_rename_outline_rounded, 'غيّر الاسم', () {
              Navigator.of(c).pop();
              _rename(context, ch);
            }),
            _act(c, ch.locked ? Icons.lock_open_rounded : Icons.lock_rounded, ch.locked ? 'افتح القفل' : 'اقفل القناة', () {
              Navigator.of(c).pop();
              _lock(context, ch);
            }),
            _act(c, Icons.swap_vert_rounded, 'حرّك فوق/تحت', () {
              Navigator.of(c).pop();
              _move(context, ch);
            }),
            _act(c, Icons.info_outline_rounded, 'معلومات القناة', () {
              Navigator.of(c).pop();
              _info(context, ch);
            }),
            _act(c, Icons.delete_outline_rounded, 'احذف القناة', () {
              Navigator.of(c).pop();
              _delete(context, ch);
            }, danger: true),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _act(BuildContext c, IconData ic, String t, VoidCallback f, {bool danger = false}) => ListTile(
        dense: true,
        leading: Icon(ic, size: 18, color: danger ? kBad : kGold),
        title: Text(t, style: TextStyle(fontSize: 12.5, color: danger ? kBad : Colors.white)),
        onTap: f,
      );

  Future<void> _rename(BuildContext context, StbChannel ch) async {
    final ctl = TextEditingController(text: ch.name);
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('اسم القناة', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: TextField(controller: ctl, autofocus: true, decoration: const InputDecoration(hintText: 'الاسم الجديد')),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(c).pop(ctl.text.trim()), child: const Text('تمام')),
        ],
      ),
    );
    if (name == null || name.isEmpty || name == ch.name) return;
    if (!context.mounted) return;
    final go = await confirmWrite(
      context,
      title: 'تغيير اسم قناة',
      summary: 'الاسم هيتغير على الريسيفر نفسه.',
      changes: ['«${ch.name}» → «$name»'],
    );
    if (!go) return;
    try {
      await Rx.i.rename(ch, name);
      if (context.mounted) snack(context, 'اتغير الاسم');
    } catch (e) {
      if (context.mounted) snack(context, errText(e));
    }
  }

  Future<void> _lock(BuildContext context, StbChannel ch) async {
    final pwd = await askPassword(context, ch.locked ? 'باسورد الريسيفر (لفتح القفل)' : 'باسورد الريسيفر (للقفل)');
    if (pwd == null || pwd.isEmpty) return;
    if (!context.mounted) return;
    final ok = await Rx.i.passwordOk(pwd);
    if (!ok) {
      if (context.mounted) snack(context, 'الباسورد غلط');
      return;
    }
    if (!context.mounted) return;
    final go = await confirmWrite(
      context,
      title: ch.locked ? 'فتح قفل قناة' : 'قفل قناة',
      summary: ch.locked ? 'القناة هتتفتح من غير باسورد.' : 'القناة هتتقفل — مش هتتفتح غير بالباسورد.',
      changes: ['${ch.name} (قناة ${Rx.i.numOf(ch)})'],
    );
    if (!go) return;
    try {
      await Rx.i.setLock([ch]);
      if (context.mounted) snack(context, ch.locked ? 'اتفتح القفل' : 'اتقفلت القناة');
      await Rx.i.refresh();
    } catch (e) {
      if (context.mounted) snack(context, errText(e));
    }
  }

  Future<void> _move(BuildContext context, StbChannel ch) async {
    final same = ch.radio ? Rx.i.radioList : Rx.i.tvList;
    final i = same.indexWhere((x) => x.id == ch.id);
    if (i < 0) return;
    final up = i > 0 ? same[i - 1] : null;
    final down = i < same.length - 1 ? same[i + 1] : null;
    final pick = await showModalBottomSheet<StbChannel>(
      context: context,
      backgroundColor: kSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 6), child: Hdr('حرّك القناة')),
            if (up != null)
              ListTile(
                dense: true,
                leading: Icon(Icons.arrow_upward_rounded, size: 18, color: kGold),
                title: Text('فوق «${up.name}»', style: TextStyle(fontSize: 12.5)),
                onTap: () => Navigator.of(c).pop(up),
              ),
            if (down != null)
              ListTile(
                dense: true,
                leading: Icon(Icons.arrow_downward_rounded, size: 18, color: kGold),
                title: Text('تحت «${down.name}»', style: TextStyle(fontSize: 12.5)),
                onTap: () => Navigator.of(c).pop(down),
              ),
            if (up == null && down == null)
              const Padding(padding: EdgeInsets.all(16), child: Text('مفيش قناة تانية تتحرك ناحيتها', style: TextStyle(fontSize: 12, color: kMuted))),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (pick == null || !context.mounted) return;
    final go = await confirmWrite(
      context,
      title: 'تحريك قناة',
      summary: 'ترتيب القنوات على الريسيفر هيتغير.',
      changes: ['«${ch.name}» تتحرك ناحية «${pick.name}»'],
    );
    if (!go) return;
    try {
      await Rx.i.move(ch, pick);
      await Rx.i.refresh();
      if (context.mounted) snack(context, 'اتحركت');
    } catch (e) {
      if (context.mounted) snack(context, errText(e));
    }
  }

  void _info(BuildContext context, StbChannel ch) {
    final sat = gmSatOf(ch.id);
    final tp = gmTpOf(ch.id);
    final satName = Rx.i.sats.where((s) => s.index == sat).firstOrNull?.name ?? '';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Hdr(ch.name.isEmpty ? '(بدون اسم)' : ch.name),
              const SizedBox(height: 6),
              _kv('الرقم', '${Rx.i.numOf(ch)}'),
              _kv('النوع', ch.radio ? 'راديو' : 'تلفزيون'),
              _kv('المعرّف', ch.id, ltr: true),
              if (sat != null) _kv('القمر', satName.isEmpty ? '$sat' : '$satName ($sat)'),
              if (tp != null) _kv('الترددة', '$tp'),
              _kv('HD', ch.hd ? 'نعم' : 'لا'),
              _kv('مشفّر', ch.scrambled ? 'نعم' : 'لا'),
              _kv('مقفول', ch.locked ? 'نعم' : 'لا'),
              _kv('مفضلة', ch.fav ? 'نعم' : 'لا'),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, StbChannel ch) async {
    final go = await confirmWrite(
      context,
      title: 'حذف قناة من الريسيفر',
      summary: 'الحذف نهائي من على الريسيفر — مفيش تراجع.',
      changes: ['${ch.name} (قناة ${Rx.i.numOf(ch)})'],
      ok: 'احذف',
      danger: true,
    );
    if (!go) return;
    try {
      await Rx.i.remove([ch]);
      if (context.mounted) snack(context, 'اتحذفت');
    } catch (e) {
      if (context.mounted) snack(context, errText(e));
    }
  }
}

Widget _needRx(BuildContext context) => Center(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.router_outlined, size: 42, color: Color(0xFF7D8595)),
            const SizedBox(height: 12),
            const Text('محتاج يتوصل بالريسيفر الأول', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Colors.white)),
            const SizedBox(height: 6),
            const Text('الموبايل والريسيفر على نفس شبكة الواي فاي.', style: TextStyle(fontSize: 11, color: kMuted), textAlign: TextAlign.center),
            const SizedBox(height: 14),
            FilledButton(onPressed: () => openConnect(context), child: const Text('اتصل بالريسيفر')),
          ],
        ),
      ),
    );

// ================= تنضيف القنوات =================
String normName(String s) {
  var t = s.trim().toLowerCase();
  t = t.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '');
  t = t.replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه');
  t = t.replaceAll(RegExp(r'^(ar|en|fr)\s*[\|\-\:]'), '');
  t = t.replaceAll(RegExp(r'\b(hd|fhd|uhd|sd)\b'), '');
  t = t.replaceAll(RegExp(r'[^\w\u0600-\u06FF]+'), '');
  return t;
}

bool looksEmpty(String n) {
  final t = n.trim();
  if (t.isEmpty) return true;
  if (RegExp(r'^(ch|channel|قناة|قناه)\s*0*\d+$').hasMatch(t.toLowerCase())) return true;
  if (RegExp(r'^(no\s*name|noname|بدون\s*اسم|بدون)$').hasMatch(t.toLowerCase())) return true;
  return false;
}

class CleanupPage extends StatefulWidget {
  const CleanupPage({super.key});
  @override
  State<CleanupPage> createState() => _CleanupPageState();
}

class _CleanupPageState extends State<CleanupPage> {
  bool dupes = true;
  bool empties = true;
  bool tidy = true;
  bool sortAlpha = false;
  bool running = false;
  int done = 0;
  int total = 0;
  String? result;

  ({List<StbChannel> del, List<(StbChannel, String)> ren}) _plan(Rx rx) {
    final del = <StbChannel>[];
    final ren = <(StbChannel, String)>[];
    final seen = <String>{};
    for (final c in rx.chans) {
      if (empties && looksEmpty(c.name)) {
        del.add(c);
        continue;
      }
      final key = '${c.radio ? 'r' : 't'}:${normName(c.name)}';
      if (dupes && normName(c.name).isNotEmpty) {
        if (seen.contains(key)) {
          del.add(c);
          continue;
        }
        seen.add(key);
      }
      if (tidy) {
        var t = c.name.trim().replaceAll(RegExp(r'\s+'), ' ');
        t = t.replaceAll(RegExp(r'^(AR|EN|FR)\s*[\|\-\:]\s*', caseSensitive: false), '');
        if (t != c.name && t.isNotEmpty) ren.add((c, t));
      }
    }
    return (del: del, ren: ren);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Rx.i,
      builder: (context, _) {
        final rx = Rx.i;
        if (!rx.ok) return _needRx(context);
        final p = _plan(rx);
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                children: [
                  Card2(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('الخطة بتتحسب من القايمة اللي على الريسيفر دلوقتي', style: TextStyle(fontSize: 11, color: kMuted, height: 1.5)),
                        const SizedBox(height: 4),
                        Text('${rx.chans.length} قناة · اتقرت ${fmtAgo(rx.listAt)}', style: const TextStyle(fontSize: 10, color: kMuted)),
                      ],
                    ),
                  ),
                  const Hdr('العمليات'),
                  _op('احذف الأسماء المكررة', 'يسيب أول قناة من كل اسم مكرر', dupes, (v) => setState(() => dupes = v), rx),
                  _op('احذف الأسماء الفاضية', 'زي «بدون اسم» أو «CH 000»', empties, (v) => setState(() => empties = v), rx),
                  _op('نضّف الأسماء', 'شيل الفراغات الزيادة وبادئة AR| / EN|', tidy, (v) => setState(() => tidy = v), rx),
                  _op('رتّب أبجدي', 'الترتيب بيتعمل على الريسيفر بأمر الترتيب بتاعه', sortAlpha, (v) => setState(() => sortAlpha = v), rx),
                  const Hdr('النتيجة'),
                  Card2(
                    child: Column(
                      children: [
                        _kv('قنوات هتتحذف', '${p.del.length}'),
                        _kv('أسماء هتتغير', '${p.ren.length}'),
                        if (p.ren.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          for (final e in p.ren.take(4))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text('«${e.$1.name}» → «${e.$2}»',
                                  style: const TextStyle(fontSize: 10, color: kMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                        ],
                      ],
                    ),
                  ),
                  if (result != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(color: kOk.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12), border: Border.all(color: kOk.withValues(alpha: 0.3))),
                        child: Text(result!, style: const TextStyle(fontSize: 10.5, color: Color(0xFFB6F0D0), height: 1.45)),
                      ),
                    ),
                ],
              ),
            ),
            if (running)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Column(
                  children: [
                    LinearProgressIndicator(value: total == 0 ? null : done / total),
                    const SizedBox(height: 4),
                    Text('$done / $total', style: const TextStyle(fontSize: 10, color: kMuted)),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: running ? null : () => _apply(context, rx, p),
                  child: Text(
                    p.del.isEmpty && p.ren.isEmpty && !sortAlpha ? 'مفيش حاجة تتنضف' : 'معاينة الخطة وتنفيذها',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _op(String t, String s, bool v, void Function(bool) set, Rx rx) => Card2(
        pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
                  Text(s, style: const TextStyle(fontSize: 9.5, color: kMuted)),
                ],
              ),
            ),
            Switch(value: v, onChanged: set),
          ],
        ),
      );

  Future<void> _apply(BuildContext context, Rx rx, ({List<StbChannel> del, List<(StbChannel, String)> ren}) p) async {
    if (p.del.isEmpty && p.ren.isEmpty && !sortAlpha) {
      snack(context, 'مفيش تغييرات');
      return;
    }
    final changes = <String>[
      if (p.ren.isNotEmpty) '${p.ren.length} اسم هيتغير',
      if (p.del.isNotEmpty) '${p.del.length} قناة هتتحذف',
      if (sortAlpha) 'ترتيب أبجدي للقايمة',
      ...['—'],
      for (final e in p.ren.take(8)) 'اسم: «${e.$1.name}» → «${e.$2}»',
      for (final c in p.del.take(8)) 'حذف: ${c.name} (${rx.numOf(c)})',
      if (p.ren.length > 8 || p.del.length > 8) '…والباقي ${p.ren.length + p.del.length - 16 < 0 ? 0 : p.ren.length + p.del.length - 16} تغيير',
    ];
    final go = await confirmWrite(
      context,
      title: 'تنضيف القنوات على الريسيفر',
      summary: 'التغييرات دي هتتنفذ واحدة واحدة على الريسيفر. الحذف نهائي ومفيش تراجع، فخد بالك.',
      changes: changes,
      ok: 'نفّذ التنضيف',
      danger: true,
    );
    if (!go) return;
    setState(() {
      running = true;
      result = null;
      done = 0;
      total = p.ren.length + (p.del.isEmpty ? 0 : 1) + (sortAlpha ? 1 : 0);
    });
    var renOk = 0;
    var delOk = 0;
    final fails = <String>[];
    for (final e in p.ren) {
      try {
        await rx.rename(e.$1, e.$2);
        renOk++;
      } catch (err) {
        fails.add('${e.$1.name}: ${errText(err)}');
      }
      if (mounted) setState(() => done++);
    }
    if (p.del.isNotEmpty) {
      try {
        for (var i = 0; i < p.del.length; i += 40) {
          final chunk = p.del.sublist(i, (i + 40 > p.del.length) ? p.del.length : i + 40);
          await rx.remove(chunk);
          delOk += chunk.length;
        }
      } catch (err) {
        fails.add('الحذف: ${errText(err)}');
      }
      if (mounted) setState(() => done++);
    }
    if (sortAlpha) {
      try {
        final (names, _) = await rx.sortTypes();
        var idx = names.indexWhere((n) => n.toLowerCase().contains('name') || n.contains('اسم'));
        if (idx < 0 && names.isNotEmpty) idx = 0;
        if (idx >= 0) {
          await rx.sort(idx, false);
          await rx.sort(idx, true);
        }
      } catch (err) {
        fails.add('الترتيب: ${errText(err)}');
      }
      if (mounted) setState(() => done++);
    }
    await rx.refresh();
    if (!mounted) return;
    setState(() {
      running = false;
      result = 'اتعمل: $renOk اسم اتغير · $delOk قناة اتحذفت'
          '${fails.isEmpty ? '' : '\nفشل ${fails.length}: ${fails.take(3).join(' · ')}'}';
    });
  }
}

// ================= الأقمار وضبط الطبق =================
class SatsPage extends StatefulWidget {
  const SatsPage({super.key});
  @override
  State<SatsPage> createState() => _SatsPageState();
}

class _SatsPageState extends State<SatsPage> with SingleTickerProviderStateMixin {
  late final TabController tab = TabController(length: 2, vsync: this);
  bool loading = false;
  int? openSat;

  // ضبط الطبق
  FinderCfg cfg = const FinderCfg();
  bool finding = false;
  SignalReading sig = const SignalReading();
  Timer? poll;
  String? finderMsg;
  final freqCtl = TextEditingController();
  final symCtl = TextEditingController(text: '27500');

  @override
  void initState() {
    super.initState();
    if (Rx.i.ok) _loadSats();
  }

  Future<void> _loadSats() async {
    setState(() => loading = true);
    await Rx.i.loadSats();
    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    poll?.cancel();
    tab.dispose();
    super.dispose();
  }

  void _startPoll() {
    poll?.cancel();
    poll = Timer.periodic(const Duration(milliseconds: 1500), (_) async {
      try {
        final s = await Rx.i.finderSq();
        if (mounted) setState(() => sig = s);
      } catch (_) {}
    });
  }

  Future<void> _finderStart() async {
    final go = await confirmWrite(
      context,
      title: 'ابدأ وضع ضبط الطبق',
      summary: 'الريسيفر هيدخل وضع SatFinder وهيقفّل على الترددة اللي هتكتبها، عشان تظبط الطبق والإشارة قدامك.',
      changes: [
        if (freqCtl.text.trim().isNotEmpty) 'الترددة: ${freqCtl.text.trim()} ${cfg.pol == 0 ? 'H' : 'V'} · ${symCtl.text.trim()}',
        'القمر: ${cfg.satName}',
      ],
      ok: 'ابدأ',
    );
    if (!go) return;
    setState(() {
      finderMsg = null;
      finding = true;
    });
    try {
      final f = int.tryParse(freqCtl.text.trim()) ?? 0;
      final s = int.tryParse(symCtl.text.trim()) ?? 27500;
      cfg = cfg.copyWith(freq: f, sym: s);
      await Rx.i.finderStart();
      if (f > 0) await Rx.i.finderLock(cfg);
      _startPoll();
      if (mounted) setState(() => finderMsg = f > 0 ? 'الريسيفر اتقفل على الترددة — حرّك الطبق وشوف الإشارة' : 'وضع الضبط شغال');
    } catch (e) {
      if (mounted) setState(() => finderMsg = errText(e));
    }
  }

  Future<void> _finderStop() async {
    poll?.cancel();
    try {
      await Rx.i.finderEnd();
    } catch (_) {}
    if (mounted) {
      setState(() {
        finding = false;
        sig = const SignalReading();
        finderMsg = 'خرجت من وضع الضبط';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Rx.i,
      builder: (context, _) {
        final rx = Rx.i;
        if (!rx.ok) return _needRx(context);
        return Column(
          children: [
            TabBar(
              controller: tab,
              labelColor: kGold,
              unselectedLabelColor: kMuted,
              indicatorColor: kGold,
              labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              tabs: const [Tab(text: 'الأقمار'), Tab(text: 'ضبط الطبق')],
            ),
            Expanded(
              child: TabBarView(
                controller: tab,
                children: [
                  _satsTab(rx),
                  _dishTab(rx),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _satsTab(Rx rx) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
      children: [
        Row(
          children: [
            Text('${rx.sats.length} قمر · ${rx.tps.length} ترددة', style: const TextStyle(fontSize: 10.5, color: kMuted)),
            const Spacer(),
            if (loading)
              const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
            else
              TextButton.icon(
                onPressed: _loadSats,
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text('اقرا من الريسيفر', style: TextStyle(fontSize: 11)),
              ),
          ],
        ),
        if (rx.sats.isEmpty)
          Card2(
            child: Text(
              loading ? 'بيقرا الأقمار…' : 'مفيش أقمار جاية من الريسيفر. دوس «اقرا من الريسيفر».',
              style: const TextStyle(fontSize: 11.5, color: kMuted, height: 1.5),
            ),
          ),
        for (final s in rx.sats)
          Card2(
            pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            onTap: () => setState(() => openSat = openSat == s.index ? null : s.index),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.satellite_alt_rounded, size: 15, color: kGold),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(s.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    Text(s.pos, style: const TextStyle(fontSize: 10.5, color: kMuted)),
                    const SizedBox(width: 8),
                    Text('${rx.satChannels(s.index)} قناة', style: TextStyle(fontSize: 9.5, color: kGold)),
                    Icon(Icons.expand_more_rounded, size: 16, color: kMuted),
                  ],
                ),
                if (openSat == s.index) ...[
                  const SizedBox(height: 6),
                  if (rx.tps.where((t) => t.sat == s.index).isEmpty)
                    const Text('مفيش ترددات جاية للقمر ده', style: TextStyle(fontSize: 10, color: kMuted))
                  else
                    for (final t in rx.tps.where((t) => t.sat == s.index))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            const Icon(Icons.graphic_eq_rounded, size: 12, color: Color(0xFF7D8595)),
                            const SizedBox(width: 6),
                            Expanded(child: Text(t.label, style: const TextStyle(fontSize: 10.5, color: Colors.white), textDirection: TextDirection.ltr)),
                            Text('${t.channels} قناة', style: const TextStyle(fontSize: 9, color: kMuted)),
                          ],
                        ),
                      ),
                  const SizedBox(height: 6),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 6), minimumSize: const Size(0, 32)),
                    onPressed: () {
                      final firstTp = rx.tps.where((t) => t.sat == s.index).firstOrNull;
                      setState(() {
                        cfg = cfg.copyWith(satName: s.name, angle: s.angle / 10, dir: s.dir);
                        if (firstTp != null && firstTp.freq > 0) {
                          freqCtl.text = '${firstTp.freq}';
                          symCtl.text = '${firstTp.sym}';
                          cfg = cfg.copyWith(pol: firstTp.pol == 'V' ? 1 : 0);
                        }
                      });
                      tab.animateTo(1);
                    },
                    child: Text('اضبط الطبق على ${s.name}', style: const TextStyle(fontSize: 11)),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _dishTab(Rx rx) {
    final st = sig.strength ?? 0;
    final q = sig.quality ?? 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
      children: [
        Card2(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('الإشارة', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
              const SizedBox(height: 8),
              _bar('القوة', st, kInfo),
              const SizedBox(height: 6),
              _bar('الجودة', q, kOk),
              const SizedBox(height: 6),
              Text(
                finding ? 'بيقرا الإشارة كل ثانية ونص' : 'ابدأ وضع الضبط عشان تشوف الإشارة',
                style: const TextStyle(fontSize: 9.5, color: kMuted),
              ),
            ],
          ),
        ),
        const Hdr('الترددة اللي هتقفل عليها'),
        Card2(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: freqCtl,
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(labelText: 'الترددة (MHz)', hintText: '11747'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: symCtl,
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(labelText: 'الرمز (kS/s)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('الاستقطاب', style: TextStyle(fontSize: 11, color: kMuted)),
                  const SizedBox(width: 10),
                  for (final p in [(0, 'H'), (1, 'V')])
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: Text(p.$2, style: const TextStyle(fontSize: 11)),
                        selected: cfg.pol == p.$1,
                        onSelected: (_) => setState(() => cfg = cfg.copyWith(pol: p.$1)),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const Hdr('إعداد الـLNB'),
        Card2(
          child: Column(
            children: [
              _drop('نوع الـLNB', kLnbTypes, cfg.lnbType, (i) => setState(() => cfg = cfg.copyWith(lnbType: i))),
              _drop('الباور', kLnbPowers, cfg.lnbPower, (i) => setState(() => cfg = cfg.copyWith(lnbPower: i))),
              _drop('22kHz', k22kModes, cfg.k22, (i) => setState(() => cfg = cfg.copyWith(k22: i))),
              _drop('Diseqc', kDiseqcModes, cfg.diseqc, (i) => setState(() => cfg = cfg.copyWith(diseqc: i))),
            ],
          ),
        ),
        if (finderMsg != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(finderMsg!, style: const TextStyle(fontSize: 10.5, color: kMuted, height: 1.5)),
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: finding ? null : _finderStart,
                child: const Text('ابدأ وضع الضبط', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: finding ? _finderStop : null,
                child: const Text('اخرج من الوضع'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text('ضبط الطبق بيقفل الريسيفر على الترددة دي — القناة اللي بتتفرج عليها هتتغير.',
            style: TextStyle(fontSize: 9.5, color: kMuted, height: 1.5)),
      ],
    );
  }

  Widget _bar(String t, double v, Color c) => Row(
        children: [
          SizedBox(width: 42, child: Text(t, style: const TextStyle(fontSize: 10, color: kMuted))),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: (v / 100).clamp(0, 1), minHeight: 8, backgroundColor: kSurface2, color: c),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 34, child: Text('${v.round()}%', textAlign: TextAlign.left, style: TextStyle(fontSize: 10, color: c, fontWeight: FontWeight.w700))),
        ],
      );

  Widget _drop(String label, List<String> items, int v, void Function(int) set) => InkWell(
        onTap: () async {
          final i = await showModalBottomSheet<int>(
            context: context,
            backgroundColor: kSurface,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
            builder: (c) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 6), child: Hdr(label)),
                  for (var k = 0; k < items.length; k++)
                    ListTile(
                      dense: true,
                      trailing: k == v ? Icon(Icons.check_rounded, size: 18, color: kGold) : null,
                      title: Text(items[k], style: TextStyle(fontSize: 12.5, color: Colors.white)),
                      onTap: () => Navigator.of(c).pop(k),
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          );
          if (i != null) set(i);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              Expanded(child: Text(label, style: const TextStyle(fontSize: 11, color: kMuted))),
              Text(items[v.clamp(0, items.length - 1)], style: const TextStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w600)),
              const SizedBox(width: 6),
              const Icon(Icons.expand_more_rounded, size: 16, color: kMuted),
            ],
          ),
        ),
      );
}

// ================= محرر ملفات القنوات · صيغة Sunplus db15 =================
// المنطق هنا منقول حرفياً من كود محرر القنوات (com.abdo.sunedit.Db) اللي
// بيتعامل مع نفس الريسيفرات: نفس البحث عن التخطيط، نفس الفحوصات، نفس
// إزاحات الحقول. والكتابة patch-in-place: بناخد نسخة من بايتات الملف
// الأصلي وبنكتب في مكان محدد بس. مفيش إعادة بناء للملف من موديل، عشان
// كده الحفظ من غير تعديل بيطلع نفس الملف بالبايت.


/// تخطيط الملف: مقاسات السجلات وبداية منطقة الأقمار.
// ================= GX CDX (GXDatabase) =================
// ملف قنوات من نوع CDX: هيدر 64 بايت + داتا مضغوطة zlib.
// الداتا فيها: جدول أقمار، قسم ترددات، سجلات قنوات كل واحد بينتهي بـ 55 55 00 00،
// وبعدهم بلوك المجموعات والإعدادات. التعديل المسموح هنا هو اسم القناة بس،
// وبيتم جوه حقل الاسم نفسه من غير ما طول السجل يتغير.
// الملف الأصلي ما بيتلمسش: الحفظ بيطلع نسخة جديدة.

// ===== CP1256 (نفس جدول التطبيق) =====
const List<int> kCdxCp1256Hi = [
  0x20AC, 0x067E, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, 0x02C6, 0x2030, 0x0679, 0x2039, 0x0152, 0x0686, 0x0698, 0x0688,
  0x06AF, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014, 0x06A9, 0x2122, 0x0691, 0x203A, 0x0153, 0x200C, 0x200D, 0x06BA,
  0x00A0, 0x060C, 0x00A2, 0x00A3, 0x00A4, 0x00A5, 0x00A6, 0x00A7, 0x00A8, 0x00A9, 0x06BE, 0x00AB, 0x00AC, 0x00AD, 0x00AE, 0x00AF,
  0x00B0, 0x00B1, 0x00B2, 0x00B3, 0x00B4, 0x00B5, 0x00B6, 0x00B7, 0x00B8, 0x00B9, 0x061B, 0x00BB, 0x00BC, 0x00BD, 0x00BE, 0x061F,
  0x06C1, 0x0621, 0x0622, 0x0623, 0x0624, 0x0625, 0x0626, 0x0627, 0x0628, 0x0629, 0x062A, 0x062B, 0x062C, 0x062D, 0x062E, 0x062F,
  0x0630, 0x0631, 0x0632, 0x0633, 0x0634, 0x0635, 0x0636, 0x00D7, 0x0637, 0x0638, 0x0639, 0x063A, 0x0640, 0x0641, 0x0642, 0x0643,
  0x00E0, 0x0644, 0x00E2, 0x0645, 0x0646, 0x0647, 0x0648, 0x00E7, 0x00E8, 0x00E9, 0x00EA, 0x00EB, 0x0649, 0x064A, 0x00EE, 0x00EF,
  0x064B, 0x064C, 0x064D, 0x064E, 0x00F4, 0x064F, 0x0650, 0x00F7, 0x0651, 0x00F9, 0x0652, 0x00FB, 0x00FC, 0x200E, 0x200F, 0x06D2,
];

final Map<int, int> _cp1256Rev = () {
  final m = <int, int>{};
  for (var i = 0; i < 0x80; i++) {
    m[i] = i;
  }
  for (var i = 0; i < kCdxCp1256Hi.length; i++) {
    m.putIfAbsent(kCdxCp1256Hi[i], () => 0x80 + i);
  }
  return m;
}();

/// فك اسم: 0x01 لاتيني (بايت = حرف)، 0x06 عربي (CP1256)، 0 = من غير علامة.
/// بيشيل التطويل (U+0640) اللي في آخر الاسم — تعبئة الحقل بتطلع تطويل.
/// بايت التطويل في ترميز CP1256 اللي بيستخدمه ملف CDX.
const int kCdxTatweel = 0xDC;

String stripTatweel(String s) {
  var e = s.length;
  while (e > 0 && s.codeUnitAt(e - 1) == 0x0640) {
    e--;
  }
  return e == s.length ? s : s.substring(0, e);
}

String cdxDecode(List<int> bytes, int tag) {
  if (tag == 1) return stripTatweel(String.fromCharCodes(bytes));
  return stripTatweel(String.fromCharCodes([for (final x in bytes) x < 0x80 ? x : kCdxCp1256Hi[x - 0x80]]));
}

/// ترميز اسم بترميز الحقل. بيرجع null لو فيه حرف مش موجود في الترميز ده.
List<int>? cdxEncode(String text, int tag) {
  final out = <int>[];
  for (final c in text.codeUnits) {
    if (c < 0x80) {
      out.add(c);
    } else if (tag == 1) {
      if (c > 0xFF) return null;
      out.add(c);
    } else {
      final b = _cp1256Rev[c];
      if (b == null) return null;
      out.add(b);
    }
  }
  return out;
}

bool _isText(int b) => b == 0x20 || (b >= 0x21 && b <= 0x7e) || b >= 0x80;

int _a4(int n) => (n + 3) & ~3;

class CdxChan {
  final int index;
  final bool radio;
  final int fieldOff;
  final int fieldLen;
  final int tag;
  final int recStart;
  final int recEnd;
  String name;
  CdxChan(this.index, this.radio, this.fieldOff, this.fieldLen, this.tag, this.recStart, this.recEnd, this.name);
  int get cap => fieldLen - (tag == 0 ? 0 : 1);
  int get textOff => fieldOff + (tag == 0 ? 0 : 1);
}

class CdxTp {
  final int index;
  final int freq;
  final int sym;
  final int satIdx;
  final int flags;
  CdxTp(this.index, this.freq, this.sym, this.satIdx, this.flags);
}

class CdxSat {
  final int index;
  final String name;
  CdxSat(this.index, this.name);
}

class CdxOpen {
  final CdxFile? file;
  final String? error;
  CdxOpen(this.file, this.error);
}

class CdxFile {
  final Uint8List container;
  final Uint8List payload;
  final String ver;
  final int satsN, tpsN, tvN, radN, satSz;
  final int sizeAdj;
  final List<CdxChan> chans;
  final List<CdxTp> tps;
  final List<CdxSat> sats;
  final bool lastOpenEnded;

  CdxFile._(this.container, this.payload, this.ver, this.satsN, this.tpsN, this.tvN, this.radN, this.satSz,
      this.sizeAdj, this.chans, this.tps, this.sats, this.lastOpenEnded);

  int get total => tvN + radN;
  List<CdxChan> get tv => [for (final c in chans) if (!c.radio) c];
  List<CdxChan> get radio => [for (final c in chans) if (c.radio) c];

  static int u16(Uint8List b, int o) => b[o] | (b[o + 1] << 8);
  static int u32(Uint8List b, int o) => b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24);

  /// اسم الحقل: ترتيب الاسم (tag? + نص) مع حشو أصفار لحد حدود 4.
  /// بندور على أطول طول بيخلّي الحشو كله أصفار والباقي من السجل مضاعف 4.
  static List<int>? _fieldAt(Uint8List p, int start, int limit, {required bool needTail}) {
    final tag = (p[start] >= 1 && p[start] <= 15) ? p[start] : 0;
    final t0 = start + (tag == 0 ? 0 : 1);
    var i = t0;
    while (i < limit && p[i] != 0 && _isText(p[i])) {
      i++;
    }
    for (var len = i - t0; len >= 1; len--) {
      final flen = _a4((tag == 0 ? 0 : 1) + len);
      final fe = start + flen;
      if (fe > limit) continue;
      var padOk = true;
      for (var j = t0 + len; j < fe; j++) {
        if (p[j] != 0) {
          padOk = false;
          break;
        }
      }
      if (!padOk) continue;
      if (needTail) {
        final rest = limit - fe;
        if (rest < 0 || rest % 4 != 0) continue;
      }
      return [tag, len, flen];
    }
    return null;
  }

  static CdxOpen open(Uint8List b) {
    if (b.length < 80) return CdxOpen(null, 'الملف أصغر من إنه يكون ملف CDX (${b.length} بايت).');
    if (b[0] != 0x43 || b[1] != 0x44 || b[2] != 0x58 || b[3] != 0x00) {
      return CdxOpen(null, 'مش ملف GX CDX: البداية مش CDX.');
    }
    var vEnd = 4;
    while (vEnd < 28 && b[vEnd] != 0) {
      vEnd++;
    }
    final ver = String.fromCharCodes(b.sublist(4, vEnd));
    if (!ver.startsWith('GXDatabaseV')) {
      return CdxOpen(null, 'النسخة "$ver" مش معروفة، فمش هنعدّل فيها.');
    }
    final sizeField = u32(b, 28);
    final compSize = u32(b, 56);
    if (compSize != b.length - 64) {
      return CdxOpen(null, 'حجم الجزء المضغوط في الهيدر ($compSize) مش مطابق للملف (${b.length - 64}).');
    }
    Uint8List pay;
    try {
      pay = Uint8List.fromList(dio.ZLibDecoder().convert(b.sublist(64)));
    } catch (_) {
      return CdxOpen(null, 'الجزء المضغوط مش zlib سليم.');
    }
    var adj = -1;
    if (sizeField == pay.length) {
      adj = 0;
    } else if (sizeField == pay.length + 24) {
      adj = 24;
    } else {
      return CdxOpen(null, 'حجم البيانات في الهيدر ($sizeField) مش مطابق للمفكوك (${pay.length}).');
    }
    final satsN = u16(b, 32), tpsN = u16(b, 34), tvN = u16(b, 36), radN = u16(b, 38), satSz = u16(b, 40);
    if (satSz != 28) return CdxOpen(null, 'حجم سجل القمر $satSz مش 28، فالتخطيط مختلف عن اللي اتعمل عليه.');
    final n = tvN + radN;
    if (n < 1) return CdxOpen(null, 'الملف بيقول إن فيه صفر قنوات.');

    // علامات نهاية السجلات
    final marks = <int>[];
    for (var i = 0; i + 4 <= pay.length; i++) {
      if (pay[i] == 0x55 && pay[i + 1] == 0x55 && pay[i + 2] == 0 && pay[i + 3] == 0) {
        marks.add(i);
        i += 3;
      }
    }
    if (marks.length != n) {
      return CdxOpen(null, 'عدد علامات نهاية السجلات (${marks.length}) مش مطابق لعدد القنوات في الهيدر ($n).');
    }

    // مكان اسم القناة جوه السجل: ثابت في الملف، بنستنتجه من السجلات نفسها.
    var bestOff = -1, bestCount = -1;
    for (var off = 24; off <= 48; off++) {
      var c = 0;
      for (var k = 0; k + 1 < marks.length; k++) {
        final s = marks[k] + 4, e = marks[k + 1] + 4;
        if (s + off + 4 > e) continue;
        if (_fieldAt(pay, s + off, e - 4, needTail: true) != null) c++;
      }
      if (c > bestCount) {
        bestCount = c;
        bestOff = off;
      }
    }
    if (bestOff < 0 || bestCount != n - 1) {
      return CdxOpen(null, 'مقدرتش أحدد مكان اسم القناة في كل سجل (نجح $bestCount من ${n - 1}).');
    }

    final chans = <CdxChan>[];
    for (var k = 0; k + 1 < marks.length; k++) {
      final s = marks[k] + 4, e = marks[k + 1] + 4;
      final f = _fieldAt(pay, s + bestOff, e - 4, needTail: true);
      if (f == null) return CdxOpen(null, 'سجل قناة رقم ${k + 1} مش مفهوم، فمش هنعدّل في الملف.');
      final tag = f[0], len = f[1], flen = f[2];
      final name = cdxDecode(pay.sublist(s + bestOff + (tag == 0 ? 0 : 1), s + bestOff + (tag == 0 ? 0 : 1) + len), tag);
      chans.add(CdxChan(k, k >= tvN, s + bestOff, flen, tag, s, e, name));
    }
    // السجل الأخير مالوش علامة نهاية — بس حقل الاسم بتاعه بيبدأ بنفس الإزاحة.
    final lastStart = marks[marks.length - 1] + 4;
    final lf = _fieldAt(pay, lastStart + bestOff, pay.length, needTail: false);
    if (lf == null) return CdxOpen(null, 'آخر سجل قناة مش مفهوم، فمش هنعدّل في الملف.');
    final ltag = lf[0], llen = lf[1], lflen = lf[2];
    final lname = cdxDecode(pay.sublist(lastStart + bestOff + (ltag == 0 ? 0 : 1), lastStart + bestOff + (ltag == 0 ? 0 : 1) + llen), ltag);
    chans.add(CdxChan(n - 1, (n - 1) >= tvN, lastStart + bestOff, lflen, ltag, lastStart, -1, lname));

    // الأقمار
    final sats = <CdxSat>[];
    final satEnd = satsN * satSz;
    if (satEnd > pay.length) return CdxOpen(null, 'جدول الأقمار أطول من البيانات.');
    for (var i = 0; i < satsN; i++) {
      final o = i * satSz + 1;
      var j = o;
      while (j < i * satSz + satSz && pay[j] != 0) {
        j++;
      }
      sats.add(CdxSat(i, cdxDecode(pay.sublist(o, j), 0)));
    }

    // الترددات
    final tps = <CdxTp>[];
    var pos = satEnd;
    final tpEnd = marks[0];
    var guard = 0;
    while (pos + 12 <= tpEnd && guard < 200000) {
      guard++;
      if (pay[pos] == 0xaa && pay[pos + 1] == 0xaa) {
        tps.add(CdxTp(tps.length, u16(pay, pos + 4), u16(pay, pos + 6), u16(pay, pos + 10) >> 4, u16(pay, pos + 2)));
        pos += 12;
      } else {
        final f = _fieldAt(pay, pos, tpEnd, needTail: false);
        if (f == null) break;
        pos += f[2];
      }
    }

    return CdxOpen(
      CdxFile._(b, pay, ver, satsN, tpsN, tvN, radN, satSz, adj, chans, tps, sats, true),
      null,
    );
  }
}

class CdxDraft {
  Uint8List payload;
  final Uint8List container;
  final CdxFile base;
  final String fileName;
  final List<String> log = <String>[];

  static const int _maxHist = 8;
  final List<Uint8List> _hist = <Uint8List>[];
  final List<List<String>> _hlog = <List<String>>[];
  int _hi = 0;

  CdxDraft(this.container, this.base, this.fileName) : payload = Uint8List.fromList(base.payload) {
    _hist.add(payload);
    _hlog.add(<String>[]);
  }

  bool get dirty => log.isNotEmpty;
  bool get canUndo => _hi > 0;
  bool get canRedo => _hi < _hist.length - 1;

  bool undo() {
    if (!canUndo) return false;
    _hi--;
    payload = _hist[_hi];
    log
      ..clear()
      ..addAll(_hlog[_hi]);
    return true;
  }

  bool redo() {
    if (!canRedo) return false;
    _hi++;
    payload = _hist[_hi];
    log
      ..clear()
      ..addAll(_hlog[_hi]);
    return true;
  }

  void _commit(Uint8List next, String desc) {
    final lg = List<String>.of(log)..add(desc);
    _hist.length = _hi + 1;
    _hlog.length = _hi + 1;
    _hist.add(next);
    _hlog.add(lg);
    if (_hist.length > _maxHist) {
      _hist.removeAt(0);
      _hlog.removeAt(0);
    }
    _hi = _hist.length - 1;
    payload = next;
    log
      ..clear()
      ..addAll(lg);
  }

  int tagOf(int i) {
    final c = base.chans[i];
    final t = payload[c.fieldOff];
    return (t >= 1 && t <= 15) ? t : 0;
  }

  /// أقصى طول آمن لاسم القناة دي. بنقف عند حد الحقل، ولو البايت اللي بعد
  /// الحقل صفر (يعني حد الحقل نفسه مش مؤكد) بنقف عند آخر حرف من الاسم الحالي.
  int capOf(int i) {
    final c = base.chans[i];
    final tag = tagOf(i);
    final t0 = c.fieldOff + (tag == 0 ? 0 : 1);
    final end = c.fieldOff + c.fieldLen;
    final after = end;
    if (after >= payload.length || payload[after] != 0) return end - t0;
    var j = t0;
    while (j < end && payload[j] != 0) {
      j++;
    }
    return j - t0;
  }

  String nameOf(int i) {
    final c = base.chans[i];
    final tag = tagOf(i);
    var j = c.fieldOff + (tag == 0 ? 0 : 1);
    final end = c.fieldOff + c.fieldLen;
    while (j < end && payload[j] != 0) {
      j++;
    }
    return cdxDecode(payload.sublist(c.fieldOff + (tag == 0 ? 0 : 1), j), tag);
  }

  /// بيرتب الاسم الجديد: ترميز الحقل زي ما هو، وبعده ترميز عربي (0x06).
  /// بيرجع (علامة الترميز، البايتات) أو null لو مش فاضي في الحقل.
  (int, List<int>)? _plan(CdxChan c, int curTag, String clean) {
    var tag = curTag;
    var bytes = cdxEncode(clean, tag);
    final cap = c.fieldLen - (tag == 0 ? 0 : 1);
    var fits = bytes != null && bytes.length <= cap;
    if (!fits) {
      final alt = cdxEncode(clean, 6);
      if (alt != null && alt.length + 1 <= c.fieldLen) {
        tag = 6;
        bytes = alt;
        fits = true;
      }
    }
    if (!fits || bytes == null) return null;
    return (tag, bytes);
  }

  void _write(Uint8List next, CdxChan c, int tag, List<int> bytes, bool pad) {
    next.setRange(c.fieldOff, c.fieldOff + c.fieldLen, List<int>.filled(c.fieldLen, 0));
    final t0 = c.fieldOff + (tag == 0 ? 0 : 1);
    if (tag != 0) next[c.fieldOff] = tag;
    next.setRange(t0, t0 + bytes.length, bytes);
    if (pad && tag == 6) {
      for (var j = t0 + bytes.length; j < c.fieldOff + c.fieldLen; j++) {
        next[j] = kCdxTatweel;
      }
      // التطويل لازم يفضل مقروء بنفس حدود الحقل. لو الحدود اتلغبطت بنرجع أصفار.
      final lim = c.recEnd > 0 ? c.recEnd - 4 : next.length;
      final chk = CdxFile._fieldAt(next, c.fieldOff, lim, needTail: c.recEnd > 0);
      if (chk == null || chk[2] != c.fieldLen) {
        for (var j = t0 + bytes.length; j < c.fieldOff + c.fieldLen; j++) {
          next[j] = 0;
        }
      }
    }
  }

  /// غيّر اسم قناة. بيرجع رسالة الخطأ، أو null لو نجح.
  String? rename(int i, String name, {bool pad = false}) {
    if (i < 0 || i >= base.chans.length) return 'قناة مش موجودة.';
    final c = base.chans[i];
    final clean = name.trim();
    final old = nameOf(i);
    if (clean.isEmpty) return 'الاسم فاضي.';
    if (clean == old) return 'الاسم زي ما هو، مفيش تغيير.';
    final pl = _plan(c, tagOf(i), clean);
    if (pl == null) return 'الاسم أطول من المساحة المتاحة في الملف ده (${capOf(i)} بايت).';
    final next = Uint8List.fromList(payload);
    _write(next, c, pl.$1, pl.$2, pad);
    _commit(next, 'اسم قناة: «$old» ← «$clean»');
    return null;
  }

  /// أسماء مجموعة قنوات في خطوة واحدة. بيرجع عدد اللي اتغير.
  int renameMany(List<int> idxs, String Function(int i, String old) nameFor, {bool pad = false}) {
    if (idxs.isEmpty) return 0;
    final next = Uint8List.fromList(payload);
    var changed = 0, skipped = 0;
    for (final i in idxs) {
      if (i < 0 || i >= base.chans.length) continue;
      final old = nameOf(i);
      final clean = nameFor(i, old).trim();
      if (clean.isEmpty || clean == old) continue;
      final pl = _plan(base.chans[i], tagOf(i), clean);
      if (pl == null) {
        skipped++;
        continue;
      }
      _write(next, base.chans[i], pl.$1, pl.$2, pad);
      changed++;
    }
    if (changed == 0) return 0;
    _commit(next, 'أسماء $changed قناة اتغيرت${skipped > 0 ? ' · $skipped مش فاضيين' : ''}');
    return changed;
  }

  /// يبني الملف الجديد. لو مفيش تعديل بيرجّع الأصل بايت ببايت.
  Uint8List build() {
    if (!dirty) return Uint8List.fromList(container);
    final comp = Uint8List.fromList(dio.ZLibEncoder(level: 9).convert(payload));
    final out = Uint8List(64 + comp.length);
    out.setRange(0, 64, container);
    final adj = base.sizeAdj;
    final size = payload.length + adj;
    out[28] = size & 0xFF;
    out[29] = (size >> 8) & 0xFF;
    out[30] = (size >> 16) & 0xFF;
    out[31] = (size >> 24) & 0xFF;
    final cs = comp.length;
    out[56] = cs & 0xFF;
    out[57] = (cs >> 8) & 0xFF;
    out[58] = (cs >> 16) & 0xFF;
    out[59] = (cs >> 24) & 0xFF;
    out.setRange(64, 64 + comp.length, comp);
    return out;
  }
}

class BinLayout {
  final int satSz, tpSz, rec, radRec, pre;
  const BinLayout(this.satSz, this.tpSz, this.rec, this.radRec, this.pre);

  String get key => 'sat$satSz-tp$tpSz-rec$rec-rad$radRec-pre$pre';

  /// وصف عربي مختصر يظهر في شاشة الملف.
  String get labelAr => 'قمر $satSz · تردد $tpSz · قناة $rec';
}

class BinChannel {
  final int index;
  final bool radio;
  final String name;
  final int type, tp, sid, fav;
  final bool scrambled, hd;
  const BinChannel({
    required this.index,
    required this.radio,
    required this.name,
    required this.type,
    required this.tp,
    required this.sid,
    required this.fav,
    required this.scrambled,
    required this.hd,
  });
}

class BinTp {
  final int index, freq, sym, sat;
  final bool polH;
  const BinTp({
    required this.index,
    required this.freq,
    required this.sym,
    required this.polH,
    required this.sat,
  });
}

class BinSat {
  final int index;
  final String name;
  final int angle;
  const BinSat({required this.index, required this.name, required this.angle});
}

/// نتيجة الفتح: ملف مقروء، أو سبب الرفض مع اسم العيلة.
class BinOpen {
  final BinFile? file;
  final String family;
  final String? error;
  const BinOpen({this.file, required this.family, this.error});
  bool get ok => file != null;
}

class BinFile {
  final Uint8List raw;
  final BinLayout lay;
  final int tps, tvN, radN, satN;

  BinFile._(this.raw, this.lay, this.tps, this.tvN, this.radN, this.satN);

  int get satOff => 24 + lay.pre;
  int get tpOff => satOff + satN * lay.satSz;
  int get tvOff => tpOff + tps * lay.tpSz;
  int get radOff => tvOff + tvN * lay.rec;

  int get freqOff => lay.tpSz >= 32 ? 16 : (lay.tpSz == 20 ? 4 : 0);
  int get symOff => freqOff + 2;
  int get polOff => lay.tpSz >= 32 ? 24 : 8;

  int satRec(int i) => satOff + i * lay.satSz;
  int tpRec(int i) => tpOff + i * lay.tpSz;
  int chRec(int i, {bool radio = false}) =>
      radio ? radOff + i * lay.radRec : tvOff + i * lay.rec;

  int chCount({bool radio = false}) => radio ? radN : tvN;

  static int u16(List<int> b, int o) => b[o] | (b[o + 1] << 8);
  static int u32(List<int> b, int o) =>
      b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24);

  // -- قراءة الحقول ------------------------------------------------------
  String chName(int i, {bool radio = false}) {
    final o = chRec(i, radio: radio) + 2;
    return decodeBinName(raw.sublist(o, o + 42));
  }

  int chTp(int i, {bool radio = false}) => u16(raw, chRec(i, radio: radio) + 44);
  int chSid(int i, {bool radio = false}) => u16(raw, chRec(i, radio: radio) + 46);
  int chFav(int i, {bool radio = false}) => raw[chRec(i, radio: radio) + 52];
  bool chScrambled(int i, {bool radio = false}) =>
      (raw[chRec(i, radio: radio) + 53] & 0x10) != 0;
  bool chHd(int i, {bool radio = false}) =>
      (u16(raw, chRec(i, radio: radio) + 54) & 1) != 0;

  int tpFreq(int i) => u16(raw, tpRec(i) + freqOff);
  int tpSym(int i) => u16(raw, tpRec(i) + symOff);
  bool tpPolH(int i) => lay.tpSz >= 20 && raw[tpRec(i) + polOff] == 1;
  int tpSat(int i) => lay.tpSz >= 20 ? raw[tpRec(i) + 25] : 0;

  /// اسم مزوّد الخدمة اللي جوه سجل التردد (16 بايت في التخطيطات الكبيرة).
  String tpName(int i) {
    if (lay.tpSz < 32) return '';
    final o = tpRec(i);
    return decodeBinName(raw.sublist(o, o + 16));
  }

  String satName(int i) {
    final o = satRec(i) + 4;
    return decodeBinName(raw.sublist(o, o + 20));
  }

  int satAngle(int i) => u32(raw, satRec(i) + 24);

  List<BinChannel> channels({bool radio = false}) => [
        for (var i = 0; i < chCount(radio: radio); i++)
          BinChannel(
            index: i,
            radio: radio,
            name: chName(i, radio: radio),
            type: raw[chRec(i, radio: radio) + 1],
            tp: chTp(i, radio: radio),
            sid: chSid(i, radio: radio),
            fav: chFav(i, radio: radio),
            scrambled: chScrambled(i, radio: radio),
            hd: chHd(i, radio: radio),
          ),
      ];

  List<BinTp> transponders() => [
        for (var i = 0; i < tps; i++)
          BinTp(
            index: i,
            freq: tpFreq(i),
            sym: tpSym(i),
            polH: tpPolH(i),
            sat: tpSat(i),
          ),
      ];

  List<BinSat> satellites() => [
        for (var i = 0; i < satN; i++)
          BinSat(index: i, name: satName(i), angle: satAngle(i)),
      ];

  // -- البحث عن التخطيط --------------------------------------------------
  static List<BinLayout> layouts(Uint8List raw) {
    final out = <BinLayout>[];
    if (raw.length < 24 || !_isDb15(raw)) return out;
    final tps = u32(raw, 8), tv = u32(raw, 12), rad = u32(raw, 16), sats = u32(raw, 20);
    if (tps > 50000 || tv > 100000 || rad > 100000 || sats > 5000) return out;
    for (final satSz in const [36, 32]) {
      for (final tpSz in const [36, 32, 20, 16]) {
        for (final pre in const [0, 4]) {
          final base = 24 + pre + sats * satSz + tps * tpSz;
          final rest = raw.length - base;
          if (rest < 0) continue;
          for (var rec = 84; rec <= 140; rec += 2) {
            for (final radRec in {rec, 108, 116}) {
              if (tv * rec + rad * radRec == rest) {
                out.add(BinLayout(satSz, tpSz, rec, radRec, pre));
              }
            }
          }
        }
      }
    }
    return out;
  }

  static bool _isDb15(Uint8List b) =>
      b.length >= 4 && b[0] == 0x64 && b[1] == 0x62 && b[2] == 0x31 && b[3] == 0x35;

  /// نفس فحوصات المحرر: عيّنة من السجلات لازم تبقى منطقية قبل ما نقبل التخطيط.
  static bool _sampleOk(Uint8List raw, BinLayout lay) {
    final db = BinFile._(
      raw,
      lay,
      u32(raw, 8),
      u32(raw, 12),
      u32(raw, 16),
      u32(raw, 20),
    );
    if (db.tvOff > raw.length || db.radOff > raw.length) return false;
    if (db.satOff + db.satN * lay.satSz > raw.length) return false;
    for (var i = 0; i < db.satN; i++) {
      final o = db.satRec(i) + 4;
      if (o + 20 > raw.length) return false;
      var any = false;
      for (var k = o; k < o + 20; k++) {
        if (raw[k] != 0) {
          any = true;
          break;
        }
      }
      if (!any) return false;
    }
    final tpsN = db.tps < 20 ? db.tps : 20;
    for (var i = 0; i < tpsN; i++) {
      final f = db.tpFreq(i);
      if (f < 2800 || f > 14000) return false;
    }
    final tvN = db.tvN < 300 ? db.tvN : 300;
    for (var i = 0; i < tvN; i++) {
      if (db.raw[db.chRec(i) + 1] != 1) return false;
      if (db.tps > 0 && db.chTp(i) >= db.tps) return false;
    }
    final radN = db.radN < 300 ? db.radN : 300;
    for (var i = 0; i < radN; i++) {
      if (db.raw[db.chRec(i, radio: true) + 1] != 2) return false;
      if (db.tps > 0 && db.chTp(i, radio: true) >= db.tps) return false;
    }
    if (db.satN > 0 && lay.tpSz >= 20) {
      for (var i = 0; i < db.tps; i++) {
        if (db.tpSat(i) >= db.satN) return false;
      }
    }
    return true;
  }

  /// فتح ملف: أول تخطيط يعدّي الفحوصات، بنفس ترتيب بحث المحرر.
  static BinOpen open(Uint8List raw) {
    final family = familyOf(raw);
    if (raw.length < 24) {
      return BinOpen(family: family, error: 'الملف أصغر من إنه يكون ملف قنوات (${raw.length} بايت).');
    }
    if (!_isDb15(raw)) {
      return BinOpen(family: family, error: 'الملف مش من صيغة db15.');
    }
    final cands = layouts(raw);
    if (cands.isEmpty) {
      return BinOpen(
        family: family,
        error: 'مفيش تخطيط سجلات بيغطي الملف كله بالظبط، فمش هنعدّل فيه.',
      );
    }
    for (final lay in cands) {
      if (_sampleOk(raw, lay)) {
        return BinOpen(
          family: family,
          file: BinFile._(raw, lay, u32(raw, 8), u32(raw, 12), u32(raw, 16), u32(raw, 20)),
        );
      }
    }
    return BinOpen(
      family: family,
      error: 'جربنا ${cands.length} تخطيط ومفيش واحد سجلاته منطقية، فمش هنعدّل فيه.',
    );
  }

  /// اسم عيلة الملف من أول بايتات. ده بيدينا رسالة واضحة بدل التخمين.
  static String familyOf(Uint8List b) {
    if (b.length < 4) return 'ملف صغير';
    final m = b.sublist(0, 4);
    String hex(List<int> v) => v.map((e) => e.toRadixString(16).padLeft(2, '0')).join(' ');
    bool eq(List<int> v) {
      for (var i = 0; i < v.length; i++) {
        if (m[i] != v[i]) return false;
      }
      return true;
    }

    if (eq([0x64, 0x62, 0x31, 0x35])) return 'Sunplus db15';
    if (eq([0x2A, 0x5E, 0x5F, 0x5E])) return 'Montage / Chmax';
    if (eq([0x43, 0x44, 0x58, 0x00])) return 'GX (CDX)';
    if (eq([0x53, 0x51, 0x4C, 0x69])) return 'Twin (قاعدة SQLite)';
    if (eq([0x52, 0x61, 0x72, 0x21])) return 'أرشيف RAR مضغوط';
    if (eq([0xAA, 0x55, 0xAA, 0x55])) return 'GX (فلاشة كاملة)';
    if (eq([0x44, 0x42, 0x5F, 0x30])) return 'Sunplus DB_0';
    if (eq([0x30, 0x00, 0x49, 0x53])) return 'Sunplus (صيغة 49 53)';
    if (eq([0x02, 0x00, 0x00, 0x41]) || eq([0x00, 0x00, 0x00, 0x41])) return 'Ali 3329';
    if (eq([0x80, 0x00, 0x00, 0x00])) return 'Montage (دَمب)';
    if (eq([0x54, 0x67, 0x38, 0x4B])) return 'GX (Tg8K)';
    if (eq([0x53, 0x67, 0x38, 0x4B])) return 'GX (Sg8K)';
    if (eq([0x34, 0x78, 0x56, 0x12])) return 'Montage (4xV)';
    if (eq([0x4E, 0x6F, 0x76, 0x61])) return 'Novatek (DBN)';
    if (eq([0x58, 0x2C, 0x64, 0xFB]) || eq([0xA7, 0x4C, 0x64, 0xFB])) return 'Sunplus DBM';
    if (eq([0x7B, 0x22, 0x54, 0x79]) || eq([0x7B, 0x22, 0x73, 0x61])) return 'JSON (SDX)';
    return 'صيغة مش معروفة (${hex(m)})';
  }
}

/// مسودة تعديل: بايتات الملف + سجل التغييرات.
/// كل تعديل بيتحقق بإعادة فتح الملف كامل، ولو النتيجة مش مقروءة بيرجع نفسه.


// ================= قاموس الأسماء (مرحلة 6) =================
// قاموس بسيط: اسم إنجليزي ← اسم عربي. المطابقة بالاسم بالظبط أو ببادئة الاسم
// (زي «BEIN SPORTS» مع «BEIN SPORTS 1»)، والقاموس قابل للتعديل والاستيراد من ملف.
const Map<String, String> kDictStarter = {
  'mbc 1': 'إم بي سي 1',
  'mbc 2': 'إم بي سي 2',
  'mbc 3': 'إم بي سي 3',
  'mbc 4': 'إم بي سي 4',
  'mbc 5': 'إم بي سي 5',
  'mbc masr': 'إم بي سي مصر',
  'mbc drama': 'إم بي سي دراما',
  'mbc action': 'إم بي سي أكشن',
  'mbc max': 'إم بي سي ماكس',
  'mbc bollywood': 'إم بي سي بوليوود',
  'on e': 'أون إي',
  'on drama': 'أون دراما',
  'on sport': 'أون سبورت',
  'al nahar': 'النهار',
  'al nahar drama': 'النهار دراما',
  'al nahar sport': 'النهار سبورت',
  'cnn': 'سي إن إن',
  'bbc': 'بي بي سي',
  'sky news': 'سكاي نيوز',
  'bein sports': 'بي إن سبورت',
  'rotana cinema': 'روتانا سينما',
  'rotana classic': 'روتانا كلاسيك',
  'rotana khalejia': 'روتانا خليجية',
  'spacetoon': 'سبيستون',
  'majid': 'ماجد',
  'discovery': 'ديسكفري',
  'nat geo': 'ناشيونال جيوغرافيك',
  'al jazeera': 'الجزيرة',
  'al arabiya': 'العربية',
  'extra news': 'إكسترا نيوز',
  'dmc': 'دي إم سي',
  'nile drama': 'نايل دراما',
  'nile cinema': 'نايل سينما',
  'nile comedy': 'نايل كوميدي',
  'nile life': 'نايل لايف',
  'nile news': 'نايل نيوز',
  'dubai tv': 'دبي',
  'abu dhabi': 'أبو ظبي',
  'samar': 'سمر',
  'cbc': 'سي بي سي',
  'dream': 'دريم',
  'al kahera': 'القاهرة',
  'al oula': 'الأولى',
  'al masriya': 'المصرية',
};

Map<String, String> dictLoad() {
  try {
    final raw = Store.p.getString('name_dict');
    if (raw == null || raw.isEmpty) return Map.of(kDictStarter);
    final m = jsonDecode(raw);
    if (m is! Map) return Map.of(kDictStarter);
    final out = <String, String>{};
    m.forEach((k, v) {
      if ('$k'.trim().isNotEmpty && '$v'.trim().isNotEmpty) out['$k'.trim().toLowerCase()] = '$v'.trim();
    });
    return out.isEmpty ? Map.of(kDictStarter) : out;
  } catch (_) {
    return Map.of(kDictStarter);
  }
}

Future<void> dictSave(Map<String, String> d) =>
    Store.p.setString('name_dict', jsonEncode(d));

/// استيراد قاموس من نص: كل سطر «الإنجليزي <فاصل> العربي» (تاب، فاصلة، أو =).
Map<String, String> dictParse(String text) {
  final out = <String, String>{};
  for (final line in text.split(RegExp(r'[\r\n]'))) {
    final t = line.trim();
    if (t.isEmpty || t.startsWith('#')) continue;
    final m = RegExp(r'^(.+?)\s*(?:\t|=|,|;)\s*(.+)$').firstMatch(t);
    if (m == null) continue;
    final k = m.group(1)!.trim().toLowerCase();
    final v = m.group(2)!.trim();
    if (k.isNotEmpty && v.isNotEmpty) out[k] = v;
  }
  return out;
}

String dictNorm(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[\-_.,:;\u00a0]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// الاسم العربي لو في مطابقة، أو null. بالظبط الأول، وبعدين أطول بادئة.
String? dictArabic(String name, Map<String, String> dict) {
  final n = dictNorm(name);
  if (n.isEmpty) return null;
  final exact = dict[n];
  if (exact != null) return exact;
  final keys = dict.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  for (final k in keys) {
    if (n == k) return dict[k];
    if (n.startsWith('$k ') || n.startsWith('$k-')) {
      final rest = n.substring(k.length).trim();
      return rest.isEmpty ? dict[k] : '${dict[k]} $rest';
    }
  }
  return null;
}

// ================= دمج ملفات القنوات (مرحلة 5) =================
/// خطة الدمج: بنضيف قنوات الملف التاني اللي ترددها موجود في الأول بنفس (تردد/معدل/استقطاب).
/// القناة اللي ترددها مش موجود بتتساب وبتتعدّ، ومفيش تردد أو قمر بيتضاف — لأن ربط التردد
/// بقمره في الملف مش متأكدين منه، ومش هنكتب حاجة بالتخمين.
class BinMergePlan {
  final List<Uint8List> recs;
  final int skipped;
  final int otherTv;
  const BinMergePlan(this.recs, this.skipped, this.otherTv);
  int get added => recs.length;
  bool get ok => recs.isNotEmpty;
}

BinMergePlan? planMerge(BinFile a, BinFile b) {
  if (a.lay.key != b.lay.key) return null;
  final bTps = b.transponders();
  // ممكن يكون في أكتر من تردد بنفس (تردد/معدل/استقطاب) — بنحتفظ بكلهم
  // وبنفضّل نفس رقم التردد لو موجود، عشان الملف مع نفسه يطلع زي ما هو بالظبط.
  final keyToA = <String, List<int>>{};
  for (final t in a.transponders()) {
    keyToA.putIfAbsent('${t.freq}|${t.sym}|${t.polH ? 1 : 0}', () => <int>[]).add(t.index);
  }
  final rec = a.lay.rec;
  final out = <Uint8List>[];
  var skipped = 0;
  for (var i = 0; i < b.tvN; i++) {
    final tp = b.chTp(i);
    if (tp < 0 || tp >= bTps.length) {
      skipped++;
      continue;
    }
    final t = bTps[tp];
    final cand = keyToA['${t.freq}|${t.sym}|${t.polH ? 1 : 0}'];
    if (cand == null || cand.isEmpty) {
      skipped++;
      continue;
    }
    final ai = cand.contains(tp) ? tp : cand.first;
    final r = Uint8List.fromList(b.raw.sublist(b.chRec(i), b.chRec(i) + rec));
    r[44] = ai & 0xFF;
    r[45] = (ai >> 8) & 0xFF;
    out.add(r);
  }
  return BinMergePlan(out, skipped, b.tvN);
}

class BinDraft {
  Uint8List buf;
  final String fileName;
  final List<String> log = <String>[];

  // تاريخ التعديلات: كل خطوة بتحتفظ بالبايتات اللي بعدها. التراجع بيرجّع
  // النسخة اللي قبلها بالظبط، والإعادة بترجّع اللي بعدها.
  static const int _maxHist = 8;
  final List<Uint8List> _hist = <Uint8List>[];
  final List<List<String>> _hlog = <List<String>>[];
  int _hi = 0;

  BinDraft(this.buf, this.fileName) {
    _hist.add(buf);
    _hlog.add(<String>[]);
  }

  BinFile get view => BinFile.open(buf).file!;

  bool get canUndo => _hi > 0;
  bool get canRedo => _hi < _hist.length - 1;

  bool undo() {
    if (!canUndo) return false;
    _hi--;
    buf = _hist[_hi];
    log
      ..clear()
      ..addAll(_hlog[_hi]);
    return true;
  }

  bool redo() {
    if (!canRedo) return false;
    _hi++;
    buf = _hist[_hi];
    log
      ..clear()
      ..addAll(_hlog[_hi]);
    return true;
  }

  void _commit(Uint8List result, String desc) {
    final lg = List<String>.of(log)..add(desc);
    _hist.length = _hi + 1;
    _hlog.length = _hi + 1;
    _hist.add(result);
    _hlog.add(lg);
    if (_hist.length > _maxHist) {
      _hist.removeAt(0);
      _hlog.removeAt(0);
    }
    _hi = _hist.length - 1;
    buf = result;
    log
      ..clear()
      ..addAll(lg);
  }

  bool _apply(String desc, void Function(Uint8List next, BinFile v) mut) {
    final v = BinFile.open(buf).file;
    if (v == null) return false;
    final next = Uint8List.fromList(buf);
    Uint8List result = next;
    try {
      mut(next, v);
    } on _Replace catch (r) {
      result = r.bytes;
    } catch (_) {
      return false;
    }
    final check = BinFile.open(result);
    if (check.file == null) return false;
    _commit(result, desc);
    return true;
  }

  /// بيملا آخر حقل الاسم بتطويل (0xE0) — نفس اللي المحرر المرجعي بيعمله
  /// عشان الاسم العربي يطلع بعرض الحقل كله على الريسيفر.
  static Uint8List _padTatweel(Uint8List enc) {
    var last = enc.length - 1;
    while (last >= 0 && enc[last] == 0) {
      last--;
    }
    for (var i = last + 1; i < enc.length; i++) {
      enc[i] = 0xE0;
    }
    return enc;
  }

  bool renameChannel(int i, String name, {bool radio = false, bool pad = false}) {
    final old = view.chName(i, radio: radio);
    final clean = name.trim();
    if (clean.isEmpty || clean == old) return false;
    if (!binNameLossless(clean)) return false;
    return _apply(
      'اسم قناة: «$old» ← «$clean»',
      (next, v) {
        final o = v.chRec(i, radio: radio) + 2;
        var enc = encodeBinName(clean, 42);
        if (pad && enc.isNotEmpty && enc[0] == 2) enc = _padTatweel(enc);
        next.setRange(o, o + 42, enc);
      },
    );
  }

  /// أسماء مجموعة قنوات في خطوة واحدة: دخول واحد في التراجع، وسطر واحد في السجل.
  int renameMany(List<int> idxs, String Function(int i, String old) nameFor, {bool radio = false, bool pad = false}) {
    if (idxs.isEmpty) return 0;
    final olds = [for (final i in idxs) view.chName(i, radio: radio)];
    final news = [for (var k = 0; k < idxs.length; k++) nameFor(idxs[k], olds[k]).trim()];
    // أي اسم فيه حرف مش بيتكتب في الملف بيتساب زي ما هو بدل ما يتحوّل لـ'?'
    for (var k = 0; k < news.length; k++) {
      if (news[k].isNotEmpty && !binNameLossless(news[k])) news[k] = '';
    }
    var changed = 0;
    for (var k = 0; k < idxs.length; k++) {
      if (news[k].isNotEmpty && news[k] != olds[k]) changed++;
    }
    if (changed == 0) return 0;
    final ok = _apply(
      'أسماء $changed قناة اتغيرت (منها «${olds.firstWhere((o) => o.isNotEmpty, orElse: () => '')}»)',
      (next, v) {
        for (var k = 0; k < idxs.length; k++) {
          if (news[k].isEmpty || news[k] == olds[k]) continue;
          final o = v.chRec(idxs[k], radio: radio) + 2;
          var enc = encodeBinName(news[k], 42);
          if (pad && enc.isNotEmpty && enc[0] == 2) enc = _padTatweel(enc);
          next.setRange(o, o + 42, enc);
        }
      },
    );
    return ok ? changed : 0;
  }

  bool setTpFreq(int i, int freq) {
    if (freq < 2800 || freq > 14000) return false;
    final old = view.tpFreq(i);
    if (old == freq) return false;
    return _apply(
      'تردد: $old ← $freq ميجا',
      (next, v) {
        final o = v.tpRec(i) + v.freqOff;
        next[o] = freq & 0xFF;
        next[o + 1] = (freq >> 8) & 0xFF;
      },
    );
  }

  bool setTpSym(int i, int sym) {
    if (sym < 1000 || sym > 45000) return false;
    final old = view.tpSym(i);
    if (old == sym) return false;
    return _apply(
      'معدل الترميز: $old ← $sym',
      (next, v) {
        final o = v.tpRec(i) + v.symOff;
        next[o] = sym & 0xFF;
        next[o + 1] = (sym >> 8) & 0xFF;
      },
    );
  }

  /// استقطاب التردد: 1 = أفقي H، 0 = رأسي V (نفس البايت اللي القارئ بيقراه).
  bool setTpPol(int i, bool h) {
    if (i < 0 || i >= view.tps) return false;
    // التخطيطات الصغيرة (سجل تردد 16 بايت) القارئ مش بياخد منها الاستقطاب،
    // فمش بنكتب بايت القارئ مش بيقراه.
    if (view.lay.tpSz < 20) return false;
    if (view.tpPolH(i) == h) return false;
    final fr = view.tpFreq(i);
    return _apply(
      'استقطاب $fr ميجا: ${h ? 'أفقي H' : 'رأسي V'}',
      (next, v) {
        next[v.tpRec(i) + v.polOff] = h ? 1 : 0;
      },
    );
  }

  /// اسم مزوّد الخدمة جوه سجل التردد (16 بايت، نفس ترميز الأسماء).
  bool renameTp(int i, String name) {
    if (i < 0 || i >= view.tps) return false;
    if (view.lay.tpSz < 32) return false;
    final clean = name.trim();
    final old = view.tpName(i);
    if (clean == old) return false;
    if (clean.isEmpty && old.isEmpty) return false;
    return _apply(
      'اسم تردد: «$old» ← «$clean»',
      (next, v) {
        final o = v.tpRec(i);
        next.setRange(o, o + 16, encodeBinName(clean, 16));
      },
    );
  }

  /// اسم القمر (20 بايت بعد أول 4 بايت في سجل القمر).
  bool setSatName(int i, String name) {
    if (i < 0 || i >= view.satN) return false;
    final clean = name.trim();
    final old = view.satName(i);
    if (clean == old) return false;
    if (clean.isEmpty && old.isEmpty) return false;
    return _apply(
      'اسم قمر: «$old» ← «$clean»',
      (next, v) {
        final o = v.satRec(i) + 4;
        next.setRange(o, o + 20, encodeBinName(clean, 20));
      },
    );
  }

  /// موقع القمر بأعشار الدرجة (70 = 7.0).
  bool setSatAngle(int i, int tenths) {
    if (i < 0 || i >= view.satN) return false;
    if (tenths < 0 || tenths > 1800) return false;
    if (view.satAngle(i) == tenths) return false;
    final old = view.satAngle(i);
    return _apply(
      'موقع قمر: ${(old / 10).toStringAsFixed(1)}° ← ${(tenths / 10).toStringAsFixed(1)}°',
      (next, v) {
        final o = v.satRec(i) + 24;
        next[o] = tenths & 0xFF;
        next[o + 1] = (tenths >> 8) & 0xFF;
        next[o + 2] = 0;
        next[o + 3] = 0;
      },
    );
  }

  bool setFav(int i, bool fav, {bool radio = false}) {
    final old = view.chFav(i, radio: radio) != 0;
    if (old == fav) return false;
    final name = view.chName(i, radio: radio);
    return _apply(
      '${fav ? 'قفل' : 'فك قفل'} القناة: «$name»',
      (next, v) {
        next[v.chRec(i, radio: radio) + 52] = fav ? 1 : 0;
      },
    );
  }

  /// مسح قناة: بنشيل سجلها، بنزحزح اللي بعده سجل واحد، وبننقص العدّاد.
  bool deleteChannel(int i, {bool radio = false}) {
    final name = view.chName(i, radio: radio);
    return _apply(
      'مسح قناة: «$name»',
      (next, v) {
        final rec = radio ? v.lay.radRec : v.lay.rec;
        final o = v.chRec(i, radio: radio);
        final out = Uint8List(next.length - rec);
        out.setRange(0, o, next);
        out.setRange(o, out.length, next.sublist(o + rec));
        final cnt = v.chCount(radio: radio) - 1;
        final co = radio ? 16 : 12;
        out[co] = cnt & 0xFF;
        out[co + 1] = (cnt >> 8) & 0xFF;
        out[co + 2] = (cnt >> 16) & 0xFF;
        out[co + 3] = (cnt >> 24) & 0xFF;
        // الملف بيقصر سجل واحد، فبنرجع البايتات الجديدة لـ_apply
        throw _Replace(out);
      },
    );
  }

  /// تبديل مكان قناتين (الطول ما بيتغيرش).
  bool swapChannels(int i, int j, {bool radio = false}) {
    if (i == j) return false;
    final a = view.chName(i, radio: radio);
    final b = view.chName(j, radio: radio);
    return _apply(
      'ترتيب: «$a» في مكان «$b»',
      (next, v) {
        final rec = radio ? v.lay.radRec : v.lay.rec;
        final oa = v.chRec(i, radio: radio);
        final ob = v.chRec(j, radio: radio);
        final ra = Uint8List.fromList(next.sublist(oa, oa + rec));
        final rb = Uint8List.fromList(next.sublist(ob, ob + rec));
        next.setRange(oa, oa + rec, rb);
        next.setRange(ob, ob + rec, ra);
      },
    );
  }

  /// مفضلة/إلغاء مفضلة لمجموعة قنوات في خطوة واحدة (دخول واحد في التراجع).
  int setFavMany(List<int> idxs, bool fav, {bool radio = false}) {
    final n = view.chCount(radio: radio);
    var changed = 0;
    for (final i in idxs) {
      if (i < 0 || i >= n) continue;
      if ((view.chFav(i, radio: radio) != 0) != fav) changed++;
    }
    if (changed == 0) return 0;
    final ok = _apply(
      '${fav ? 'قفل' : 'فك قفل'} $changed قناة',
      (next, v) {
        for (final i in idxs) {
          if (i < 0 || i >= n) continue;
          if ((v.chFav(i, radio: radio) != 0) == fav) continue;
          next[v.chRec(i, radio: radio) + 52] = fav ? 1 : 0;
        }
      },
    );
    return ok ? changed : 0;
  }

  /// مسح مجموعة قنوات في خطوة واحدة. بيرجع عدد اللي اتمسح.
  int deleteMany(List<int> idxs, {bool radio = false}) {
    final n = view.chCount(radio: radio);
    final set = idxs.where((i) => i >= 0 && i < n).toSet().toList()..sort();
    if (set.isEmpty) return 0;
    final rec = radio ? view.lay.radRec : view.lay.rec;
    final ok = _apply(
      'مسح ${set.length} قناة',
      (next, v) {
        var out = next;
        for (final i in set.reversed) {
          final o = v.chRec(i, radio: radio);
          final b = Uint8List(out.length - rec);
          b.setRange(0, o, out);
          b.setRange(o, b.length, out.sublist(o + rec));
          out = b;
        }
        final cnt = n - set.length;
        final co = radio ? 16 : 12;
        out[co] = cnt & 0xFF;
        out[co + 1] = (cnt >> 8) & 0xFF;
        out[co + 2] = (cnt >> 16) & 0xFF;
        out[co + 3] = (cnt >> 24) & 0xFF;
        throw _Replace(out);
      },
    );
    return ok ? set.length : 0;
  }

  /// نقل قناة لمكان رقم في نفس الجدول (الباقي بيتزحزح).
  bool moveTo(int from, int to, {bool radio = false}) {
    final n = view.chCount(radio: radio);
    if (from < 0 || from >= n) return false;
    final t = to < 0 ? 0 : (to > n - 1 ? n - 1 : to);
    if (t == from) return false;
    final name = view.chName(from, radio: radio);
    return _apply(
      'نقل «$name» من ${from + 1} لـ ${t + 1}',
      (next, v) {
        final rec = radio ? v.lay.radRec : v.lay.rec;
        final recs = <Uint8List>[
          for (var i = 0; i < n; i++) Uint8List.fromList(next.sublist(v.chRec(i, radio: radio), v.chRec(i, radio: radio) + rec)),
        ];
        final moved = recs.removeAt(from);
        recs.insert(t, moved);
        for (var i = 0; i < n; i++) {
          next.setRange(v.chRec(i, radio: radio), v.chRec(i, radio: radio) + rec, recs[i]);
        }
      },
    );
  }

  /// ترتيب حسب التصنيفات: بيغيّر ترتيب سجلات القنوات بس، ومش بيلمس أي بايت جوه أي سجل.
  /// غير المطابق بييجي في الآخر بترتيبه الحالي (نفس اللي المحرر المرجعي بيقوله).
  int sortByCategory(List<(String, List<String>)> cats, {bool radio = false}) {
    final v = BinFile.open(buf).file;
    if (v == null) return 0;
    final n = v.chCount(radio: radio);
    if (n < 2) return 0;
    final catOf = <int>[];
    for (var i = 0; i < n; i++) {
      catOf.add(catIndexOf(v.chName(i, radio: radio), cats));
    }
    final order = <int>[for (var i = 0; i < n; i++) i]
      ..sort((a, b) => catOf[a] != catOf[b] ? catOf[a].compareTo(catOf[b]) : a.compareTo(b));
    var moved = 0;
    for (var i = 0; i < n; i++) {
      if (order[i] != i) moved++;
    }
    if (moved == 0) return 0;
    final ok = _apply(
      'ترتيب حسب التصنيفات: $moved قناة اتحركت',
      (next, v2) {
        final rec = radio ? v2.lay.radRec : v2.lay.rec;
        final base = radio ? v2.radOff : v2.tvOff;
        final block = Uint8List.fromList(next.sublist(base, base + n * rec));
        for (var i = 0; i < n; i++) {
          final src = order[i] * rec;
          next.setRange(base + i * rec, base + i * rec + rec, block.sublist(src, src + rec));
        }
      },
    );
    return ok ? moved : 0;
  }


  /// مرحلة 5: تنفيذ خطة الدمج — قنوات بتتضاف في آخر قايمة التلفزيون، والعدّاد بيزيد،
  /// والباقي (راديو + ذيل الملف) بيتزحزح زي ما هو.
  bool applyMerge(BinMergePlan p, String otherName) {
    final a = BinFile.open(buf).file;
    if (a == null || !p.ok) return false;
    final rec = a.lay.rec;
    final tvEnd = a.tvOff + a.tvN * rec;
    final out = Uint8List(a.raw.length + p.added * rec);
    out.setRange(0, tvEnd, a.raw);
    for (var i = 0; i < p.added; i++) {
      out.setRange(tvEnd + i * rec, tvEnd + (i + 1) * rec, p.recs[i]);
    }
    out.setRange(tvEnd + p.added * rec, out.length, a.raw.sublist(tvEnd));
    final cnt = a.tvN + p.added;
    out[12] = cnt & 0xFF;
    out[13] = (cnt >> 8) & 0xFF;
    out[14] = (cnt >> 16) & 0xFF;
    out[15] = (cnt >> 24) & 0xFF;
    final chk = BinFile.open(out).file;
    if (chk == null || chk.tvN != cnt) return false;
    _commit(out, 'دمج ${p.added} قناة من «$otherName»${p.skipped > 0 ? ' · اتساب ${p.skipped}' : ''}');
    return true;
  }

  Uint8List save() => Uint8List.fromList(buf);
}

/// المسح بيغيّر طول الملف، فبنستخدم استثناء داخلي يحمل البايتات الجديدة.
class _Replace implements Exception {
  final Uint8List bytes;
  _Replace(this.bytes);
}

// ================= الأسماء: ISO-8859-6 للعربي · Latin-1 لغيره =================
// الجدول مأخوذ من ترميز ISO-8859-6 نفسه (مش تخمين)، والنصف الأعلى بس اللي
// بيختلف عن ASCII.

const Map<int, String> _iso6 = {
  0xA0: '\u00A0', 0xA4: '\u00A4', 0xAC: '\u060C', 0xAD: '\u00AD',
  0xBB: '\u061B', 0xBF: '\u061F',
  0xC1: '\u0621', 0xC2: '\u0622', 0xC3: '\u0623', 0xC4: '\u0624',
  0xC5: '\u0625', 0xC6: '\u0626', 0xC7: '\u0627', 0xC8: '\u0628',
  0xC9: '\u0629', 0xCA: '\u062A', 0xCB: '\u062B', 0xCC: '\u062C',
  0xCD: '\u062D', 0xCE: '\u062E', 0xCF: '\u062F', 0xD0: '\u0630',
  0xD1: '\u0631', 0xD2: '\u0632', 0xD3: '\u0633', 0xD4: '\u0634',
  0xD5: '\u0635', 0xD6: '\u0636', 0xD7: '\u0637', 0xD8: '\u0638',
  0xD9: '\u0639', 0xDA: '\u063A',
  0xE0: '\u0640', 0xE1: '\u0641', 0xE2: '\u0642', 0xE3: '\u0643',
  0xE4: '\u0644', 0xE5: '\u0645', 0xE6: '\u0646', 0xE7: '\u0647',
  0xE8: '\u0648', 0xE9: '\u0649', 0xEA: '\u064A', 0xEB: '\u064B',
  0xEC: '\u064C', 0xED: '\u064D', 0xEE: '\u064E', 0xEF: '\u064F',
  0xF0: '\u0650', 0xF1: '\u0651', 0xF2: '\u0652',
};

final Map<int, int> _iso6Rev = {
  for (final e in _iso6.entries) e.value.codeUnitAt(0): e.key,
};

String _latin1(List<int> bytes) => String.fromCharCodes(bytes);

/// فك اسم من حقل ثابت: أول بايت ممكن يكون علامة الترميز (2 = عربي).
String decodeBinName(List<int> field) => stripTatweel(_decodeBinNameRaw(field));

String _decodeBinNameRaw(List<int> field) {
  var end = field.indexOf(0);
  if (end < 0) end = field.length;
  if (end == 0) return '';
  final head = field[0];
  if (head == 2 || head == 21) {
    final body = field.sublist(1, end);
    try {
      return utf8.decode(body);
    } catch (_) {
      return body.map((b) => _iso6[b] ?? _latin1([b])).join();
    }
  }
  if (head >= 1 && head <= 11) {
    // علامات تراميز تانية مش موجودة في المكتبة اللي عندنا؛ بنقراها Latin-1.
    return _latin1(field.sublist(1, end));
  }
  return _latin1(field.sublist(0, end));
}

/// ترميز اسم لحقل ثابت العرض. العربي بياخد 0x02 قبله، زي ما المحرر بيعمل.

/// هل الاسم ده ممكن يتكتب في الملف من غير ما يخسر حرف؟
/// المسار العربي (بايت 2 + ISO-8859-6) بيرمي '?' لأي حرف مش في الجدول (زي ü)،
/// فبنرفض الاسم بدل ما نكتب حرف غلط من غير ما حد ياخد باله.
bool binNameLossless(String name) {
  if (name.codeUnits.every((c) => c <= 0xFF)) return true;
  for (final c in name.codeUnits) {
    if (c < 0x80) continue;
    if (!_iso6Rev.containsKey(c)) return false;
  }
  return true;
}

Uint8List encodeBinName(String name, int width) {
  final out = <int>[];
  final latin = name.codeUnits.every((c) => c <= 0xFF);
  if (latin) {
    out.addAll(name.codeUnits);
  } else {
    out.add(2);
    for (final c in name.codeUnits) {
      if (c < 0x80) {
        out.add(c); // ASCII بيفضل زي ما هو جوه الحقل العربي
      } else {
        out.add(_iso6Rev[c] ?? 0x3F); // ?
      }
    }
  }
  if (out.length > width) out.length = width;
  while (out.length < width) {
    out.add(0);
  }
  return Uint8List.fromList(out);
}

// ================= شاشة محرر ملفات القنوات =================


/// تسليم ملف للمحرر قبل ما الشاشة تتبني (زر «افتح في المحرر» أو اختبار).

// ================= التصنيفات (مرحلة 4) =================
// الترتيب هنا هو أولوية المطابقة: أول تصنيف فيه كلمة من اسم القناة هو اللي بيتحسب.
// الكلمات دي افتراضية وقابلة للتعديل من جوه التطبيق — مش جدول المحرر المرجعي نفسه.
const List<(String, List<String>)> kCatDefaults = [
  ('أخبار', ['news', 'أخبار', 'اخبار', 'إخبارية', 'cnn', 'bbc', 'sky news', 'الجزيرة', 'العربية', 'extra news', 'dmc news']),
  ('رياضة', ['sport', 'sports', 'رياضة', 'bein', 'ssc', 'ad sport', 'dubai sport', 'on sport']),
  ('أفلام', ['movie', 'movies', 'cinema', 'film', 'أفلام', 'افلام', 'سينما', 'mbc 2', 'mbc max', 'mbc action', 'rotana cinema']),
  ('مسلسلات', ['series', 'drama', 'دراما', 'مسلسل', 'مسلسلات', 'mbc drama', 'osn']),
  ('أطفال', ['kids', 'kid', 'baby', 'cartoon', 'أطفال', 'اطفال', 'tom', 'spacetoon', 'majid', 'mbc 3', ' toy']),
  ('موسيقى', ['music', 'موسيقى', 'مزيكا', 'mtv', 'nogoum', 'غنا']),
  ('علوم', ['science', 'documentary', 'doc ', 'discovery', 'nat geo', 'ناشيونال', 'وثائقي']),
  ('ديني', ['quran', 'قرآن', 'قران', 'إسلامي', 'islamic', 'sunnah', 'رسالة', 'دين']),
];

List<(String, List<String>)> catsLoad() {
  try {
    final raw = Store.p.getString('cat_table');
    if (raw == null || raw.isEmpty) return List.of(kCatDefaults);
    final l = jsonDecode(raw);
    if (l is! List) return List.of(kCatDefaults);
    final out = <(String, List<String>)>[];
    for (final e in l) {
      if (e is Map && e['n'] != null) {
        out.add(('${e['n']}', [for (final k in (e['k'] as List? ?? const [])) '$k']));
      }
    }
    return out.isEmpty ? List.of(kCatDefaults) : out;
  } catch (_) {
    return List.of(kCatDefaults);
  }
}

Future<void> catsSave(List<(String, List<String>)> cats) => Store.p.setString(
      'cat_table',
      jsonEncode([for (final c in cats) {'n': c.$1, 'k': c.$2}]),
    );

/// رقم أول تصنيف بيطابق اسم القناة، أو عدد التصنيفات لو مفيش مطابقة.
int catIndexOf(String name, List<(String, List<String>)> cats) {
  final n = name.toLowerCase();
  for (var i = 0; i < cats.length; i++) {
    for (final w in cats[i].$2) {
      final t = w.trim().toLowerCase();
      if (t.isNotEmpty && n.contains(t)) return i;
    }
  }
  return cats.length;
}

class EditorHandoff {
  static Uint8List? bytes;
  static String name = '';
  static void open(Uint8List b, String n) {
    bytes = b;
    name = n;
  }
}

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});
  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  @override
  void initState() {
    super.initState();
    final b = EditorHandoff.bytes;
    if (b != null) {
      final n = EditorHandoff.name;
      EditorHandoff.bytes = null;
      EditorHandoff.name = '';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openBytes(n, b);
      });
    }
  }

  BinDraft? _d;
  CdxDraft? _cdx;
  String _err = '';
  String _fam = '';
  String _srcName = '';
  int _tab = 0;
  bool _busy = false;
  bool _selMode = false;
  final Set<int> _sel = <int>{};

  // ---------- فتح الملفات ----------
  Future<void> _openBytes(String name, Uint8List bytes) async {
    // ملف JSON (sdx / chl) مش ملف سجلات — بتروح لمحرر ملفات الفلاشة بتاع Home.
    var i = 0;
    while (i < bytes.length && (bytes[i] == 0x20 || bytes[i] == 0x0A || bytes[i] == 0x0D || bytes[i] == 0x09)) {
      i++;
    }
    if (i < bytes.length && bytes[i] == 0x7B) {
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ChFileScreen(initialBytes: bytes, initialName: name),
      ));
      return;
    }
    // ملف GX CDX: بيتفك ويتعرض في نفس المحرر، بتعديل الاسم بس.
    final cx = CdxFile.open(bytes);
    if (cx.file != null) {
      setState(() {
        _cdx = CdxDraft(bytes, cx.file!, name);
        _d = null;
        _srcName = name;
        _err = '';
        _fam = '';
        _tab = 0;
      });
      return;
    }
    final r = BinFile.open(bytes);
    if (!r.ok) {
      setState(() {
        _cdx = null;
        _d = null;
        _srcName = name;
        _fam = r.family;
        _err = (bytes.length >= 4 && bytes[0] == 0x43 && bytes[1] == 0x44 && bytes[2] == 0x58 && bytes[3] == 0x00)
            ? (cx.error ?? '')
            : (r.error ?? '');
      });
      return;
    }
    setState(() {
      _d = BinDraft(bytes, name);
      _srcName = name;
      _err = '';
      _fam = '';
      _tab = 0;
    });
  }

  Future<void> _openPhone() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // بنقبل أي ملف: النوع بيتحدد من أول بايتاته، مش من الامتداد.
      // ملفات GX مثلاً بتيجي .cdx، وملفات تانية بتيجي .rar أو من غير امتداد.
      final picked = await FilePicker.pickFile(
        dialogTitle: 'اختار ملف من الموبايل',
        type: FileType.any,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      await _openBytes(picked.name, bytes);
    } catch (e) {
      setState(() => _err = 'حصلت مشكلة وأنا بفتح الملف: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openLibrary() async {
    final files = Library.i.files.where((f) => f.isChannels).toList();
    if (files.isEmpty) {
      snack(context, 'المكتبة فاضية. استورد ملف المكتبة الأول من شاشة المكتبة.');
      return;
    }
    final pick = await showModalBottomSheet<LibFile>(
      context: context,
      backgroundColor: kSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Hdr('ملفات القنوات في المكتبة'),
              const SizedBox(height: 6),
              SizedBox(
                height: 340,
                child: ListView.builder(
                  itemCount: files.length,
                  itemBuilder: (c2, i) {
                    final f = files[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Card2(
                        onTap: () => Navigator.of(c).pop(f),
                        child: Row(
                          children: [
                            Icon(Icons.insert_drive_file_rounded, size: 16, color: kGold),
                            SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(f.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
                                  Text('${f.file} · ${sizeAr(f.sizeBytes)}', style: const TextStyle(fontSize: 9.5, color: kMuted)),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_left_rounded, size: 18, color: kMuted),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (pick == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await Library.i.readFile(pick);
      await _openBytes(pick.file, bytes);
    } on LibError catch (e) {
      setState(() => _err = e.msg);
    } catch (e) {
      setState(() => _err = 'حصلت مشكلة وأنا بقرا الملف من المكتبة: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------- الحفظ ----------
  String _newName() {
    final n = _srcName.isEmpty ? 'channels.bin' : _srcName;
    final dot = n.lastIndexOf('.');
    final base = dot > 0 ? n.substring(0, dot) : n;
    final ext = dot > 0 ? n.substring(dot) : '.bin';
    return '${base}_edit$ext';
  }

  Future<void> _save() async {
    final d = _d;
    if (d == null) return;
    if (d.log.isEmpty) {
      snack(context, 'مفيش تعديلات لسه. عدّل حاجة الأول.');
      return;
    }
    final name = _newName();
    final go = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: kSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Hdr('اللي هيتحفظ'),
              const SizedBox(height: 8),
              Card2(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final l in d.log.take(8))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.edit_rounded, size: 13, color: kGold),
                            SizedBox(width: 6),
                            Expanded(child: Text(l, style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4))),
                          ],
                        ),
                      ),
                    if (d.log.length > 8)
                      Text('و${d.log.length - 8} تعديل كمان', style: const TextStyle(fontSize: 10, color: kMuted)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Card2(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الملف الجديد: $name', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white)),
                    const SizedBox(height: 3),
                    Text('الأصلي «$_srcName» ما بيتغيرش خالص. النسخة الجديدة حجمها ${sizeAr(d.buf.length)}.', style: const TextStyle(fontSize: 10, color: kMuted, height: 1.4)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(c).pop(false),
                      child: const Text('إلغاء'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(c).pop(true),
                      icon: const Icon(Icons.save_alt_rounded, size: 18),
                      label: const Text('احفظ النسخة', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (go != true) return;
    try {
      final bytes = d.save();
      await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: 'application/octet-stream',
        dialogTitle: 'حفظ $name',
      );
      if (!mounted) return;
      setState(() {
        _d = BinDraft(bytes, name);
        _srcName = name;
      });
      snack(context, 'اتحفظت نسخة جديدة: $name');
    } catch (e) {
      if (mounted) snack(context, 'مش عارف أحفظ: $e');
    }
  }

  // ---------- شيتات التعديل ----------
  void _chanSheet(BinFile v, BinChannel ch) {
    final d = _d!;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Hdr('قناة ${ch.index + 1} · ${ch.radio ? 'راديو' : 'تلفزيون'}'),
              const SizedBox(height: 6),
              Card2(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ch.name.isEmpty ? '(من غير اسم)' : ch.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text('تردد ${v.tpFreq(ch.tp)} ميجا · SID ${ch.sid} · ${v.tpPolH(ch.tp) ? 'أفقي' : 'رأسي'}', style: const TextStyle(fontSize: 10.5, color: kMuted)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              _act(Icons.drive_file_rename_outline_rounded, 'غيّر الاسم', () {
                Navigator.of(c).pop();
                _rename(ch);
              }),
              _act(Icons.arrow_upward_rounded, 'طلّعها فوق', () {
                Navigator.of(c).pop();
                if (d.swapChannels(ch.index, ch.index - 1, radio: ch.radio)) {
                  setState(() {});
                } else {
                  snack(context, 'مش عارف أطلّعها. يمكن هي أول قناة.');
                }
              }),
              _act(Icons.arrow_downward_rounded, 'نزّلها تحت', () {
                Navigator.of(c).pop();
                if (d.swapChannels(ch.index, ch.index + 1, radio: ch.radio)) {
                  setState(() {});
                } else {
                  snack(context, 'مش عارف أنزّلها. يمكن هي آخر قناة.');
                }
              }),
              _act(ch.fav != 0 ? Icons.star_rounded : Icons.star_border_rounded, ch.fav != 0 ? 'شيلها من المفضلة' : 'حطها في المفضلة', () {
                Navigator.of(c).pop();
                if (d.setFav(ch.index, ch.fav == 0, radio: ch.radio)) setState(() {});
              }),
              _act(Icons.delete_outline_rounded, 'امسح القناة', () {
                Navigator.of(c).pop();
                _delete(ch);
              }, bad: true),
            ],
          ),
        ),
      ),
    );
  }

  Widget _act(IconData ic, String text, VoidCallback tap, {bool bad = false}) {
    final col = bad ? kBad : kGold;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: kSurface2,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Icon(ic, size: 17, color: col),
                const SizedBox(width: 9),
                Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: bad ? kBad : Colors.white)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _rename(BinChannel ch) async {
    final d = _d!;
    final ctl = TextEditingController(text: ch.name.replaceAll(RegExp(r'\u0640+$'), ''));
    var pad = false;
    final name = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          backgroundColor: kSurface,
          title: const Text('اسم القناة', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctl,
                autofocus: true,
                maxLength: 21,
                decoration: const InputDecoration(counterText: '21 حرف على الأكثر'),
                style: const TextStyle(fontSize: 14),
              ),
              Row(
                children: [
                  Checkbox(value: pad, onChanged: (v) => setD(() => pad = v ?? false)),
                  const Expanded(child: Text('املأ الاسم بتطويل', style: TextStyle(fontSize: 12))),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.of(c).pop(ctl.text), child: const Text('تم')),
          ],
        ),
      ),
    );
    if (name == null) return;
    if (d.renameChannel(ch.index, name, radio: ch.radio, pad: pad)) {
      setState(() {});
      snack(context, 'الاسم اتغير في المسودة. لسه محتاج تحفظ.');
    } else {
      snack(context, 'الاسم فاضي أو زي ما هو، فمفيش تغيير.');
    }
  }

  Future<void> _delete(BinChannel ch) async {
    final d = _d!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('مسح القناة', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        content: Text(
          'هتمسح «${ch.name}» من النسخة الجديدة، والعدّاد بينقص واحد.\nالملف الأصلي ما بيتغيرش.',
          style: const TextStyle(fontSize: 12, height: 1.5),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('رجوع')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kBad),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('امسح'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (d.deleteChannel(ch.index, radio: ch.radio)) {
      setState(() {});
      snack(context, 'اتمسحت من المسودة. لسه محتاج تحفظ.');
    } else {
      snack(context, 'مقدرتش أمسح: النسخة الجديدة مش هتبقى مقروءة.');
    }
  }

  Future<void> _tpSheet(BinFile v, BinTp tp) async {
    final d = _d!;
    final f = TextEditingController(text: '${tp.freq}');
    final s = TextEditingController(text: '${tp.sym}');
    final pn = TextEditingController(text: v.tpName(tp.index));
    final hasName = v.lay.tpSz >= 32;
    final canPol = v.lay.tpSz >= 20;
    var polH = tp.polH;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          backgroundColor: kSurface,
          title: Text('تردد ${tp.index + 1}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: f,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'التردد (ميجا)', helperText: '2800 لـ 14000'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: s,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'معدل الترميز', helperText: '1000 لـ 45000'),
              ),
              if (hasName) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: pn,
                  maxLength: 15,
                  decoration: const InputDecoration(labelText: 'اسم مزوّد الخدمة', counterText: ''),
                ),
              ],
              if (canPol)
                Row(
                  children: [
                    Switch(value: polH, onChanged: (x) => setD(() => polH = x)),
                    Expanded(child: Text(polH ? 'استقطاب: أفقي H' : 'استقطاب: رأسي V', style: const TextStyle(fontSize: 12))),
                  ],
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('تم')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final nf = int.tryParse(f.text.trim());
    final ns = int.tryParse(s.text.trim());
    var did = false;
    if (nf != null && nf != tp.freq) {
      if (d.setTpFreq(tp.index, nf)) {
        did = true;
      } else {
        snack(context, 'التردد لازم يكون بين 2800 و 14000 ميجا.');
      }
    }
    if (ns != null && ns != tp.sym) {
      if (d.setTpSym(tp.index, ns)) {
        did = true;
      } else {
        snack(context, 'معدل الترميز لازم يكون بين 1000 و 45000.');
      }
    }
    if (hasName && pn.text.trim() != v.tpName(tp.index)) {
      if (d.renameTp(tp.index, pn.text)) {
        did = true;
      } else {
        snack(context, 'اسم المزوّد ما اتغيرش.');
      }
    }
    if (canPol && polH != tp.polH) {
      if (d.setTpPol(tp.index, polH)) {
        did = true;
      } else {
        snack(context, 'الاستقطاب ما اتغيرش.');
      }
    }
    if (did) setState(() {});
  }

  Future<void> _satSheet(BinFile v, BinSat st) async {
    final d = _d!;
    final nm = TextEditingController(text: st.name);
    final ang = TextEditingController(text: (st.angle / 10).toStringAsFixed(1));
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kSurface,
        title: Text('قمر ${st.index + 1}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nm,
              maxLength: 19,
              decoration: const InputDecoration(labelText: 'اسم القمر', counterText: ''),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: ang,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'الموقع بالدرجة', helperText: 'مثال 7.0 — من 0 لـ 180'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('تم')),
        ],
      ),
    );
    if (ok != true) return;
    var did = false;
    if (nm.text.trim() != st.name) {
      if (d.setSatName(st.index, nm.text)) {
        did = true;
      } else {
        snack(context, 'اسم القمر ما اتغيرش.');
      }
    }
    final a = double.tryParse(ang.text.trim().replaceAll(',', '.'));
    if (a != null) {
      final t = (a * 10).round();
      if (t != st.angle) {
        if (d.setSatAngle(st.index, t)) {
          did = true;
        } else {
          snack(context, 'الموقع لازم يكون بين 0 و 180 درجة.');
        }
      }
    }
    if (did) setState(() {});
  }

  // ---------- البناء ----------
  @override
  Widget build(BuildContext context) {
    final cd = _cdx;
    if (cd != null) return _cdxView(cd);
    final d = _d;
    if (d == null) return _start();
    final v = d.view;
    final chans = _tab == 1 ? v.channels(radio: true) : v.channels();
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
            children: [
              _summary(v),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Pill('تلفزيون ${v.tvN}', on: _tab == 0, onTap: () => _goTab(0)),
                    const SizedBox(width: 6),
                    Pill('راديو ${v.radN}', on: _tab == 1, onTap: () => _goTab(1)),
                    const SizedBox(width: 6),
                    Pill('ترددات ${v.tps}', on: _tab == 2, onTap: () => _goTab(2)),
                    const SizedBox(width: 6),
                    Pill('أقمار ${v.satN}', on: _tab == 3, onTap: () => _goTab(3)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if ((_tab == 0 || _tab == 1) && !_selMode)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => _catSheet(),
                      icon: const Icon(Icons.category_rounded, size: 16),
                      label: const Text('رتّب حسب التصنيفات', style: TextStyle(fontSize: 11.5)),
                    ),
                  ),
                ),
              if ((_tab == 0) && !_selMode)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => _mergeSheet(),
                      icon: const Icon(Icons.call_merge_rounded, size: 16),
                      label: const Text('دمج مع ملف تاني', style: TextStyle(fontSize: 11.5)),
                    ),
                  ),
                ),
              if ((_tab == 0 || _tab == 1) && !_selMode)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => _dictSheet(),
                      icon: const Icon(Icons.translate_rounded, size: 16),
                      label: const Text('عرّب الأسماء من القاموس', style: TextStyle(fontSize: 11.5)),
                    ),
                  ),
                ),
              if (_selMode && (_tab == 0 || _tab == 1)) _selBar(),
              if (_tab == 0 || _tab == 1) ...[
                if (chans.isEmpty)
                  const EmptyCard(icon: Icons.tv_off_rounded, title: 'مفيش قنوات هنا', body: 'المنطقة دي فاضية في الملف.')
                else
                  for (final ch in chans) _chanRow(v, ch),
              ] else if (_tab == 2) ...[
                for (final tp in v.transponders()) _tpRow(v, tp),
              ] else ...[
                for (final s in v.satellites()) _satRow(s),
              ],
            ],
          ),
        ),
        _saveBar(d),
      ],
    );
  }




  /// مرحلة 6: تعريب الأسماء من القاموس — معاينة قبل أي كتابة، وخطوة واحدة في التراجع.
  Future<void> _dictSheet() async {
    final d = _d;
    if (d == null) return;
    final radio = _tab == 1;
    var dict = dictLoad();
    final res = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: kSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => StatefulBuilder(
        builder: (c, ss) {
          final v = d.view;
          final n = v.chCount(radio: radio);
          final hits = <(int, String, String)>[];
          for (var i = 0; i < n; i++) {
            final old = v.chName(i, radio: radio);
            final ar = dictArabic(old, dict);
            if (ar != null && ar != old) hits.add((i, old, ar));
          }
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(c).viewInsets.bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('عرّب الأسماء من القاموس', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 3),
                  Text('${hits.length} قناة من $n ليها اسم في القاموس. الباقي ما بيتغيّرش.',
                      style: const TextStyle(fontSize: 11, color: kMuted, height: 1.45)),
                  const SizedBox(height: 6),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final h in hits.take(60))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(h.$2, style: const TextStyle(fontSize: 11.5, color: kMuted)),
                            subtitle: Text(h.$3, style: const TextStyle(fontSize: 12.5, color: Colors.white, fontWeight: FontWeight.w700)),
                          ),
                        if (hits.length > 60)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text('و${hits.length - 60} كمان…', style: const TextStyle(fontSize: 10.5, color: kMuted)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () async {
                          final picked = await FilePicker.pickFile(dialogTitle: 'قاموس (إنجليزي، عربي)', type: FileType.any);
                          if (picked == null) return;
                          final txt = utf8.decode(await picked.readAsBytes(), allowMalformed: true);
                          final add = dictParse(txt);
                          if (add.isEmpty) return;
                          dict = {...dict, ...add};
                          await dictSave(dict);
                          ss(() {});
                        },
                        child: const Text('استورد قاموس', style: TextStyle(fontSize: 11)),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: hits.isEmpty ? null : () => Navigator.pop(c, true),
                        icon: const Icon(Icons.translate_rounded, size: 18),
                        label: Text('عرّب ${hits.length} اسم', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (res != true) return;
    final v = d.view;
    final n = v.chCount(radio: radio);
    final idxs = <int>[];
    for (var i = 0; i < n; i++) {
      final old = v.chName(i, radio: radio);
      final ar = dictArabic(old, dict);
      if (ar != null && ar != old) idxs.add(i);
    }
    if (idxs.isEmpty) return;
    final done = d.renameMany(idxs, (i, old) => dictArabic(old, dict) ?? old, radio: radio);
    if (!mounted) return;
    setState(() {});
    snack(context, done == 0 ? 'مفيش اسم اتغيّر' : 'اتعرّب $done اسم — الأصل ما اتغيرش، احفظ نسخة جديدة');
  }

  /// مرحلة 5: دمج قنوات ملف تاني. الأعداد بتتعرض قبل أي كتابة، والترددات والأقمار مش بتتغيّر.
  Future<void> _mergeSheet() async {
    final d = _d;
    if (d == null) return;
    final picked = await FilePicker.pickFile(dialogTitle: 'اختار الملف التاني', type: FileType.any);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    final other = BinFile.open(bytes).file;
    if (other == null) {
      if (mounted) snack(context, 'الملف التاني مش ملف قنوات db15 مقروء');
      return;
    }
    final plan = planMerge(d.view, other);
    if (plan == null) {
      if (mounted) snack(context, 'الملفين بتخطيطين مختلفين — الدمج مش آمن');
      return;
    }
    if (!plan.ok) {
      if (mounted) snack(context, 'مفيش قناة في الملف التاني ترددها موجود هنا، فمفيش حاجة تتضاف');
      return;
    }
    final name = picked.name;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('أدمج الملفين؟', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        content: Text(
          'هيتضاف ${plan.added} قناة من ${plan.otherTv} قناة في «$name».\n'
          '${plan.skipped > 0 ? 'وهيتساب ${plan.skipped} قناة لأن ترددها مش موجود في الملف ده — مش هنضيف ترددات جديدة.\n' : ''}'
          'الترددات والأقمار مش بتتغيّر. الملف الأصلي مش بيتغيّر: الحفظ بيطلع نسخة جديدة، والدمج خطوة واحدة في التراجع.',
          style: const TextStyle(fontSize: 11.5, height: 1.55),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('ادمج')),
        ],
      ),
    );
    if (ok != true) return;
    final done = d.applyMerge(plan, name);
    if (!mounted) return;
    setState(() {});
    snack(context, done ? 'اتضاف ${plan.added} قناة — احفظ نسخة جديدة' : 'الدمج مشي غلط، مفيش حاجة اتغيرت');
  }

  /// مرحلة 4: ترتيب القنوات حسب التصنيفات — معاينة الأول، وبعدها الترتيب خطوة واحدة تتراجع.
  Future<void> _catSheet() async {
    final d = _d;
    if (d == null) return;
    final radio = _tab == 1;
    var cats = catsLoad();
    final res = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: kSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => StatefulBuilder(
        builder: (c, ss) {
          final v = d.view;
          final n = v.chCount(radio: radio);
          final counts = List<int>.filled(cats.length + 1, 0);
          for (var i = 0; i < n; i++) {
            counts[catIndexOf(v.chName(i, radio: radio), cats)]++;
          }
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(c).viewInsets.bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('رتّب حسب التصنيفات', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 3),
                  const Text('التصنيف بيتحدد من كلمة في اسم القناة، والأولوية من فوق لتحت. اللي مش مطابق بيفضل في الآخر بترتيبه الحالي.',
                      style: TextStyle(fontSize: 10.5, color: kMuted, height: 1.45)),
                  const SizedBox(height: 6),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (var i = 0; i < cats.length; i++)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text('${i + 1}. ${cats[i].$1}',
                                style: const TextStyle(fontSize: 12.5, color: Colors.white, fontWeight: FontWeight.w700)),
                            subtitle: Text(cats[i].$2.join('، '),
                                maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: kMuted)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('${counts[i]}', style: TextStyle(fontSize: 11.5, color: kGold, fontWeight: FontWeight.w700)),
                                IconButton(
                                  tooltip: 'عدّل الكلمات',
                                  icon: const Icon(Icons.edit_rounded, size: 16),
                                  onPressed: () async {
                                    final t = await askText(c, 'كلمات «${cats[i].$1}»', initial: cats[i].$2.join('، '), hint: 'بينهم فاصلة');
                                    if (t == null) return;
                                    final ws = [for (final w in t.split(RegExp(r'[،,]'))) if (w.trim().isNotEmpty) w.trim()];
                                    cats[i] = (cats[i].$1, ws);
                                    ss(() {});
                                  },
                                ),
                                IconButton(
                                  tooltip: 'قدّم',
                                  icon: const Icon(Icons.arrow_upward_rounded, size: 16),
                                  onPressed: i == 0
                                      ? null
                                      : () => ss(() {
                                            final t = cats[i];
                                            cats[i] = cats[i - 1];
                                            cats[i - 1] = t;
                                          }),
                                ),
                              ],
                            ),
                          ),
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: const Text('من غير تصنيف', style: TextStyle(fontSize: 12, color: kMuted)),
                          trailing: Text('${counts.last}', style: const TextStyle(fontSize: 11.5, color: kMuted)),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => ss(() => cats = List.of(kCatDefaults)),
                        child: const Text('رجّع الافتراضي', style: TextStyle(fontSize: 11)),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: () => Navigator.pop(c, true),
                        icon: const Icon(Icons.sort_rounded, size: 18),
                        label: const Text('رتّب الملف', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (res != true) return;
    await catsSave(cats);
    final v = d.view;
    final n = v.chCount(radio: radio);
    final catOf = [for (var i = 0; i < n; i++) catIndexOf(v.chName(i, radio: radio), cats)];
    final order = <int>[for (var i = 0; i < n; i++) i]
      ..sort((a, b) => catOf[a] != catOf[b] ? catOf[a].compareTo(catOf[b]) : a.compareTo(b));
    var willMove = 0;
    for (var i = 0; i < n; i++) {
      if (order[i] != i) willMove++;
    }
    if (willMove == 0) {
      if (mounted) snack(context, 'الترتيب زي ما هو — مفيش قناة محتاجة تتحرك');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('أرتّب الملف؟', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        content: Text(
          'هيتغيّر ترتيب $willMove قناة من $n.\n'
          'الأسماء والترددات والأقفال والمفضلة مش بتتغيّر — الترتيب بس.\n'
          'الملف الأصلي مش بيتغيّر: الحفظ بيطلع نسخة جديدة، وتقدر ترجّع الترتيب بزرار تراجع.',
          style: const TextStyle(fontSize: 11.5, height: 1.55),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('رتّب')),
        ],
      ),
    );
    if (ok != true) return;
    final moved = d.sortByCategory(cats, radio: radio);
    if (!mounted) return;
    setState(() {});
    snack(context, moved == 0 ? 'مفيش تغيير' : 'اتحرك $moved قناة — الأصل ما اتغيرش، احفظ نسخة جديدة');
  }

  Widget _summary(BinFile v) {
    return Card2(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: kGold.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: kGold.withValues(alpha: 0.28)),
                ),
                child: Icon(Icons.insert_drive_file_rounded, size: 17, color: kGold),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_srcName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
                    Text('${v.lay.labelAr} · ${sizeAr(v.raw.length)}', style: const TextStyle(fontSize: 9.5, color: kMuted)),
                  ],
                ),
              ),
              Pill('Sunplus db15', on: true),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _stat('قنوات', '${v.tvN}'),
              _stat('راديو', '${v.radN}'),
              _stat('ترددات', '${v.tps}'),
              _stat('أقمار', '${v.satN}'),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.shield_outlined, size: 12, color: kOk),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'الأصل «$_srcName» ما بيتغيرش · الحفظ بيطلع نسخة جديدة',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 9.5, color: kMuted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stat(String k, String v) => Expanded(
        child: Column(
          children: [
            Text(v, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: kGold)),
            Text(k, style: TextStyle(fontSize: 9, color: kMuted)),
          ],
        ),
      );

  // ---------- تحديد متعدد + تغيير أسماء مجموعة ----------
  void _goTab(int t) {
    setState(() {
      _tab = t;
      _sel.clear();
      _selMode = false;
    });
  }

  void _toggleSel(int i) {
    setState(() {
      if (!_sel.remove(i)) _sel.add(i);
    });
  }

  void _enterSel(int i) {
    setState(() {
      _selMode = true;
      _sel.add(i);
    });
  }

  void _clearSel() {
    setState(() {
      _sel.clear();
      _selMode = false;
    });
  }

  void _selAll() {
    setState(() {
      final cd = _cdx;
      if (cd != null) {
        for (final c in (_tab == 1 ? cd.base.radio : cd.base.tv)) {
          _sel.add(c.index);
        }
      } else {
        final v = _d?.view;
        if (v != null) {
          final n = _tab == 1 ? v.radN : v.tvN;
          for (var i = 0; i < n; i++) {
            _sel.add(i);
          }
        }
      }
    });
  }

  Widget _selBar() {
    final n = _sel.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card2(
        pad: const EdgeInsets.fromLTRB(10, 6, 10, 8),
        color: kGold.withValues(alpha: 0.10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.checklist_rounded, size: 16, color: kGold),
                const SizedBox(width: 6),
                Expanded(child: Text('$n قناة محددة', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white))),
                TextButton(onPressed: _selAll, child: const Text('الكل', style: TextStyle(fontSize: 11))),
                IconButton(
                  onPressed: _clearSel,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  tooltip: 'إلغاء التحديد',
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: n == 0 ? null : _bulkRenameDlg,
                icon: const Icon(Icons.drive_file_rename_outline_rounded, size: 16),
                label: const Text('غيّر أسماء المحدد', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
            ),
            if (_cdx == null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: n == 0 ? null : () => _bulkFav(true),
                      icon: const Icon(Icons.star_rounded, size: 15),
                      label: const Text('مفضلة', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: n == 0 ? null : () => _bulkFav(false),
                      icon: const Icon(Icons.star_border_rounded, size: 15),
                      label: const Text('شيل المفضلة', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: n == 0 ? null : _bulkDelete,
                      icon: const Icon(Icons.delete_outline_rounded, size: 15),
                      label: const Text('احذف المحدد', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: n == 0 ? null : _bulkMoveTo,
                      icon: const Icon(Icons.swap_vert_rounded, size: 15),
                      label: const Text('انقل لمكان', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _bulkRenameDlg() async {
    final n = _sel.length;
    if (n == 0) return;
    final ctl = TextEditingController();
    var numbered = true;
    var pad = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          backgroundColor: kSurface,
          title: Text(n == 1 ? 'اسم القناة المحددة' : 'اسم $n قناة', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctl,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'الاسم'),
                style: const TextStyle(fontSize: 14),
              ),
              Row(
                children: [
                  Checkbox(value: numbered, onChanged: (v) => setD(() => numbered = v ?? true)),
                  const Expanded(child: Text('زوّد رقم لكل قناة', style: TextStyle(fontSize: 12))),
                ],
              ),
              Row(
                children: [
                  Checkbox(value: pad, onChanged: (v) => setD(() => pad = v ?? false)),
                  const Expanded(child: Text('املأ الاسم بتطويل (للعربي)', style: TextStyle(fontSize: 12))),
                ],
              ),
              const Text('التغيير في المسودة بس — لسه محتاج تحفظ نسخة.', style: TextStyle(fontSize: 10, color: kMuted)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('تم')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final base = ctl.text.trim();
    if (base.isEmpty) {
      snack(context, 'اكتب الاسم الأول.');
      return;
    }
    var k = 0;
    String nextName(int i, String old) => numbered ? '$base ${++k}' : base;
    var done = 0;
    if (_cdx != null) {
      done = _cdx!.renameMany(_sel.toList(), nextName, pad: pad);
    } else if (_d != null) {
      done = _d!.renameMany(_sel.toList(), nextName, radio: _tab == 1, pad: pad);
    }
    if (done > 0) {
      setState(() {});
      snack(context, 'اتغيّر اسم $done قناة في المسودة. لسه محتاج تحفظ.');
    } else {
      snack(context, 'مفيش اسم اتغير (فاضي، زي ما هو، أو مفيش مكان في الملف).');
    }
  }

  void _bulkFav(bool fav) {
    final d = _d;
    if (d == null) return;
    final done = d.setFavMany(_sel.toList(), fav, radio: _tab == 1);
    if (done > 0) {
      setState(() {});
      snack(context, '${fav ? 'اتقفلت' : 'اتفكت'} $done قناة في المسودة. لسه محتاج تحفظ.');
    } else {
      snack(context, 'مفيش قناة اتغيرت.');
    }
  }

  Future<void> _bulkDelete() async {
    final d = _d;
    if (d == null) return;
    final idxs = _sel.toList()..sort();
    final names = [for (final i in idxs.take(5)) d.view.chName(i, radio: _tab == 1)];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kSurface,
        title: Text('مسح ${idxs.length} قناة؟', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final nm in names)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text('• ${nm.isEmpty ? '(من غير اسم)' : nm}', style: const TextStyle(fontSize: 12)),
              ),
            if (idxs.length > names.length)
              Text('و${idxs.length - names.length} غيرهم', style: const TextStyle(fontSize: 11, color: kMuted)),
            const SizedBox(height: 8),
            const Text('الحذف في المسودة بس — لسه محتاج تحفظ نسخة.', style: TextStyle(fontSize: 10, color: kMuted)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('احذف')),
        ],
      ),
    );
    if (ok != true) return;
    final done = d.deleteMany(idxs, radio: _tab == 1);
    if (done > 0) {
      _clearSel();
      setState(() {});
      snack(context, 'اتمسحت $done قناة من المسودة. لسه محتاج تحفظ.');
    } else {
      snack(context, 'مفيش قناة اتمسحت.');
    }
  }

  Future<void> _bulkMoveTo() async {
    final d = _d;
    if (d == null) return;
    if (_sel.length != 1) {
      snack(context, 'النقل بيشتغل على قناة واحدة. حدد قناة واحدة بس.');
      return;
    }
    final i = _sel.first;
    final n = d.view.chCount(radio: _tab == 1);
    final ctl = TextEditingController(text: '${i + 1}');
    final v = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kSurface,
        title: Text('نقل «${d.view.chName(i, radio: _tab == 1)}»', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: ctl,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(hintText: 'رقم المكان من 1 لـ $n'),
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 6),
            const Text('الباقي بيتزحزح. التغيير في المسودة بس.', style: TextStyle(fontSize: 10, color: kMuted)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.of(c).pop(int.tryParse(ctl.text.trim())),
            child: const Text('انقل'),
          ),
        ],
      ),
    );
    if (v == null) return;
    if (v < 1 || v > n) {
      snack(context, 'الرقم لازم يكون من 1 لـ $n.');
      return;
    }
    if (d.moveTo(i, v - 1, radio: _tab == 1)) {
      _clearSel();
      setState(() {});
      snack(context, 'اتنقلت القناة للمكان $v في المسودة. لسه محتاج تحفظ.');
    } else {
      snack(context, 'هي في المكان ده أصلاً.');
    }
  }

  // ---------- GX CDX (GXDatabase) ----------
  Widget _cdxView(CdxDraft d) {
    final f = d.base;
    final chans = _tab == 1 ? f.radio : f.tv;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
            children: [
              _cdxSummary(d),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Pill('تلفزيون ${f.tvN}', on: _tab == 0, onTap: () => _goTab(0)),
                    const SizedBox(width: 6),
                    Pill('راديو ${f.radN}', on: _tab == 1, onTap: () => _goTab(1)),
                    const SizedBox(width: 6),
                    Pill('ترددات ${f.tps.length}', on: _tab == 2, onTap: () => _goTab(2)),
                    const SizedBox(width: 6),
                    Pill('أقمار ${f.sats.length}', on: _tab == 3, onTap: () => _goTab(3)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (_selMode && (_tab == 0 || _tab == 1)) _selBar(),
              if (_tab == 0 || _tab == 1) ...[
                if (chans.isEmpty)
                  const EmptyCard(icon: Icons.tv_off_rounded, title: 'مفيش قنوات هنا', body: 'المنطقة دي فاضية في الملف.')
                else
                  for (var k = 0; k < chans.length; k++) _cdxChanRow(d, chans[k], k),
              ] else if (_tab == 2) ...[
                for (final tp in f.tps) _cdxTpRow(f, tp),
              ] else ...[
                for (final s in f.sats) _cdxSatRow(s),
              ],
            ],
          ),
        ),
        _cdxSaveBar(d),
      ],
    );
  }

  Widget _cdxSummary(CdxDraft d) {
    final f = d.base;
    return Card2(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: kGold.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: kGold.withValues(alpha: 0.28)),
                ),
                child: Icon(Icons.memory_rounded, size: 17, color: kGold),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_srcName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
                    Text('${f.ver} · ${sizeAr(d.container.length)}', style: const TextStyle(fontSize: 9.5, color: kMuted)),
                  ],
                ),
              ),
              const Pill('GX CDX', on: true),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _stat('قنوات', '${f.tvN}'),
              _stat('راديو', '${f.radN}'),
              _stat('ترددات', '${f.tps.length}'),
              _stat('أقمار', '${f.sats.length}'),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.shield_outlined, size: 12, color: kOk),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'الأصل «$_srcName» ما بيتغيرش · الحفظ بيطلع نسخة جديدة',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 9.5, color: kMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'في ملفات GX بيتعدل الاسم بس. الترتيب والقفل والإخفاء مش متاحين للصيغة دي.',
            style: TextStyle(fontSize: 9.5, color: kMuted, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _cdxChanRow(CdxDraft d, CdxChan ch, int pos) {
    final nm = d.nameOf(ch.index);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Card2(
        onTap: () => _selMode ? _toggleSel(ch.index) : _cdxChanSheet(d, ch),
        onLongPress: () => _enterSel(ch.index),
        color: _sel.contains(ch.index) ? kGold.withValues(alpha: 0.16) : null,
        pad: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            SizedBox(width: 26, child: Text('${pos + 1}', style: const TextStyle(fontSize: 10, color: kMuted))),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(nm.isEmpty ? '(من غير اسم)' : nm, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
                  Text('مساحة الاسم ${d.capOf(ch.index)} بايت', style: const TextStyle(fontSize: 9.5, color: kMuted)),
                ],
              ),
            ),
            if (_sel.contains(ch.index))
              Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.check_circle_rounded, size: 15, color: kGold)),
            const Icon(Icons.chevron_left_rounded, size: 17, color: kMuted),
          ],
        ),
      ),
    );
  }

  Widget _cdxTpRow(CdxFile f, CdxTp tp) {
    final sat = tp.satIdx < f.sats.length ? f.sats[tp.satIdx].name : 'قمر ${tp.satIdx}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Card2(
        pad: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            SizedBox(width: 26, child: Text('${tp.index + 1}', style: const TextStyle(fontSize: 10, color: kMuted))),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${tp.freq} ميجا · ترميز ${tp.sym}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
                  Text(sat, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9.5, color: kMuted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cdxSatRow(CdxSat s) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Card2(
        pad: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Row(
          children: [
            SizedBox(width: 26, child: Text('${s.index + 1}', style: const TextStyle(fontSize: 10, color: kMuted))),
            Expanded(child: Text(s.name.isEmpty ? '(من غير اسم)' : s.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white))),
          ],
        ),
      ),
    );
  }

  void _cdxChanSheet(CdxDraft d, CdxChan ch) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Hdr('قناة ${ch.index + 1} · ${ch.radio ? 'راديو' : 'تلفزيون'}'),
              const SizedBox(height: 6),
              Card2(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.nameOf(ch.index).isEmpty ? '(من غير اسم)' : d.nameOf(ch.index), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text('مساحة الاسم في الملف ${d.capOf(ch.index)} بايت', style: const TextStyle(fontSize: 10.5, color: kMuted)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              _act(Icons.drive_file_rename_outline_rounded, 'غيّر الاسم', () {
                Navigator.of(c).pop();
                _cdxRename(ch);
              }),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _cdxRename(CdxChan ch) async {
    final d = _cdx!;
    final ctl = TextEditingController(text: d.nameOf(ch.index).replaceAll(RegExp(r'\u0640+$'), ''));
    final cap = d.capOf(ch.index);
    var pad = false;
    final name = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          backgroundColor: kSurface,
          title: const Text('اسم القناة', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctl,
                autofocus: true,
                maxLength: cap,
                decoration: InputDecoration(counterText: '$cap بايت على الأكثر في الملف ده'),
                style: const TextStyle(fontSize: 14),
              ),
              Row(
                children: [
                  Checkbox(value: pad, onChanged: (v) => setD(() => pad = v ?? false)),
                  const Expanded(child: Text('املأ الاسم بتطويل', style: TextStyle(fontSize: 12))),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.of(c).pop(ctl.text), child: const Text('تم')),
          ],
        ),
      ),
    );
    if (name == null) return;
    final err = d.rename(ch.index, name, pad: pad);
    if (err == null) {
      setState(() {});
      snack(context, 'الاسم اتغير في المسودة. لسه محتاج تحفظ.');
    } else {
      snack(context, err);
    }
  }

  Widget _cdxSaveBar(CdxDraft d) {
    final n = d.log.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      decoration: const BoxDecoration(
        color: Color(0xFF12151B),
        border: Border(top: BorderSide(color: kLine)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              n == 0 ? 'مفيش تعديلات لسه' : '$n تعديل في المسودة',
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white),
            ),
          ),
          IconButton(
            onPressed: d.canUndo
                ? () => setState(() {
                      d.undo();
                      _sel.clear();
                    })
                : null,
            icon: const Icon(Icons.undo_rounded, size: 18),
            tooltip: 'تراجع',
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: d.canRedo
                ? () => setState(() {
                      d.redo();
                      _sel.clear();
                    })
                : null,
            icon: const Icon(Icons.redo_rounded, size: 18),
            tooltip: 'إعادة',
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: 4),
          FilledButton.icon(
            onPressed: _cdxSave,
            icon: const Icon(Icons.save_alt_rounded, size: 18),
            label: const Text('حفظ نسخة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Future<void> _cdxSave() async {
    final d = _cdx;
    if (d == null) return;
    if (!d.dirty) {
      snack(context, 'مفيش تعديلات لسه. عدّل حاجة الأول.');
      return;
    }
    final name = _newName();
    final go = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: kSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Hdr('اللي هيتحفظ'),
              const SizedBox(height: 8),
              Card2(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final l in d.log.take(8))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.edit_rounded, size: 13, color: kGold),
                            const SizedBox(width: 6),
                            Expanded(child: Text(l, style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4))),
                          ],
                        ),
                      ),
                    if (d.log.length > 8)
                      Text('و${d.log.length - 8} تعديل كمان', style: const TextStyle(fontSize: 10, color: kMuted)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Card2(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الملف الجديد: $name', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white)),
                    const SizedBox(height: 3),
                    const Text('الأصلي ما بيتغيرش خالص. البيانات بتتفك وتترجع تتضغط من جديد، وأسماء القنوات بس هي اللي بتتغير.', style: TextStyle(fontSize: 10, color: kMuted, height: 1.4)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(c).pop(false),
                      child: const Text('إلغاء'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(c).pop(true),
                      icon: const Icon(Icons.save_alt_rounded, size: 18),
                      label: const Text('احفظ النسخة', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (go != true) return;
    try {
      final bytes = d.build();
      await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: 'application/octet-stream',
        dialogTitle: 'حفظ $name',
      );
      if (!mounted) return;
      final re = CdxFile.open(bytes);
      setState(() {
        if (re.file != null) _cdx = CdxDraft(bytes, re.file!, name);
        _srcName = name;
      });
      snack(context, 'اتحفظت نسخة جديدة: $name');
    } catch (e) {
      if (mounted) snack(context, 'مش عارف أحفظ: $e');
    }
  }

  Widget _chanRow(BinFile v, BinChannel ch) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Card2(
        onTap: () => _selMode ? _toggleSel(ch.index) : _chanSheet(v, ch),
        onLongPress: () => _enterSel(ch.index),
        color: _sel.contains(ch.index) ? kGold.withValues(alpha: 0.16) : null,
        pad: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Text('${ch.index + 1}', style: const TextStyle(fontSize: 10, color: kMuted)),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ch.name.isEmpty ? '(من غير اسم)' : ch.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
                  Text('${v.tpFreq(ch.tp)} ميجا · SID ${ch.sid}', style: const TextStyle(fontSize: 9.5, color: kMuted)),
                ],
              ),
            ),
            if (ch.hd) const Pill('HD', tint: kInfo),
            if (ch.scrambled) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.lock_rounded, size: 13, color: kMuted)),
            if (ch.fav != 0) Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.star_rounded, size: 14, color: kGold)),
            if (_sel.contains(ch.index))
              Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.check_circle_rounded, size: 15, color: kGold)),
            Icon(Icons.chevron_left_rounded, size: 17, color: kMuted),
          ],
        ),
      ),
    );
  }

  Widget _tpRow(BinFile v, BinTp tp) {
    final pn = v.tpName(tp.index);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Card2(
        onTap: () => _tpSheet(v, tp),
        pad: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            SizedBox(width: 26, child: Text('${tp.index + 1}', style: const TextStyle(fontSize: 10, color: kMuted))),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${tp.freq} ميجا · ${tp.polH ? 'أفقي H' : 'رأسي V'}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
                  Text('${pn.isEmpty ? 'بدون مزوّد' : pn} · ترميز ${tp.sym} · ${tp.sat < v.satN ? v.satName(tp.sat) : 'قمر ${tp.sat}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9.5, color: kMuted)),
                ],
              ),
            ),
            const Icon(Icons.chevron_left_rounded, size: 17, color: kMuted),
          ],
        ),
      ),
    );
  }

  Widget _satRow(BinSat s) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Card2(
        onTap: () => _satSheet(_d!.view, s),
        pad: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Row(
          children: [
            SizedBox(width: 26, child: Text('${s.index + 1}', style: const TextStyle(fontSize: 10, color: kMuted))),
            Expanded(child: Text(s.name.isEmpty ? '(من غير اسم)' : s.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white))),
            Text('${(s.angle / 10).toStringAsFixed(1)}°', style: const TextStyle(fontSize: 10.5, color: kMuted)),
          ],
        ),
      ),
    );
  }

  Widget _saveBar(BinDraft d) {
    final n = d.log.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      decoration: const BoxDecoration(
        color: Color(0xFF12151B),
        border: Border(top: BorderSide(color: kLine)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              n == 0 ? 'مفيش تعديلات لسه' : '$n تعديل في المسودة',
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white),
            ),
          ),
          IconButton(
            onPressed: d.canUndo
                ? () => setState(() {
                      d.undo();
                      _sel.clear();
                    })
                : null,
            icon: const Icon(Icons.undo_rounded, size: 18),
            tooltip: 'تراجع',
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: d.canRedo
                ? () => setState(() {
                      d.redo();
                      _sel.clear();
                    })
                : null,
            icon: const Icon(Icons.redo_rounded, size: 18),
            tooltip: 'إعادة',
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: 4),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_alt_rounded, size: 18),
            label: const Text('حفظ نسخة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _start() {
    final fam = _fam;
    final why = _err;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
      children: [
        Card2(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: kGold.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: kGold.withValues(alpha: 0.28)),
                    ),
                    child: Icon(Icons.edit_document, size: 17, color: kGold),
                  ),
                  const SizedBox(width: 9),
                  const Expanded(child: Text('الملف كسجلات', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white))),
                  const Pill('Sunplus db15', on: true),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'بيفتح ملف القنوات كسجلات: أقمار، ترددات، قنوات. التعديل بيتم في المسودة، والحفظ بيطلع نسخة جديدة والملف الأصلي ما بيتغيرش.',
                style: TextStyle(fontSize: 11.5, color: kMuted, height: 1.5),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.check_circle_outline_rounded, size: 13, color: kOk),
                  const SizedBox(width: 5),
                  Expanded(child: Text('اقرا واكتب بايت ببايت: الحفظ من غير تعديل بيطلع نفس الملف', style: const TextStyle(fontSize: 10, color: kMuted))),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.shield_outlined, size: 13, color: kOk),
                  const SizedBox(width: 5),
                  Expanded(child: Text('أي ملف مش مقروء بالكامل بيترفض بدل ما يتكتب بالتخمين', style: const TextStyle(fontSize: 10, color: kMuted))),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_err.isNotEmpty) ...[
          Card2(
            color: kBad.withValues(alpha: 0.10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.block_rounded, size: 16, color: kBad),
                    const SizedBox(width: 7),
                    Expanded(child: Text(_srcName.isEmpty ? 'الملف مرفوض' : 'مش هعدّل «$_srcName»', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white))),
                  ],
                ),
                const SizedBox(height: 6),
                if (fam.isNotEmpty) Text('العيلة: $fam', style: const TextStyle(fontSize: 11, color: Colors.white)),
                if (why.isNotEmpty) Text(why, style: const TextStyle(fontSize: 10.5, color: kMuted, height: 1.4)),
                const SizedBox(height: 6),
                const Text(
                  'المحرر ده مبني ومتجرّب على عيلة Sunplus db15. أي عيلة تانية بيعرف يقولك هي إيه، وبيرفض يعدّل فيها بدل ما يخمّن الصيغة.',
                  style: TextStyle(fontSize: 10, color: kMuted, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        Card2(
          onTap: _busy ? null : _openLibrary,
          child: Row(
            children: [
              Icon(Icons.video_library_rounded, size: 18, color: kGold),
              SizedBox(width: 9),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('افتح من المكتبة', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
                    Text('ملفات القنوات اللي مستوردها جوه التطبيق', style: TextStyle(fontSize: 9.5, color: kMuted)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left_rounded, size: 18, color: kMuted),
            ],
          ),
        ),
        const SizedBox(height: 7),
        Card2(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChFileScreen())),
          child: Row(
            children: [
              Icon(Icons.description_rounded, size: 18, color: kGold),
              SizedBox(width: 9),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ملف قنوات من فلاشة الريسيفر', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
                    Text('.sdx أو .chl — تعدّل الأسماء والترتيب والقفل والأقمار', style: TextStyle(fontSize: 9.5, color: kMuted)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left_rounded, size: 18, color: kMuted),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Card2(
          onTap: _busy ? null : _openPhone,
          child: Row(
            children: [
              Icon(Icons.folder_open_rounded, size: 18, color: kGold),
              SizedBox(width: 9),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('افتح من الموبايل', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
                    Text('أي ملف · bin · cdx · db · rar · من غير امتداد', style: TextStyle(fontSize: 9.5, color: kMuted)),
                  ],
                ),
              ),
              if (_busy)
                const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              else
                const Icon(Icons.chevron_left_rounded, size: 18, color: kMuted),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const Hdr('تقدر تعمل إيه'),
        const SizedBox(height: 6),
        Card2(
          pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Column(
            children: const [
              _CapRow(Icons.drive_file_rename_outline_rounded, 'غيّر اسم أي قناة', 'عربي أو إنجليزي، في نفس مكان الاسم'),
              _CapRow(Icons.swap_vert_rounded, 'رتّب القنوات', 'طلّع قناة فوق أو نزّلها تحت'),
              _CapRow(Icons.delete_outline_rounded, 'امسح قناة', 'والعدّاد بينقص واحد'),
              _CapRow(Icons.tune_rounded, 'عدّل الترددات', 'التردد ومعدل الترميز'),
              _CapRow(Icons.lock_outline_rounded, 'شيل أو حط في المفضلة', 'زي زرار المفضلة في الريسيفر'),
            ],
          ),
        ),
      ],
    );
  }
}

class _CapRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String sub;
  const _CapRow(this.icon, this.title, this.sub);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 15, color: kGold),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white)),
                Text(sub, style: const TextStyle(fontSize: 9, color: kMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ======================= v-file: تعديل ملف القنوات (USB) =======================
// ملف القنوات اللي الريسيفر بيطلّعه على الفلاشة: GX «.sdx» (أوبجكتات JSON ورا بعض — اتأكدنا منه على ملف
// H8 mini XR سوفت 2.09) أو CHMax «.chl» (برضه JSON). كله على الموبايل: بيقرا الملف ويكتب نسخة جديدة في
// Download/A2R — مفيش أي نت ولا أي حاجة بتتبعت لحد. الأصل مبيتلمسش أبدًا.
// القواعد: أي مفتاح منعرفوش بيفضل زي ما هو وبنفس الترتيب، مفيش مفتاح جديد بيتضاف، والملف بيتحفظ بنفس نسخته.
// الأوبجكت اللي ماتغيرش بيتكتب بنفس البايتات بالظبط (حتى لو فيه حروف مكسورة).

class ChFObj {
  Uint8List raw; // البايتات زي ما هي
  final Uint8List pre; // اللي قبله في الملف (عادة فاضي)
  final String key; // أول مفتاح
  final Map<String, dynamic>? data; // null = مش UTF-8 سليم → بيتكتب زي ما هو ومبيتعدلش
  final Map<String, dynamic>? view; // للعرض بس (حتى لو فيه حروف مكسورة)
  bool dirty = false;
  ChFObj(this.raw, this.pre, this.key, this.data, this.view);
  /// sdx: الأوبجكت جواه مفتاح واحد ({"program_tv_object_0":{...}}) — chl: الأوبجكت نفسه
  Map<String, dynamic>? get body {
    final d = data ?? view;
    if (d == null) return null;
    final v = d.length == 1 ? d.values.first : null;
    return v is Map<String, dynamic> ? v : d;
  }
}

class ChFProg {
  final ChFObj o;
  final bool radio;
  final int uid;
  ChFProg(this.o, this.radio, this.uid);
}

/// بيقسم الملف لأوبجكتات JSON ورا بعض من غير ما يغير ولا بايت: (البداية، النهاية) لكل أوبجكت
List<(int, int)> chfSplit(Uint8List b) {
  final out = <(int, int)>[];
  var d = 0, st = 0;
  var ins = false, esc = false;
  for (var i = 0; i < b.length; i++) {
    final c = b[i];
    if (ins) {
      if (esc) {
        esc = false;
      } else if (c == 0x5C) {
        esc = true;
      } else if (c == 0x22) {
        ins = false;
      }
      continue;
    }
    if (c == 0x22) {
      if (d == 0) throw const FormatException('نص برا أوبجكت');
      ins = true;
    } else if (c == 0x7B) {
      if (d == 0) st = i;
      d++;
    } else if (c == 0x7D) {
      d--;
      if (d < 0) throw const FormatException('قوس زيادة');
      if (d == 0) out.add((st, i + 1));
    } else if (d == 0 && c != 0x20 && c != 0x0A && c != 0x0D && c != 0x09 && c != 0) {
      throw const FormatException('حاجة برا الأوبجكتات');
    }
  }
  if (d != 0 || ins) throw const FormatException('الملف مقطوع');
  return out;
}

/// طول الاسم زي ما ريسيفر GX بيحسبه (ucNameLen): عدد الحروف + 1 لو فيه حرف مش إنجليزي (بايت نوع الكتابة).
/// اتأكدنا منه على كل الـ4815 قناة في ملف H8 mini XR.
int chfNameLen(String s) {
  final r = s.runes.toList();
  return r.length + (r.any((c) => c > 127) ? 1 : 0);
}

/// مكان كل خانة جوه uiStatus (sdx). TV/CA/VideoCodec/HD/NetNameSelected اتأكدنا منها على ملفه (4815 قناة مطابقة 100%).
/// Lock=0 وSkip=2 من ترتيب الخانات (TV=1 بينهم) — Hide=24 استنتاج (بعد HD) — كلهم صفر في ملفه فمش متجربين.
const kChfBits = {'Lock': 0, 'Skip': 2, 'Hide': 24};

class ChFDoc {
  final String fileName;
  final Uint8List orig;
  String fmt = ''; // sdx | chl
  final objs = <ChFObj>[];
  Uint8List tail = Uint8List(0);
  List<ChFProg> tv = [], radio = [];
  final Map<ChFObj, bool> _progKind = {}; // الأوبجكت ده قناة؟ (راديو ولا لأ)
  String? readOnly; // سبب إن الملف مفتوح قراءة بس
  String? noDelete; // سبب منع المسح/النقل
  bool noMove = false;
  String version = '';
  int maxName = 27, maxBytes = 0;
  ChFObj? header, index;
  final sats = <ChFObj>[], tps = <ChFObj>[];
  int changes = 0;
  int _uid = 0;
  final Set<String> _dupIds = {};

  ChFDoc._(this.fileName, this.orig);

  static ChFDoc parse(String name, Uint8List b) {
    final d = ChFDoc._(name, b);
    d._parse();
    return d;
  }

  List<ChFProg> listOf(bool r) => r ? radio : tv;

  void _parse() {
    if (orig.length >= 4 && orig[0] == 0x43 && orig[1] == 0x44 && orig[2] == 0x58 && orig[3] == 0) {
      fmt = 'cdx';
      readOnly = 'النوع ده مش مدعوم في النسخة دي (CDX — ملف GX مضغوط).';
      return;
    }
    final List<(int, int)> parts;
    try {
      parts = chfSplit(orig);
    } catch (e) {
      fmt = '?';
      readOnly = 'ده مش ملف قنوات أعرفه ($e)';
      return;
    }
    var last = 0;
    for (final (s, e) in parts) {
      final raw = Uint8List.sublistView(orig, s, e);
      var key = '';
      if (raw.length > 3 && raw[1] == 0x22) {
        final q = raw.indexOf(0x22, 2);
        if (q > 2) key = latin1.decode(raw.sublist(2, q));
      }
      Map<String, dynamic>? data, view;
      try {
        final v = jsonDecode(utf8.decode(raw));
        if (v is Map<String, dynamic>) data = v;
      } catch (_) {
        try {
          final v = jsonDecode(utf8.decode(raw, allowMalformed: true));
          if (v is Map<String, dynamic>) view = v;
        } catch (_) {}
      }
      objs.add(ChFObj(Uint8List.fromList(raw), Uint8List.fromList(orig.sublist(last, s)), key, data, view));
      last = e;
    }
    tail = Uint8List.fromList(orig.sublist(last));
    if (objs.isEmpty) {
      fmt = '?';
      readOnly = 'الملف فاضي';
      return;
    }
    final f = objs.first;
    if (objs.any((o) => o.key == 'database_header_object') || f.key.startsWith('satellite_object_')) {
      fmt = 'sdx';
      _parseSdx();
    } else if (f.body?['Type'] == 'index' || objs.any((o) => o.body?['Type'] == 'index')) {
      fmt = 'chl';
      _parseChl();
    } else {
      fmt = '?';
      readOnly = 'ده مش ملف قنوات أعرفه';
    }
    final seen = <String>{};
    for (final p in [...tv, ...radio]) {
      final id = _baseId(p);
      if (!seen.add(id)) _dupIds.add(id);
    }
    _linkStruct();
  }

  void _ro(String why) => readOnly ??= why;

  bool _blocks(bool Function(ChFObj) isTv, bool Function(ChFObj) isRadio) {
    // القنوات لازم تكون ورا بعض (التلفزيون بلوك والراديو بلوك)
    var st = 0; // 0 قبل، 1 جوه، 2 بعد
    var sr = 0;
    for (final o in objs) {
      final t = isTv(o), r = isRadio(o);
      if (t) {
        if (st == 2) return false;
        st = 1;
        _progKind[o] = false;
        tv.add(ChFProg(o, false, _uid++));
      } else if (st == 1) {
        st = 2;
      }
      if (r) {
        if (sr == 2) return false;
        sr = 1;
        _progKind[o] = true;
        radio.add(ChFProg(o, true, _uid++));
      } else if (sr == 1) {
        sr = 2;
      }
    }
    return true;
  }

  void _parseSdx() {
    final rt = RegExp(r'^program_tv_object_\d+$'), rr = RegExp(r'^program_radio_object_\d+$');
    if (!_blocks((o) => rt.hasMatch(o.key), (o) => rr.hasMatch(o.key))) _ro('ترتيب القنوات جوه الملف مش متعود عليه');
    for (final o in objs) {
      if (o.key.startsWith('satellite_object_')) sats.add(o);
      if (o.key.startsWith('transponder_object_')) tps.add(o);
      if (o.key == 'database_header_object') header = o;
      if (o.key == 'global_variable_object') {
        final m = o.body?['max_service_name_length'];
        if (m is int && m > 0) maxName = m;
      }
      if (o.key.startsWith('fav_list_object_')) {
        final l = o.body?['stProgNo'];
        if (l is List && l.isNotEmpty) noDelete = 'في قنوات في المفضلة جوه الملف — المسح ممكن يبوظها، فقفلته';
      }
    }
    final h = header?.data?['database_header_object'];
    if (h is! Map<String, dynamic>) {
      _ro('الملف من غير عنوان (database_header_object) — فتحته قراءة بس');
    } else {
      version = [if (h['szDatabaseName'] != null) '${h['szDatabaseName']}', if (h['sDataBaseVer'] != null) 'نسخة ${h['sDataBaseVer']}'].join(' • ');
      if (h['sTVNumber'] is! int || h['sRadioNumber'] is! int) {
        _ro('العنوان مفيهوش عدد القنوات — فتحته قراءة بس');
      } else if (h['sTVNumber'] != tv.length || h['sRadioNumber'] != radio.length) {
        _ro('عدد القنوات في العنوان (${h['sTVNumber']}+${h['sRadioNumber']}) مش زي اللي في الملف (${tv.length}+${radio.length}) — فتحته قراءة بس');
      }
    }
    if (h is Map<String, dynamic>) {
      for (final k in ['uiOriginalSize', 'uiFileLength']) {
        if (h[k] is int) _hdrOrig[k] = h[k] as int;
      }
    }
    for (final st in sats) {
      final b = st.data == null ? null : st.body;
      if (b == null) continue;
      _satOrig[st] = {for (final k in ['sSaveCurSatPlayTVIndex', 'sSaveCurSatPlayRadioIndex']) if (b[k] is int) k: b[k] as int};
    }
    for (final p in [...tv, ...radio]) {
      final b = p.o.body;
      if (b == null || b['ServiceName'] is! String || b['ucNameLen'] is! int) {
        _ro('في قناة من غير اسم أو طول اسم (ServiceName / ucNameLen) — فتحته قراءة بس');
        break;
      }
    }
  }

  Map<int, int> _tpSat = {};

  void _parseChl() {
    bool isCh(ChFObj o, String t) => o.body?['Type'] == 'ch' && '${o.body?['TVType']}'.toLowerCase() == t;
    if (!_blocks((o) => isCh(o, 'tv'), (o) => isCh(o, 'radio'))) _ro('ترتيب القنوات جوه الملف مش متعود عليه');
    for (final o in objs) {
      final t = o.body?['Type'];
      if (t == 'index') index ??= o;
      if (t == 'sat') sats.add(o);
      if (t == 'tp') {
        tps.add(o);
        final i = o.body?['Index'], s = o.body?['SatIndex'];
        if (i is int && s is int) _tpSat[i] = s;
      }
      if (t == 'fav') {
        final a = o.body?['TVChs'], r = o.body?['RadioChs'];
        if ((a is List && a.isNotEmpty) || (r is List && r.isNotEmpty)) {
          noDelete = 'في قنوات في المفضلة جوه الملف — المسح والنقل ممكن يبوظوها، فقفلتهم';
          noMove = true;
        }
      }
    }
    maxName = 0;
    maxBytes = 40;
    final ix = index?.data;
    if (ix == null || ix['ChTV'] is! int || ix['CHRadio'] is! int) {
      _ro('الملف مفيهوش عدد القنوات (index) — فتحته قراءة بس');
    } else {
      version = 'CHMax${ix['Ver'] != null ? ' • نسخة ${ix['Ver']}' : ''}';
    }
    for (final p in [...tv, ...radio]) {
      if (p.o.body?['Name'] is! String) {
        _ro('في قناة من غير اسم (Name) — فتحته قراءة بس');
        break;
      }
    }
  }

  String nameOf(ChFProg p) => '${p.o.body?[fmt == 'chl' ? 'Name' : 'ServiceName'] ?? ''}';

  String _baseId(ChFProg p) {
    final b = p.o.body ?? const {};
    if (fmt == 'sdx') {
      final s = b['stProgNo'];
      return s is Map ? '${s['ServiceID'] ?? ''}' : '';
    }
    final tp = b['TPIndex'], sid = b['SID'];
    final sat = tp is int ? _tpSat[tp] : null;
    if (sat != null && tp is int && sid is int && sat < 10000 && tp < 100000 && sid < 100000) {
      return '${sat.toString().padLeft(4, '0')}${tp.toString().padLeft(5, '0')}${sid.toString().padLeft(5, '0')}';
    }
    return 'chl-$tp-$sid';
  }

  /// رقم القناة (زي اللي الريسيفر بيبعته)؛ المكرر بياخد «~رقم» في الآخر علشان كل قناة تفضل لوحدها
  String idOf(ChFProg p) {
    final id = _baseId(p);
    return _dupIds.contains(id) ? '$id~${p.uid}' : id;
  }

  bool flagOf(ChFProg p, String k) {
    final b = p.o.body ?? const {};
    if (fmt == 'chl') return '${b[k] ?? 0}' != '0';
    final ui = b['uiSet'];
    final bits = ui is Map ? ui['uiBit'] : null;
    if (k == 'Scramble') return bits is Map && '${bits['CA'] ?? 0}' != '0';
    return bits is Map && '${bits[k] ?? 0}' != '0';
  }

  ChFProg? byUid(int uid) {
    for (final p in tv) {
      if (p.uid == uid) return p;
    }
    for (final p in radio) {
      if (p.uid == uid) return p;
    }
    return null;
  }

  int satCount() => sats.length;

  List<StbSat> satList() {
    final out = <StbSat>[];
    for (var i = 0; i < sats.length; i++) {
      final b = sats[i].body ?? const {};
      if (fmt == 'sdx') {
        final bits = (b['uiSet'] is Map) ? (b['uiSet'] as Map)['uiBit'] : null;
        out.add(StbSat(i, '${b['SatName'] ?? 'قمر ${i + 1}'}', b['SatAngle'] is int ? b['SatAngle'] as int : 0, bits is Map && bits['SatDir'] is int ? bits['SatDir'] as int : 0));
      } else {
        final a = b['Angle'] is int ? b['Angle'] as int : 0;
        out.add(StbSat(b['Index'] is int ? b['Index'] as int : i, '${b['Name'] ?? 'قمر ${i + 1}'}', a > 1800 ? 3600 - a : a, a > 1800 ? 1 : 0));
      }
    }
    return out;
  }

  // ---------------- التعديلات ----------------
  void _need() {
    if (readOnly != null) throw Exception(readOnly!);
  }

  /// غيّر الاسم — بيرجع رسالة لو مينفعش
  String? rename(ChFProg p, String name) {
    _need();
    name = name.trim();
    if (name.isEmpty) return 'الاسم فاضي';
    final b = p.o.data == null ? null : p.o.body;
    if (b == null) return 'القناة دي اسمها فيه حروف مكسورة — سبتها زي ما هي';
    if (fmt == 'sdx') {
      final l = chfNameLen(name);
      if (l > maxName) return 'الاسم أطول من اللي الريسيفر بيقبله ($l من $maxName)';
      if (b['ServiceName'] == name) return null;
      b['ServiceName'] = name;
      if (b.containsKey('ucNameLen')) b['ucNameLen'] = l;
    } else {
      final l = utf8.encode(name).length;
      if (maxBytes > 0 && l > maxBytes) return 'الاسم أطول من $maxBytes بايت';
      if (b['Name'] == name) return null;
      b['Name'] = name;
    }
    p.o.dirty = true;
    changes++;
    return null;
  }

  String? delete(Iterable<int> uids) {
    _need();
    if (noDelete != null) return noDelete;
    final s = uids.toSet();
    final n = tv.length + radio.length;
    tv.removeWhere((p) => s.contains(p.uid));
    radio.removeWhere((p) => s.contains(p.uid));
    changes += n - tv.length - radio.length;
    return null;
  }

  /// زي أمر 1005: القناة تروح مكان القناة التانية (من،إلى قبل الشيل)
  String? move(ChFProg p, ChFProg target) {
    _need();
    if (noMove) return noDelete;
    final l = listOf(p.radio);
    final from = l.indexOf(p), to = l.indexOf(target);
    if (from < 0 || to < 0 || from == to) return null;
    l.removeAt(from);
    l.insert(to, p);
    changes++;
    return null;
  }

  /// قفل/تخطي/إخفاء — بيغيّر uiBit وuiStatus مع بعض (sdx) أو المفتاح نفسه (chl)
  String? setFlag(ChFProg p, String k, bool on) {
    _need();
    final b = p.o.data == null ? null : p.o.body;
    if (b == null) return 'القناة دي مينفعش تتعدل';
    if (fmt == 'chl') {
      if (!b.containsKey(k)) return 'الملف ده مفيهوش «$k»';
      final v = on ? 1 : 0;
      if (b[k] == v) return null;
      b[k] = b[k] is bool ? on : v;
    } else {
      final ui = b['uiSet'];
      final bits = ui is Map ? ui['uiBit'] : null;
      final bit = kChfBits[k];
      if (ui is! Map || bits is! Map || !bits.containsKey(k) || bit == null) return 'الملف ده مفيهوش «$k»';
      final cur = bits[k] is int ? bits[k] as int : 0;
      final hasSt = ui['uiStatus'] is int;
      var st = hasSt ? (ui['uiStatus'] as int) & 0xFFFFFFFF : 0;
      if (hasSt && ((st >> bit) & 1) != cur) return 'مش متأكد من مكان «$k» في الملف ده — مغيرتوش';
      final v = on ? 1 : 0;
      if (cur == v) return null;
      bits[k] = v;
      if (hasSt) {
        st = on ? (st | (1 << bit)) : (st & ~(1 << bit));
        st &= 0xFFFFFFFF;
        ui['uiStatus'] = st >= 0x80000000 ? st - 0x100000000 : st;
      }
    }
    p.o.dirty = true;
    changes++;
    return null;
  }

  // ---------------- الأقمار والترددات ----------------
  // sdx (ملف H8): التردد بيتعرف بمكانه (TPIndex = مكانه في الملف، مترتبين بالقمر)، والقناة مربوطة بيه
  // جوه ServiceID (4 رقم القمر + 5 رقم التردد + 5 رقم الخدمة) و unShort.sHi16 = رقم التردد.
  // chl: التردد ليه Index ثابت والقناة بتشاور عليه بـ TPIndex؛ القمر Index = مكانه.
  // أي تعديل في الأقمار/الترددات بيعيد الترقيم على طول، فالفلاتر والحفظ بيفضلوا مظبوطين.
  String? noStruct; // ليه تعديل الأقمار/الترددات مقفول
  bool _linked = false; // كل قناة اتربطت بترددها
  int maxSats = 100, maxTps = 4000, maxSatName = 0;
  final Map<ChFObj, ChFObj> _tpOwner = {}; // التردد → القمر
  final Map<ChFObj, ChFObj> _progTp = {}; // القناة → التردد
  final Map<ChFObj, int> _progSid = {};
  final Map<ChFObj, String> _structKind = {}; // 's' قمر / 't' تردد (الأوبجكتات الأصلية)
  final Map<ChFObj, ChFObj> _satSel = {}; // آخر تردد متعلم على القمر (SelectedTP)
  ChFObj? _watch, _watchProg, _box;
  Uint8List? _boxRaw0;
  final Map<String, ChFObj> _boxSat = {};
  int _nextTpIdx = 0;

  bool get canStruct => readOnly == null && noStruct == null;

  static Map<String, dynamic>? _bitsOf(Map b) {
    final ui = b['uiSet'];
    final bits = ui is Map ? ui['uiBit'] : null;
    return bits is Map<String, dynamic> ? bits : null;
  }

  /// بيغيّر خانة في uiBit وفي uiStatus مع بعض (من bit لعرض width). لو الاتنين مش متطابقين في الملف بيرفض.
  /// SatDir = خانة 18 و SelectedTP = خانات 22..31 — اتأكدنا منهم على كل الـ57 قمر في ملف H8.
  static String? _setPacked(Map b, String k, int bit, int width, int v) {
    final ui = b['uiSet'];
    final bits = ui is Map ? ui['uiBit'] : null;
    if (ui is! Map || bits is! Map || bits[k] is! int) return 'الملف ده مفيهوش «$k»';
    final mask = (1 << width) - 1;
    if (v < 0 || v > mask) return 'القيمة كبيرة على «$k»';
    final hasSt = ui['uiStatus'] is int;
    var st = hasSt ? (ui['uiStatus'] as int) & 0xFFFFFFFF : 0;
    if (hasSt && ((st >> bit) & mask) != bits[k]) return 'مش متأكد من مكان «$k» في الملف ده — مغيرتوش';
    if (bits[k] == v) return null;
    bits[k] = v;
    if (hasSt) {
      st = ((st & ~(mask << bit)) | (v << bit)) & 0xFFFFFFFF;
      ui['uiStatus'] = st >= 0x80000000 ? st - 0x100000000 : st;
    }
    return null;
  }

  void _linkStruct() {
    if (readOnly != null || (fmt != 'sdx' && fmt != 'chl')) return;
    String? why;
    void no(String w) => why ??= w;
    bool contiguous(List<ChFObj> l) {
      if (l.isEmpty) return true;
      final a = objs.indexOf(l.first);
      for (var i = 0; i < l.length; i++) {
        if (a + i >= objs.length || !identical(objs[a + i], l[i])) return false;
      }
      return true;
    }

    if (sats.isEmpty) no('الملف مفيهوش أقمار');
    if (!contiguous(sats) || !contiguous(tps)) no('الأقمار أو الترددات مش ورا بعض في الملف');
    if (sats.any((o) => o.data == null) || tps.any((o) => o.data == null)) no('في قمر أو تردد فيه حروف مكسورة');
    if (why == null && fmt == 'sdx') {
      for (final o in objs) {
        if (o.key == 'watching_prog_object') _watch = o;
        if (o.key == 'box_object') _box = o;
        if (o.key == 'global_variable_object') {
          final b = o.body ?? const {};
          if (b['max_no_of_satellites'] is int) maxSats = b['max_no_of_satellites'] as int;
          if (b['max_no_of_transponders'] is int) maxTps = b['max_no_of_transponders'] as int;
        }
      }
      for (var k = 0; k < tps.length; k++) {
        final b = tps[k].body ?? const {};
        final f = b['stFlag'];
        final si = f is Map ? f['SatIndex'] : null;
        if (f is! Map || si is! int || si < 0 || si >= sats.length || f['TPIndex'] != k || b['Freq'] is! int || b['SR'] is! int || f['POL'] is! int) {
          no('ترتيب الترددات في الملف مش متعود عليه');
          break;
        }
        _tpOwner[tps[k]] = sats[si];
      }
      if (why == null) {
        for (final p in [...tv, ...radio]) {
          final sp = p.o.body?['stProgNo'];
          final id = sp is Map ? '${sp['ServiceID'] ?? ''}' : '';
          final sat = id.length == 14 ? int.tryParse(id.substring(0, 4)) : null;
          final tp = id.length == 14 ? int.tryParse(id.substring(4, 9)) : null;
          final sid = id.length == 14 ? int.tryParse(id.substring(9)) : null;
          if (p.o.data == null || sat == null || tp == null || sid == null || tp >= tps.length || sat >= sats.length || !identical(_tpOwner[tps[tp]], sats[sat])) {
            no('في قناة مش مربوطة بتردد معروف');
            break;
          }
          _progTp[p.o] = tps[tp];
          _progSid[p.o] = sid;
        }
      }
      if (why == null) {
        for (final s in sats) {
          final n = s.body?['SatName'];
          if (n is String && n.length > maxSatName) maxSatName = n.length;
          final sel = _bitsOf(s.body ?? const {})?['SelectedTP'];
          final l = tpsOf(s);
          if (sel is int && sel >= 0 && sel < l.length) _satSel[s] = l[sel];
        }
        if (maxSatName < 8) maxSatName = 16;
        final w = _watch?.data == null ? null : _watch!.body;
        final us = (w?['stProgNo'] is Map) ? (w!['stProgNo'] as Map)['unShort'] : null;
        if (us is Map && us['sHi16'] is int && us['sLo16'] is int) {
          final hi = us['sHi16'] as int;
          final tw = hi >= 0 && hi < tps.length ? tps[hi] : null;
          for (final p in [...tv, ...radio]) {
            if (identical(_progTp[p.o], tw) && _progSid[p.o] == us['sLo16']) {
              _watchProg = p.o;
              break;
            }
          }
        }
        if (_box != null) {
          _boxRaw0 = _box!.raw;
          final s = latin1.decode(_box!.raw);
          for (final k in ['uiSatSelect', 'ucCurSat']) {
            final m = RegExp('"$k":(\\d+)').firstMatch(s);
            final v = m == null ? null : int.tryParse(m.group(1)!);
            if (v != null && v < sats.length) _boxSat[k] = sats[v];
          }
        }
      }
    } else if (why == null) {
      final byIdx = <int, ChFObj>{};
      for (var i = 0; i < sats.length; i++) {
        if (sats[i].body?['Index'] != i) no('ترتيب الأقمار في الملف مش متعود عليه');
      }
      var mx = -1;
      for (final t in tps) {
        final b = t.body ?? const {};
        final ix = b['Index'], si = b['SatIndex'];
        if (ix is! int || si is! int || si < 0 || si >= sats.length || byIdx.containsKey(ix) || b['Freq'] is! int || b['SR'] is! int) {
          no('ترتيب الترددات في الملف مش متعود عليه');
          break;
        }
        byIdx[ix] = t;
        _tpOwner[t] = sats[si];
        if (ix > mx) mx = ix;
      }
      _nextTpIdx = mx + 1;
      if (why == null) {
        for (final p in [...tv, ...radio]) {
          final b = p.o.body ?? const {};
          final t = b['TPIndex'] is int ? byIdx[b['TPIndex']] : null;
          if (t == null || p.o.data == null) {
            no('في قناة مش مربوطة بتردد معروف');
            break;
          }
          _progTp[p.o] = t;
          _progSid[p.o] = b['SID'] is int ? b['SID'] as int : 0;
        }
      }
      maxSatName = 30;
    }
    _linked = why == null;
    if (why == null) {
      for (final o in objs) {
        if (o.key.startsWith('fav_list_object_')) {
          final l = o.body?['stProgNo'];
          if (l is List && l.isNotEmpty) no('في قنوات في المفضلة جوه الملف — تعديل الأقمار والترددات ممكن يبوظها');
        }
        if (fmt == 'chl' && o.body?['Type'] == 'fav') {
          final a = o.body?['TVChs'], r = o.body?['RadioChs'];
          if ((a is List && a.isNotEmpty) || (r is List && r.isNotEmpty)) no('في قنوات في المفضلة جوه الملف — تعديل الأقمار والترددات ممكن يبوظها');
        }
      }
    }
    noStruct = why;
    if (_linked) {
      for (final s in sats) {
        _structKind[s] = 's';
      }
      for (final t in tps) {
        _structKind[t] = 't';
      }
    }
  }

  List<ChFObj> tpsOf(ChFObj s) => [for (final t in tps) if (identical(_tpOwner[t], s)) t];
  ChFObj? satOfTp(ChFObj t) => _tpOwner[t];
  ChFObj? tpOfProg(ChFProg p) => _progTp[p.o];

  /// عدد القنوات على كل تردد
  Map<ChFObj, int> tpChannelCounts() {
    final m = <ChFObj, int>{};
    for (final p in [...tv, ...radio]) {
      final t = _progTp[p.o];
      if (t != null) m[t] = (m[t] ?? 0) + 1;
    }
    return m;
  }

  Map<ChFObj, int> satChannelCounts() {
    final m = <ChFObj, int>{};
    tpChannelCounts().forEach((t, n) {
      final s = _tpOwner[t];
      if (s != null) m[s] = (m[s] ?? 0) + n;
    });
    return m;
  }

  ChFSat satInfo(ChFObj s) {
    final b = s.body ?? const {};
    if (fmt == 'sdx') {
      final bits = _bitsOf(b);
      return ChFSat('${b['SatName'] ?? ''}', b['SatAngle'] is int ? b['SatAngle'] as int : 0, bits?['SatDir'] == 1, b['LowLnbFreq'] is int ? b['LowLnbFreq'] as int : null, b['HighLnbFreq'] is int ? b['HighLnbFreq'] as int : null);
    }
    final a = b['Angle'] is int ? b['Angle'] as int : 0;
    return ChFSat('${b['Name'] ?? ''}', a > 1800 ? 3600 - a : a, a > 1800, null, null);
  }

  ChFTp tpInfo(ChFObj t) {
    final b = t.body ?? const {};
    final f = b['Freq'] is int ? b['Freq'] as int : 0, sr = b['SR'] is int ? b['SR'] as int : 0;
    if (fmt == 'sdx') {
      final fl = b['stFlag'] is Map ? b['stFlag'] as Map : const {};
      final fec = fl['FEC'];
      return ChFTp(f, sr, fl['POL'] == 1 ? 'V' : 'H', fec == 0 || fec == null ? 'auto' : '$fec');
    }
    return ChFTp(f, sr, '${b['Pol'] ?? 'H'}'.toUpperCase().startsWith('V') ? 'V' : 'H', '${b['FEC'] ?? 'auto'}');
  }

  String? _structNeed() {
    if (readOnly != null) return readOnly;
    if (noStruct != null) return noStruct;
    return null;
  }

  /// أقصى طول لاسم القمر بالبايت (قفل حقيقي): سجل القمر في الريسيفر 52 بايت
  /// (sSatRecLen) والحقول التانية بتاخد ~22 منهم، فالاسم مستحيل يعدّي 30.
  static const satNameHardMax = 30;

  String? _satNameErr(String name) {
    if (name.isEmpty) return 'الاسم فاضي';
    if (name.runes.any((c) => c < 32 || c == 127)) return 'الاسم فيه رموز مخفية';
    if (utf8.encode(name).length > satNameHardMax) return 'الاسم طويل أوي (أقصى حاجة $satNameHardMax بايت)';
    return null;
  }

  /// تنبيه بس (مش بيمنع الحفظ): اسم أطول من أطول اسم في الملف أو فيه حروف عربي
  String? satNameWarn(String name) {
    name = name.trim();
    if (name.isEmpty || _satNameErr(name) != null) return null;
    if (fmt != 'sdx') return null;
    final ar = name.runes.any((c) => c > 126);
    final long = utf8.encode(name).length > maxSatName;
    if (!ar && !long) return null;
    final what = ar && long ? 'أطول من $maxSatName حرف وعربي' : ar ? 'فيه حروف عربي' : 'أطول من $maxSatName حرف';
    return 'الاسم ده $what — ممكن الرسيفر يقصه أو مايعرضوش صح، جرّب على نسخة';
  }

  /// اقتراحات لاسم القمر: الاسم الحقيقي على نفس الزاوية + عربي مختصر + الاسم الحالي متنضّف
  List<String> satNameSuggestions(ChFSat s) => chfSatSuggest(s, tags: satNameTags());

  /// بادئات زي «hz.» / «hazem.» اللي بتتكرر في أسامي الأقمار (توقيع اللي عمل الملف)
  Set<String> satNameTags() {
    final c = <String, int>{};
    for (final x in sats) {
      final m = RegExp(r'^([A-Za-z]{1,8})\.(?=\S)').firstMatch(satInfo(x).name);
      if (m != null) c[m.group(1)!.toLowerCase()] = (c[m.group(1)!.toLowerCase()] ?? 0) + 1;
    }
    return {'hz', 'hazem', for (final e in c.entries) if (e.value >= 3) e.key};
  }

  /// «اقترح أسامي لكل الأقمار»: (القمر، القديم، المقترح) للي هيتغيّر بس
  List<(ChFObj, String, String)> satNamePlan({bool long = false}) {
    final tags = satNameTags();
    final out = <(ChFObj, String, String)>[];
    for (final x in sats) {
      final i = satInfo(x);
      final r = chfSatLookup(i);
      var nn = r == null ? chfSatClean(i.name, tags) : (long ? r.full : r.short);
      if (utf8.encode(nn).length > satNameHardMax) nn = r?.short ?? nn;
      if (nn.isEmpty || nn == i.name) continue;
      // لو الاسم المقترح موجود أصلاً على قمر تاني (زي «beIN VIP» على 7°W
      // والاقتراح «Nilesat 7W» اللي هياخده قمر نايل سات) — سيبه زي ما هو
      // بدل ما يبقى عندك قمرين بنفس الاسم على نفس المكان
      final key = nn.toLowerCase();
      final clash = sats.any((y) => !identical(y, x) && chfSatClean(satInfo(y).name, tags).toLowerCase() == key) ||
          out.any((e) => e.$3.toLowerCase() == key);
      if (clash) continue;
      out.add((x, i.name, nn));
    }
    return out;
  }

  /// تعديل القمر: الاسم / الزاوية (بالعُشر: 70 = 7.0°) / غرب ولا شرق / LNB
  String? satEdit(ChFObj s, {String? name, int? angle, bool? west, int? low, int? high}) {
    final e0 = _structNeed();
    if (e0 != null) return e0;
    final b = s.body!;
    final cur = satInfo(s);
    if (name != null) {
      name = name.trim();
      final e = _satNameErr(name);
      if (e != null) return e;
    }
    if (angle != null && (angle < 0 || angle > 1800)) return 'الزاوية لازم بين 0 و 180 درجة';
    for (final v in [low, high]) {
      if (v != null && (v < 0 || v > 30000)) return 'قيمة الـLNB مش مظبوطة';
    }
    var ch = false;
    if (fmt == 'sdx') {
      if (west != null && west != cur.west) {
        final e = _setPacked(b, 'SatDir', 18, 1, west ? 1 : 0);
        if (e != null) return e;
        ch = true;
      }
      if (name != null && b['SatName'] != name) {
        b['SatName'] = name;
        ch = true;
      }
      if (angle != null && b['SatAngle'] is int && b['SatAngle'] != angle) {
        b['SatAngle'] = angle;
        ch = true;
      }
      if (low != null && b['LowLnbFreq'] is int && b['LowLnbFreq'] != low) {
        b['LowLnbFreq'] = low;
        ch = true;
      }
      if (high != null && b['HighLnbFreq'] is int && b['HighLnbFreq'] != high) {
        b['HighLnbFreq'] = high;
        ch = true;
      }
    } else {
      if (name != null && b['Name'] != name) {
        b['Name'] = name;
        ch = true;
      }
      if (angle != null || west != null) {
        final a = angle ?? cur.angle, w = west ?? cur.west;
        final v = w && a > 0 ? 3600 - a : a;
        if (b['Angle'] is int && b['Angle'] != v) {
          b['Angle'] = v;
          ch = true;
        }
      }
    }
    if (ch) {
      s.dirty = true;
      changes++;
    }
    return null;
  }

  /// بحث واستبدال في أسامي الأقمار — بيرجع (كام اتغير، أول مشكلة)
  (int, String?) satReplace(String find, String repl) {
    final e0 = _structNeed();
    if (e0 != null) return (0, e0);
    if (find.isEmpty) return (0, 'اكتب الكلمة اللي هتدور عليها');
    var n = 0;
    String? err;
    for (final s in [...sats]) {
      final old = satInfo(s).name;
      if (!old.contains(find)) continue;
      final nn = old.replaceAll(find, repl).trim();
      final e = satEdit(s, name: nn);
      if (e != null) {
        err ??= '$old: $e';
      } else if (nn != old) {
        n++;
      }
    }
    return (n, err);
  }

  String? satMove(int from, int to) {
    final e0 = _structNeed();
    if (e0 != null) return e0;
    if (from < 0 || from >= sats.length || to < 0 || to >= sats.length || from == to) return null;
    final s = sats.removeAt(from);
    sats.insert(to, s);
    _renumber();
    changes++;
    return null;
  }

  void _dropProgsOn(Set<ChFObj> gone) {
    tv.removeWhere((p) => gone.contains(_progTp[p.o]));
    radio.removeWhere((p) => gone.contains(_progTp[p.o]));
  }

  /// مسح القمر بتردداته وقنواته
  String? satDelete(ChFObj s) {
    final e0 = _structNeed();
    if (e0 != null) return e0;
    if (noDelete != null) return noDelete;
    if (sats.length <= 1) return 'لازم يفضل قمر واحد على الأقل';
    final gone = tpsOf(s).toSet();
    _dropProgsOn(gone);
    tps.removeWhere(gone.contains);
    sats.remove(s);
    _renumber();
    changes++;
    return null;
  }

  static Map<String, dynamic> _copy(Map m) => jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

  /// قمر جديد على نفس شكل قمر موجود (من غير موتور ولا DiSEqC)، بيتضاف في الآخر
  String? satAdd(String name, int angle, bool west, {int? low, int? high}) {
    final e0 = _structNeed();
    if (e0 != null) return e0;
    if (sats.length >= maxSats) return 'الريسيفر بياخد $maxSats قمر بس';
    name = name.trim();
    final ne = _satNameErr(name);
    if (ne != null) return ne;
    if (angle < 0 || angle > 1800) return 'الزاوية لازم بين 0 و 180 درجة';
    late Map<String, dynamic> body;
    late String key;
    if (fmt == 'sdx') {
      ChFObj tpl = sats.last;
      for (final s in sats) {
        final bits = _bitsOf(s.body ?? const {});
        if (bits != null && (bits['Motor'] ?? 0) == 0 && (bits['DiSEqC'] ?? 0) == 0 && (bits['DiSEqC11'] ?? 0) == 0 && (bits['SelectedTP'] ?? 0) == 0) {
          tpl = s;
          break;
        }
      }
      body = _copy(tpl.body!);
      if (body.containsKey('SatName')) body['SatName'] = name;
      if (body.containsKey('SatAngle')) body['SatAngle'] = angle;
      if (low != null && body.containsKey('LowLnbFreq')) body['LowLnbFreq'] = low;
      if (high != null && body.containsKey('HighLnbFreq')) body['HighLnbFreq'] = high;
      for (final k in ['sSaveCurSatPlayTVIndex', 'sSaveCurSatPlayRadioIndex']) {
        if (body.containsKey(k)) body[k] = 0;
      }
      if (_bitsOf(body)?['SelectedTP'] is int) {
        final e = _setPacked(body, 'SelectedTP', 22, 10, 0);
        if (e != null) return e;
      }
      final e = _setPacked(body, 'SatDir', 18, 1, west ? 1 : 0);
      if (e != null) return e;
      key = 'satellite_object_${sats.length}';
    } else {
      body = _copy(sats.first.body!);
      body['Index'] = sats.length;
      body['Name'] = name;
      body['Angle'] = west && angle > 0 ? 3600 - angle : angle;
      key = '';
    }
    final data = fmt == 'sdx' ? <String, dynamic>{key: body} : body;
    final o = ChFObj(Uint8List.fromList(utf8.encode(jsonEncode(data))), Uint8List(0), fmt == 'sdx' ? key : '', data, null)..dirty = true;
    sats.add(o);
    _structKind[o] = 's';
    _renumber();
    changes++;
    return null;
  }

  String? _tpErr(ChFObj s, int freq, int sr, String pol, {ChFObj? except}) {
    if (freq < 2000 || freq > 14000) return 'التردد لازم بين 2000 و 14000';
    if (sr < 1000 || sr > 60000) return 'الـSymbol Rate لازم بين 1000 و 60000';
    if (pol != 'H' && pol != 'V') return 'الاستقطاب H أو V';
    for (final t in tpsOf(s)) {
      if (identical(t, except)) continue;
      final i = tpInfo(t);
      if (i.pol == pol && (i.freq - freq).abs() <= 2) return 'التردد $freq $pol موجود على القمر ده';
    }
    return null;
  }

  String? tpEdit(ChFObj t, {required int freq, required int sr, required String pol}) {
    final e0 = _structNeed();
    if (e0 != null) return e0;
    final s = _tpOwner[t];
    if (s == null) return 'التردد مش لاقيه';
    final e = _tpErr(s, freq, sr, pol, except: t);
    if (e != null) return e;
    final b = t.body!;
    var ch = false;
    if (b['Freq'] != freq) {
      b['Freq'] = freq;
      ch = true;
    }
    if (b['SR'] != sr) {
      b['SR'] = sr;
      ch = true;
    }
    if (fmt == 'sdx') {
      final f = b['stFlag'] as Map;
      final v = pol == 'V' ? 1 : 0;
      if (f['POL'] != v) {
        f['POL'] = v;
        ch = true;
      }
    } else if (tpInfo(t).pol != pol) {
      b['Pol'] = pol;
      ch = true;
    }
    if (ch) {
      t.dirty = true;
      changes++;
    }
    return null;
  }

  /// تردد جديد على القمر (بنفس شكل تردد موجود، FEC أوتو)
  String? tpAdd(ChFObj s, int freq, int sr, String pol) {
    final e0 = _structNeed();
    if (e0 != null) return e0;
    if (!sats.contains(s)) return 'القمر مش لاقيه';
    if (tps.length >= maxTps) return 'الريسيفر بياخد $maxTps تردد بس';
    final e = _tpErr(s, freq, sr, pol);
    if (e != null) return e;
    late Map<String, dynamic> body;
    late String key;
    if (tps.isEmpty) return 'الملف مفيهوش ولا تردد أعمل على شكله';
    if (fmt == 'sdx') {
      ChFObj? tpl;
      int score(ChFObj t) {
        final b = t.body ?? const {};
        final ext = b['ext_data'];
        return (b.containsKey('NetName') ? 0 : 4) + (identical(_tpOwner[t], s) ? 2 : 0) + (ext is! Map || ext['pls_number'] == 262142 ? 1 : 0);
      }

      for (final t in tps) {
        if (tpl == null || score(t) > score(tpl)) tpl = t;
      }
      body = _copy(tpl!.body!);
      if (body.containsKey('NetName')) {
        body.remove('NetName');
        if (body['usNetworkLen'] is int) body['usNetworkLen'] = 0;
      }
      final f = body['stFlag'] as Map;
      if (f.containsKey('NetNameNo') && !body.containsKey('NetName')) f['NetNameNo'] = 0;
      body['Freq'] = freq;
      body['SR'] = sr;
      f['POL'] = pol == 'V' ? 1 : 0;
      if (f.containsKey('FEC')) f['FEC'] = 0;
      key = 'transponder_object_${tps.length}';
    } else {
      body = _copy(tps.first.body!);
      body['Index'] = _nextTpIdx++;
      body['SatIndex'] = sats.indexOf(s);
      body['Freq'] = freq;
      body['SR'] = sr;
      body['Pol'] = pol;
      if (body.containsKey('FEC')) body['FEC'] = 'auto';
      key = '';
    }
    final data = fmt == 'sdx' ? <String, dynamic>{key: body} : body;
    final o = ChFObj(Uint8List.fromList(utf8.encode(jsonEncode(data))), Uint8List(0), key, data, null)..dirty = true;
    final mine = tpsOf(s);
    final at = mine.isEmpty ? tps.length : tps.indexOf(mine.last) + 1;
    tps.insert(at, o);
    _tpOwner[o] = s;
    _structKind[o] = 't';
    _renumber();
    changes++;
    return null;
  }

  /// مسح ترددات بقنواتها
  String? tpDelete(Iterable<ChFObj> list) {
    final e0 = _structNeed();
    if (e0 != null) return e0;
    if (noDelete != null) return noDelete;
    final gone = list.toSet();
    if (gone.isEmpty) return null;
    _dropProgsOn(gone);
    tps.removeWhere(gone.contains);
    _renumber();
    changes += gone.length;
    return null;
  }

  /// سطور «تردد استقطاب SR» (أو «تردد SR استقطاب»، أو بـ / أو ,) → الترددات + السطور الغلط
  static (List<ChFTp>, List<String>) parseTpLines(String text) {
    final ok = <ChFTp>[], bad = <String>[];
    for (final raw in text.split(RegExp(r'[\r\n]+'))) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      final nums = RegExp(r'\d{3,5}').allMatches(line).map((m) => int.parse(m.group(0)!)).toList();
      final pm = RegExp(r'(?<![A-Za-z])([HhVv])(?![A-Za-z])').firstMatch(line);
      if (nums.length < 2 || pm == null) {
        bad.add(line);
        continue;
      }
      ok.add(ChFTp(nums[0], nums[1], pm.group(1)!.toUpperCase(), 'auto'));
    }
    return (ok, bad);
  }

  /// إعادة ترقيم كل حاجة بعد أي تعديل في الأقمار/الترددات
  void _renumber() {
    final si = <ChFObj, int>{for (var i = 0; i < sats.length; i++) sats[i]: i};
    if (fmt == 'sdx') {
      final ordered = <ChFObj>[for (final s in sats) ...tpsOf(s)];
      tps
        ..clear()
        ..addAll(ordered);
      final ti = <ChFObj, int>{for (var i = 0; i < tps.length; i++) tps[i]: i};
      for (final t in tps) {
        final f = t.body!['stFlag'] as Map;
        final s = si[_tpOwner[t]]!, k = ti[t]!;
        if (f['SatIndex'] != s || f['TPIndex'] != k) {
          f['SatIndex'] = s;
          f['TPIndex'] = k;
          t.dirty = true;
        }
      }
      for (final p in [...tv, ...radio]) {
        final t = _progTp[p.o];
        if (t == null) continue;
        final sp = p.o.body!['stProgNo'] as Map;
        final k = ti[t]!, s = si[_tpOwner[t]]!, sid = _progSid[p.o]!;
        final id = '${s.toString().padLeft(4, '0')}${k.toString().padLeft(5, '0')}${sid.toString().padLeft(5, '0')}';
        var d = false;
        if (sp['ServiceID'] != id) {
          sp['ServiceID'] = id;
          d = true;
        }
        final us = sp['unShort'];
        if (us is Map && us['sHi16'] is int && us['sHi16'] != k) {
          us['sHi16'] = k;
          d = true;
        }
        if (d) p.o.dirty = true;
      }
      for (final s in sats) {
        final b = s.body!;
        final cur = _bitsOf(b)?['SelectedTP'];
        if (cur is! int) continue;
        final sel = _satSel[s];
        final v = sel == null ? 0 : tpsOf(s).indexOf(sel);
        final nv = v < 0 ? 0 : v;
        if (cur != nv && _setPacked(b, 'SelectedTP', 22, 10, nv) == null) s.dirty = true;
      }
      // القناة اللي كانت شغالة (watching_prog_object)
      final w = _watch?.data == null ? null : _watch!.body;
      if (w != null && w['stProgNo'] is Map) {
        final all = [...tv, ...radio];
        ChFProg? p;
        for (final q in all) {
          if (identical(q.o, _watchProg)) {
            p = q;
            break;
          }
        }
        p ??= tv.isNotEmpty ? tv.first : (radio.isNotEmpty ? radio.first : null);
        final t = p == null ? null : _progTp[p.o];
        if (p != null && t != null) {
          final sp = w['stProgNo'] as Map;
          final k = ti[t]!, sid = _progSid[p.o]!;
          final us = sp['unShort'];
          var d = false;
          if (us is Map) {
            if (us['sHi16'] is int && us['sHi16'] != k) {
              us['sHi16'] = k;
              d = true;
            }
            if (us['sLo16'] is int && us['sLo16'] != sid) {
              us['sLo16'] = sid;
              d = true;
            }
          }
          if (sp['uiWord32'] is int && sp['uiWord32'] != ((k << 16) | sid)) {
            sp['uiWord32'] = (k << 16) | sid;
            d = true;
          }
          if (d) _watch!.dirty = true;
        }
      }
      // القمر المختار في الإعدادات (box_object) — بنغيّر الرقم في البايتات على طول (فيه حروف مكسورة)
      if (_box != null && _boxRaw0 != null && _boxSat.isNotEmpty) {
        var s = latin1.decode(_boxRaw0!);
        _boxSat.forEach((k, sat) {
          s = s.replaceFirst(RegExp('"$k":\\d+'), '"$k":${si[sat] ?? 0}');
        });
        _box!.raw = Uint8List.fromList(latin1.encode(s));
      }
    } else {
      for (var i = 0; i < sats.length; i++) {
        final b = sats[i].body!;
        if (b['Index'] != i) {
          b['Index'] = i;
          sats[i].dirty = true;
        }
      }
      _tpSat.clear();
      for (final t in tps) {
        final b = t.body!;
        final s = si[_tpOwner[t]]!;
        if (b['SatIndex'] != s) {
          b['SatIndex'] = s;
          t.dirty = true;
        }
        if (b['Index'] is int) _tpSat[b['Index'] as int] = s;
      }
    }
    _dupIds.clear();
    final seen = <String>{};
    for (final p in [...tv, ...radio]) {
      final id = _baseId(p);
      if (!seen.add(id)) _dupIds.add(id);
    }
  }

  /// مكان القناة للمقارنة: (زاوية القمر بإشارة، التردد، الاستقطاب، رقم الخدمة)
  (int, int, String, int)? placeOf(ChFProg p) {
    final t = _progTp[p.o];
    final s = t == null ? null : _tpOwner[t];
    if (t == null || s == null) return null;
    final si = satInfo(s), ti = tpInfo(t);
    return (si.signed, ti.freq, ti.pol, _progSid[p.o] ?? 0);
  }

  bool get linked => _linked;

  /// ترتيب القايمة بالكامل (لازم نفس القنوات)
  String? reorder(bool radioList, List<ChFProg> order) {
    _need();
    if (noMove) return noDelete;
    final l = listOf(radioList);
    if (order.length != l.length || order.toSet().length != l.length || !order.every(l.contains)) return 'الترتيب مش كامل';
    var same = true;
    for (var i = 0; i < l.length; i++) {
      if (!identical(l[i], order[i])) {
        same = false;
        break;
      }
    }
    if (same) return null;
    l
      ..clear()
      ..addAll(order);
    changes++;
    return null;
  }

  // ---------------- الكتابة ----------------
  static Uint8List _cat(List<List<int>> l) {
    final b = BytesBuilder(copy: false);
    for (final x in l) {
      b.add(x);
    }
    return b.toBytes();
  }

  /// بايتات الأوبجكت بمفتاح جديد (sdx) ولو اتعدل بيتكتب JSON مضغوط بنفس ترتيب المفاتيح
  List<int> _bytes(ChFObj o, String? newKey) {
    if (o.dirty && o.data != null) {
      if (newKey != null && o.data!.length == 1) return utf8.encode(jsonEncode({newKey: o.data!.values.first}));
      return utf8.encode(jsonEncode(o.data));
    }
    if (newKey == null || newKey == o.key) return o.raw;
    return [0x7B, 0x22, ...latin1.encode(newKey), ...o.raw.sublist(2 + o.key.length)];
  }

  Uint8List build() {
    _need();
    // sdx: آخر قناة اتشافت على كل قمر (sSaveCurSatPlayTVIndex) = مكان في القايمة → يمشي مع القناة
    if (fmt == 'sdx') _fixSatIndexes();
    if (fmt == 'chl') _fixChl();
    final out = <List<int>>[];
    int? headerAt;
    var tvDone = false, radioDone = false, satsDone = false, tpsDone = false;
    for (final o in objs) {
      final sk = _structKind[o];
      if (sk != null) {
        if (sk == 's' ? satsDone : tpsDone) continue;
        final l = sk == 's' ? sats : tps;
        for (var i = 0; i < l.length; i++) {
          final nk = fmt == 'sdx' ? '${sk == 's' ? 'satellite' : 'transponder'}_object_$i' : null;
          out.add(l[i].pre);
          out.add(_bytes(l[i], nk));
        }
        if (sk == 's') {
          satsDone = true;
        } else {
          tpsDone = true;
        }
        continue;
      }
      final k = _progKind[o];
      if (k != null) {
        if ((k ? radioDone : tvDone)) continue;
        final l = listOf(k);
        for (var i = 0; i < l.length; i++) {
          final p = l[i];
          final nk = fmt == 'sdx' ? 'program_${k ? 'radio' : 'tv'}_object_$i' : null;
          final bb = _bytes(p.o, nk);
          out.add(p.o.pre);
          out.add(bb);
        }
        if (k) {
          radioDone = true;
        } else {
          tvDone = true;
        }
        continue;
      }
      if (identical(o, header)) {
        headerAt = out.length;
        out.add(o.pre);
        out.add(const []); // مكانه — بيتكتب تحت بعد ما نعرف الطول
        continue;
      }
      final bb = _bytes(o, null);
      out.add(o.pre);
      out.add(bb);
    }
    if (headerAt != null) {
      final h = header!.data!['database_header_object'] as Map<String, dynamic>;
      // uiOriginalSize/uiFileLength = طول اللي قبل العنوان (في ملفه بالظبط) — بنحافظ على نفس العلاقة
      final oldPre = _origPreHeader();
      final newPre = _sizeBefore(out, headerAt + 1);
      var dirty = false;
      void put(String k, int v) {
        if (h[k] is int && h[k] != v) {
          h[k] = v;
          dirty = true;
        }
      }

      put('sTVNumber', tv.length);
      put('sRadioNumber', radio.length);
      if (_linked) {
        put('sSatellite', sats.length);
        put('sTransponder', tps.length);
      }
      for (final k in ['uiOriginalSize', 'uiFileLength']) {
        final o0 = _hdrOrig[k];
        if (o0 != null) put(k, o0 + newPre - oldPre);
      }
      if (dirty) header!.dirty = true;
      out[headerAt + 1] = _bytes(header!, null);
    }
    out.add(tail);
    return _cat(out);
  }

  int? _opre;
  /// القيم الأصلية من الملف (علشان الحفظ مرتين ورا بعض يطلع نفس النتيجة)
  final Map<String, int> _hdrOrig = {};
  final Map<ChFObj, Map<String, int>> _satOrig = {};
  int _origPreHeader() {
    if (_opre != null) return _opre!;
    var n = 0;
    for (final o in objs) {
      n += o.pre.length;
      if (identical(o, header)) break;
      n += o.raw.length;
    }
    return _opre = n;
  }

  static int _sizeBefore(List<List<int>> out, int i) {
    var n = 0;
    for (var k = 0; k < i; k++) {
      n += out[k].length;
    }
    return n;
  }

  void _fixSatIndexes() {
    for (final radioList in [false, true]) {
      final key = radioList ? 'sSaveCurSatPlayRadioIndex' : 'sSaveCurSatPlayTVIndex';
      final l = listOf(radioList);
      final oldList = [for (final o in objs) if (_progKind[o] == radioList) o];
      final newOf = <ChFObj, int>{for (var i = 0; i < l.length; i++) l[i].o: i};
      for (var si = 0; si < sats.length; si++) {
        final s = sats[si];
        final b = s.data == null ? null : s.body;
        final old = _satOrig[s]?[key];
        if (b == null || old == null) continue;
        int nv;
        if (old >= 0 && old < oldList.length && newOf.containsKey(oldList[old])) {
          nv = newOf[oldList[old]]!;
        } else if (old >= 0 && old < oldList.length) {
          // القناة اتمسحت → أول قناة فاضلة على نفس القمر، وإلا 0
          final i = l.indexWhere((p) => gmSatOf(_baseId(p)) == si);
          nv = i < 0 ? 0 : i;
        } else {
          continue;
        }
        if (b[key] != nv) {
          b[key] = nv;
          s.dirty = true;
        }
      }
    }
  }

  void _fixChl() {
    for (final r in [false, true]) {
      final l = listOf(r);
      for (var i = 0; i < l.length; i++) {
        final b = l[i].o.data == null ? null : l[i].o.body;
        if (b != null && b['Index'] is int && b['Index'] != i) {
          b['Index'] = i;
          l[i].o.dirty = true;
        }
      }
    }
    final ix = index?.data;
    if (ix != null) {
      if (ix['ChTV'] is int && ix['ChTV'] != tv.length) {
        ix['ChTV'] = tv.length;
        index!.dirty = true;
      }
      if (ix['CHRadio'] is int && ix['CHRadio'] != radio.length) {
        ix['CHRadio'] = radio.length;
        index!.dirty = true;
      }
      if (_linked && ix['Sat'] is int && ix['Sat'] != sats.length) {
        ix['Sat'] = sats.length;
        index!.dirty = true;
      }
      if (_linked && ix['TP'] is int && ix['TP'] != tps.length) {
        ix['TP'] = tps.length;
        index!.dirty = true;
      }
    }
  }

  /// بيقرا الملف الجديد تاني ويتأكد إنه سليم (نفس النوع، العدد، الأسامي بنفس الترتيب)
  String? verify(Uint8List out) {
    final d = ChFDoc.parse(fileName, out);
    if (d.readOnly != null) return d.readOnly;
    if (d.fmt != fmt || d.version != version) return 'النوع اتغير';
    if (d.tv.length != tv.length || d.radio.length != radio.length) return 'العدد مش مظبوط';
    if (d.sats.length != sats.length || d.tps.length != tps.length) return 'عدد الأقمار/الترددات مش مظبوط';
    if (_linked && !d._linked) return 'الربط بين القنوات والترددات باظ (${d.noStruct})';
    if (_linked) {
      for (var i = 0; i < tv.length; i++) {
        if (d.placeOf(d.tv[i]) != placeOf(tv[i])) return 'تردد القناة ${i + 1} اتغير';
      }
      for (var i = 0; i < sats.length; i++) {
        if (d.satInfo(d.sats[i]).name != satInfo(sats[i]).name) return 'الأقمار مش مظبوطة';
      }
    }
    for (var i = 0; i < tv.length; i++) {
      if (d.nameOf(d.tv[i]) != nameOf(tv[i])) return 'الترتيب مش مظبوط عند ${i + 1}';
    }
    for (var i = 0; i < radio.length; i++) {
      if (d.nameOf(d.radio[i]) != nameOf(radio[i])) return 'ترتيب الراديو مش مظبوط';
    }
    return null;
  }

  /// اسم الملف الجديد: <الأصل>_A2R_<يوم.شهر_ساعةدقيقة>.<نفس الامتداد>
  String newName(DateTime t) {
    final dot = fileName.lastIndexOf('.');
    final base = dot > 0 ? fileName.substring(0, dot) : fileName;
    final ext = dot > 0 ? fileName.substring(dot) : (fmt == 'chl' ? '.chl' : '.sdx');
    String two(int v) => v.toString().padLeft(2, '0');
    return '${base}_A2R_${t.day}.${t.month}_${two(t.hour)}${two(t.minute)}$ext';
  }
}

class ChFSat {
  final String name;
  final int angle; // بالعُشر: 70 = 7.0°
  final bool west;
  final int? low, high;
  const ChFSat(this.name, this.angle, this.west, this.low, this.high);
  int get signed => west ? -angle : angle;
  String get pos => '${(angle / 10).toStringAsFixed(1)}°${west ? 'W' : 'E'}';
}

/// الاسم الحقيقي للقمر حسب مكانه المداري — جدول بتاعنا، أوفلاين.
/// pos = الزاوية بالعُشر (+ شرق / − غرب). sure=false = مش متأكدين 100% من الاسم الحالي هناك.
class ChFSatName {
  final int pos;
  final String full, short;
  final String? ar;
  final bool sure;
  const ChFSatName(this.pos, this.full, this.short, [this.ar, this.sure = true]);
}

const kChfSatNames = <ChFSatName>[
  ChFSatName(-345, 'Intelsat 35e', 'Intelsat 35e', null, false),
  ChFSatName(-300, 'Hispasat 30W-5/30W-6', 'Hispasat 30W', 'هيسباسات 30W'),
  ChFSatName(-248, 'AlcomSat 1', 'AlcomSat 24W', 'ألكوم سات'),
  ChFSatName(-220, 'SES 4', 'SES 4 22W', null, false),
  ChFSatName(-150, 'Telstar 12 Vantage', 'Telstar 15W'),
  ChFSatName(-140, 'Express AM8', 'Express 14W'),
  ChFSatName(-110, 'Express AM44', 'Express 11W', null, false),
  ChFSatName(-80, 'Eutelsat 8 West B', 'Eutelsat 8W', null, false),
  ChFSatName(-70, 'Nilesat 201/301', 'Nilesat 7W', 'نايل سات 7W'),
  ChFSatName(-50, 'Eutelsat 5 West B', 'Eutelsat 5W'),
  ChFSatName(-40, 'Amos 3/7', 'Amos 4W', 'عاموس 4W'),
  ChFSatName(-30, 'ABS 3A', 'ABS 3W', null, false),
  ChFSatName(-8, 'Thor 5/6/7 & Intelsat 10-02', 'Thor 1W', 'ثور 1W'),
  ChFSatName(19, 'BulgariaSat 1', 'Bulgaria 1.9E'),
  ChFSatName(31, 'Eutelsat 3B', 'Eutelsat 3B'),
  ChFSatName(48, 'Astra 4A / SES 5', 'Astra 4.8E', 'أسترا 4.8E'),
  ChFSatName(70, 'Eutelsat 7B/7C', 'Eutelsat 7E', 'يوتلسات 7E'),
  ChFSatName(90, 'Eutelsat 9B', 'Eutelsat 9E', 'يوتلسات 9E'),
  ChFSatName(100, 'Eutelsat 10B', 'Eutelsat 10E', 'يوتلسات 10E'),
  ChFSatName(130, 'Hot Bird 13F/13G', 'Hotbird 13E', 'هوت بيرد 13E'),
  ChFSatName(160, 'Eutelsat 16A', 'Eutelsat 16E', 'يوتلسات 16E'),
  ChFSatName(192, 'Astra 1KR/1L/1M/1N', 'Astra 19.2E', 'أسترا 19.2E'),
  ChFSatName(215, 'Eutelsat 21B', 'Eutelsat 21B'),
  ChFSatName(235, 'Astra 3B/3C', 'Astra 23.5E', 'أسترا 23.5E'),
  ChFSatName(260, 'Badr 4/5/6/7/8 (Arabsat)', 'Badr 26E', 'عرب سات 26E'),
  ChFSatName(282, 'Astra 2E/2F/2G', 'Astra 28.2E', 'أسترا 28.2E'),
  ChFSatName(305, 'Arabsat 5A/6A', 'Arabsat 30.5E', 'عرب سات 30.5E'),
  ChFSatName(310, 'Turksat 5A', 'Turksat 31E', 'ترك سات 31E'),
  ChFSatName(360, 'Eutelsat 36D', 'Eutelsat 36E', 'يوتلسات 36E'),
  ChFSatName(390, 'Hellas Sat 3/4', 'Hellas 39E', 'هيلاس سات 39E'),
  ChFSatName(400, 'Express AM7', 'Express 40E'),
  ChFSatName(420, 'Turksat 3A/4A/5B', 'Turksat 42E', 'ترك سات 42E'),
  ChFSatName(450, 'Azerspace 2 / Intelsat 38', 'Azerspace 45E'),
  ChFSatName(460, 'Azerspace 1', 'Azerspace 46E'),
  ChFSatName(500, 'Turksat 4B', 'Turksat 50E', 'ترك سات 50E'),
  ChFSatName(515, 'Belintersat 1 (ChinaSat 15)', 'Belintersat', null, false),
  ChFSatName(520, 'TurkmenAlem52E/MonacoSat', 'TurkmenAlem'),
  ChFSatName(525, 'Al Yah 1 (Yahsat 1A)', 'Yahsat 52.5E', 'الياه سات 52.5E'),
  ChFSatName(530, 'Express AM6', 'Express 53E'),
  ChFSatName(549, 'Yamal 402', 'Yamal 55E'),
  ChFSatName(560, 'Express AT1', 'Express 56E', null, false),
  ChFSatName(570, 'NSS 12', 'NSS 57E'),
  ChFSatName(585, 'KazSat 3', 'KazSat 58.5E'),
  ChFSatName(600, 'Intelsat 33e', 'Intelsat 60E', null, false),
  ChFSatName(620, 'Intelsat 39', 'Intelsat 62E'),
  ChFSatName(685, 'Intelsat 20/36', 'Intelsat 20'),
  ChFSatName(705, 'Eutelsat 70B', 'Eutelsat 70B', null, false),
  ChFSatName(750, 'ABS 2/2A', 'ABS 75E'),
  ChFSatName(765, 'Apstar 7', 'Apstar 76.5E'),
  ChFSatName(785, 'Thaicom 6/8', 'Thaicom 6/8'),
  ChFSatName(800, 'Express 80', 'Express 80E'),
  ChFSatName(830, 'GSAT 10/30', 'GSAT 83E'),
  ChFSatName(852, 'Intelsat 15 / Horizons 2', 'Intelsat 85E', null, false),
  ChFSatName(875, 'ChinaSat 12', 'ChinaSat 87.5', null, false),
  ChFSatName(880, 'ST-2', 'ST-2 88E'),
  ChFSatName(900, 'Yamal 401', 'Yamal 90E'),
  ChFSatName(935, 'GSAT 15/17', 'GSAT 93.5E'),
  ChFSatName(950, 'SES 8/12', 'SES 95E'),
  ChFSatName(1005, 'AsiaSat 5', 'AsiaSat 5'),
  ChFSatName(1055, 'AsiaSat 7', 'AsiaSat 7'),
];

/// أقرب قمر في الجدول (±0.3° ونفس الشرق/الغرب). قريب من الصفر (≤1°) الشرق/الغرب ممكن يتعكس في الملفات.
/// الاسم نفسه بيدل على قمر في الجدول؟ (عيلة + رقم، أو عيلة متفردة)
/// بنستخدمه بس لما مفيش مطابقة قوية بالمكان — عشان اسم زي «Eutelsat7» بزاوية
/// مكتوبة غلط في الملف (0.7° بدل 7.0°) مايقترحش «Thor 1W» لمجرد إن 0.7 قريبة من الصفر.
/// بيرجع null لو مفيش مرشح واحد واضح.
ChFSatName? chfSatByName(String name) {
  final toks = <String>[];
  for (final m in RegExp(r'[a-z]+|\d+(?:\.\d+)?').allMatches(chfSatClean(name).toLowerCase())) {
    toks.add(m.group(0)!);
  }
  if (toks.isEmpty) return null;
  ChFSatName? hit;
  for (final e in kChfSatNames) {
    final et = <String>[
      for (final m in RegExp(r'[a-z]+|\d+(?:\.\d+)?').allMatches(e.full.toLowerCase())) m.group(0)!,
    ];
    if (!et.contains(toks.first)) continue; // العيلة لازم تبقى في اسم القمر
    var numOk = false;
    for (var i = 1; i < toks.length; i++) {
      final t = toks[i];
      if (et.contains(t)) numOk = true;
      final pv = double.tryParse(t);
      if (pv != null && (e.pos.abs() / 10 - pv).abs() < 0.05) numOk = true;
    }
    final famUnique = kChfSatNames.where((x) {
      final xt = RegExp(r'[a-z]+|\d+(?:\.\d+)?').allMatches(x.full.toLowerCase()).map((m) => m.group(0)!);
      return xt.contains(toks.first);
    }).length == 1;
    if (!numOk && !famUnique) continue;
    if (hit != null) return null; // أكتر من مرشح — مش متأكدين
    hit = e;
  }
  return hit;
}

ChFSatName? chfSatLookup(ChFSat s) {
  if (s.angle < 0) return null;
  ChFSatName? best;
  var bd = 4;
  for (final e in kChfSatNames) {
    final dd = (e.pos - s.signed).abs();
    if (dd < bd) {
      bd = dd;
      best = e;
    }
  }
  if (best != null) return best;
  // مفيش مطابقة قوية بالمكان — جرّب الاسم نفسه قبل ما تلجأ لتقريب الصفر
  best = chfSatByName(s.name);
  if (best != null) return best;
  if (s.angle <= 10) {
    for (final e in kChfSatNames) {
      final dd = (e.pos.abs() - s.angle).abs();
      if (e.pos.abs() <= 10 && dd < bd) {
        bd = dd;
        best = e;
      }
    }
  }
  return best;
}

/// الاسم الحالي متنضّف: من غير «hz.»/«hazem.»، من غير _ ومسافات زيادة ونقط في الآخر
String chfSatClean(String name, [Set<String> tags = const {'hz', 'hazem'}]) {
  var x = name.trim();
  final m = RegExp(r'^([A-Za-z]{1,8})\.(?=\S)').firstMatch(x);
  if (m != null && tags.contains(m.group(1)!.toLowerCase())) x = x.substring(m.end);
  x = x.replaceAll('_', ' ').replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'\s+-\s*'), '-').replaceAll(RegExp(r'[.\-\s]+$'), '').trim();
  return x;
}

/// اقتراحات الاسم: المختصر الحقيقي، الكامل، العربي، الحالي متنضّف — من غير تكرار
List<String> chfSatSuggest(ChFSat s, {Set<String> tags = const {'hz', 'hazem'}}) {
  final r = chfSatLookup(s);
  final out = <String>[];
  void add(String? x) {
    if (x == null) return;
    x = x.trim();
    if (x.isEmpty || out.contains(x) || utf8.encode(x).length > ChFDoc.satNameHardMax) return;
    out.add(x);
  }

  if (r != null) {
    add(r.short);
    add(r.full);
    add(r.ar);
  }
  if (s.name.trim().isNotEmpty) add(chfSatClean(s.name, tags));
  out.remove(s.name.trim());
  return out;
}

class ChFTp {
  final int freq, sr;
  final String pol, fec;
  const ChFTp(this.freq, this.sr, this.pol, this.fec);
  @override
  String toString() => '$freq $pol $sr';
}

/// مقارنة ملفين: القناة بتتطابق برقم الخدمة + الاستقطاب + القمر (±0.3°) + التردد (±3)،
/// ولو أي ملف مش مربوط بالترددات → برقم القناة (ServiceID) زي ما هو.
class ChFCompare {
  final ChFDoc a, b;
  final Map<ChFProg, ChFProg> match = {};
  final List<ChFProg> onlyA = [], onlyB = [];
  late final bool byPlace;
  ChFCompare(this.a, this.b) {
    byPlace = a.linked && b.linked;
    _run();
  }

  String _key(ChFDoc d, ChFProg p) {
    if (!byPlace) return '${p.radio ? 'R' : 'T'}|${d._baseId(p)}';
    final pl = d.placeOf(p)!;
    return '${p.radio ? 'R' : 'T'}|${pl.$4}|${pl.$3}';
  }

  void _run() {
    final pool = <String, List<ChFProg>>{};
    for (final q in [...b.tv, ...b.radio]) {
      pool.putIfAbsent(_key(b, q), () => []).add(q);
    }
    final used = <ChFProg>{};
    for (final p in [...a.tv, ...a.radio]) {
      final c = pool[_key(a, p)];
      ChFProg? hit;
      if (c != null) {
        final pa = byPlace ? a.placeOf(p) : null;
        for (final q in c) {
          if (used.contains(q)) continue;
          if (pa != null) {
            final pb = b.placeOf(q)!;
            if ((pa.$1 - pb.$1).abs() > 3 || (pa.$2 - pb.$2).abs() > 3) continue;
          }
          hit = q;
          break;
        }
      }
      if (hit != null) {
        used.add(hit);
        match[p] = hit;
      } else {
        onlyA.add(p);
      }
    }
    for (final q in [...b.tv, ...b.radio]) {
      if (!used.contains(q)) onlyB.add(q);
    }
  }

  List<(ChFProg, ChFProg)> nameDiff() => [
        for (final e in match.entries)
          if (a.nameOf(e.key).trim() != b.nameOf(e.value).trim()) (e.key, e.value)
      ];

  /// القفل/التخطي المختلفين: (قناتي، المفتاح، القيمة في الملف التاني)
  List<(ChFProg, String, bool)> flagDiff() => [
        for (final e in match.entries)
          for (final k in ['Lock', 'Skip'])
            if (a.flagOf(e.key, k) != b.flagOf(e.value, k)) (e.key, k, b.flagOf(e.value, k))
      ];

  /// ترتيبي زي الملف التاني: المتطابق بترتيبه هناك، والباقي في الآخر بترتيبه عندي
  List<ChFProg> orderLike(bool radio) {
    final pos = <ChFProg, int>{};
    final lb = b.listOf(radio);
    for (var i = 0; i < lb.length; i++) {
      pos[lb[i]] = i;
    }
    final la = a.listOf(radio);
    final m = [for (final p in la) if (match[p] != null && pos[match[p]] != null) p];
    m.sort((x, y) => pos[match[x]]!.compareTo(pos[match[y]]!));
    return [...m, for (final p in la) if (match[p] == null || pos[match[p]] == null) p];
  }

  /// الترددات اللي في الملف التاني ومش عندي — بس على الأقمار اللي عندي (نفس الزاوية ±0.3°)
  /// بيرجع (قمري، التردد) + أسامي الأقمار اللي مش عندي خالص
  (List<(ChFObj, ChFTp)>, List<String>) missingTps() {
    final out = <(ChFObj, ChFTp)>[];
    final noSat = <String>[];
    if (!a.linked || !b.linked) return (out, noSat);
    for (final sb in b.sats) {
      final ib = b.satInfo(sb);
      // ممكن يبقى في كذا قمر على نفس الزاوية: بندوّر في تردداتهم كلهم، والناقص بيروح للي اسمه زيه (أو أولهم)
      final cand = [for (final s in a.sats) if ((a.satInfo(s).signed - ib.signed).abs() <= 3) s];
      if (cand.isEmpty) {
        noSat.add('${ib.name} ${ib.pos}');
        continue;
      }
      final sa = cand.firstWhere((s) => a.satInfo(s).name.trim().toLowerCase() == ib.name.trim().toLowerCase(), orElse: () => cand.first);
      final mine = [for (final s in cand) for (final t in a.tpsOf(s)) a.tpInfo(t)];
      for (final tb in b.tpsOf(sb)) {
        final x = b.tpInfo(tb);
        if (mine.any((m) => m.pol == x.pol && (m.freq - x.freq).abs() <= 3)) continue;
        if (out.any((o) => cand.contains(o.$1) && o.$2.pol == x.pol && (o.$2.freq - x.freq).abs() <= 3)) continue;
        out.add((sa, x));
      }
    }
    return (out, noSat);
  }
}

/// «ريسيفر» وهمي فوق الملف: نفس شاشة الترتيب وكل أدواتها بتشتغل على الملف على طول (من غير شبكة)
class FileGm extends GmClient {
  final ChFDoc doc;
  FileGm(this.doc) : super('ملف');

  StbChannel _ch(ChFProg p, int i) => StbChannel(doc.idOf(p), doc.nameOf(p), p.radio, i, {
        'ServiceName': doc.nameOf(p),
        'Lock': doc.flagOf(p, 'Lock') ? 1 : 0,
        'Skip': doc.flagOf(p, 'Skip') ? 1 : 0,
        'Hide': doc.flagOf(p, 'Hide') ? 1 : 0,
        'Scramble': doc.flagOf(p, doc.fmt == 'chl' ? 'CA' : 'Scramble') ? 1 : 0,
        'HD': doc.flagOf(p, 'HD') ? 1 : 0,
        '_fp': p.uid,
      });

  ChFProg _p(StbChannel c) {
    final p = doc.byUid(c.raw['_fp'] is int ? c.raw['_fp'] as int : -1);
    if (p == null) throw Exception('القناة مش لاقيها في الملف');
    return p;
  }

  bool flag(StbChannel c, String k) => doc.flagOf(_p(c), k);

  /// بيرجع عدد اللي اتغيروا + أول رسالة مشكلة
  (int, String?) setFlags(List<StbChannel> l, String k, bool on) {
    var n = 0;
    String? err;
    for (final c in l) {
      final p = _p(c);
      final before = doc.flagOf(p, k);
      final e = doc.setFlag(p, k, on);
      if (e != null) {
        err ??= e;
      } else if (before != on) {
        n++;
      }
    }
    notifyListeners();
    return (n, err);
  }

  @override
  Future<List<StbChannel>> channels({void Function(int got)? progress}) async => [
        for (var i = 0; i < doc.tv.length; i++) _ch(doc.tv[i], i),
        for (var i = 0; i < doc.radio.length; i++) _ch(doc.radio[i], i),
      ];

  @override
  Future<List<StbSat>> satellites() async => doc.satList();

  @override
  Future<void> renameChannel(StbChannel ch, String name) async {
    final e = doc.rename(_p(ch), name);
    if (e != null) throw Exception(e);
    notifyListeners();
  }

  @override
  Future<void> deleteChannels(List<StbChannel> list) async {
    final e = doc.delete([for (final c in list) _p(c).uid]);
    if (e != null) throw Exception(e);
    notifyListeners();
  }

  @override
  Future<void> moveChannel(StbChannel c, StbChannel target) async {
    final e = doc.move(_p(c), _p(target));
    if (e != null) throw Exception(e);
  }

  @override
  Future<bool> passwordOk(String pwd) async => true;

  /// القفل في الشاشة بيقلب الحالة (زي 1003)
  @override
  Future<void> lockChannels(List<StbChannel> list) async {
    for (final c in list) {
      final p = _p(c);
      final e = doc.setFlag(p, 'Lock', !doc.flagOf(p, 'Lock'));
      if (e != null) throw Exception(e);
    }
    notifyListeners();
  }

  @override
  Future<(List<String>, int)> sortTypes() async => (<String>[], -1);
}

// ---------------- الشاشة ----------------

class ChFPickPage extends StatefulWidget {
  final String title, okLabel;
  final String? note;
  final List<String> rows;
  const ChFPickPage({super.key, required this.title, required this.rows, this.okLabel = 'نفّذ', this.note});
  @override
  State<ChFPickPage> createState() => _ChFPickPageState();
}

class _ChFPickPageState extends State<ChFPickPage> {
  late final Set<int> on = {for (var i = 0; i < widget.rows.length; i++) i};
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title), actions: [
          TextButton(
            onPressed: () => setState(() => on.length == widget.rows.length ? on.clear() : on.addAll([for (var i = 0; i < widget.rows.length; i++) i])),
            child: Text(on.length == widget.rows.length ? 'شيل الكل' : 'علّم الكل'),
          ),
        ]),
        body: Column(children: [
          if (widget.note != null) Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 4), child: Text(widget.note!, style: const TextStyle(fontSize: 12, color: kMuted))),
          Expanded(
            child: ListView.builder(
              itemCount: widget.rows.length,
              itemBuilder: (_, i) => CheckboxListTile(
                dense: true,
                value: on.contains(i),
                onChanged: (v) => setState(() => v == true ? on.add(i) : on.remove(i)),
                title: Text(widget.rows[i], style: const TextStyle(fontSize: 13)),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(width: double.infinity, child: FilledButton(onPressed: on.isEmpty ? null : () => Navigator.pop(context, on), child: Text('${widget.okLabel} (${on.length})'))),
            ),
          ),
        ]),
      );
}

int? _chfAngle(String s) {
  final v = double.tryParse(s.trim().replaceAll(',', '.').replaceAll('°', ''));
  return v == null ? null : (v * 10).round();
}

/// تعديل/إضافة قمر: (الاسم، الزاوية بالعُشر، غرب؟، LNB واطي، LNB عالي)
Future<(String, int, bool, int?, int?)?> chfSatDialog(BuildContext context, ChFDoc d, ChFSat? init) async {
  final n = TextEditingController(text: init?.name ?? '');
  final a = TextEditingController(text: init == null ? '' : (init.angle / 10).toStringAsFixed(1));
  final lo = TextEditingController(text: '${init?.low ?? 9750}'), hi = TextEditingController(text: '${init?.high ?? 10600}');
  var west = init?.west ?? false;
  final lnb = d.fmt == 'sdx';
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(init == null ? 'قمر جديد' : 'تعديل القمر'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: n,
                autofocus: init == null,
                onChanged: (_) => set(() {}),
                decoration: InputDecoration(labelText: 'الاسم', helperText: d.fmt == 'sdx' ? 'الأفضل إنجليزي ولحد ${d.maxSatName} حرف' : null, border: const OutlineInputBorder(), isDense: true),
              ),
            ),
            if (d.satNameWarn(n.text) != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.warning_amber_rounded, size: 16, color: Colors.orangeAccent),
                  const SizedBox(width: 4),
                  Expanded(child: Text(d.satNameWarn(n.text)!, style: const TextStyle(fontSize: 11.5, color: Colors.orangeAccent))),
                ]),
              ),
            Builder(builder: (_) {
              final ang = _chfAngle(a.text);
              final sug = chfSatSuggest(ChFSat(init?.name ?? '', ang ?? init?.angle ?? -1, west, null, null), tags: d.satNameTags())
                  .where((x) => x != n.text.trim())
                  .toList();
              if (sug.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('اقتراحات (دوس عشان تحطه):', style: TextStyle(fontSize: 11.5, color: kMuted)),
                  const SizedBox(height: 4),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final x in sug)
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(x, style: const TextStyle(fontSize: 12)),
                        onPressed: () => set(() {
                          n.text = x;
                          n.selection = TextSelection.collapsed(offset: x.length);
                        }),
                      ),
                  ]),
                ]),
              );
            }),
            const SizedBox(height: 10),
            Directionality(textDirection: TextDirection.ltr, child: TextField(controller: a, onChanged: (_) => set(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'الزاوية °', hintText: '7.0', border: OutlineInputBorder(), isDense: true))),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: const [ButtonSegment(value: false, label: Text('E شرق')), ButtonSegment(value: true, label: Text('W غرب'))],
                selected: {west},
                onSelectionChanged: (v) => set(() => west = v.first),
              ),
            ),
            if (lnb) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: lo, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'LNB واطي', border: OutlineInputBorder(), isDense: true))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: hi, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'LNB عالي', border: OutlineInputBorder(), isDense: true))),
              ]),
            ],
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('احفظ')),
        ],
      ),
    ),
  );
  if (ok != true) return null;
  final ang = _chfAngle(a.text);
  if (ang == null) {
    if (context.mounted) toast(context, 'الزاوية مش مظبوطة (مثلاً 7.0)');
    return null;
  }
  return (n.text.trim(), ang, west, lnb ? int.tryParse(lo.text.trim()) : null, lnb ? int.tryParse(hi.text.trim()) : null);
}

Future<ChFTp?> chfTpDialog(BuildContext context, ChFTp? init) async {
  final f = TextEditingController(text: init == null ? '' : '${init.freq}');
  final sr = TextEditingController(text: init == null ? '27500' : '${init.sr}');
  var pol = init?.pol ?? 'H';
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(init == null ? 'تردد جديد' : 'تعديل التردد'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: f, autofocus: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'التردد (MHz)', hintText: '11526', border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 10),
          TextField(controller: sr, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Symbol Rate', border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 10),
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'H', label: Text('H أفقي')), ButtonSegment(value: 'V', label: Text('V رأسي'))],
            selected: {pol},
            onSelectionChanged: (v) => set(() => pol = v.first),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('احفظ')),
        ],
      ),
    ),
  );
  if (ok != true) return null;
  final fv = int.tryParse(f.text.trim()), sv = int.tryParse(sr.text.trim());
  if (fv == null || sv == null) {
    if (context.mounted) toast(context, 'اكتب أرقام بس');
    return null;
  }
  return ChFTp(fv, sv, pol, 'auto');
}

class ChFSatsPage extends StatefulWidget {
  final ChFDoc doc;
  const ChFSatsPage({super.key, required this.doc});
  @override
  State<ChFSatsPage> createState() => _ChFSatsPageState();
}

class _ChFSatsPageState extends State<ChFSatsPage> {
  ChFDoc get d => widget.doc;

  void _err(String? e) {
    if (e != null) toast(context, e);
    setState(() {});
  }

  Future<void> _add() async {
    final r = await chfSatDialog(context, d, null);
    if (r == null || !mounted) return;
    final e = d.satAdd(r.$1, r.$2, r.$3, low: r.$4, high: r.$5);
    _err(e ?? 'اتضاف القمر ✓ (في آخر القايمة)');
  }

  Future<void> _edit(ChFObj s) async {
    final r = await chfSatDialog(context, d, d.satInfo(s));
    if (r == null || !mounted) return;
    final e = d.satEdit(s, name: r.$1, angle: r.$2, west: r.$3, low: r.$4, high: r.$5);
    _err(e ?? d.satNameWarn(r.$1));
  }

  Future<void> _suggestAll() async {
    var long = false;
    final plan0 = d.satNamePlan();
    if (plan0.isEmpty && d.satNamePlan(long: true).isEmpty) {
      toast(context, 'مفيش أسامي محتاجة تتغيّر');
      return;
    }
    final pick = await Navigator.push<(Set<int>, bool)>(context, MaterialPageRoute(builder: (_) => ChFSatSuggestPage(doc: d)));
    if (pick == null || !mounted) return;
    long = pick.$2;
    final plan = d.satNamePlan(long: long);
    var n = 0;
    String? err;
    var warns = 0;
    for (final i in pick.$1) {
      if (i >= plan.length) continue;
      final (o, _, nn) = plan[i];
      final e = d.satEdit(o, name: nn);
      if (e != null) {
        err ??= e;
      } else {
        n++;
        if (d.satNameWarn(nn) != null) warns++;
      }
    }
    _err(err != null ? 'اتغير $n — ومشكلة: $err' : 'اتغير $n اسم ✓${warns > 0 ? ' ($warns منهم أطول من ${d.maxSatName} حرف أو عربي — جرّب على نسخة)' : ''}');
  }

  Future<void> _delete(ChFObj s, int tps, int chs) async {
    final i = d.satInfo(s);
    if (!await confirm(context, 'هتمسح «${i.name}» ${i.pos} بـ$tps تردد و$chs قناة عليه. تكمل؟ (الملف الأصلي مش هيتلمس)')) return;
    if (mounted) _err(d.satDelete(s));
  }

  Future<void> _replace() async {
    final f = TextEditingController(), r = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('بحث واستبدال في أسامي الأقمار'),
        content: Directionality(
          textDirection: TextDirection.ltr,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: f, autofocus: true, decoration: const InputDecoration(labelText: 'دوّر على', hintText: 'hz.', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 10),
            TextField(controller: r, decoration: const InputDecoration(labelText: 'غيّرها لـ (ممكن فاضي)', border: OutlineInputBorder(), isDense: true)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('غيّر')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final (n, e) = d.satReplace(f.text, r.text);
    _err(e == null ? 'اتغير $n اسم' : 'اتغير $n — ومشكلة: $e');
  }

  @override
  Widget build(BuildContext context) {
    final chs = d.satChannelCounts();
    final tpc = <ChFObj, int>{};
    for (final t in d.tps) {
      final s = d.satOfTp(t);
      if (s != null) tpc[s] = (tpc[s] ?? 0) + 1;
    }
    final can = d.canStruct;
    return Scaffold(
      appBar: AppBar(title: Text('الأقمار (${d.sats.length})'), actions: [
        IconButton(tooltip: 'اقترح أسامي لكل الأقمار', icon: const Icon(Icons.auto_fix_high_rounded), onPressed: can ? _suggestAll : null),
        IconButton(tooltip: 'بحث واستبدال', icon: const Icon(Icons.find_replace_rounded), onPressed: can ? _replace : null),
        IconButton(tooltip: 'قمر جديد', icon: const Icon(Icons.add_rounded), onPressed: can ? _add : null),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Text(can ? '✎ = غيّر اسم القمر (أو امسكه مطوّل) • 🪄 فوق = اقتراح أسامي لكل الأقمار. دوس على القمر تشوف ترددات. ↑↓ بيغيّر ترتيب الأقمار (الترددات والقنوات بتمشي معاه). تعديل الملف بس — الريسيفر هيعرف لما تحمّل الملف الجديد.' : 'مقفول: ${d.noStruct ?? d.readOnly}',
              style: TextStyle(fontSize: 12, color: can ? kMuted : Colors.orangeAccent)),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: d.sats.length,
            itemBuilder: (_, i) {
              final s = d.sats[i];
              final info = d.satInfo(s);
              final nt = tpc[s] ?? 0, nc = chs[s] ?? 0;
              return ListTile(
                dense: true,
                leading: CircleAvatar(radius: 14, backgroundColor: kSurface2, child: Text('${i + 1}', style: TextStyle(fontSize: 11, color: kGold))),
                title: Text(info.name, textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${info.pos} • $nt تردد • $nc قناة${info.low != null ? ' • LNB ${info.low}/${info.high}' : ''}', style: const TextStyle(fontSize: 11, color: kMuted)),
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => ChFTpsPage(doc: d, sat: s)));
                  if (mounted) setState(() {});
                },
                onLongPress: can ? () => _edit(s) : null,
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  // chedit6: ✎ باين على كل قمر (مش بس جوه ⋮)
                  IconButton(tooltip: 'غيّر اسم القمر', visualDensity: VisualDensity.compact, icon: Icon(Icons.edit_rounded, size: 18, color: kGold), onPressed: can ? () => _edit(s) : null),
                  IconButton(visualDensity: VisualDensity.compact, icon: Icon(Icons.arrow_upward_rounded, size: 18), onPressed: !can || i == 0 ? null : () => _err(d.satMove(i, i - 1))),
                  IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.arrow_downward_rounded, size: 18), onPressed: !can || i == d.sats.length - 1 ? null : () => _err(d.satMove(i, i + 1))),
                  PopupMenuButton<String>(
                    enabled: can,
                    onSelected: (v) {
                      if (v == 'e') _edit(s);
                      if (v == 'd') _delete(s, nt, nc);
                      if (v == 't') _err(d.satMove(i, 0));
                      if (v == 'b') _err(d.satMove(i, d.sats.length - 1));
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'e', child: Text('تعديل (الاسم / الزاوية / LNB)')),
                      PopupMenuItem(value: 't', child: Text('لأول القايمة')),
                      PopupMenuItem(value: 'b', child: Text('لآخر القايمة')),
                      PopupMenuItem(value: 'd', child: Text('مسح القمر', style: TextStyle(color: kBad))),
                    ],
                  ),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// «اقترح أسامي لكل الأقمار»: القديم ← المقترح بعلامات صح + اختيار مختصر/كامل
class ChFSatSuggestPage extends StatefulWidget {
  final ChFDoc doc;
  const ChFSatSuggestPage({super.key, required this.doc});
  @override
  State<ChFSatSuggestPage> createState() => _ChFSatSuggestPageState();
}

class _ChFSatSuggestPageState extends State<ChFSatSuggestPage> {
  bool long = false;
  late List<(ChFObj, String, String)> plan = widget.doc.satNamePlan();
  late Set<int> on = {for (var i = 0; i < plan.length; i++) i};

  void _toggle(bool v) => setState(() {
        long = v;
        plan = widget.doc.satNamePlan(long: long);
        on = {for (var i = 0; i < plan.length; i++) i};
      });

  @override
  Widget build(BuildContext context) {
    final d = widget.doc;
    return Scaffold(
      appBar: AppBar(title: const Text('اقترح أسامي للأقمار'), actions: [
        TextButton(
          onPressed: () => setState(() => on.length == plan.length ? on.clear() : on.addAll([for (var i = 0; i < plan.length; i++) i])),
          child: Text(on.length == plan.length ? 'شيل الكل' : 'علّم الكل'),
        ),
      ]),
      body: Column(children: [
        SwitchListTile(
          dense: true,
          value: long,
          onChanged: _toggle,
          title: const Text('الاسم الكامل'),
          subtitle: Text(long ? 'الاسم الكامل (ممكن يبقى أطول من ${d.maxSatName} حرف)' : 'المختصر (لحد ${d.maxSatName} حرف غالباً)', style: const TextStyle(fontSize: 11, color: kMuted)),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Text('الاسم الحقيقي على حسب مكان القمر (الزاوية). لو القمر مش في الجدول بيتنضّف اسمه بس (من غير hz. وكده).', style: TextStyle(fontSize: 11.5, color: kMuted)),
        ),
        Expanded(
          child: plan.isEmpty
              ? const Center(child: Text('مفيش أسامي محتاجة تتغيّر', style: TextStyle(color: kMuted)))
              : ListView.builder(
                  itemCount: plan.length,
                  itemBuilder: (_, i) {
                    final (o, old, nn) = plan[i];
                    final w = d.satNameWarn(nn);
                    return CheckboxListTile(
                      dense: true,
                      value: on.contains(i),
                      onChanged: (v) => setState(() => v == true ? on.add(i) : on.remove(i)),
                      title: Text('$old  ←  $nn', textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: const TextStyle(fontSize: 13)),
                      subtitle: Text('${d.satInfo(o).pos}${w != null ? ' • ⚠ أطول/عربي' : ''}', style: TextStyle(fontSize: 11, color: w != null ? Colors.orangeAccent : kMuted)),
                    );
                  },
                ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(width: double.infinity, child: FilledButton(onPressed: on.isEmpty ? null : () => Navigator.pop(context, (on, long)), child: Text('غيّر (${on.length})'))),
          ),
        ),
      ]),
    );
  }
}

class ChFTpsPage extends StatefulWidget {
  final ChFDoc doc;
  final ChFObj sat;
  const ChFTpsPage({super.key, required this.doc, required this.sat});
  @override
  State<ChFTpsPage> createState() => _ChFTpsPageState();
}

class _ChFTpsPageState extends State<ChFTpsPage> {
  ChFDoc get d => widget.doc;
  final Set<ChFObj> sel = {};

  void _err(String? e) {
    if (e != null) toast(context, e);
    setState(() {});
  }

  Future<void> _add() async {
    final t = await chfTpDialog(context, null);
    if (t == null || !mounted) return;
    _err(d.tpAdd(widget.sat, t.freq, t.sr, t.pol) ?? 'اتضاف ${t.freq} ${t.pol} ${t.sr} ✓');
  }

  Future<void> _paste() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (x) => AlertDialog(
        title: const Text('لزق ترددات'),
        content: Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(controller: c, autofocus: true, minLines: 5, maxLines: 12, decoration: const InputDecoration(hintText: '11526 H 27500\n12034 V 27500', helperText: 'كل سطر: تردد  H/V  SR', border: OutlineInputBorder())),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(x, true), child: const Text('كمّل')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final (list, bad) = ChFDoc.parseTpLines(c.text);
    if (list.isEmpty) {
      toast(context, 'مفيش ولا سطر مفهوم');
      return;
    }
    final pick = await Navigator.push<Set<int>>(
      context,
      MaterialPageRoute(builder: (_) => ChFPickPage(title: 'ترددات هتتضاف', okLabel: 'ضيف', rows: [for (final t in list) '$t'], note: bad.isEmpty ? null : 'سطور مش مفهومة واتسابت: ${bad.take(5).join(' • ')}${bad.length > 5 ? ' …' : ''}')),
    );
    if (pick == null || !mounted) return;
    var n = 0;
    final errs = <String>[];
    for (final i in pick.toList()..sort()) {
      final e = d.tpAdd(widget.sat, list[i].freq, list[i].sr, list[i].pol);
      if (e == null) {
        n++;
      } else {
        errs.add('${list[i]}: $e');
      }
    }
    _err('اتضاف $n تردد${errs.isEmpty ? '' : ' — ${errs.length} متضافوش (${errs.first})'}');
  }

  Future<void> _edit(ChFObj t) async {
    final r = await chfTpDialog(context, d.tpInfo(t));
    if (r == null || !mounted) return;
    _err(d.tpEdit(t, freq: r.freq, sr: r.sr, pol: r.pol));
  }

  Future<void> _delete(Iterable<ChFObj> l, Map<ChFObj, int> cnt) async {
    final list = l.toList();
    final nc = list.fold<int>(0, (a, t) => a + (cnt[t] ?? 0));
    if (!await confirm(context, 'هتمسح ${list.length} تردد و$nc قناة عليهم. تكمل؟')) return;
    if (!mounted) return;
    final e = d.tpDelete(list);
    sel.clear();
    _err(e);
  }

  @override
  Widget build(BuildContext context) {
    final info = d.satInfo(widget.sat);
    final l = d.tpsOf(widget.sat);
    final cnt = d.tpChannelCounts();
    final empty = [for (final t in l) if ((cnt[t] ?? 0) == 0) t];
    final can = d.canStruct && d.sats.contains(widget.sat);
    sel.removeWhere((t) => !l.contains(t));
    return Scaffold(
      appBar: AppBar(title: Text('${info.name} ${info.pos}', textDirection: TextDirection.ltr), actions: [
        if (sel.isNotEmpty) IconButton(tooltip: 'امسح المتعلم عليهم', icon: const Icon(Icons.delete_rounded, color: kBad), onPressed: can ? () => _delete(sel, cnt) : null),
        IconButton(tooltip: 'لزق ترددات', icon: const Icon(Icons.content_paste_rounded), onPressed: can ? _paste : null),
        IconButton(tooltip: 'تردد جديد', icon: const Icon(Icons.add_rounded), onPressed: can ? _add : null),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Row(children: [
            Expanded(child: Text('${l.length} تردد • ${sel.isEmpty ? 'علّم عشان تمسح أكتر من واحد' : '${sel.length} متعلم'}', style: const TextStyle(fontSize: 12, color: kMuted))),
            if (empty.isNotEmpty) TextButton(onPressed: can ? () => _delete(empty, cnt) : null, child: Text('امسح الفاضيين (${empty.length})')),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Text('الترددات الجديدة بتتضاف في الملف بس — لازم تعمل بحث على التردد في الريسيفر بعد ما تحمّل الملف عشان القنوات تظهر.', style: TextStyle(fontSize: 11, color: kMuted)),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: l.length,
            itemBuilder: (_, i) {
              final t = l[i];
              final x = d.tpInfo(t);
              return CheckboxListTile(
                dense: true,
                value: sel.contains(t),
                onChanged: can ? (v) => setState(() => v == true ? sel.add(t) : sel.remove(t)) : null,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text('${x.freq}  ${x.pol}  ${x.sr}', textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${cnt[t] ?? 0} قناة${x.fec != 'auto' ? ' • FEC ${x.fec}' : ''}', style: const TextStyle(fontSize: 11, color: kMuted)),
                secondary: PopupMenuButton<String>(
                  enabled: can,
                  onSelected: (v) {
                    if (v == 'e') _edit(t);
                    if (v == 'd') _delete([t], cnt);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'e', child: Text('تعديل')),
                    PopupMenuItem(value: 'd', child: Text('مسح (بقنواته)', style: TextStyle(color: kBad))),
                  ],
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class ChFComparePage extends StatefulWidget {
  final ChFDoc doc;
  /// للاختبار: الملف التاني على طول
  final ChFDoc? other;
  const ChFComparePage({super.key, required this.doc, this.other});
  @override
  State<ChFComparePage> createState() => _ChFComparePageState();
}

class _ChFComparePageState extends State<ChFComparePage> {
  ChFDoc get d => widget.doc;
  ChFDoc? o;
  ChFCompare? cmp;

  @override
  void initState() {
    super.initState();
    if (widget.other != null) _set(widget.other!);
  }

  void _set(ChFDoc x) {
    o = x;
    cmp = (x.fmt == 'sdx' || x.fmt == 'chl') && x.tv.length + x.radio.length > 0 ? ChFCompare(d, x) : null;
  }

  void _redo(String msg) {
    setState(() => _set(o!));
    toast(context, msg);
  }

  Future<void> _pick() async {
    final r = await FilePicker.pickFile(type: FileType.any);
    if (r == null || !mounted) return;
    final b = await r.readAsBytes();
    if (!mounted) return;
    final x = ChFDoc.parse(r.name, b);
    if ((x.fmt != 'sdx' && x.fmt != 'chl') || x.tv.length + x.radio.length == 0) {
      toast(context, 'ده مش ملف قنوات أعرف أقراه (${x.readOnly ?? x.fmt})');
      return;
    }
    setState(() => _set(x));
  }

  Future<void> _names() async {
    final c = cmp!;
    final l = c.nameDiff();
    final pick = await Navigator.push<Set<int>>(context, MaterialPageRoute(builder: (_) => ChFPickPage(title: 'انسخ الأسامي من الملف التاني', okLabel: 'انسخ', rows: [for (final (a, b) in l) '${d.nameOf(a)}  ←  ${o!.nameOf(b)}'])));
    if (pick == null || !mounted) return;
    var n = 0;
    String? err;
    for (final i in pick) {
      final (a, b) = l[i];
      final e = d.rename(a, o!.nameOf(b));
      if (e == null) {
        n++;
      } else {
        err ??= '${o!.nameOf(b)}: $e';
      }
    }
    _redo('اتغير $n اسم${err == null ? '' : ' — اتساب اللي مينفعش ($err)'}');
  }

  Future<void> _sort(bool radio) async {
    final c = cmp!;
    final order = c.orderLike(radio);
    final m = order.where((p) => c.match[p] != null).length;
    if (!await confirm(context, 'هرتب ${radio ? 'الراديو' : 'التلفزيون'} زي الملف التاني: $m قناة بترتيبهم هناك، و${order.length - m} مش موجودين هناك في الآخر بنفس ترتيبهم. تكمل؟')) return;
    if (!mounted) return;
    final e = d.reorder(radio, order);
    _redo(e ?? 'اترتبت ✓');
  }

  Future<void> _flags() async {
    final l = cmp!.flagDiff();
    final pick = await Navigator.push<Set<int>>(context, MaterialPageRoute(builder: (_) => ChFPickPage(title: 'انسخ القفل / التخطي', okLabel: 'انسخ', rows: [for (final (p, k, v) in l) '${d.nameOf(p)} — ${k == 'Lock' ? 'قفل' : 'تخطي'}: ${v ? 'يتفعل' : 'يتشال'}'])));
    if (pick == null || !mounted) return;
    var n = 0;
    String? err;
    for (final i in pick) {
      final (p, k, v) = l[i];
      final e = d.setFlag(p, k, v);
      if (e == null) {
        n++;
      } else {
        err ??= e;
      }
    }
    _redo('اتغير $n${err == null ? '' : ' — مشكلة: $err'}');
  }

  Future<void> _tps() async {
    final (l, noSat) = cmp!.missingTps();
    final pick = await Navigator.push<Set<int>>(
      context,
      MaterialPageRoute(
          builder: (_) => ChFPickPage(
                title: 'ترددات ناقصة عندي',
                okLabel: 'ضيف',
                rows: [for (final (s, t) in l) '${d.satInfo(s).name} ${d.satInfo(s).pos}:  $t'],
                note: 'بتتضاف للأقمار اللي عندك بس (نفس الزاوية). بعد ما تحمّل الملف اعمل بحث على الترددات دي في الريسيفر.${noSat.isEmpty ? '' : '\nأقمار في الملف التاني مش عندك (مش هتتضاف): ${noSat.take(6).join(' • ')}${noSat.length > 6 ? ' …' : ''}'}',
              )),
    );
    if (pick == null || !mounted) return;
    var n = 0;
    String? err;
    for (final i in pick.toList()..sort()) {
      final (s, t) = l[i];
      final e = d.tpAdd(s, t.freq, t.sr, t.pol);
      if (e == null) {
        n++;
      } else {
        err ??= '$t: $e';
      }
    }
    _redo('اتضاف $n تردد${err == null ? '' : ' — مشكلة: $err'}');
  }

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [Text(a, style: const TextStyle(color: kMuted, fontSize: 12)), const Spacer(), Text(b, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))]),
      );

  Widget _list(String title, List<String> rows) => ExpansionTile(
        title: Text('$title (${rows.length})', style: const TextStyle(fontSize: 13)),
        children: [
          for (final r in rows.take(300)) ListTile(dense: true, title: Text(r, style: const TextStyle(fontSize: 12))),
          if (rows.length > 300) ListTile(dense: true, title: Text('و${rows.length - 300} كمان…', style: const TextStyle(fontSize: 12, color: kMuted))),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final c = cmp;
    final can = d.readOnly == null;
    return Scaffold(
      appBar: AppBar(title: const Text('مقارنة بملف تاني'), actions: [
        if (o != null) IconButton(tooltip: 'ملف تاني', icon: const Icon(Icons.folder_open_rounded), onPressed: _pick),
      ]),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        if (o == null) ...[
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text('افتح ملف قنوات تاني (من ريسيفر تاني أو نسخة قديمة). هقارنه بملفك وأوريك الفرق، وتقدر تنسخ منه الأسامي أو الترتيب أو القفل أو الترددات الناقصة. الملف التاني مبيتعدلش خالص.', style: TextStyle(fontSize: 13, height: 1.5)),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: _pick, icon: const Icon(Icons.file_open_rounded), label: const Text('اختار الملف التاني (.sdx / .chl)')),
        ] else if (c != null) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(o!.fileName, style: const TextStyle(fontWeight: FontWeight.w800)),
                if (o!.version.isNotEmpty) Text(o!.version, style: const TextStyle(fontSize: 11, color: kMuted)),
                const SizedBox(height: 8),
                _row('قنوات مشتركة', '${c.match.length}'),
                _row('عندي بس', '${c.onlyA.length}'),
                _row('عنده بس', '${c.onlyB.length}'),
                _row('الاسم مختلف', '${c.nameDiff().length}'),
                if (!c.byPlace) const Text('المطابقة برقم القناة بس (واحد من الملفين مش مربوط بالترددات)', style: TextStyle(fontSize: 11, color: Colors.orangeAccent)),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(onPressed: !can || c.nameDiff().isEmpty ? null : _names, icon: const Icon(Icons.drive_file_rename_outline_rounded), label: Text('انسخ الأسامي منه (${c.nameDiff().length})')),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: FilledButton.tonalIcon(onPressed: !can || d.noMove || c.match.isEmpty ? null : () => _sort(false), icon: const Icon(Icons.sort_rounded), label: const Text('رتّب التلفزيون زيه'))),
            const SizedBox(width: 8),
            Expanded(child: FilledButton.tonalIcon(onPressed: !can || d.noMove || d.radio.isEmpty || c.match.isEmpty ? null : () => _sort(true), icon: const Icon(Icons.sort_rounded), label: const Text('رتّب الراديو زيه'))),
          ]),
          const SizedBox(height: 6),
          FilledButton.tonalIcon(onPressed: !can || c.flagDiff().isEmpty ? null : _flags, icon: const Icon(Icons.lock_rounded), label: Text('انسخ القفل / التخطي (${c.flagDiff().length})')),
          const SizedBox(height: 6),
          FilledButton.tonalIcon(onPressed: !d.canStruct || c.missingTps().$1.isEmpty ? null : _tps, icon: const Icon(Icons.settings_input_antenna_rounded), label: Text('ترددات ناقصة عندي (${c.missingTps().$1.length})')),
          const SizedBox(height: 10),
          _list('الاسم مختلف', [for (final (a, b) in c.nameDiff()) '${d.nameOf(a)}  ←  ${o!.nameOf(b)}']),
          _list('عندي بس', [for (final p in c.onlyA) d.nameOf(p)]),
          _list('عنده بس', [for (final p in c.onlyB) o!.nameOf(p)]),
        ] else
          const Card(child: Padding(padding: EdgeInsets.all(14), child: Text('الملف ده مفيهوش قنوات أعرف أقارنها'))),
        const SizedBox(height: 10),
        const Text('كله على الموبايل — مفيش نت. التعديلات بتتحفظ لما ترجع وتدوس «احفظ كملف جديد».', style: TextStyle(fontSize: 11, color: kMuted)),
      ]),
    );
  }
}

// ---------------- ضبط الطبق ----------------
/// قراية القوة/الجودة من رد الريسيفر — بيدوّر على أي مفتاح اسمه شبه strength/quality


SignalReading parseSignal(dynamic r) {
  final flat = <String, dynamic>{};
  void walk(dynamic x) {
    if (x is Map) {
      x.forEach((k, v) {
        if (v is Map || v is List) {
          walk(v);
        } else {
          flat['$k'.toLowerCase()] = v;
        }
      });
    } else if (x is List) {
      for (final e in x) {
        walk(e);
      }
    }
  }

  walk(r);
  double? find(List<String> keys) {
    for (final e in flat.entries) {
      if (keys.any((k) => e.key.contains(k))) {
        final p = _pct(e.value);
        if (p != null) return p;
      }
    }
    return null;
  }

  final snrRaw = flat.entries.where((e) => e.key.contains('snr') || e.key.contains('cn') || e.key.contains('mer')).map((e) => double.tryParse('${e.value}')).firstWhere((v) => v != null, orElse: () => null);
  final lockV = flat.entries.where((e) => e.key.contains('lock') && !e.key.contains('screen')).map((e) => '${e.value}').firstWhere((_) => true, orElse: () => '');
  return SignalReading(
    strength: find(['strength', 'level', 'intensity', 'power', 'signal_s', 'sig']),
    quality: find(['quality', 'qual', 'signal_q']),
    snr: snrRaw,
    locked: lockV.isEmpty ? null : (lockV == '1' || lockV.toLowerCase() == 'true'),
  );
}

/// فترة الصفارة حسب الجودة: كل ما الإشارة أحسن الصفارة أسرع
int beepIntervalMs(double q) => (1400 - (q.clamp(0, 100) * 12.4)).round().clamp(150, 1400);

class Gauge extends StatelessWidget {
  final String label;
  final double? value;
  final Color color;
  final double size;
  const Gauge({super.key, required this.label, required this.value, required this.color, this.size = 138});
  @override
  Widget build(BuildContext context) {
    final v = (value ?? 0).clamp(0, 100) / 100;
    return Column(children: [
      SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          SizedBox.expand(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: v.toDouble()),
              duration: const Duration(milliseconds: 350),
              builder: (c, x, _) => CircularProgressIndicator(
                value: x,
                strokeWidth: size / 11.5,
                strokeCap: StrokeCap.round,
                backgroundColor: kSurface2,
                color: Color.lerp(kBad, color, x),
              ),
            ),
          ),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Text(value == null ? '—' : '${value!.round()}%', style: TextStyle(fontSize: size * 0.22, fontWeight: FontWeight.w800)),
            Text(label, style: const TextStyle(fontSize: 12, color: kMuted)),
          ]),
        ]),
      ),
    ]);
  }
}


// ---- helpers Home's file editor calls (defined here so the ported code compiles) ----
void toast(BuildContext c, String m) => snack(c, m);

Future<bool> confirm(BuildContext c, String msg) async =>
    await showDialog<bool>(
      context: c,
      builder: (x) => AlertDialog(
        backgroundColor: kSurface,
        content: Text(msg, style: const TextStyle(fontSize: 13, height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.of(x).pop(false), child: const Text('لأ')),
          FilledButton(onPressed: () => Navigator.of(x).pop(true), child: const Text('أيوه')),
        ],
      ),
    ) ??
    false;

Future<String?> askText(BuildContext c, String title,
    {String initial = '', String? hint, bool obscure = false, TextInputType? type}) async {
  final ctl = TextEditingController(text: initial);
  final r = await showDialog<String>(
    context: c,
    builder: (x) => AlertDialog(
      backgroundColor: kSurface,
      title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
      content: TextField(
        controller: ctl,
        autofocus: true,
        obscureText: obscure,
        keyboardType: type,
        style: const TextStyle(fontSize: 14),
        decoration: hint == null ? null : InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(x).pop(), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.of(x).pop(ctl.text), child: const Text('تم')),
      ],
    ),
  );
  return r;
}

String hhmm(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

/// Home gates editing behind a global edit-lock flag; A2R-SAT has no such lock.

// ================= شاشة ملف القنوات .sdx / .chl (من A2R Home) =================
// المنطق كله من A2R Home زي ما هو (ChFDoc / chfSplit / ChFObj / FileGm):
// الملف بيتقسم لأوبجكتات JSON من غير ما يتحرك بايت، والتعديل بيمس الأوبجكت
// اللي اتعدل بس، والباقي بيتكتب بنفس بايتاته. الحفظ بيطلع نسخة جديدة.

class ChFileScreen extends StatefulWidget {
  const ChFileScreen({super.key, this.initialBytes, this.initialName});
  final Uint8List? initialBytes;
  final String? initialName;

  @override
  State<ChFileScreen> createState() => _ChFileScreenState();
}

class _ChFileScreenState extends State<ChFileScreen> {
  ChFDoc? doc;

  void _apply(ChFDoc d) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ChFApplyPage(doc: d)));
  }
  String? saved;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    final b = widget.initialBytes;
    if (b != null) _open(widget.initialName ?? 'channels.sdx', b);
  }

  void _open(String name, Uint8List b) {
    final d = ChFDoc.parse(name, b);
    setState(() {
      doc = d;
      saved = null;
    });
  }

  Future<void> _pick() async {
    if (doc != null && doc!.changes > 0) {
      final go = await confirm(context, 'في ${doc!.changes} تعديل لسه متحفظوش. تفتح ملف تاني وتسيبهم؟');
      if (!go) return;
    }
    final r = await FilePicker.pickFile(type: FileType.any);
    if (r == null || !mounted) return;
    final b = await r.readAsBytes();
    if (!mounted) return;
    _open(r.name, b);
  }

  Future<void> _edit(bool radio) async {
    final d = doc!;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChFileListPage(doc: d, radio: radio)),
    );
    if (mounted) setState(() {});
  }

  Future<void> _sats() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ChFSatsPage(doc: doc!)));
    if (mounted) setState(() {});
  }

  Future<void> _reset() async {
    final d = doc!;
    if (d.changes > 0) {
      final go = await confirm(context, 'هرجّع كل حاجة زي الملف الأصلي (${d.changes} تعديل هيروحوا). تكمل؟');
      if (!go) return;
    }
    _open(d.fileName, d.orig);
  }

  Future<void> _save() async {
    final d = doc!;
    setState(() => busy = true);
    try {
      final out = d.build();
      final bad = d.verify(out);
      if (bad != null) {
        if (mounted) toast(context, 'مقدرتش أحفظ: الملف الجديد مطلعش سليم ($bad) — الأصل زي ما هو');
        return;
      }
      final name = d.newName(DateTime.now());
      await FilePicker.saveFile(
        fileName: name,
        bytes: out,
        mimeType: 'application/octet-stream',
        dialogTitle: 'حفظ $name',
      );
      if (!mounted) return;
      setState(() => saved = name);
      snack(context, 'اتحفظت نسخة جديدة: $name');
    } catch (e) {
      if (mounted) toast(context, 'خطأ: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.5),
        child: Row(
          children: [
            Text(a, style: const TextStyle(color: kMuted, fontSize: 11)),
            const Spacer(),
            Flexible(
              child: Text(
                b,
                textAlign: TextAlign.left,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final d = doc;
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        title: const Text('ملف القنوات (.sdx / .chl)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        leading: IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: () => Navigator.of(context).pop()),
        actions: [
          if (d != null)
            IconButton(
              tooltip: 'افتح ملف تاني',
              icon: const Icon(Icons.folder_open_rounded),
              onPressed: busy ? null : _pick,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
        children: [
          if (d == null) ...[
            Card2(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: kGold.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: kGold.withValues(alpha: 0.28)),
                        ),
                        child: Icon(Icons.description_rounded, size: 17, color: kGold),
                      ),
                      const SizedBox(width: 9),
                      const Expanded(
                        child: Text('ملف قنوات من فلاشة الريسيفر', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
                      ),
                      const Pill('sdx · chl', on: true),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'طلّع ملف القنوات من الريسيفر على فلاشة (.sdx أو .chl)، انقله للموبايل، وافتحه هنا. '
                    'هتعدل براحتك — كل حاجة بتحصل على الموبايل على طول ومن غير نت. '
                    'لما تخلص: «احفظ كملف جديد» بيعمل نسخة والأصل بيفضل زي ما هو، وبعدين حمّلها على الريسيفر من الفلاشة.',
                    style: TextStyle(fontSize: 11.5, color: kMuted, height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Card2(
              onTap: _pick,
              child: Row(
                children: [
                  Icon(Icons.file_open_rounded, size: 18, color: kGold),
                  SizedBox(width: 9),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('اختار الملف', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
                        Text('.sdx أو .chl — أي ملف، والتطبيق بيقولك نوعه', style: TextStyle(fontSize: 9.5, color: kMuted)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_left_rounded, size: 18, color: kMuted),
                ],
              ),
            ),
          ] else ...[
            Card2(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.description_rounded, size: 16, color: kGold),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          d.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                      ),
                      Pill(
                        d.fmt == 'sdx' ? 'GX .sdx' : d.fmt == 'chl' ? 'CHMax .chl' : d.fmt == 'cdx' ? 'CDX' : 'مش معروف',
                        on: d.fmt == 'sdx' || d.fmt == 'chl',
                        tint: d.fmt == 'sdx' || d.fmt == 'chl' ? kOk : kBad,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (d.version.isNotEmpty) _row('نسخة الملف', d.version),
                  _row('الحجم', '${(d.orig.length / 1024).toStringAsFixed(0)} KB'),
                  if (d.fmt == 'sdx' || d.fmt == 'chl') ...[
                    _row('الأقمار / الترددات', '${d.sats.length} / ${d.tps.length}'),
                    _row('تلفزيون / راديو', '${d.tv.length} / ${d.radio.length}'),
                    if (d.fmt == 'sdx') _row('أطول اسم', '${d.maxName} حرف'),
                  ],
                  _row('تعديلات لسه متحفظتش', '${d.changes}'),
                ],
              ),
            ),
            if (d.readOnly != null) ...[
              const SizedBox(height: 8),
              Card2(
                color: kBad.withValues(alpha: 0.10),
                child: Row(
                  children: [
                    const Icon(Icons.block_rounded, size: 16, color: kBad),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('مفتوح قراءة بس: ${d.readOnly}', style: const TextStyle(fontSize: 11.5, color: Colors.white, height: 1.4)),
                    ),
                  ],
                ),
              ),
            ],
            if (d.readOnly == null && d.noDelete != null) ...[
              const SizedBox(height: 8),
              Card2(
                child: Text(d.noDelete!, style: const TextStyle(fontSize: 11, color: kMuted, height: 1.4)),
              ),
            ],
            const SizedBox(height: 10),
            if (d.fmt == 'sdx' || d.fmt == 'chl') ...[
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: busy ? null : () => _edit(false),
                      icon: const Icon(Icons.tv_rounded, size: 18),
                      label: Text('التلفزيون (${d.tv.length})', style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: busy || d.radio.isEmpty ? null : () => _edit(true),
                      icon: const Icon(Icons.radio_rounded, size: 18),
                      label: Text('الراديو (${d.radio.length})', style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: busy || d.sats.isEmpty ? null : _sats,
                icon: const Icon(Icons.satellite_alt_rounded, size: 18),
                label: Text('الأقمار والترددات (${d.sats.length})', style: const TextStyle(fontSize: 12)),
              ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: busy ? null : () => _apply(d),
                icon: const Icon(Icons.compare_arrows_rounded, size: 18),
                label: const Text('قارن وانقل للريسيفر', style: TextStyle(fontSize: 12)),
              ),
              if (d.readOnly == null && d.noStruct != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('تعديل الأقمار والترددات مقفول: ${d.noStruct}', style: const TextStyle(fontSize: 10.5, color: kMuted)),
                ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: busy || d.readOnly != null || d.changes == 0 ? null : _save,
                icon: const Icon(Icons.save_rounded, size: 18),
                label: Text(
                  d.changes == 0 ? 'احفظ كملف جديد' : 'احفظ كملف جديد (${d.changes} تعديل)',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: busy || d.changes == 0 ? null : _reset,
                icon: const Icon(Icons.undo_rounded, size: 18),
                label: const Text('رجّع زي الأصل', style: TextStyle(fontSize: 12)),
              ),
            ],
            if (saved != null) ...[
              const SizedBox(height: 10),
              Card2(
                child: Text(
                  'اتحفظ ✓ $saved\n\nعلشان تحمّله على الريسيفر بالفلاشة:\n'
                  '1. انسخ الملف الجديد للفلاشة (في نفس المكان اللي الملف الأصلي كان فيه).\n'
                  '2. لو الريسيفر مش شايفه، غيّر اسمه لنفس اسم الملف الأصلي بالظبط (${d.fileName}).\n'
                  '3. من قايمة الريسيفر: تحميل/استرجاع من USB (الاسم بيختلف من ريسيفر للتاني) واختار الملف.\n'
                  '4. خلي الملف الأصلي معاك على الفلاشة في فولدر تاني — لو حاجة باظت ترجّعه بنفس الطريقة.',
                  style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.6),
                ),
              ),
            ],
            const SizedBox(height: 10),
            const Text(
              'كله على الموبايل — مفيش نت ولا حاجة بتتبعت لأي حد. الحاجات اللي منعرفهاش في الملف بتفضل زي ما هي بالظبط، والملف بيتحفظ بنفس نسخته.',
              style: TextStyle(fontSize: 10, color: kMuted, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------- قايمة القنوات جوه الملف ----------------
class ChFileListPage extends StatefulWidget {
  const ChFileListPage({super.key, required this.doc, required this.radio});
  final ChFDoc doc;
  final bool radio;

  @override
  State<ChFileListPage> createState() => _ChFileListPageState();
}

class _ChFileListPageState extends State<ChFileListPage> {
  String _q = '';

  List<ChFProg> get _list {
    final l = widget.doc.listOf(widget.radio);
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return l;
    return [for (final p in l) if (widget.doc.nameOf(p).toLowerCase().contains(q)) p];
  }

  Future<void> _sheet(ChFProg p) async {
    final d = widget.doc;
    final i = d.listOf(widget.radio).indexOf(p);
    final last = d.listOf(widget.radio).length - 1;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: kSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Hdr('قناة ${i + 1} · ${widget.radio ? 'راديو' : 'تلفزيون'}'),
              const SizedBox(height: 6),
              Card2(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        d.nameOf(p).isEmpty ? '(من غير اسم)' : d.nameOf(p),
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Colors.white),
                      ),
                    ),
                    if (d.flagOf(p, 'Lock')) const Pill('مقفولة', on: true, tint: kBad),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              _act(Icons.drive_file_rename_outline_rounded, 'غيّر الاسم', () async {
                Navigator.of(c).pop();
                final n = await askText(context, 'اسم القناة', initial: d.nameOf(p));
                if (n == null || n.trim().isEmpty) return;
                final e = d.rename(p, n.trim());
                if (e != null) {
                  if (mounted) toast(context, e);
                } else if (mounted) {
                  setState(() {});
                }
              }),
              _act(Icons.arrow_upward_rounded, 'طلّعها فوق', () {
                Navigator.of(c).pop();
                if (i <= 0) {
                  toast(context, 'دي أول قناة.');
                  return;
                }
                final e = d.move(p, d.listOf(widget.radio)[i - 1]);
                if (e != null) {
                  toast(context, e);
                } else {
                  setState(() {});
                }
              }),
              _act(Icons.arrow_downward_rounded, 'نزّلها تحت', () {
                Navigator.of(c).pop();
                if (i >= last) {
                  toast(context, 'دي آخر قناة.');
                  return;
                }
                final e = d.move(d.listOf(widget.radio)[i + 1], p);
                if (e != null) {
                  toast(context, e);
                } else {
                  setState(() {});
                }
              }),
              _act(
                d.flagOf(p, 'Lock') ? Icons.lock_open_rounded : Icons.lock_rounded,
                d.flagOf(p, 'Lock') ? 'افك القفل' : 'اقفل القناة',
                () {
                  Navigator.of(c).pop();
                  final e = d.setFlag(p, 'Lock', !d.flagOf(p, 'Lock'));
                  if (e != null) {
                    toast(context, e);
                  } else {
                    setState(() {});
                  }
                },
              ),
              _act(Icons.visibility_off_rounded, 'إخفاء / إظهار', () {
                Navigator.of(c).pop();
                final e = d.setFlag(p, 'Hide', !d.flagOf(p, 'Hide'));
                if (e != null) {
                  toast(context, e);
                } else {
                  setState(() {});
                }
              }),
              _act(Icons.skip_next_rounded, 'تخطي / إلغاء التخطي', () {
                Navigator.of(c).pop();
                final e = d.setFlag(p, 'Skip', !d.flagOf(p, 'Skip'));
                if (e != null) {
                  toast(context, e);
                } else {
                  setState(() {});
                }
              }),
              _act(Icons.delete_outline_rounded, 'امسح القناة', () async {
                Navigator.of(c).pop();
                final go = await confirm(context, 'هتمسح «${d.nameOf(p)}» من النسخة الجديدة. الأصل ما بيتغيرش.');
                if (!go) return;
                final e = d.delete([p.uid]);
                if (e != null) {
                  toast(context, e);
                } else {
                  setState(() {});
                }
              }, bad: true),
            ],
          ),
        ),
      ),
    );
  }

  Widget _act(IconData ic, String text, VoidCallback tap, {bool bad = false}) {
    final col = bad ? kBad : kGold;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: kSurface2,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Icon(ic, size: 17, color: col),
                const SizedBox(width: 9),
                Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: bad ? kBad : Colors.white)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.doc;
    final l = _list;
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        title: Text(
          '${widget.radio ? 'الراديو' : 'التلفزيون'} · ${d.listOf(widget.radio).length}',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        leading: IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: () => Navigator.of(context).pop()),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
            child: TextField(
              onChanged: (v) => setState(() => _q = v),
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                isDense: true,
                prefixIcon: Icon(Icons.search_rounded, size: 18),
                hintText: 'دوّر بالاسم',
                hintStyle: TextStyle(fontSize: 12, color: kMuted),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              itemCount: l.length,
              itemBuilder: (c, k) {
                final p = l[k];
                final idx = d.listOf(widget.radio).indexOf(p);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Card2(
                    onTap: () => _sheet(p),
                    pad: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Row(
                      children: [
                        SizedBox(width: 26, child: Text('${idx + 1}', style: const TextStyle(fontSize: 10, color: kMuted))),
                        Expanded(
                          child: Text(
                            d.nameOf(p).isEmpty ? '(من غير اسم)' : d.nameOf(p),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                        ),
                        if (d.flagOf(p, 'Hide')) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.visibility_off_rounded, size: 13, color: kMuted)),
                        if (d.flagOf(p, 'Skip')) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.skip_next_rounded, size: 13, color: kMuted)),
                        if (d.flagOf(p, 'Lock')) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.lock_rounded, size: 13, color: kLock)),
                        const Icon(Icons.chevron_left_rounded, size: 17, color: kMuted),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// محرك المقارنة والنسخ من A2R Home: ChFApplyPage و ChFComparePage والخطط (ChApplyPlan/ChMinPlan).
// منقول من A2R Home زي ما هو.
class ChApplyCh {
  final int uid;
  final String id, name;
  final bool radio, lock;
  const ChApplyCh(this.uid, this.id, this.name, this.radio, {this.lock = false});
}


class ChApplyPlan {
  final List<StbChannel> del; // هتتمسح من الريسيفر (اتمسحت في الملف)
  final List<(StbChannel, String)> ren; // اسمها اتغير في الملف
  final List<StbChannel> lockOn, lockOff; // القفل اتغير في الملف
  final List<String> wantTv, wantRadio; // الترتيب المطلوب (أرقام الريسيفر)
  final List<String> missing; // في الملف ومش لاقيها على الريسيفر
  final int matched, byName, extra, origCount;
  /// chapply: قنوات الريسيفر المتطابقة (من غير اللي هتتمسح) بترتيب الملف — الزيادة على الريسيفر مش فيها (بتفضل مكانها)
  final List<StbChannel> orderTv, orderRadio;
  const ChApplyPlan(this.del, this.ren, this.lockOn, this.lockOff, this.wantTv, this.wantRadio, this.missing, this.matched, this.byName, this.extra, this.origCount,
      {this.orderTv = const [], this.orderRadio = const []});
  bool get empty => del.isEmpty && ren.isEmpty && lockOn.isEmpty && lockOff.isEmpty;
}

String _chApplyKey(String n) => chKey(n).toLowerCase();

/// يقارن الملف (الأصلي + بعد التعديل) بقنوات الريسيفر:
/// المطابقة برقم القناة اللي كان في الملف الأصلي + نفس الاسم الأصلي، وبعدين بالاسم الأصلي لو مش متكرر.
/// القنوات اللي على الريسيفر ومش في الملف خالص بتفضل زي ما هي (في آخر الترتيب) — عمرها ما بتتمسح.
ChApplyPlan chApplyFilePlan({required List<ChApplyCh> orig, required List<ChApplyCh> now, required List<StbChannel> rx}) {
  String base(String id) => id.contains('~') ? id.substring(0, id.indexOf('~')) : id;
  // نفس الرقم ممكن يتكرر (قناة متكررة على نفس الترددة) → قايمة لكل رقم، وبناخد أول واحدة لسه متاخدتش بنفس الاسم
  final rxBy = <String, List<StbChannel>>{};
  for (final c in rx) {
    (rxBy['${c.radio ? 1 : 0}|${base(c.id)}'] ??= []).add(c);
  }
  final used = <StbChannel>{};
  final m = <int, StbChannel>{}; // uid → قناة الريسيفر
  var byName = 0;
  for (final p in orig) {
    for (final c in rxBy['${p.radio ? 1 : 0}|${base(p.id)}'] ?? const <StbChannel>[]) {
      if (!used.contains(c) && _chApplyKey(c.name) == _chApplyKey(p.name)) {
        m[p.uid] = c;
        used.add(c);
        break;
      }
    }
  }
  // chapply: نفس الرقم واسمها على الريسيفر = الاسم الجديد في الملف (اتسمّت قبل كده — «كمّل» بعد ما اتقطع)
  final nowName = {for (final p in now) p.uid: _chApplyKey(p.name)};
  for (final p in orig) {
    if (m.containsKey(p.uid)) continue;
    final nn = nowName[p.uid];
    if (nn == null || nn.isEmpty) continue;
    for (final c in rxBy['${p.radio ? 1 : 0}|${base(p.id)}'] ?? const <StbChannel>[]) {
      if (!used.contains(c) && _chApplyKey(c.name) == nn) {
        m[p.uid] = c;
        used.add(c);
        break;
      }
    }
  }
  // بالاسم: لازم الاسم ميتكررش لا في الملف ولا على الريسيفر (من اللي لسه متطابقوش)
  final fCnt = <String, int>{}, rCnt = <String, int>{};
  final rByName = <String, StbChannel>{};
  for (final p in orig) {
    if (m.containsKey(p.uid)) continue;
    final x = '${p.radio ? 1 : 0}|${_chApplyKey(p.name)}';
    fCnt[x] = (fCnt[x] ?? 0) + 1;
  }
  for (final c in rx) {
    if (used.contains(c)) continue;
    final x = '${c.radio ? 1 : 0}|${_chApplyKey(c.name)}';
    rCnt[x] = (rCnt[x] ?? 0) + 1;
    rByName[x] = c;
  }
  for (final p in orig) {
    if (m.containsKey(p.uid) || _chApplyKey(p.name).isEmpty) continue;
    final x = '${p.radio ? 1 : 0}|${_chApplyKey(p.name)}';
    if (fCnt[x] == 1 && rCnt[x] == 1) {
      m[p.uid] = rByName[x]!;
      used.add(rByName[x]!);
      byName++;
    }
  }
  final nowUids = {for (final p in now) p.uid};
  final del = [for (final p in orig) if (!nowUids.contains(p.uid) && m[p.uid] != null) m[p.uid]!];
  final delSet = del.toSet();
  final ren = <(StbChannel, String)>[], lockOn = <StbChannel>[], lockOff = <StbChannel>[], missing = <String>[];
  final wTv = <String>[], wRa = <String>[];
  final oTv = <StbChannel>[], oRa = <StbChannel>[];
  for (final p in now) {
    final c = m[p.uid];
    if (c == null) {
      missing.add(p.name);
      continue;
    }
    if (p.name.trim().isNotEmpty && p.name.trim() != c.name.trim()) ren.add((c, p.name));
    if (p.lock != c.locked) (p.lock ? lockOn : lockOff).add(c);
    (p.radio ? wRa : wTv).add(c.id);
    if (c.radio == p.radio) (p.radio ? oRa : oTv).add(c);
  }
  var extra = 0;
  for (final c in rx) {
    if (used.contains(c) || delSet.contains(c)) continue;
    extra++;
    (c.radio ? wRa : wTv).add(c.id);
  }
  return ChApplyPlan(del, ren, lockOn, lockOff, wTv, wRa, missing, m.length, byName, extra, orig.length, orderTv: oTv, orderRadio: oRa);
}

// ---------------- chapply: «طبّق الملف على الريسيفر» — أقل حركات + مقارنة صح + ملخص ----------------

/// حركة على الريسيفر بنفس طريقته: بيدوّر على أول قناة بالرقم ده (الناقلة والهدف)، يشيلها ويحطها مكان الهدف
void chRxSimMove(List<StbChannel> sim, StbChannel m, StbChannel t) {
  final from = sim.indexWhere((x) => x.id == m.id), to = sim.indexWhere((x) => x.id == t.id);
  if (from < 0 || to < 0 || from == to) return;
  final c = sim.removeAt(from);
  sim.insert(to, c);
}

/// الريسيفر هيلاقي القناة دي نفسها بالرقم؟ (لو في قناة قبلها بنفس الرقم، الحركة هتروح للتانية)
bool chRxUnique(List<StbChannel> sim, StbChannel c) => identical(sim.firstWhere((x) => x.id == c.id, orElse: () => c), c);

/// الترتيب المطلوب للقايمة كلها: القنوات المتطابقة بترتيب الملف في نفس «الأماكن» اللي هي فيها دلوقتي،
/// والقنوات الزيادة على الريسيفر (مش في الملف) بتفضل في مكانها بالظبط
List<StbChannel> chTargetKeepExtras(List<StbChannel> cur, List<StbChannel> order) {
  final inCur = Set<StbChannel>.identity()..addAll(cur);
  final ord = [for (final c in order) if (inCur.contains(c)) c];
  final s = Set<StbChannel>.identity()..addAll(ord);
  final out = [...cur];
  var k = 0;
  for (var i = 0; i < out.length; i++) {
    if (s.contains(cur[i])) out[i] = ord[k++];
  }
  return out;
}

/// أطول تسلسل متزايد (بالمكان في الترتيب المطلوب) — القنوات دي مش هتتحرك خالص
Set<StbChannel> chLisKeep(List<StbChannel> cur, List<StbChannel> target) {
  final rank = Map<StbChannel, int>.identity();
  for (var i = 0; i < target.length; i++) {
    rank[target[i]] = i;
  }
  final seq = [for (final c in cur) rank[c] ?? -1];
  final tails = <int>[], tailIdx = <int>[], prev = List<int>.filled(seq.length, -1);
  for (var i = 0; i < seq.length; i++) {
    final v = seq[i];
    if (v < 0) continue;
    var lo = 0, hi = tails.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (tails[mid] < v) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    if (lo > 0) prev[i] = tailIdx[lo - 1];
    if (lo == tails.length) {
      tails.add(v);
      tailIdx.add(i);
    } else {
      tails[lo] = v;
      tailIdx[lo] = i;
    }
  }
  final keep = Set<StbChannel>.identity();
  var i = tailIdx.isEmpty ? -1 : tailIdx.last;
  while (i >= 0) {
    keep.add(cur[i]);
    i = prev[i];
  }
  return keep;
}


class ChMinPlan {
  final List<(StbChannel, StbChannel)> moves;
  final List<StbChannel> skipped; // قنوات رقمها مكرر — الريسيفر ممكن يحرك التانية، فسيبناها مكانها
  const ChMinPlan(this.moves, this.skipped);
}

/// أقل حركات: القنوات اللي في مكانها النسبي صح (LIS) مبتتحركش، وكل قناة تانية بحركة واحدة لجنب جارتها في الترتيب.
/// طالعة لفوق → MoveToPosition = اللي المفروض بعدها • نازلة لتحت → MoveToPosition = اللي المفروض قبلها.
/// [topGuard]: الحركة اللي هدفها أول القايمة (index 0) مبتتطبقش على H8 → بتتعمل بحركات لتحت بس.
ChMinPlan chPlanMovesMin(List<StbChannel> cur, List<StbChannel> target, {bool topGuard = true}) {
  final sim = [...cur];
  final settled = chLisKeep(cur, target);
  final moves = <(StbChannel, StbChannel)>[];
  final skipped = <StbChannel>[];
  int at(StbChannel c) => sim.indexWhere((x) => identical(x, c));
  for (var r = 0; r < target.length; r++) {
    final w = target[r];
    if (settled.contains(w)) continue;
    StbChannel? pred, succ;
    for (var k = r - 1; k >= 0; k--) {
      if (settled.contains(target[k])) {
        pred = target[k];
        break;
      }
    }
    for (var k = r + 1; k < target.length; k++) {
      if (settled.contains(target[k])) {
        succ = target[k];
        break;
      }
    }
    final iw = at(w), ip = pred == null ? -1 : at(pred), iS = succ == null ? sim.length : at(succ);
    if (iw > ip && iw < iS) {
      settled.add(w); // في مكانها النسبي خلاص
      continue;
    }
    if (!chRxUnique(sim, w)) {
      skipped.add(w);
      continue;
    }
    final step = <(StbChannel, StbChannel)>[];
    if (iw > iS) {
      // لازم تطلع لفوق قبل succ
      StbChannel? t = succ;
      if (!chRxUnique(sim, t!)) {
        final alt = iS - 1;
        t = alt > ip && alt >= 0 && !identical(sim[alt], w) && chRxUnique(sim, sim[alt]) ? sim[alt] : null;
      }
      if (t != null && topGuard && at(t) == 0) {
        final ds = chDownStepsForUp(sim, w, t);
        if (ds.every((m) => chRxUnique(sim, m.$1))) step.addAll(ds);
      } else if (t != null) {
        step.add((w, t));
      }
    } else {
      // لازم تنزل لتحت بعد pred
      StbChannel? t = pred;
      if (!chRxUnique(sim, t!)) {
        final alt = ip + 1;
        t = alt < iS && alt < sim.length && !identical(sim[alt], w) && chRxUnique(sim, sim[alt]) ? sim[alt] : null;
      }
      if (t != null) step.add((w, t));
    }
    if (step.isEmpty) {
      skipped.add(w);
      continue;
    }
    for (final m in step) {
      chRxSimMove(sim, m.$1, m.$2);
      moves.add(m);
    }
    settled.add(w);
  }
  return ChMinPlan(moves, skipped);
}

/// المقارنة النهائية: ترتيب القنوات المتطابقة بس (بالرقم + الاسم). الزيادة على الريسيفر واللي مش لاقيينها مبتتحسبش.
/// بيرجع (عدد الأماكن المختلفة، أول 5 «المكان X: المتوقع A، لقيت B»، كام قناة مش لاقيها)
(int, List<String>, int) chOrderCheck(List<StbChannel> got, List<StbChannel> order, {Set<String> ignore = const {}}) {
  String k(StbChannel c) => '${c.radio ? 1 : 0}|${c.id}|${c.name.trim()}';
  final want = <String, int>{};
  for (final c in order) {
    if (ignore.contains(k(c))) continue;
    want[k(c)] = (want[k(c)] ?? 0) + 1;
  }
  final left = Map<String, int>.from(want);
  final sub = <(int, StbChannel)>[];
  for (var i = 0; i < got.length; i++) {
    final x = k(got[i]);
    if ((left[x] ?? 0) > 0) {
      left[x] = left[x]! - 1;
      sub.add((i, got[i]));
    }
  }
  final found = Map<String, int>.from(want);
  for (final e in left.entries) {
    found[e.key] = found[e.key]! - e.value;
  }
  final exp = <StbChannel>[];
  for (final c in order) {
    final x = k(c);
    if ((found[x] ?? 0) > 0) {
      found[x] = found[x]! - 1;
      exp.add(c);
    }
  }
  var bad = 0;
  final first = <String>[];
  for (var j = 0; j < sub.length && j < exp.length; j++) {
    if (k(sub[j].$2) == k(exp[j])) continue;
    bad++;
    if (first.length < 5) first.add('المكان ${sub[j].$1 + 1}: المتوقع «${exp[j].name}»، لقيت «${sub[j].$2.name}»');
  }
  final missing = left.values.fold<int>(0, (a, b) => a + b);
  return (bad, first, missing);
}

/// تقدير الوقت بالثواني (من السجلات: كل طلب ~0.7–1.3 ثانية، وقراية 4,764 قناة ~20 ثانية)
int chApplyEtaSec({required int del, required int ren, required int lock, required int moves, required int total, bool sends = true}) {
  final reads = (total / 240).ceil(); // قراية كاملة
  var s = (del / 50).ceil() * 2 + ren * 1 + (lock / 50).ceil() * 2 + (moves * 1.1).ceil();
  if (sends && del + ren + lock > 0) s += reads; // قراية بعد الإرسال
  if (moves > 0) s += 4 + reads; // أول حركة + قراية نهائية
  return s;
}

String chEtaText(int sec) => sec < 60 ? 'أقل من دقيقة' : 'حوالي ${(sec / 60).ceil()} دقيقة';

/// الحاجات اللي اتغيرت في الملف ومينفعش تتبعت بالشبكة (بالفلاشة بس)
List<String> chfNonNetworkChanges(ChFDoc orig, ChFDoc now) {
  final out = <String>[];
  final a = orig.satList(), b = now.satList();
  if (a.length != b.length) {
    out.add('عدد الأقمار اتغير (${a.length} ← ${b.length})');
  }
  var ren = 0, ord = 0;
  final aBy = {for (final s in a) '${s.angle}|${s.dir}': s};
  for (var i = 0; i < b.length; i++) {
    final s = b[i];
    if (i < a.length && a[i].name != s.name && '${a[i].angle}|${a[i].dir}' == '${s.angle}|${s.dir}') ren++;
    if (i < a.length && '${a[i].angle}|${a[i].dir}' != '${s.angle}|${s.dir}' && aBy.containsKey('${s.angle}|${s.dir}')) ord++;
  }
  if (ren > 0) out.add('أسامي الأقمار ($ren)');
  if (ord > 0) out.add('ترتيب الأقمار');
  if (orig.tps.length != now.tps.length) {
    out.add('الترددات (${orig.tps.length} ← ${now.tps.length})');
  } else {
    var t = 0;
    for (var i = 0; i < now.tps.length; i++) {
      if (now.tps[i].dirty || !listEquals(now.tps[i].raw, orig.tps[i].raw)) t++;
    }
    if (t > 0) out.add('الترددات ($t)');
  }
  final ob = <int, ChFProg>{for (final p in [...orig.tv, ...orig.radio]) p.uid: p};
  var skip = 0, hide = 0;
  for (final p in [...now.tv, ...now.radio]) {
    final o = ob[p.uid];
    if (o == null) continue;
    if (orig.flagOf(o, 'Skip') != now.flagOf(p, 'Skip')) skip++;
    if (orig.flagOf(o, 'Hide') != now.flagOf(p, 'Hide')) hide++;
  }
  if (skip > 0) out.add('التخطي ($skip قناة)');
  if (hide > 0) out.add('الإخفاء ($hide قناة)');
  return out;
}

/// أسامي الأقمار من الملف → أسامي في التطبيق للريسيفر ده (رقم قمر الريسيفر ← الاسم).
/// المطابقة بالزاوية والاتجاه (لو مش متكررة)، ولو مفيش زاوية بالاسم الأصلي في الملف
Map<int, String> chSatNamesFromFile(List<StbSat> rx, List<StbSat> fileOrig, List<StbSat> fileNow) {
  final out = <int, String>{};
  String pos(StbSat s) => '${s.angle}|${s.dir}';
  final rxByPos = <String, List<StbSat>>{};
  for (final s in rx) {
    if (s.angle > 0) (rxByPos[pos(s)] ??= []).add(s);
  }
  final used = <int>{};
  for (var i = 0; i < fileNow.length; i++) {
    final n = fileNow[i];
    final o = i < fileOrig.length ? fileOrig[i] : n;
    StbSat? hit;
    final l = n.angle > 0 ? rxByPos[pos(n)] : null;
    if (l != null && l.length == 1) hit = l.first;
    hit ??= rx.where((s) => !used.contains(s.index) && s.name.trim().toLowerCase() == o.name.trim().toLowerCase()).firstOrNull;
    if (hit == null || used.contains(hit.index)) continue;
    used.add(hit.index);
    if (n.name.trim().isNotEmpty && n.name.trim() != hit.name.trim()) out[hit.index] = n.name.trim();
  }
  return out;
}

/// سجل التطبيق اللي اتقطع (علشان «كمّل» بعد ما التطبيق يتقفل) — بالريسيفر واسم الملف
String chApplyRunKey(String sn) => 'stb_apply_run_$sn';
Map<String, dynamic>? chApplyRunRead(String sn) {
  try {
    final m = jsonDecode(Store.p.getString(chApplyRunKey(sn)) ?? '') as Map;
    return Map<String, dynamic>.from(m);
  } catch (_) {
    return null;
  }
}

Future<void> chApplyRunSave(String sn, Map<String, dynamic>? r) => r == null ? Store.p.remove(chApplyRunKey(sn)) : Store.p.setString(chApplyRunKey(sn), jsonEncode(r));

/// v-ch5: «قفل تعديل القنوات» على الريسيفر (طلب 20 → EditChannelLock). null = مش معروف (ملف، مش متصل، أو مردّش).
/// بنعرّف بس — مش بنفترض إنه بيمنع التعديل (ريسيفر أحمد H8 رجّع 1 والتعديل كان شغال قبل كده)
Future<bool?> gmEditLockOn(GmClient gm) async {
  if (gm is FileGm || !gm.connected) return null;
  try {
    final st = await gm.controlState();
    final v = '${st['EditChannelLock'] ?? ''}'.trim();
    AppLog.add('STB', 'قفل تعديل القنوات (طلب 20): ${v.isEmpty ? 'مش موجود في الرد' : v}');
    if (v.isEmpty) return null;
    return v != '0' && v.toLowerCase() != 'false';
  } catch (e) {
    AppLog.add('STB', 'قفل تعديل القنوات: مقدرتش أقرا الحالة $e');
    return null;
  }
}

/// v-ch5: شريط «قفل تعديل القنوات شغال» + زرار يفتح صفحة الأمان (القفل/الفتح هناك بالباسورد)
Widget chEditLockBanner(BuildContext context, GmClient gm, {Future<void> Function()? after}) => Container(
      margin: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(color: kGold.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12), border: Border.all(color: kGold.withValues(alpha: 0.6))),
      child: Row(children: [
        Icon(Icons.lock_rounded, size: 18, color: kGold),
        SizedBox(width: 8),
        const Expanded(
            child: Text('قفل تعديل القنوات شغال على الريسيفر. ممكن ميأثرش، بس لو التعديل مااتطبقش يبقى ده غالباً السبب.', style: TextStyle(fontSize: 11.5))),
        TextButton(
          onPressed: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => const SecurityPage()));
            if (after != null) await after();
          },
          child: const Text('افتحه'),
        ),
      ]),
    );

/// v-ch5: اسم ملف التسجيل: <اسم القناة>_<يوم.شهر>_<ساعة دقيقة>.ts (من غير حروف ممنوعة في أسامي الملفات)
String chRecName(String channel, DateTime t) {
  var n = channel.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), ' ').trim().replaceAll(RegExp(r'\s+'), '_');
  if (n.isEmpty) n = 'قناة';
  if (n.runes.length > 60) n = String.fromCharCodes(n.runes.take(60));
  String two(int x) => x.toString().padLeft(2, '0');
  return '${n}_${t.day}.${t.month}_${two(t.hour)}${two(t.minute)}.ts';
}

/// v-ch5: المساحة الفاضية بالميجا (من أمر df بتاع الموبايل نفسه). null = معرفناش
Future<int?> chFreeMb(String path) async {
  try {
    final r = await Process.run('df', ['-k', path]).timeout(const Duration(seconds: 3));
    final lines = '${r.stdout}'.trim().split('\n');
    if (lines.length < 2) return null;
    final c = lines.last.trim().split(RegExp(r'\s+'));
    if (c.length < 4) return null;
    final kb = int.tryParse(c[3]);
    return kb == null ? null : kb ~/ 1024;
  } catch (_) {
    return null;
  }
}

/// v-ch5: القناة الشغالة من قايمة القنوات نفسها (حقل Playing = 1، أو WillBePlayed = 1) — شفناهم في سجل H8 mini XR
String? chListPlaying(List<StbChannel> l) {
  bool on(StbChannel c, String k) => '${c.raw[k] ?? ''}'.trim() == '1';
  for (final c in l) {
    if (on(c, 'Playing')) return c.id;
  }
  for (final c in l) {
    if (on(c, 'WillBePlayed')) return c.id;
  }
  return null;
}

/// v-ch5: يروح لصف رقم [i] في قايمة طويلة (آلاف القنوات) من غير ما يبني كل الصفوف:
/// بيقيس صف ظاهر، يقفز للمكان التقريبي، وبعدين يظبطه على الصف نفسه
/// chedit7: القناة الشغالة على الريسيفر دلوقتي (بتتحدّث لايف من notify 2001 / طلب 3 كل 10 ثواني) — كل الصفحات بتسمعها
final ValueNotifier<String?> kStbPlaying = ValueNotifier<String?>(null);

/// chedit7: هل المستخدم حرّك القايمة بإيده في آخر 5 ثواني؟ (القفز الأوتوماتيك مبيتحسبش)
/// chedit9: note() من إشعارات السحب نفسها — بتتحسب لمسة إيدك بس (السحب أو الزق بعده)، مش jumpTo/ensureVisible

class ChScrollWatch {
  int userAt = 0;
  void attach(ScrollController sc) {
    sc.addListener(() {
      if (sc.hasClients && sc.position.userScrollDirection != ScrollDirection.idle) userAt = DateTime.now().millisecondsSinceEpoch;
    });
  }

  void note(ScrollNotification n) {
    final user = (n is ScrollStartNotification && n.dragDetails != null) ||
        (n is ScrollUpdateNotification && n.dragDetails != null) ||
        (n is UserScrollNotification && n.direction != ScrollDirection.idle);
    if (user) userAt = DateTime.now().millisecondsSinceEpoch;
  }

  bool get recent => DateTime.now().millisecondsSinceEpoch - userAt < 5000;
}

/// chedit7: نروح للقناة الشغالة لوحدنا؟ لأ لو بتسحب/بترتب/بتختار/فيه بحث أو فلتر/حرّكت القايمة بإيدك من قريب
bool chLiveJumpOk({required bool dragging, required bool dirty, required bool selecting, required bool filtered, required bool userScrolled, bool busy = false}) =>
    !dragging && !dirty && !selecting && !filtered && !userScrolled && !busy;

/// chsearch: مفتاح البحث في صفحة الترتيب — من غير مسافات ولا نقط ولا شرط، العربي متوحّد (أإآ←ا، ة←ه، ى←ي)، والأرقام العربي = الإنجليزي
final RegExp _chSearchStrip = RegExp(r'[\s._\-]+'), _chSearchDigits = RegExp(r'^\d+$'); // chsearch2: مرة واحدة مش مع كل قناة
String chSearchKey(String s) => normAr(s).replaceAll(_chSearchStrip, '');

/// chsearch: القناة تطلع في البحث؟ [pos] = رقمها الظاهر في القايمة (من 1)
bool chSearchHit(String name, int pos, String q) => chSearchHitKey(name, pos, chSearchKey(q));

/// chsearch2: نفس اللي فوق بس مفتاح البحث محسوب مرة واحدة (مش مع كل قناة)
bool chSearchHitKey(String name, int pos, String k) {
  if (k.isEmpty) return true;
  if (_chSearchDigits.hasMatch(k) && '$pos' == k) return true;
  return chSearchKey(name).contains(k);
}

/// chedit9: القفزة اللي بتحصل لما القايمة تفتح (مرة واحدة لكل فتحة):
/// 'go' = روح دلوقتي • 'wait' = القناة لسه متحمّلتش (نجرب تاني مع الصفحة الجاية) • 'cancel' = حرّكت القايمة بإيدك بعد ما فتحت • 'skip' = مش عايزين
String chOpenJump({required bool want, required int wantAt, required int userAt, required bool searching, required int index}) {
  if (!want) return 'skip';
  if (userAt > wantAt) return 'cancel';
  if (searching) return 'skip';
  return index < 0 ? 'wait' : 'go';
}

/// chedit9: نقرا القايمة من الريسيفر في الخلفية؟ (مش مقرية في الاتصال ده، وأقدم من 10 دقايق أو الريسيفر قال إنها اتغيرت)
bool chBgRefreshNeeded({required bool rxFresh, required int listAt, required int last2002, required int now}) {
  if (listAt <= 0) return true;
  if (last2002 > listAt) return true;
  if (rxFresh) return false;
  return now - listAt > 10 * 60 * 1000;
}

String chStamp(int ms) {
  if (ms <= 0) return '-';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final n = DateTime.now();
  String two(int x) => x.toString().padLeft(2, '0');
  final t = '${two(d.hour)}:${two(d.minute)}';
  return d.year == n.year && d.month == n.month && d.day == n.day ? 'النهارده $t' : '${d.day}/${d.month} $t';
}

/// chedit9: لما القايمة تتغير (قراية جديدة) نفضل على نفس القناة اللي كانت فوق الشاشة: كام بكسل نحرّك
double chAnchorShift(List<StbChannel> oldShown, List<StbChannel> newShown, double pixels, double rowH) {
  if (oldShown.isEmpty || newShown.isEmpty || rowH <= 0 || pixels <= 0) return 0;
  final oi = (pixels / rowH).floor().clamp(0, oldShown.length - 1);
  final id = oldShown[oi].id, radio = oldShown[oi].radio;
  final ni = newShown.indexWhere((c) => c.id == id && c.radio == radio);
  if (ni < 0 || ni == oi) return 0;
  return (ni - oi) * rowH;
}

/// طول الصف اللي اتقاس آخر مرة في القايمة دي (chedit9)
final Expando<double> _chRowH = Expando<double>('chRowH');
double? chRowHeightOf(ScrollController sc) => _chRowH[sc];

/// v-ch5: يروح لصف رقم [i] في قايمة طويلة (آلاف القنوات) من غير ما يبني كل الصفوف:
/// بيقيس صف ظاهر، يقفز للمكان التقريبي، وبعدين يظبطه على الصف نفسه
/// [extra] = المسافة اللي بره الحاجة المقاسة (لو الـkey على حاجة جوه Padding). لو الـkey على Container فيه margin، الـmargin محسوب أصلاً → extra = 0
/// chedit9: [count] = عدد صفوف القايمة — لو القناة لسه مبنيتش بعد القفزة، بنحسب طول الصف الحقيقي من طول القايمة اللي Flutter قاسه
/// (متوسط الصفوف اللي اتبنت فعلاً) ونقفز تاني لحد ما تتبني (لحد 10 مرات). قبل كده كان بيستسلم لو الصف الأول مش ظاهر
void chJumpToRow(ScrollController sc, GlobalKey measure, GlobalKey target, int i, {double guess = 60, double extra = 0, int count = 0}) {
  if (!sc.hasClients || i < 0) return;
  final s = measure.currentContext?.size?.height;
  if (s != null && (!identical(measure, target) || _chRowH[sc] == null)) _chRowH[sc] = s + extra;
  final h = (_chRowH[sc] ?? (guess + extra)).clamp(30.0, 200.0);
  final p = sc.position;
  p.jumpTo(max(0.0, i * h - p.viewportDimension * 0.35));
  var tries = 0;
  double last = -1;
  void fix(_) {
    if (!sc.hasClients) return;
    final c = target.currentContext;
    if (c != null) {
      Scrollable.ensureVisible(c, alignment: 0.35, duration: const Duration(milliseconds: 200));
      return;
    }
    if (tries++ >= 10) return;
    final pos = sc.position;
    final vp = pos.viewportDimension;
    final hr = count > 0 ? ((pos.maxScrollExtent + vp) / count).clamp(20.0, 200.0) : h;
    var next = max(0.0, i * hr - vp * 0.35);
    if ((next - last).abs() < 1 && (next - pos.pixels).abs() < 1) next = max(0.0, next + (tries.isEven ? vp : -vp) * 0.5); // متعلقناش في نفس المكان
    last = next;
    pos.jumpTo(next);
    WidgetsBinding.instance.addPostFrameCallback(fix);
    WidgetsBinding.instance.scheduleFrame();
  }

  WidgetsBinding.instance.addPostFrameCallback(fix);
  WidgetsBinding.instance.scheduleFrame();
}

/// chedit9: نسخة قايمة القنوات المحفوظة على الموبايل (لكل ريسيفر بالـS/N) — بتفتح على طول، والريسيفر بيتقري في الخلفية

class ChFApplyPage extends StatefulWidget {
  final ChFDoc doc;
  const ChFApplyPage({super.key, required this.doc});
  @override
  State<ChFApplyPage> createState() => _ChFApplyPageState();
}


class _ChFApplyPageState extends State<ChFApplyPage> {
  GmClient? gm;
  bool mine = false, busy = true, cancel = false, done = false;
  String step = 'بتصل بالريسيفر…', err = '';
  List<StbChannel> rx = [];
  ChApplyPlan? plan;
  bool _editLock = false;
  final List<String> report = [];
  // chapply
  List<String> nonNet = [];
  Map<int, String> satFromFile = {};
  List<StbSat> rxSats = [];
  Map<String, dynamic>? runRec;
  int pDone = 0, pTotal = 0;
  final Stopwatch _stepSw = Stopwatch();
  int sortRound = 0;
  List<StbChannel>? _lastFull;
  bool canContinue = false;
  int mTvC = 0, mRaC = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    final g = gm;
    if (mine && g != null) g.disconnect().catchError((_) {});
    super.dispose();
  }

  void _log(String m) => AppLog.add('FILE→STB', m);
  void _alog(String m) => AppLog.add('APPLY', m);
  String get _sn => gm == null ? '' : stbSnKey(gm!);

  List<ChApplyCh> get _origList => chfApplyList(ChFDoc.parse(widget.doc.fileName, widget.doc.orig));

  Future<void> _saveRec(String stage, [Map<String, dynamic> extra = const {}]) async {
    if (gm == null) return;
    await chApplyRunSave(_sn, {'file': widget.doc.fileName, 'at': DateTime.now().millisecondsSinceEpoch, 'stage': stage, ...extra});
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      err = '';
      step = 'بتصل بالريسيفر…';
      canContinue = false;
    });
    try {
      var g = gm;
      if (g == null || !g.connected) {
        final a = GmClient.active;
        if (a != null && a.connected) {
          g = a;
          mine = false;
        } else {
          final ip = Store.receiverIp ?? StbBook.all.firstOrNull?.ip;
          if (ip == null || ip.isEmpty) throw StateError('مفيش ريسيفر متسجل. افتح تبويب الريسيفر واتصل بيه مرة الأول');
          g = GmClient(ip);
          await g.connect();
          mine = true;
        }
        gm = g;
      }
      _log('اتصال ${g.host}${mine ? ' (اتصال جديد من الصفحة دي)' : ' (نفس اتصال تبويب الريسيفر)'}');
      setState(() => step = 'بحمّل قنوات الريسيفر…');
      final sw = Stopwatch()..start();
      final l = await g.channels(progress: (n) {
        if (mounted) setState(() => step = 'بحمّل قنوات الريسيفر… $n');
      });
      _alog('قراية القايمة: ${l.length} قناة في ${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)} ث');
      if (!mounted) return;
      final d = widget.doc;
      final od = ChFDoc.parse(d.fileName, d.orig);
      final orig = chfApplyList(od);
      final now = chfApplyList(d);
      final pl = chApplyFilePlan(orig: orig, now: now, rx: l);
      _log('مقارنة: الملف الأصلي ${orig.length} • دلوقتي ${now.length} • الريسيفر ${l.length} • اتطابق ${pl.matched} (بالاسم ${pl.byName}) • مسح ${pl.del.length} • أسامي ${pl.ren.length} • قفل +${pl.lockOn.length}/-${pl.lockOff.length} • مش على الريسيفر ${pl.missing.length} • زيادة على الريسيفر ${pl.extra}');
      var nn = <String>[];
      try {
        nn = chfNonNetworkChanges(od, d);
      } catch (_) {}
      var rs = <StbSat>[];
      var sf = <int, String>{};
      if (d.sats.isNotEmpty) {
        try {
          rs = await g.satellites();
          sf = chSatNamesFromFile(rs, od.satList(), d.satList());
        } catch (e) {
          _alog('الأقمار من الريسيفر ✗ $e');
        }
      }
      if (nn.isNotEmpty) _alog('مش هيتبعت بالشبكة (فلاشة بس): ${nn.join('، ')}');
      final lk = await gmEditLockOn(g);
      final rec = chApplyRunRead(stbSnKey(g));
      if (!mounted) return;
      setState(() {
        rx = l;
        plan = pl;
        nonNet = nn;
        rxSats = rs;
        satFromFile = sf;
        runRec = rec != null && rec['file'] == d.fileName && rec['stage'] != 'done' ? rec : null;
        _editLock = lk == true;
        mTvC = _movesFor(l, pl, false);
        mRaC = _movesFor(l, pl, true);
        busy = false;
      });
    } catch (e) {
      _log('تحميل ✗ $e');
      if (mounted) {
        setState(() {
          busy = false;
          err = '$e';
        });
      }
    }
  }

  /// خطة الترتيب لنوع واحد (تلفزيون/راديو) من القايمة [full]: أقل حركات، والزيادة على الريسيفر في مكانها
  (List<StbChannel>, List<StbChannel>, ChMinPlan) _sortPlan(List<StbChannel> full, ChApplyPlan pl, bool radio) {
    final cur = [for (final c in full) if (c.radio == radio) c];
    final order = radio ? pl.orderRadio : pl.orderTv;
    final target = chTargetKeepExtras(cur, order);
    final g = gm;
    final mp = g != null && !(g is FileGm) && chUpBadCount(g) >= 2 ? ChMinPlan(chPlanMovesDown(cur, target), const []) : chPlanMovesMin(cur, target);
    return (cur, order, mp);
  }

  int _movesFor(List<StbChannel> full, ChApplyPlan pl, bool radio) {
    try {
      return _sortPlan(full, pl, radio).$3.moves.length;
    } catch (_) {
      return 0;
    }
  }

  int get _eta {
    final pl = plan;
    if (pl == null) return 0;
    return chApplyEtaSec(del: pl.del.length, ren: pl.ren.length, lock: pl.lockOn.length + pl.lockOff.length, moves: mTvC + mRaC, total: rx.length);
  }

  void _prog(String s, int d, int t) {
    if (!mounted) return;
    setState(() {
      step = s;
      pDone = d;
      pTotal = t;
    });
  }

  String get _etaLeft {
    if (pTotal <= 0 || pDone <= 0) return '';
    final per = _stepSw.elapsedMilliseconds / pDone;
    final left = ((pTotal - pDone) * per / 1000).round();
    return ' • فاضل ${left < 60 ? '$left ثانية' : 'حوالي ${(left / 60).ceil()} دقيقة'}';
  }

  Future<void> _run({bool namesOnly = false, bool resume = false}) async {
    final g = gm, pl = plan;
    if (g == null || pl == null) return;
    final lockN = pl.lockOn.length + pl.lockOff.length;
    final mv = namesOnly ? 0 : mTvC + mRaC;
    final eta = chApplyEtaSec(del: pl.del.length, ren: pl.ren.length, lock: lockN, moves: mv, total: rx.length);
    if (!await confirm(
        context,
        'الريسيفر: ${(g.info?.model ?? '').isNotEmpty ? g.info!.model : (g.info?.ip ?? '')} · ${g.info?.ip ?? ''}\n\n'
        '${resume ? 'هكمّل من حالة الريسيفر دلوقتي (اللي اتعمل قبل كده مش هيتبعت تاني).\n\n' : ''}هيتعمل: ${pl.del.length} مسح، ${pl.ren.length} اسم${lockN > 0 ? '، $lockN قفل/فتح (تجريبي)' : ''}${namesOnly ? '' : '، $mv حركة'} — ${chEtaText(eta)}\n\nهحفظ نسخة احتياطي الأول. المسح مالوش رجوع غير بالنسخة. تكمل؟')) {
      _log('تطبيق: اتلغى من التأكيد');
      return;
    }
    String? pwd;
    if (lockN > 0) {
      if (!mounted) return;
      final p = await askText(context, 'باسورد الريسيفر (للقفل/الفتح) — سيبه فاضي وتخطّى القفل', obscure: true, type: TextInputType.number);
      if (p != null && p.isNotEmpty) {
        try {
          if (await g.passwordOk(p)) {
            pwd = p;
            _log('القفل: الباسورد صح');
          } else {
            _log('القفل: الباسورد غلط — هتخطّى القفل');
            if (mounted) toast(context, 'الباسورد غلط — هكمّل من غير القفل');
          }
        } catch (e) {
          _log('القفل: فحص الباسورد ✗ $e');
        }
      } else {
        _log('القفل: اتخطّى (مفيش باسورد)');
      }
    }
    setState(() {
      busy = true;
      cancel = false;
      done = false;
      canContinue = false;
      report.clear();
      sortRound = 0;
    });
    final all = Stopwatch()..start();
    _alog('بدأ${resume ? ' (كمّل)' : ''}${namesOnly ? ' — أسامي ومسح بس' : ''}: مسح ${pl.del.length} • أسامي ${pl.ren.length} • قفل $lockN • حركات $mv • تقدير ${eta}ث');
    try {
      _prog('بحفظ نسخة احتياطي من الريسيفر…', 0, 0);
      final f = await chWriteFiles(rx, g.info);
      _log('نسخة احتياطي ${f.first.path}');
      report.add('نسخة احتياطي ✓');
      await _saveRec('send');
      var sent = 0;
      // 1) المسح
      if (pl.del.isNotEmpty) {
        _stepSw
          ..reset()
          ..start();
        var dn = 0;
        for (var i = 0; i < pl.del.length && !cancel; i += 50) {
          final part = pl.del.sublist(i, min(i + 50, pl.del.length));
          _prog('بمسح ${i + part.length} من ${pl.del.length}…', dn, pl.del.length);
          _log('1002 مسح ${part.length}: ${part.take(5).map((c) => c.name).join(', ')}${part.length > 5 ? '…' : ''}');
          await g.deleteChannels(part);
          dn += part.length;
          sent++;
          await Future.delayed(const Duration(milliseconds: 600));
        }
        _alog('المسح: $dn في ${(_stepSw.elapsedMilliseconds / 1000).toStringAsFixed(1)} ث');
        report.add('مسح $dn اتبعت');
      }
      // 2) الأسامي (اللي اسمها زي الملف مش في الخطة أصلاً)
      if (pl.ren.isNotEmpty && !cancel) {
        _stepSw
          ..reset()
          ..start();
        var rn = 0;
        for (final (c, n) in pl.ren) {
          if (cancel) break;
          _prog('بغيّر الأسامي ${rn + 1} من ${pl.ren.length}', rn, pl.ren.length);
          await g.renameChannel(c, n);
          rn++;
          sent++;
          if (rn % 20 == 0) await _saveRec('ren', {'done': rn});
          await Future.delayed(const Duration(milliseconds: 200));
        }
        _alog('الأسامي: $rn من ${pl.ren.length} في ${(_stepSw.elapsedMilliseconds / 1000).toStringAsFixed(1)} ث (${rn == 0 ? 0 : (_stepSw.elapsedMilliseconds / rn).round()}ms لكل اسم)');
        _log('1001 أسامي: اتبعت $rn من ${pl.ren.length}');
        report.add('أسامي: اتبعت $rn من ${pl.ren.length}');
      }
      // 3) القفل (1003 بيقلب الحالة)
      if (pwd != null && !cancel) {
        final t = [...pl.lockOn, ...pl.lockOff];
        _stepSw
          ..reset()
          ..start();
        for (var i = 0; i < t.length && !cancel; i += 50) {
          final part = t.sublist(i, min(i + 50, t.length));
          _prog('بقفل/بفتح ${i + part.length} من ${t.length}…', i, t.length);
          await g.passwordOk(pwd);
          _log('1003 قفل/فتح ${part.length}');
          await g.lockChannels(part);
          sent++;
          await Future.delayed(const Duration(milliseconds: 600));
        }
        _alog('القفل: ${t.length} في ${(_stepSw.elapsedMilliseconds / 1000).toStringAsFixed(1)} ث');
        report.add('قفل/فتح: اتبعت ${t.length} (تجريبي)');
      }
      if (cancel) {
        _log('تطبيق: وقفته بإيدك');
        report.add('وقفت بإيدك — دوس «كمّل» بعدين يكمّل من حالة الريسيفر');
        if (mounted) setState(() => busy = false);
        return;
      }
      // 4) نتأكد — بس لو اتبعت حاجة
      var fresh = rx;
      if (sent > 0) {
        _prog('بقرا القنوات تاني من الريسيفر…', 0, 0);
        await Future.delayed(const Duration(milliseconds: 900));
        final sw = Stopwatch()..start();
        g.quiet++;
        try {
          fresh = await g.channels();
        } finally {
          g.quiet--;
        }
        _alog('قراية بعد الإرسال: ${fresh.length} قناة في ${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)} ث');
        final names = {for (final c in fresh) '${c.radio ? 1 : 0}|${c.id}': c.name};
        final okRen = pl.ren.where((r) => names['${r.$1.radio ? 1 : 0}|${r.$1.id}']?.trim() == r.$2.trim()).length;
        final left = pl.del.where((c) => names.containsKey('${c.radio ? 1 : 0}|${c.id}')).length;
        _log('بعد الإرسال: أسامي اتأكد $okRen من ${pl.ren.length} • مسح لسه موجود $left من ${pl.del.length}');
        if (pl.ren.isNotEmpty) report.add('الأسامي اللي اتأكدت من الريسيفر: $okRen من ${pl.ren.length}');
        if (pl.del.isNotEmpty) report.add(left == 0 ? 'المسح اتأكد ✓' : 'لسه $left قناة متمسحتش');
        if ((okRen < pl.ren.length || left > 0) && _editLock) report.add('ممكن السبب: «قفل تعديل القنوات» شغال على الريسيفر');
      } else {
        _alog('مفيش حاجة اتبعتت (لا مسح ولا أسامي ولا قفل) — مش هقرا القايمة تاني');
      }
      if (!mounted) return;
      setState(() => rx = fresh);
      if (namesOnly) {
        report.add('الترتيب اتساب زي ما هو (اخترت الأسامي والمسح بس)');
        await chApplyRunSave(_sn, null);
        done = true;
      } else {
        await _saveRec('sort');
        await _sortAll(fresh);
      }
    } catch (e) {
      _log('تطبيق ✗ $e');
      _alog('خطأ وقفني: $e');
      report.add('خطأ وقفني: $e — دوس «كمّل» يكمّل من حالة الريسيفر');
      if (mounted) toast(context, 'خطأ: $e');
    }
    _alog('الكل خلص في ${(all.elapsedMilliseconds / 1000).toStringAsFixed(1)} ث');
    if (mounted) setState(() => busy = false);
  }

  /// الترتيب على الريسيفر: أقل حركات، أول حركة بتتأكد بقراية الصفحات اللي اتأثرت بس، وقراية كاملة واحدة في الآخر
  Future<void> _sortAll(List<StbChannel> full) async {
    final g = gm!;
    final d = widget.doc;
    final origL = _origList, nowL = chfApplyList(d);
    var pl = chApplyFilePlan(orig: origL, now: nowL, rx: full);
    var cur = [...full];
    var anyMoves = false;
    final checks = <(bool, List<StbChannel>, Set<String>)>[];
    g.quiet++;
    var quietOn = true;
    try {
      for (final radio in [false, true]) {
        var (sub, order, mp) = _sortPlan(cur, pl, radio);
        final skipKeys = {for (final c in mp.skipped) '${c.radio ? 1 : 0}|${c.id}|${c.name.trim()}'};
        if (mp.skipped.isNotEmpty) {
          _alog('${radio ? 'الراديو' : 'التلفزيون'}: ${mp.skipped.length} قناة رقمها مكرر على الريسيفر — اتسابت مكانها (الريسيفر ممكن يحرك التانية): ${mp.skipped.take(5).map((c) => c.name).join('، ')}');
          report.add('${mp.skipped.length} قناة رقمها مكرر اتسابت مكانها');
        }
        checks.add((radio, order, skipKeys));
        if (mp.moves.isEmpty) {
          _alog('${radio ? 'الراديو' : 'التلفزيون'}: الترتيب زي الملف — مفيش حركات');
          continue;
        }
        anyMoves = true;
        var moves = mp.moves;
        _alog('${radio ? 'الراديو' : 'التلفزيون'}: ${moves.length} حركة (أقل عدد — ${sub.length - moves.length} قناة مش هتتحرك)');
        _stepSw
          ..reset()
          ..start();
        // أول حركة لوحدها + قراية الصفحات اللي اتأثرت
        final m0 = moves.first;
        final sim = [...cur];
        final a = sim.indexWhere((x) => identical(x, m0.$1)), b = sim.indexWhere((x) => identical(x, m0.$2));
        final down = a < b;
        _alog('أول حركة: «${m0.$1.name}» لمكان «${m0.$2.name}» • ${down ? 'لتحت' : 'لفوق'}');
        _prog('بجرّب أول حركة…', 0, moves.length);
        await g.moveChannel(m0.$1, m0.$2);
        chRxSimMove(sim, m0.$1, m0.$2);
        await Future.delayed(const Duration(milliseconds: 900));
        List<StbChannel>? real;
        final pages = chPagesFor(min(a, b), max(a, b), cur.length);
        try {
          final got = <((int, int), List<StbChannel>)>[];
          for (final pg in pages) {
            got.add((pg, await g.channelsRange(pg.$1, pg.$2)));
          }
          real = chMergePages(cur, got);
        } catch (e) {
          _alog('قراية الصفحات ✗ $e');
        }
        if (real == null) {
          _alog('القراية الجزئية مش متاحة — بقرا القايمة كلها مرة');
          real = await g.channels();
        } else {
          _alog('أول حركة: قريت ${pages.length} صفحة بس');
        }
        final exact = listEquals([for (final c in real) '${c.id}|${c.name}'], [for (final c in sim) '${c.id}|${c.name}']);
        final landed = exact || chMoveLanded(real, m0.$1, m0.$2, down: down);
        _alog('أول حركة: ${exact ? 'مطابقة بالظبط' : landed ? 'القناة وصلت مكانها (فيه فرق تاني — هخطط الباقي من القايمة الحقيقية)' : 'مااتطبقتش'}');
        cur = real;
        pl = chApplyFilePlan(orig: origL, now: nowL, rx: cur);
        if (!landed && !(g is FileGm)) {
          final n = chUpBadCount(g) + 1;
          await Store.p.setString(chUpBadKey(g), '$n');
          _alog('هعيد التخطيط لتحت بس (مرة رقم $n للريسيفر ده)');
          final s2 = [for (final c in cur) if (c.radio == radio) c];
          moves = chPlanMovesDown(s2, chTargetKeepExtras(s2, radio ? pl.orderRadio : pl.orderTv));
        } else {
          moves = _sortPlan(cur, pl, radio).$3.moves;
        }
        order = radio ? pl.orderRadio : pl.orderTv;
        checks[checks.length - 1] = (radio, order, skipKeys);
        final total = moves.length + 1;
        for (var k = 0; k < moves.length; k++) {
          if (cancel) break;
          _prog('حركة ${k + 2} من $total', k + 1, total);
          if ((k + 1) % 50 == 0 || k == moves.length - 1) _alog('حركة ${k + 2} من $total (${(_stepSw.elapsedMilliseconds / 1000).toStringAsFixed(1)} ث)');
          await g.moveChannel(moves[k].$1, moves[k].$2);
          if ((k + 1) % 20 == 0) await _saveRec('sort', {'done': k + 2, 'total': total});
          await Future.delayed(const Duration(milliseconds: 250));
        }
        _alog('${radio ? 'الراديو' : 'التلفزيون'}: الحركات خلصت في ${(_stepSw.elapsedMilliseconds / 1000).toStringAsFixed(1)} ث');
        if (cancel) break;
        // الراديو بيتخطط على القايمة بعد التلفزيون — منحتاجش قراية في النص (الترتيب بتاع التلفزيون مش بيأثر على أرقام الراديو)
      }
      if (!anyMoves) {
        g.quiet--;
        quietOn = false;
        report.add('الترتيب زي الملف ✓');
        await chApplyRunSave(_sn, null);
        done = true;
        return;
      }
      // قراية واحدة في الآخر + مقارنة القنوات المتطابقة بس
      _prog('بقرا القايمة مرة أخيرة علشان أتأكد…', 0, 0);
      await Future.delayed(const Duration(milliseconds: 900));
      final sw = Stopwatch()..start();
      final got = await g.channels();
      g.ownUntil = DateTime.now().millisecondsSinceEpoch + 6000;
      g.quiet--;
      quietOn = false;
      _alog('القراية الأخيرة: ${got.length} قناة في ${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)} ث');
      var bad = 0, miss = 0;
      final first = <String>[];
      for (final (radio, order, skip) in checks) {
        final r = chOrderCheck([for (final c in got) if (c.radio == radio) c], order, ignore: skip);
        bad += r.$1;
        miss += r.$3;
        first.addAll(r.$2);
      }
      setState(() => rx = got);
      _lastFull = got;
      if (cancel) {
        report.add('وقفت بإيدك — دوس «كمّل» يكمّل الترتيب من حالة الريسيفر');
        canContinue = true;
        return;
      }
      if (bad == 0) {
        _alog('الترتيب مطابق للملف ✓ (القنوات المتطابقة بس${miss > 0 ? ' • $miss مش لاقيها' : ''})');
        report.add('الترتيب مطابق للملف ✓');
        await chApplyRunSave(_sn, null);
        done = true;
      } else {
        _alog('الترتيب مش مطابق: $bad مكان مختلف');
        for (final x in first.take(5)) {
          _alog(x);
        }
        report.add('الترتيب فيه $bad مكان مختلف عن الملف${first.isEmpty ? '' : ' — أولها: ${first.first}'}');
        canContinue = sortRound < 2;
        if (!canContinue) report.add('جربت مرتين زيادة ولسه — ابعتلي السجل');
      }
    } finally {
      if (quietOn) g.quiet--;
      if (mounted) setState(() {});
    }
  }

  Future<void> _continueSort() async {
    final full = _lastFull;
    if (full == null || gm == null) return;
    setState(() {
      busy = true;
      cancel = false;
      canContinue = false;
      sortRound++;
    });
    _alog('كمّل الترتيب (مرة ${sortRound + 1}) من القايمة الحقيقية');
    try {
      await _sortAll(full);
    } catch (e) {
      _alog('خطأ وقفني: $e');
      report.add('خطأ وقفني: $e');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _takeSatNames() async {
    final g = gm;
    if (g == null || satFromFile.isEmpty) return;
    final byIdx = {for (final s in rxSats) s.index: s};
    final rows = [for (final e in satFromFile.entries) '${byIdx[e.key]?.name ?? 'قمر ${e.key + 1}'} ← ${e.value}'];
    if (!await confirm(context, 'هسمّي ${rows.length} قمر في التطبيق بأسامي الملف:\n${rows.take(8).join('\n')}${rows.length > 8 ? '\n…' : ''}\n\nالأسامي دي في التطبيق بس — على التلفزيون هيفضل القديم.')) return;
    final sn = stbSnKey(g);
    final m = satNamesRead(sn)..addAll(satFromFile);
    await satNamesSave(sn, m);
    _alog('أسامي الأقمار من الملف → التطبيق: ${rows.length} (${rows.take(5).join('، ')})');
    if (mounted) toast(context, 'اتحفظ ✓ ${rows.length} اسم قمر في التطبيق — على التلفزيون هيفضل القديم');
  }

  Widget _row(String a, String b, {Color? c}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [Expanded(child: Text(a, style: const TextStyle(fontSize: 13))), Text(b, style: TextStyle(fontWeight: FontWeight.w700, color: c ?? kGold))]),
      );

  @override
  Widget build(BuildContext context) {
    final pl = plan;
    final low = pl != null && pl.origCount > 0 && pl.matched < pl.origCount * 0.5;
    final mv = mTvC + mRaC;
    final rec = runRec;
    return Scaffold(
      appBar: AppBar(title: const Text('طبّق الملف على الريسيفر'), actions: [IconButton(onPressed: busy ? null : _load, icon: const Icon(Icons.refresh_rounded))]),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Card(
          color: kGold.withValues(alpha: 0.10),
          child: const Padding(
            padding: EdgeInsets.all(12),
            child: Text('تجريبي: بيبعت تعديلات الملف (مسح / أسامي / قفل / ترتيب) للريسيفر بالشبكة بالأوامر اللي التطبيق بيستخدمها أصلاً.', style: TextStyle(fontSize: 12, height: 1.5)),
          ),
        ),
        if (_editLock && gm != null) chEditLockBanner(context, gm!, after: _load),
        if (busy)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                LinearProgressIndicator(value: pTotal > 0 ? (pDone / pTotal).clamp(0.0, 1.0) : null),
                const SizedBox(height: 8),
                Text('$step${pTotal > 0 ? ' • $pDone من $pTotal' : ''}$_etaLeft', style: const TextStyle(fontSize: 12)),
                if (plan != null) Align(alignment: AlignmentDirectional.centerEnd, child: TextButton(onPressed: () => setState(() => cancel = true), child: const Text('وقّف'))),
              ]),
            ),
          ),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.all(12), child: Text(err, style: const TextStyle(color: kBad))),
        if (rec != null && !busy && pl != null)
          Card(
            color: Colors.orange.withValues(alpha: .12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('المرة اللي فاتت اتقطعت ${hhmm(rec['at'] is int ? rec['at'] as int : 0)} (${rec['stage'] == 'sort' ? 'وقت الترتيب' : 'وقت الأسامي/المسح'}${rec['done'] != null ? ' — وصل ${rec['done']}${rec['total'] != null ? ' من ${rec['total']}' : ''}' : ''}).', style: const TextStyle(fontSize: 12.5)),
                const Text('«كمّل» بيقرا الريسيفر زي ما هو دلوقتي ويبعت اللي فاضل بس.', style: TextStyle(fontSize: 11.5, color: kMuted)),
                Row(children: [
                  FilledButton.icon(onPressed: () => _run(resume: true), icon: const Icon(Icons.play_arrow_rounded), label: const Text('كمّل')),
                  const SizedBox(width: 8),
                  TextButton(
                      onPressed: () async {
                        await chApplyRunSave(_sn, null);
                        setState(() => runRec = null);
                      },
                      child: const Text('تجاهل')),
                ]),
              ]),
            ),
          ),
        if (pl != null) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Text('هيتعمل: ${pl.del.length} مسح، ${pl.ren.length} اسم، $mv حركة — ${chEtaText(_eta)}', style: TextStyle(fontWeight: FontWeight.w800, color: kGold)),
                Divider(),
                _row('قنوات الريسيفر', '${rx.length}'),
                _row('اتطابقت مع الملف', '${pl.matched} من ${pl.origCount}${pl.byName > 0 ? ' (${pl.byName} بالاسم)' : ''}', c: low ? kBad : null),
                _row('هتتمسح', '${pl.del.length}'),
                _row('أسامي هتتغير', '${pl.ren.length}'),
                _row('قفل / فتح (تجريبي)', '${pl.lockOn.length} / ${pl.lockOff.length}'),
                _row('حركات الترتيب (أقل عدد)', '$mv'),
                if (pl.extra > 0) _row('على الريسيفر ومش في الملف (هتفضل مكانها)', '${pl.extra}', c: kMuted),
              ]),
            ),
          ),
          if (nonNet.isNotEmpty || satFromFile.isNotEmpty)
            Card(
              color: Colors.orange.withValues(alpha: .12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('دول مش هينفع يتبعتوا بالشبكة — لازم الملف يتحط على الريسيفر بالفلاشة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Colors.orangeAccent)),
                  const SizedBox(height: 4),
                  for (final x in nonNet) Text('• $x', style: const TextStyle(fontSize: 12.5, height: 1.5)),
                  if (satFromFile.isNotEmpty && !nonNet.any((x) => x.startsWith('أسامي الأقمار'))) Text('• أسامي الأقمار (${satFromFile.length}) مختلفة عن الريسيفر', style: const TextStyle(fontSize: 12.5, height: 1.5)),
                  if (satFromFile.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(onPressed: busy ? null : _takeSatNames, icon: const Icon(Icons.drive_file_rename_outline_rounded, size: 18), label: Text('خد أسامي الأقمار من الملف كأسامي في التطبيق (${satFromFile.length})')),
                    const Text('الأسامي دي في التطبيق بس — على التلفزيون هيفضل القديم', style: TextStyle(fontSize: 11, color: kMuted)),
                  ],
                ]),
              ),
            ),
          if (low)
            Card(
              color: Colors.red.withValues(alpha: .12),
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Text('أقل من نص الملف اتطابق مع الريسيفر — غالباً الملف ده مش من الريسيفر ده أو اتعمل بحث جديد بعده. الأحسن تاخد ملف جديد من الريسيفر (فلاشة) وتعدّل عليه.', style: TextStyle(fontSize: 12, color: Colors.redAccent)),
              ),
            ),
          if (pl.missing.isNotEmpty)
            ExpansionTile(
              title: Text('مش على الريسيفر — محتاجة فلاشة/بحث (${pl.missing.length})', style: const TextStyle(fontSize: 13)),
              children: [
                for (final n in pl.missing.take(200)) ListTile(dense: true, title: Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.centerLeft, child: Text(n.isEmpty ? '(من غير اسم)' : n, style: const TextStyle(fontSize: 12))))),
                if (pl.missing.length > 200) Text('… و${pl.missing.length - 200} كمان', style: const TextStyle(fontSize: 11, color: kMuted)),
              ],
            ),
          const Padding(padding: EdgeInsets.fromLTRB(4, 8, 4, 8), child: Text('الترتيب: القنوات اللي على الريسيفر ومش في الملف بتفضل في مكانها، واللي مش على الريسيفر بتتشال من الحساب.', style: TextStyle(fontSize: 11, color: kMuted))),
          FilledButton.icon(
            onPressed: busy || (pl.empty && mv == 0) || pl.matched == 0 ? null : () => _run(),
            icon: const Icon(Icons.send_rounded),
            label: Text(pl.matched == 0 ? 'مفيش ولا قناة اتطابقت' : pl.empty && mv == 0 ? 'الريسيفر زي الملف — مفيش حاجة تتبعت' : 'ابعت للريسيفر'),
          ),
          if (!pl.empty && mv > 0)
            OutlinedButton.icon(
              onPressed: busy || pl.matched == 0 ? null : () => _run(namesOnly: true),
              icon: const Icon(Icons.text_fields_rounded),
              label: const Text('الأسامي والمسح بس (من غير ترتيب)'),
            ),
          if (canContinue && !busy)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FilledButton.tonalIcon(onPressed: _continueSort, icon: const Icon(Icons.replay_rounded), label: const Text('كمّل — صلّح الباقي من القايمة الحقيقية')),
            ),
          if (report.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(done ? 'خلص ✓' : 'اللي حصل', style: TextStyle(fontWeight: FontWeight.w800, color: kGold)),
                  for (final r in report) Text('• $r', style: TextStyle(fontSize: 12, height: 1.5)),
                ]),
              ),
            ),
        ],
      ]),
    );
  }
}

// ---------------- الأقمار والترددات والمقارنة (ملف القنوات) ----------------

/// قايمة بعلامات صح — بترجع اللي اتعلم عليهم (كلهم متعلمين في الأول)

class StbBook {
  static List<StbSaved> get all {
    try {
      final l = (jsonDecode(Store.p.getString('stb_book') ?? '[]') as List).map((e) => StbSaved.fromJson(e as Map)).toList();
      if (l.isNotEmpty) return _named(l);
    } catch (_) {}
    final ip = Store.receiverIp;
    return ip == null ? [] : _named([StbSaved('ريسيفر 1', ip, '', KnownStb.modelAt(ip) ?? '')]);
  }

  /// v-ch: الأسماء اللي اتعملت لوحدها تتعرض باسم الريسيفر الحقيقي (الأسماء اللي كتبتها بإيدك زي ما هي)
  static List<StbSaved> _named(List<StbSaved> l) {
    for (var i = 0; i < l.length; i++) {
      final x = l[i];
      if (!x.auto) continue;
      final model = x.model.isNotEmpty ? x.model : (x.ip.isEmpty ? '' : KnownStb.modelAt(x.ip) ?? '');
      x.name = stbAutoName(model, x.ip, [for (var j = 0; j < l.length; j++) if (j != i) l[j].model], i + 1);
    }
    return l;
  }

  static Future<void> _save(List<StbSaved> l) => Store.p.setString('stb_book', jsonEncode([for (final x in l) x.toJson()]));
  static StbSaved? byIp(String ip) => all.where((x) => x.ip == ip).firstOrNull;

  static Future<StbSaved> upsert(String ip, String sn, String model) async {
    final l = all;
    var s = sn.isNotEmpty ? l.where((x) => x.sn == sn).firstOrNull : null;
    s ??= l.where((x) => x.ip == ip && (x.sn.isEmpty || sn.isEmpty)).firstOrNull;
    if (s == null) {
      s = StbSaved('ريسيفر ${l.length + 1}', ip, sn, model);
      l.add(s);
    } else {
      s.ip = ip;
      if (sn.isNotEmpty) s.sn = sn;
      if (model.isNotEmpty) s.model = model;
    }
    for (final x in l) {
      if (!identical(x, s) && x.ip == ip) x.ip = ''; // العنوان اتنقل لريسيفر تاني (DHCP)
    }
    _named(l);
    await _save(l);
    return s;
  }

  static Future<void> rename(StbSaved t, String name) async {
    final l = all;
    for (final x in l) {
      if (x.sn == t.sn && x.ip == t.ip) {
        x.name = name;
        // v-ch: لو مسحت الاسم أو رجّعته «ريسيفر N» يرجع يتعرض باسم الريسيفر الحقيقي
        x.auto = stbIsAutoName(name);
      }
    }
    _named(l);
    await _save(l);
  }

  static Future<void> remove(StbSaved t) async {
    final l = all..removeWhere((x) => x.sn == t.sn && x.ip == t.ip);
    await _save(l);
  }
}


class KnownStb {
  static Map<String, String> get all {
    try {
      return Map<String, String>.from(jsonDecode(Store.p.getString('stb_known') ?? '{}') as Map);
    } catch (_) {
      return {};
    }
  }

  static Future<void> put(String ip, String model) async {
    if (!isIpv4(ip)) return;
    final m = all;
    // عنوان واحد = ريسيفر واحد: لو موديل تاني كان على نفس العنوان يتشال
    m[ip] = model.trim();
    await Store.p.setString('stb_known', jsonEncode(m));
  }

  static String? modelAt(String ip) => all[ip];
}

/// v7: الجهاز ده ريسيفر؟ (عنوان ريسيفر اتعرف، أو بورت G-MScreen 20000 مفتوح، أو أعلن عن نفسه دلوقتي)
/// بيرجّع الاسم اللي يتعرض أو null
String? receiverLabelFor(String ip, Set<int> ports, {Map<String, String> known = const {}, Map<String, String> announced = const {}, String? savedIp}) {
  String nice(String model) {
    final m = model.trim();
    if (m.isEmpty || m == 'ريسيفر؟') return 'رسيفر Qmax';
    return m.toLowerCase().contains('qmax') ? 'رسيفر $m' : 'رسيفر Qmax $m';
  }

  if (announced.containsKey(ip)) return nice(announced[ip]!);
  if (known.containsKey(ip)) return nice(known[ip]!);
  if (savedIp != null && savedIp == ip) return nice('');
  if (ports.contains(kStbPort)) return nice('');
  return null;
}

/// v7: اسم من جدول الأكسس ينفع يتعرض؟ (مش وضع الواي فاي «11b/g/n» ولا سرعة ولا رقم)
bool totoGoodName(String n) {
  final t = n.trim();
  if (t.isEmpty || isBadHostName(t)) return false;
  if (RegExp(r'^(802\.)?11[a-z/+]*$|^\d|mbps|kbps|^(yes|no|on|off|none|open|wpa.*|wep|aes|tkip)$', caseSensitive: false).hasMatch(t)) return false;
  return true;
}

/// v7: MACs الأكسس نفسه من صفحة الحالة (MAC Address / BSSID)
Set<String> totoSelfMacsFrom(List<MapEntry<String, String>> pairs) => {
      for (final p in pairs)
        if (RegExp(r'mac|bssid', caseSensitive: false).hasMatch(p.key) && kMacRe.hasMatch(p.value)) normMac(kMacRe.firstMatch(p.value)![0]!),
    };

/// قايمة الحظر: "aa:bb;cc:dd" → List
List<String> splitList(String? s) => (s ?? '')
    .split(RegExp(r'[;,]'))
    .map((e) => e.trim())
    .where((e) => e.isNotEmpty)
    .toList();

/// نص الرسايل عند ZTE بيبقى UCS-2 hex (4 أرقام لكل حرف)
String decodeZteText(String hex) {
  final h = hex.trim();
  if (h.isEmpty) return '';
  if (!RegExp(r'^[0-9A-Fa-f]+$').hasMatch(h)) return h;
  if (h.length % 4 == 0) {
    final codes = <int>[];
    for (var i = 0; i < h.length; i += 4) {
      codes.add(int.parse(h.substring(i, i + 4), radix: 16));
    }
    return String.fromCharCodes(codes);
  }
  if (h.length % 2 == 0) {
    final bytes = <int>[];
    for (var i = 0; i < h.length; i += 2) {
      bytes.add(int.parse(h.substring(i, i + 2), radix: 16));
    }
    return utf8.decode(bytes, allowMalformed: true);
  }
  return h;
}

String encodeZteText(String s) =>
    s.codeUnits.map((c) => c.toRadixString(16).padLeft(4, '0')).join().toUpperCase();

/// تاريخ ZTE: "24,11,23,10,05,33,+8" → DateTime
DateTime? parseZteDate(String s) {
  final p = s.split(RegExp(r'[,;]'));
  if (p.length < 6) return null;
  try {
    final n = p.take(6).map((e) => int.parse(e.trim())).toList();
    return DateTime(2000 + n[0], n[1], n[2], n[3], n[4], n[5]);
  } catch (_) {
    return null;
  }
}

String zteSmsTime(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  final off = t.timeZoneOffset.inHours;
  return '${two(t.year % 100)};${two(t.month)};${two(t.day)};${two(t.hour)};${two(t.minute)};${two(t.second)};${off >= 0 ? '+' : ''}$off';
}

// مساعدين محرك المقارنة والنسخ — منقولين من A2R Home زي ما هم.

/// يكتب JSON + CSV في مجلد التطبيق. بيرجّع المسارات
Future<List<File>> chWriteFiles(List<StbChannel> list, StbInfo? i, {bool temp = false}) async {
  final dir = temp ? await getTemporaryDirectory() : await getApplicationDocumentsDirectory();
  final j = File('${dir.path}/${chBackupName(i, 'json')}');
  final c = File('${dir.path}/${chBackupName(i, 'csv')}');
  await j.writeAsString(chJson(list, i));
  await c.writeAsString(chCsv(list));
  return [j, c];
}

Future<void> chExportShare(List<StbChannel> list, StbInfo? i) async {
  final fs = await chWriteFiles(list, i, temp: true);
  AppLog.add('STB', 'ملف القنوات اتحفظ: ${list.length} قناة (${fs.map((f) => f.path.split('/').last).join(', ')})');
  await Clipboard.setData(ClipboardData(text: fs.map((f) => f.path).join('\n')));
}

/// مفتاح الترتيب الأبجدي: أرقام الأول، وبعدين إنجليزي/عربي حسب الاختيار. العربي بيتطبّع (أ إ آ = ا، ة = ه، ى = ي)
(int, String) chSortKey(String name, bool arabicFirst) {
  final n = _stripNoise(name);
  final s = n.isEmpty ? name.toLowerCase() : n;
  final f = s.isEmpty ? '' : s[0];
  int g;
  if (RegExp(r'[0-9]').hasMatch(f)) {
    g = 0;
  } else if (RegExp('[\u0600-\u06FF]').hasMatch(f)) {
    g = arabicFirst ? 1 : 2;
  } else {
    g = arabicFirst ? 2 : 1;
  }
  return (g, s);
}

List<StbChannel> chSorted(List<StbChannel> l, {required bool arabicFirst}) {
  final idx = {for (var i = 0; i < l.length; i++) l[i].id: i};
  final out = [...l];
  out.sort((a, b) {
    final ka = chSortKey(a.name, arabicFirst), kb = chSortKey(b.name, arabicFirst);
    final c = ka.$1 != kb.$1 ? ka.$1.compareTo(kb.$1) : ka.$2.compareTo(kb.$2);
    return c != 0 ? c : idx[a.id]!.compareTo(idx[b.id]!);
  });
  return out;
}

/// الحركات المطلوبة: لكل مكان i لو القناة اللي فيه مش اللي في الخطة، انقل قناة الخطة لمكان القناة الحالية (دايماً لفوق)
List<(StbChannel, StbChannel)> chPlanMoves(List<StbChannel> orig, List<StbChannel> plan) {
  final cur = [...orig];
  final moves = <(StbChannel, StbChannel)>[];
  for (var i = 0; i < plan.length && i < cur.length; i++) {
    if (cur[i].id == plan[i].id) continue;
    // v-ch6: الريسيفر بيدوّر بالرقم (أول قناة بالرقم ده). قناتين بنفس الرقم = الحركة ملهاش معنى واضح → بنسيبها
    final j = cur.indexWhere((c) => c.id == plan[i].id);
    if (j < i) continue;
    if (cur.indexWhere((c) => c.id == cur[i].id) != i) continue;
    moves.add((plan[i], cur[i]));
    final c = cur.removeAt(j);
    cur.insert(i, c);
  }
  return moves;
}

/// v-ch: نفس فكرة chPlanMoves بس من تحت لفوق (كل حركة بتنزّل قناة لمكان القناة اللي هناك)
/// نقل مجموعة لتحت = عدد حركات قد عدد القنوات بس بدل ما كل اللي في النص يتحرك
List<(StbChannel, StbChannel)> chPlanMovesDown(List<StbChannel> orig, List<StbChannel> plan) {
  final cur = [...orig];
  final moves = <(StbChannel, StbChannel)>[];
  final n = min(plan.length, cur.length);
  for (var i = n - 1; i >= 0; i--) {
    if (cur[i].id == plan[i].id) continue;
    final j = cur.indexWhere((c) => c.id == plan[i].id);
    if (j < 0 || j > i) continue;
    if (cur.indexWhere((c) => c.id == cur[i].id) != i) continue;
    moves.add((plan[i], cur[i]));
    final c = cur.removeAt(j);
    cur.insert(i, c);
  }
  return moves;
}

/// الحركة دي بتنزّل القناة لتحت؟ (حسب الترتيب قبلها)
bool chMoveIsDown(List<StbChannel> cur, (StbChannel, StbChannel) m) => chIdx(cur, m.$1) < chIdx(cur, m.$2);

/// v-ch6: مكان القناة نفسها في القايمة (لو مش لاقيها: أول واحدة بنفس الرقم)
int chIdx(List<StbChannel> l, StbChannel c) {
  final i = l.indexWhere((x) => identical(x, c));
  return i >= 0 ? i : l.indexWhere((x) => x.id == c.id);
}

/// أقل حركات: لفوق بس (المجرّب)، أو لتحت لو أقصر والريسيفر ماقالش إنه مبيعرفش
List<(StbChannel, StbChannel)> chBestMoves(List<StbChannel> orig, List<StbChannel> plan, {bool allowDown = true}) {
  final up = chPlanMoves(orig, plan);
  if (!allowDown) return up;
  final down = chPlanMovesDown(orig, plan);
  return down.length < up.length ? down : up;
}

/// v-ch: انقل القنوات المتحددة (بترتيبها الحالي) بحيث أولها يبقى في المكان رقم [number] (من 1) ورا بعض
List<StbChannel> chBlockMove(List<StbChannel> plan, Set<String> ids, int number) {
  final picked = [for (final c in plan) if (ids.contains(c.id)) c];
  if (picked.isEmpty) return [...plan];
  final rest = [for (final c in plan) if (!ids.contains(c.id)) c];
  final at = (number - 1).clamp(0, rest.length);
  return [...rest.sublist(0, at), ...picked, ...rest.sublist(at)];
}

// ---------- v-ch2: أدوات الاختيار والتعديل الجماعي (حسابات بس — من غير ريسيفر) ----------
/// قناة من غير اسم: فاضية، أو الاسم اللي التطبيق بيحطه «قناة <رقم>»، أو الاسم = رقمها
bool chNoName(StbChannel c) {
  final n = c.name.trim();
  if (n.isEmpty || n == c.id) return true;
  if ('${c.raw['ServiceName'] ?? c.raw['Name'] ?? ''}'.trim().isEmpty) return true;
  return RegExp(r'^(قناة|قمر|channel|ch)\s*\d*$', caseSensitive: false).hasMatch(n);
}

/// القنوات من رقم لرقم (الأرقام اللي ظاهرة، من 1) — لو اتكتبوا بالعكس بيتعدلوا
Set<String> chRangeIds(List<StbChannel> plan, int from, int to) {
  if (plan.isEmpty) return {};
  var a = min(from, to), b = max(from, to);
  a = a.clamp(1, plan.length);
  b = b.clamp(1, plan.length);
  return {for (var i = a - 1; i < b; i++) plan[i].id};
}

const List<String> kChQualityTokens = ['FHD', 'UHD', 'HD', 'SD', '4K'];

/// شيل كلمات زي HD/FHD/SD/4K من الاسم (كلمة لوحدها بس — «HDTV» أو «SHADOW» مبتتلمسش)
String chStripTokens(String name, Iterable<String> tokens) {
  var s = name;
  for (final t in tokens) {
    final e = RegExp.escape(t);
    // (HD) [HD] -HD _HD HD+  أو كلمة لوحدها
    s = s.replaceAll(RegExp('[\\(\\[]\\s*$e\\s*[\\)\\]]', caseSensitive: false), ' ');
    s = s.replaceAll(RegExp('(?<![A-Za-z0-9])[-_.]?$e\\+?(?![A-Za-z0-9])', caseSensitive: false), ' ');
  }
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  s = s.replaceAll(RegExp(r'^[-_.|:\s]+|[-_.|:\s]+$'), '').trim();
  return s;
}

/// بدّل نص بنص (من غير ما يفرق كابيتال وسمول)
String chReplaceText(String name, String find, String repl) {
  if (find.isEmpty) return name;
  final s = name.replaceAll(RegExp(RegExp.escape(find), caseSensitive: false), repl);
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// خطة تغيير الأسامي: بيتخطّى اللي متغيرش أو اللي هيبقى فاضي
List<(StbChannel, String)> chRenamePlan(List<StbChannel> list, String Function(String) fn) {
  final out = <(StbChannel, String)>[];
  for (final c in list) {
    final n = fn(c.name);
    if (n.trim().isEmpty || n == c.name) continue;
    out.add((c, n));
  }
  return out;
}

/// اسم «موحّد» عشان نلاقي المكرر: من غير مسافات زيادة ولا فرق كابيتال، واختياري من غير HD/FHD/SD
String chNormName(String name, {bool ignoreQuality = false}) {
  var s = ignoreQuality ? chStripTokens(name, kChQualityTokens) : name;
  return s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// مجموعات القنوات المكررة (نفس الاسم) بترتيبها في القايمة — كل مجموعة فيها 2 أو أكتر
List<List<StbChannel>> chDuplicateGroups(List<StbChannel> list, {bool ignoreQuality = false}) {
  final g = <String, List<StbChannel>>{};
  for (final c in list) {
    if (chNoName(c)) continue;
    final k = '${c.radio ? 'r' : 't'}|${chNormName(c.name, ignoreQuality: ignoreQuality)}';
    if (k.endsWith('|')) continue;
    (g[k] ??= []).add(c);
  }
  return [for (final v in g.values) if (v.length > 1) v];
}

/// القفل في الريسيفر (1003) بيقلب الحالة — فنبعت بس للقنوات اللي حالتها مختلفة عن المطلوب
List<StbChannel> chLockTargets(List<StbChannel> list, bool lock) => [for (final c in list) if (c.locked != lock) c];

/// ترتيب [got] زي ترتيب [want] (اللي اتمسح من الريسيفر بيتشال، والجديد بيتحط في الآخر)
/// chedit8: الحركة اتطبقت على الريسيفر؟ — القناة المنقولة بقت لازقة في القناة اللي اتنقلت لمكانها
/// (طالعة لفوق: الهدف بقى بعدها • نازلة لتحت: الهدف بقى قبلها). بيتجاهل أي اختلاف في باقي القايمة.
bool chMoveLanded(List<StbChannel> got, StbChannel moved, StbChannel target, {required bool down}) {
  for (var i = 0; i < got.length; i++) {
    if (got[i].id != moved.id || got[i].name != moved.name) continue;
    final nb = down ? i - 1 : i + 1;
    if (nb >= 0 && nb < got.length && got[nb].id == target.id && got[nb].name == target.name) return true;
  }
  return false;
}

List<StbChannel> chReorderLike(List<StbChannel> got, List<StbChannel> want) => chOrderByIds(got, [for (final w in want) w.id]);

// ---------- sortfix: الحركات زي الأول (1005 بـ MoveToPosition = القناة الهدف) ----------
// الدليل النهائي 6 ديسمبر: الطلوع خطوة بيشتغل (zc5j: 241→240 «مطابقة بالظبط»)، والنزول بيشتغل (jake: 236→237).
// الفشل الوحيد المؤكد: نقل قناة لأول القايمة (fl2a: Al-Majd3 من 200 لمكان أول قناة — متغيرتش).
// → أي حركة هدفها index 0 بتتخطط لتحت بس (القنوات اللي فوقها بتنزل لمكانها واحدة ورا التانية).
// → لو أول حركة مااتطبقتش، منوقفش: نعيد التخطيط لتحت بس من القايمة الحقيقية ونكمل.
// → لو ده حصل مرتين للريسيفر ده، كل خططه بعد كده بتبقى لتحت بس (الطلوع مش موثوق فيه هنا).
/// عبّر عن طلوع [m] لمكان [t] بحركات لتحت بس: كل قناة بينهم بتنزل لمكان [m] الحالي، من الأقرب لـ[m] للأبعد
/// (بالترتيب ده القنوات اللي في النص بتحافظ على ترتيبها — العكس كان هيقلبها)
List<(StbChannel, StbChannel)> chDownStepsForUp(List<StbChannel> cur, StbChannel m, StbChannel t) {
  final j = chIdx(cur, m), i = chIdx(cur, t);
  if (i < 0 || j < 0 || j <= i) return [(m, t)];
  final sim = [...cur];
  final steps = <(StbChannel, StbChannel)>[];
  for (var k = j - 1; k >= i; k--) {
    final mid = cur[k];
    steps.add((mid, m));
    final c = sim.removeAt(chIdx(sim, mid));
    sim.insert(chIdx(sim, m) + 1, c); // بتنزل لمكان m: m بتطلع خطوة
  }
  return steps;
}

/// كام مرة احتاج الريسيفر ده خطة لتحت بس بعد ما أول حركة مااتطبقتش
String chUpBadKey(GmClient g) => 'stb_upbad_${g.info?.serial ?? g.host}';
int chUpBadCount(GmClient g) => int.tryParse(Store.p.getString(chUpBadKey(g)) ?? '') ?? 0;

/// التخطيط الآمن: الأقصر (لفوق/لتحت زي الأول)، بس النقل لأول القايمة لتحت بس، ولو الطلوع خذلنا مرتين → كله لتحت بس
List<(StbChannel, StbChannel)> chPlanMovesSafe(GmClient g, List<StbChannel> orig, List<StbChannel> plan) {
  if (chUpBadCount(g) >= 2) return chPlanMovesDown(orig, plan);
  final up = chPlanMoves(orig, plan);
  if (up.any((m) => chIdx(orig, m.$2) == 0)) return chPlanMovesDown(orig, plan); // هدفها أول القايمة
  final down = chPlanMovesDown(orig, plan);
  return down.length < up.length ? down : up;
}

/// الصفحات (100 قناة لكل صفحة FromIndex/ToIndex) اللي بتغطي الأماكن من [lo] لـ[hi] — [total] = عدد القنوات كله
List<(int, int)> chPagesFor(int lo, int hi, int total, {int page = 100}) {
  if (total <= 0 || hi < lo) return [];
  lo = lo.clamp(0, total - 1);
  hi = hi.clamp(0, total - 1);
  return [for (var f = (lo ~/ page) * page; f <= hi; f += page) (f, min(f + page - 1, total - 1))];
}

/// دمج الصفحات اللي اتقرت في القايمة كلها. null = حاجة مش منطقية (عدد غلط / القنوات نفسها اختلفت) → قراية كاملة
List<StbChannel>? chMergePages(List<StbChannel> full, List<((int, int), List<StbChannel>)> pages) {
  if (pages.isEmpty) return null;
  final out = [...full];
  final before = <String, int>{}, after = <String, int>{};
  for (final ((from, to), pg) in pages) {
    if (from < 0 || to >= out.length || pg.length != to - from + 1) return null;
    for (var k = from; k <= to; k++) {
      final key = '${out[k].id}|${out[k].name}';
      before[key] = (before[key] ?? 0) + 1;
    }
    for (final c in pg) {
      final key = '${c.id}|${c.name}';
      after[key] = (after[key] ?? 0) + 1;
    }
  }
  if (!mapEquals(before, after)) return null; // الحركة جوه المدى: نفس القنوات بترتيب تاني
  for (final ((from, to), pg) in pages) {
    out.replaceRange(from, to + 1, pg);
  }
  return out;
}


// ---------- v-ch3: أدوات تحرير القنوات (تنظيف / تعريب / تنسيق / تصنيفات / وصفة) — حسابات بس، كله على الموبايل ----------
// مفيش أي اتصال بالنت هنا: الشغل كله بين الموبايل والريسيفر على شبكة البيت، بالأوامر المعروفة (1001 / 1002 / 1005).

/// اسم موحّد للمقارنة: صغير، من غير تشكيل/تطويل، أ=ا ة=ه ى=ي، الرموز = مسافة
String chKey(String s) => normAr(s).replaceAll('_', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

bool _hasWord(String key, String w) {
  if (w.isEmpty) return false;
  if (RegExp('[\u0600-\u06FF]').hasMatch(w)) return key.contains(w);
  return RegExp('(^|[^a-z0-9])${RegExp.escape(w)}(\$|[^a-z0-9])').hasMatch(key);
}

// ----- تنظيف -----
const List<String> kChTestWords = ['test', 'testing', 'tst', 'service', 'spare', 'demo', 'null', 'dummy', 'temp', 'sample', 'تجربه', 'تجريبي', 'اختبار'];
const List<String> kChAdultWords = ['xxx', 'xx', 'adult', 'adults', 'sex', 'sexy', 'porn', 'erotic', 'erotica', 'playboy', 'hustler', 'babes', 'redlight', 'red light', 'dorcel', 'brazzers', 'nude', 'naked', 'lust', '18+', 'للكبار'];

bool chIsTest(StbChannel c) {
  final k = chKey(c.name);
  if (k.isEmpty) return false;
  if (kChTestWords.any((w) => _hasWord(k, w))) return true;
  return RegExp(r'^(tp|ch|s)\s*\d+$').hasMatch(k);
}

bool chIsAdult(StbChannel c) {
  final raw = c.name.toLowerCase();
  if (raw.contains('18+')) return true;
  final k = chKey(c.name);
  return kChAdultWords.any((w) => w != '18+' && _hasWord(k, w));
}

/// أنواع التنظيف: test / adult / noname / scr
Set<String> chCleanIds(List<StbChannel> list, Set<String> kinds) => {
      for (final c in list)
        if ((kinds.contains('test') && chIsTest(c)) || (kinds.contains('adult') && chIsAdult(c)) || (kinds.contains('noname') && chNoName(c)) || (kinds.contains('scr') && c.scrambled)) c.id
    };

// ----- تعريب تلقائي (قاموس بتاعنا) -----
/// المفتاح بالإنجليزي (بيتطابق بعد chKey) → الاسم بالعربي
const Map<String, String> kChArDict = {
  'mbc 1': 'ام بي سي 1', 'mbc1': 'ام بي سي 1', 'mbc 2': 'ام بي سي 2', 'mbc2': 'ام بي سي 2', 'mbc 3': 'ام بي سي 3', 'mbc3': 'ام بي سي 3',
  'mbc 4': 'ام بي سي 4', 'mbc4': 'ام بي سي 4', 'mbc 5': 'ام بي سي 5', 'mbc5': 'ام بي سي 5', 'mbc action': 'ام بي سي اكشن', 'mbc max': 'ام بي سي ماكس',
  'mbc drama': 'ام بي سي دراما', 'mbc masr': 'ام بي سي مصر', 'mbc masr 2': 'ام بي سي مصر 2', 'mbc masr2': 'ام بي سي مصر 2', 'mbc bollywood': 'ام بي سي بوليود',
  'mbc iraq': 'ام بي سي العراق', 'mbc persia': 'ام بي سي فارسي', 'wanasah': 'وناسة', 'mbc+ drama': 'ام بي سي بلس دراما', 'mbc drama+': 'ام بي سي دراما بلس',
  'al jazeera': 'الجزيرة', 'aljazeera': 'الجزيرة', 'al jazeera mubasher': 'الجزيرة مباشر', 'aljazeera mubasher': 'الجزيرة مباشر', 'al jazeera documentary': 'الجزيرة الوثائقية',
  'jazeera documentary': 'الجزيرة الوثائقية', 'al arabiya': 'العربية', 'alarabiya': 'العربية', 'al arabiya business': 'العربية بيزنس', 'al hadath': 'الحدث', 'alhadath': 'الحدث',
  'sky news arabia': 'سكاي نيوز عربية', 'bbc arabic': 'بي بي سي عربي', 'france 24 arabic': 'فرانس 24 عربي', 'france 24': 'فرانس 24', 'rt arabic': 'روسيا اليوم',
  'al ghad': 'الغد', 'alghad': 'الغد', 'asharq news': 'الشرق للأخبار', 'asharq': 'الشرق', 'al mayadeen': 'الميادين', 'almayadeen': 'الميادين', 'trt arabi': 'تي ار تي عربي',
  'extra news': 'اكسترا نيوز', 'al qahera news': 'القاهرة الإخبارية', 'alqahera news': 'القاهرة الإخبارية', 'cbc': 'سي بي سي', 'cbc drama': 'سي بي سي دراما',
  'cbc sofra': 'سي بي سي سفرة', 'cbc extra': 'سي بي سي اكسترا', 'on': 'اون', 'on e': 'اون', 'on tv': 'اون', 'on drama': 'اون دراما', 'on sport': 'اون سبورت',
  'on sports': 'اون سبورت', 'on time sport': 'اون تايم سبورت', 'on time sports': 'اون تايم سبورت', 'dmc': 'دي ام سي', 'dmc drama': 'دي ام سي دراما', 'dmc sport': 'دي ام سي سبورت',
  'al hayah': 'الحياة', 'alhayah': 'الحياة', 'al hayat': 'الحياة', 'al hayah 2': 'الحياة 2', 'al hayah musalsalat': 'الحياة مسلسلات', 'al nahar': 'النهار', 'alnahar': 'النهار',
  'al nahar drama': 'النهار دراما', 'sada el balad': 'صدى البلد', 'sada elbalad': 'صدى البلد', 'sada al balad': 'صدى البلد', 'sada el balad 2': 'صدى البلد 2',
  'al mehwar': 'المحور', 'almehwar': 'المحور', 'mehwar': 'المحور', 'ten': 'تن', 'ten tv': 'تن', 'al kahera wal nas': 'القاهرة والناس', 'alkahera walnas': 'القاهرة والناس',
  'nile tv': 'النيل الدولية', 'nile news': 'النيل للأخبار', 'nile drama': 'نايل دراما', 'nile sport': 'نايل سبورت', 'nile cinema': 'نايل سينما', 'nile comedy': 'نايل كوميدي',
  'nile life': 'نايل لايف', 'nile culture': 'النيل الثقافية', 'nile family': 'نايل فاميلي', 'egypt 1': 'المصرية الأولى', 'al oula': 'الأولى', 'al masriya': 'المصرية',
  'al masria': 'المصرية', 'channel 1': 'القناة الأولى', 'channel 2': 'القناة الثانية', 'masr el ahly': 'مصر الأهلي', 'al ahly': 'الأهلي', 'al ahly tv': 'قناة الأهلي',
  'zamalek': 'الزمالك', 'zamalek tv': 'قناة الزمالك', 'rotana cinema': 'روتانا سينما', 'rotana cinema masr': 'روتانا سينما مصر', 'rotana classic': 'روتانا كلاسيك',
  'rotana drama': 'روتانا دراما', 'rotana comedy': 'روتانا كوميدي', 'rotana khalijia': 'روتانا خليجية', 'rotana clip': 'روتانا كليب', 'rotana music': 'روتانا موسيقى',
  'rotana aflam': 'روتانا افلام', 'rotana aflam+': 'روتانا افلام بلس', 'rotana kids': 'روتانا كيدز', 'melody aflam': 'ميلودي افلام', 'melody drama': 'ميلودي دراما',
  'melody hits': 'ميلودي هيتس', 'melody classic': 'ميلودي كلاسيك', 'mazzika': 'مزيكا', 'mazzika zoom': 'مزيكا زووم', 'nogoum fm': 'نجوم اف ام', 'aghani aghani': 'اغاني اغاني',
  'zee aflam': 'زي افلام', 'zee alwan': 'زي الوان', 'b4u aflam': 'بي فور يو افلام', 'cima': 'سيما', 'aflam': 'افلام', 'al nas': 'الناس', 'alnas': 'الناس',
  'al rahma': 'الرحمة', 'alrahma': 'الرحمة', 'al majd': 'المجد', 'almajd': 'المجد', 'al majd quran': 'المجد للقرآن', 'iqraa': 'اقرأ', 'iqra': 'اقرأ', 'al resalah': 'الرسالة',
  'alresalah': 'الرسالة', 'al huda': 'الهدى', 'azhari': 'أزهري', 'al azhar': 'الأزهر', 'quran': 'القرآن الكريم', 'quran kareem': 'القرآن الكريم', 'holy quran': 'القرآن الكريم',
  'sunnah': 'السنة النبوية', 'saudi quran': 'السعودية للقرآن', 'saudi sunnah': 'السعودية للسنة', 'makkah': 'مكة', 'madinah': 'المدينة', 'misr quran': 'مصر قرآن كريم',
  'spacetoon': 'سبيستون', 'space toon': 'سبيستون', 'toyor al janah': 'طيور الجنة', 'toyor aljanah': 'طيور الجنة', 'toyor baby': 'طيور بيبي', 'majid': 'ماجد', 'majid kids': 'ماجد',
  'jeem': 'جيم', 'jeem tv': 'جيم', 'baraem': 'براعم', 'karameesh': 'كراميش', 'cartoon network arabic': 'كرتون نتورك بالعربية', 'cn arabia': 'كرتون نتورك بالعربية',
  'mody kids': 'مودي كيدز', 'semsem': 'سمسم', 'koogi': 'كوجي', 'cartoon': 'كرتون', 'bein sports': 'بي ان سبورت', 'bein sport': 'بي ان سبورت', 'bein sports news': 'بي ان سبورت الإخبارية',
  'ssc': 'اس اس سي', 'ssc 1': 'اس اس سي 1', 'ssc 2': 'اس اس سي 2', 'ssc news': 'اس اس سي الإخبارية', 'ksa sports': 'السعودية الرياضية', 'saudi sport': 'السعودية الرياضية',
  'dubai sports': 'دبي الرياضية', 'dubai sport': 'دبي الرياضية', 'abu dhabi sports': 'أبوظبي الرياضية', 'ad sports': 'أبوظبي الرياضية', 'alkass': 'الكأس', 'al kass': 'الكأس',
  'sharjah sports': 'الشارقة الرياضية', 'oman sports': 'عمان الرياضية', 'kuwait sport': 'الكويت الرياضية', 'yas': 'ياس', 'time sport': 'تايم سبورت',
  'national geographic abu dhabi': 'ناشيونال جيوغرافيك أبوظبي', 'nat geo abu dhabi': 'ناشيونال جيوغرافيك أبوظبي', 'nat geo': 'ناشيونال جيوغرافيك', 'national geographic': 'ناشيونال جيوغرافيك',
  'discovery': 'ديسكفري', 'al wathaeqiya': 'الوثائقية', 'dw arabia': 'دويتشه فيله عربية', 'dw arabic': 'دويتشه فيله عربية', 'fatafeat': 'فتافيت', 'samira tv': 'سميرة', 'chef tv': 'شيف',
  'abu dhabi': 'أبوظبي', 'abu dhabi tv': 'أبوظبي', 'dubai': 'دبي', 'dubai tv': 'دبي', 'dubai one': 'دبي ون', 'sama dubai': 'سما دبي', 'noor dubai': 'نور دبي', 'sharjah': 'الشارقة',
  'sharjah tv': 'الشارقة', 'saudi': 'السعودية', 'saudi tv': 'السعودية', 'al saudiya': 'السعودية', 'al ekhbariya': 'الإخبارية', 'kuwait': 'الكويت', 'kuwait tv': 'الكويت',
  'qatar': 'قطر', 'qatar tv': 'قطر', 'oman': 'عمان', 'oman tv': 'عمان', 'bahrain': 'البحرين', 'bahrain tv': 'البحرين', 'jordan': 'الأردن', 'jordan tv': 'الأردن', 'roya': 'رؤيا',
  'roya tv': 'رؤيا', 'iraqia': 'العراقية', 'al iraqiya': 'العراقية', 'al sharqiya': 'الشرقية', 'syria': 'السورية', 'syria tv': 'السورية', 'lbc': 'ال بي سي', 'mtv lebanon': 'ام تي في لبنان',
  'al jadeed': 'الجديد', 'aljadeed': 'الجديد', 'libya': 'ليبيا', 'al wataniya': 'الوطنية', 'tunisia': 'تونس', 'algeria': 'الجزائر', 'el bilad': 'البلاد', 'al aoula': 'الأولى',
  '2m': 'دوزيم', 'sudan': 'السودان', 'sudan tv': 'السودان', 'yemen': 'اليمن', 'yemen tv': 'اليمن', 'palestine': 'فلسطين', 'palestine tv': 'فلسطين', 'al aqsa': 'الأقصى',
  'mbc 3 kids': 'ام بي سي 3', 'al kahera': 'القاهرة', 'al qahera': 'القاهرة', 'el sharq': 'الشرق', 'watan': 'وطن', 'mekameleen': 'مكملين', 'al araby': 'العربي', 'al araby 2': 'العربي 2',
};

/// الكلام اللي يتساب آخر الاسم زي ما هو بعد التعريب (HD، +1 …)
final RegExp _chArTail = RegExp(r'^(\s+(hd|fhd|uhd|sd|4k|tv|\+\d|\+|\d))*$');

/// القاموس الفعلي = بتاعنا + تعديلات أحمد (قيمة فاضية = اتمسح)
Map<String, String> chArDictMerge(Map<String, String> user) {
  final m = <String, String>{for (final e in kChArDict.entries) chKey(e.key): e.value};
  user.forEach((k, v) {
    final kk = chKey(k);
    if (kk.isEmpty) return;
    if (v.trim().isEmpty) {
      m.remove(kk);
    } else {
      m[kk] = v.trim();
    }
  });
  return m;
}

/// الاسم بالعربي لو الاسم كله (أو الاسم + HD/+1 في الآخر) موجود في القاموس، وإلا null
String? chArabize(String name, Map<String, String> dict) {
  if (RegExp('[\u0600-\u06FF]').hasMatch(name)) return null; // عربي أصلاً
  final k = chKey(name);
  if (k.isEmpty) return null;
  final keys = dict.keys.where((d) => d.isNotEmpty && (k == d || k.startsWith('$d '))).toList()..sort((a, b) => b.length.compareTo(a.length));
  for (final d in keys) {
    final rest = k.substring(d.length);
    if (!_chArTail.hasMatch(rest)) continue;
    // نرجّع الذيل بنفس شكله في الاسم الأصلي (HD مش hd)
    final words = name.trim().split(RegExp(r'\s+'));
    final tailN = rest.trim().isEmpty ? 0 : rest.trim().split(' ').length;
    final tail = tailN == 0 ? '' : ' ${words.sublist(max(0, words.length - tailN)).join(' ')}';
    return '${dict[d]}$tail';
  }
  return null;
}

// ----- تنسيق الأسامي -----
class ChFmtOpts {
  final bool removeTatweel, titleCase, even;
  final int maxLen;
  const ChFmtOpts({this.removeTatweel = true, this.titleCase = false, this.even = false, this.maxLen = 20});
  Map<String, dynamic> toJson() => {'t': removeTatweel, 'c': titleCase, 'e': even, 'm': maxLen};
  static ChFmtOpts fromJson(dynamic j) => j is Map ? ChFmtOpts(removeTatweel: j['t'] != false, titleCase: j['c'] == true, even: j['e'] == true, maxLen: (j['m'] is int ? j['m'] as int : 20).clamp(8, 40)) : const ChFmtOpts();
}

/// تنظيف الاسم: حروف تحكم ومسافات زيادة ورموز في الأول والآخر وتكرار رموز
String chCleanName(String name, ChFmtOpts o) {
  var s = name.replaceAll(RegExp('[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]'), '');
  if (o.removeTatweel) s = s.replaceAll('\u0640', '');
  s = s.replaceAll(RegExp(r'[*#~^`|]+'), ' ');
  s = s.replaceAllMapped(RegExp(r'([-_.:])\1+'), (m) => m[1]!);
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  s = s.replaceAll(RegExp(r'^[-_.:,\s]+|[-_.:,\s]+$'), '').trim();
  s = s.replaceAll(RegExp(r'\(\s+'), '(').replaceAll(RegExp(r'\s+\)'), ')');
  if (o.titleCase) {
    s = s.split(' ').map((w) => RegExp(r'^[a-z][a-z]+$').hasMatch(w) ? '${w[0].toUpperCase()}${w.substring(1)}' : w).join(' ');
  }
  return s;
}

const String _arNoJoinAfter = 'اأإآٱدذرزوؤةءى';

/// يطوّل الاسم العربي بالتطويل (ـ) لحد [target] حرف — بس بين حرفين بيتوصلوا جوه نفس الكلمة
String chTatweelPad(String name, int target) {
  if (name.length >= target || !RegExp('[\u0621-\u064A]').hasMatch(name)) return name;
  bool isAr(String ch) => RegExp('[\u0621-\u064A]').hasMatch(ch);
  final slots = <int>[];
  for (var i = 0; i < name.length - 1; i++) {
    if (isAr(name[i]) && isAr(name[i + 1]) && !_arNoJoinAfter.contains(name[i]) && name[i + 1] != 'ء') slots.add(i);
  }
  if (slots.isEmpty) return name;
  final add = List<int>.filled(name.length, 0);
  var need = target - name.length;
  var k = 0;
  while (need > 0) {
    add[slots[k % slots.length]]++;
    need--;
    k++;
  }
  final b = StringBuffer();
  for (var i = 0; i < name.length; i++) {
    b.write(name[i]);
    if (add[i] > 0) b.write('\u0640' * add[i]);
  }
  return b.toString();
}

/// خطة التنسيق: لو «تساوي الأطوال» شغال، الأسامي العربي بتتطول لأطول اسم عربي (بحد أقصى maxLen)
List<(StbChannel, String)> chFormatPlan(List<StbChannel> list, ChFmtOpts o, {Map<String, String>? pre}) {
  final cleaned = {for (final c in list) c.id: chCleanName(pre?[c.id] ?? c.name, o)};
  var target = 0;
  if (o.even) {
    for (final c in list) {
      final n = cleaned[c.id]!;
      if (RegExp('[\u0621-\u064A]').hasMatch(n) && n.length <= o.maxLen) target = max(target, n.length);
    }
  }
  final out = <(StbChannel, String)>[];
  for (final c in list) {
    var n = cleaned[c.id]!;
    if (o.even && target > 0) n = chTatweelPad(n, target);
    if (n.trim().isEmpty || n == c.name) continue;
    out.add((c, n));
  }
  return out;
}

// ----- ترتيب بالتصنيفات -----
class ChSatRow {
  final StbSat? sat;
  final int pos, n, other;
  const ChSatRow(this.sat, this.pos, this.n, this.other);
}

/// صفوف صفحة الأقمار بلفّة واحدة على القنوات: كل أقمار الريسيفر/الملف بترتيبها، وبعدهم أي رقم قمر مش معروف، و«من غير قمر» في الآخر
List<ChSatRow> chSatRows(List<StbChannel> all, bool radio, List<StbSat> sats) {
  final n = <int, int>{}, o = <int, int>{};
  var noSat = 0, noSatO = 0;
  for (final c in all) {
    final s = gmSatOf(c.id);
    final mine = c.radio == radio;
    if (s == null) {
      mine ? noSat++ : noSatO++;
    } else {
      final m = mine ? n : o;
      m[s] = (m[s] ?? 0) + 1;
    }
  }
  final known = {for (final s in sats) s.index};
  final extra = {...n.keys, ...o.keys}.where((k) => !known.contains(k)).toList()..sort();
  return [
    for (var i = 0; i < sats.length; i++) ChSatRow(sats[i], i, n[sats[i].index] ?? 0, o[sats[i].index] ?? 0),
    for (final k in extra) ChSatRow(StbSat(k, 'قمر ${k + 1}', 0, 0), -1, n[k] ?? 0, o[k] ?? 0),
    if (noSat + noSatO > 0) ChSatRow(null, -1, noSat, noSatO),
  ];
}

/// القايمة [got] بترتيب الأرقام [ids] (اللي مش موجود بيتشال، واللي مش في [ids] في الآخر بترتيبه)
List<StbChannel> chOrderByIds(List<StbChannel> got, List<String> ids) {
  // chedit6: في قنوات بنفس الرقم على الريسيفر (5 أزواج في ملف أحمد) → طابور لكل رقم: كل نسخة بتتاخد مرة، ومفيش قناة بتضيع
  final q = <String, List<StbChannel>>{};
  for (final c in got) {
    (q[c.id] ??= []).add(c);
  }
  final used = Set<StbChannel>.identity();
  final out = <StbChannel>[];
  for (final id in ids) {
    final l = q[id];
    if (l == null || l.isEmpty) continue;
    final c = l.removeAt(0);
    used.add(c);
    out.add(c);
  }
  return [...out, for (final c in got) if (!used.contains(c)) c];
}

/// chedit6: «قارن بملف قنوات» على الريسيفر نفسه — قنوات الريسيفر ↔ ملف (من ريسيفر تاني أو نسخة قديمة).
/// 1) نفس الرقم ونفس الاسم  2) نفس الرقم (بالترتيب)  3) نفس الاسم لو مش متكرر في الناحيتين
Map<StbChannel, ChApplyCh> chMatchRxFile(List<StbChannel> rx, List<ChApplyCh> file) {
  String base(String id) => id.contains('~') ? id.substring(0, id.indexOf('~')) : id;
  String k(bool r, String id) => '${r ? 1 : 0}|${base(id)}';
  final out = Map<StbChannel, ChApplyCh>.identity();
  final usedF = Set<ChApplyCh>.identity();
  final byId = <String, List<ChApplyCh>>{};
  for (final p in file) {
    (byId[k(p.radio, p.id)] ??= []).add(p);
  }
  for (final c in rx) {
    for (final p in byId[k(c.radio, c.id)] ?? const <ChApplyCh>[]) {
      if (!usedF.contains(p) && _chApplyKey(p.name) == _chApplyKey(c.name)) {
        out[c] = p;
        usedF.add(p);
        break;
      }
    }
  }
  for (final c in rx) {
    if (out.containsKey(c)) continue;
    for (final p in byId[k(c.radio, c.id)] ?? const <ChApplyCh>[]) {
      if (!usedF.contains(p)) {
        out[c] = p;
        usedF.add(p);
        break;
      }
    }
  }
  final fc = <String, int>{}, rc = <String, int>{};
  final fBy = <String, ChApplyCh>{};
  for (final p in file) {
    if (usedF.contains(p)) continue;
    final x = '${p.radio ? 1 : 0}|${_chApplyKey(p.name)}';
    fc[x] = (fc[x] ?? 0) + 1;
    fBy[x] = p;
  }
  for (final c in rx) {
    if (out.containsKey(c)) continue;
    final x = '${c.radio ? 1 : 0}|${_chApplyKey(c.name)}';
    rc[x] = (rc[x] ?? 0) + 1;
  }
  for (final c in rx) {
    if (out.containsKey(c) || _chApplyKey(c.name).isEmpty) continue;
    final x = '${c.radio ? 1 : 0}|${_chApplyKey(c.name)}';
    if (fc[x] == 1 && rc[x] == 1) {
      out[c] = fBy[x]!;
      usedF.add(fBy[x]!);
    }
  }
  return out;
}

/// ترتيب [list] زي الملف: المتطابق بترتيبه في الملف، والباقي في الآخر بترتيبه الحالي
List<StbChannel> chOrderLikeFile(List<StbChannel> list, Map<StbChannel, ChApplyCh> m, List<ChApplyCh> file) {
  final pos = Map<ChApplyCh, int>.identity();
  for (var i = 0; i < file.length; i++) {
    pos[file[i]] = i;
  }
  final hit = [for (final c in list) if (m[c] != null && pos[m[c]] != null) c];
  hit.sort((a, b) => pos[m[a]]!.compareTo(pos[m[b]]!));
  final hs = Set<StbChannel>.identity()..addAll(hit);
  return [...hit, for (final c in list) if (!hs.contains(c)) c];
}

/// الحاجات اللي بالملف والفلاشة بس (مفيش أمر شبكة معروف في G-MScreen — مش هنجرب أوامر ممكن تبوّظ الريسيفر)
const String kChFileOnlyNote = 'تغيير اسم/ترتيب الأقمار والترددات بالملف والفلاشة بس — الريسيفر مش بيقبله بالشبكة';

Future<void> chFileOnlyDialog(BuildContext context, String what, {String? note}) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(what),
      content: Text('${note ?? kChFileOnlyNote}.\n\nG-MScreen مفيهوش أمر بالشبكة لده (الريسيفر بيدّي قايمة الأقمار والترددات للقراية بس)، ومش هنجرب أوامر مش معروفة على الريسيفر بتاعك.\n\nالطريقة: طلّع ملف القنوات على فلاشة ← عدّله في «تعديل ملف القنوات» ← حمّله تاني على الريسيفر.', style: const TextStyle(fontSize: 13, height: 1.5)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('تمام')),
        FilledButton.icon(onPressed: () => Navigator.pop(d, true), icon: const Icon(Icons.usb_rounded, size: 18), label: const Text('افتح تعديل ملف القنوات')),
      ],
    ),
  );
  if (go == true && context.mounted) await Navigator.push(context, MaterialPageRoute(builder: (_) => const ChFileScreen()));
}

/// قناة من ملف القنوات: [id] و[name] زي ما كانوا في الملف الأصلي (قبل التعديل) — دول اللي بنطابق بيهم الريسيفر
Future<String?> satRenameDialog(BuildContext context, StbSat sat, String current) async {
  final c = TextEditingController(text: current);
  return showDialog<String>(
    context: context,
    builder: (c2) => AlertDialog(
      title: Text('سمّي «${sat.name}»'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: c, autofocus: true, decoration: const InputDecoration(hintText: 'اسم القمر في التطبيق')),
        const SizedBox(height: 10),
        const Text('الاسم ده في التطبيق بس — على التلفزيون هيفضل القديم', style: TextStyle(fontSize: 12, color: kMuted)),
      ]),
      actions: [
        if (current != sat.name) TextButton(onPressed: () => Navigator.pop(c2, ''), child: const Text('رجّع الاسم الأصلي')),
        TextButton(onPressed: () => Navigator.pop(c2), child: const Text('إلغاء')),
        FilledButton(
            onPressed: () {
              final v = c.text.trim();
              Navigator.pop(c2, v.isEmpty ? null : v);
            },
            child: const Text('حفظ')),
      ],
    ),
  );
}
class SectionTitle extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.icon, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Row(children: [
          if (icon != null) ...[Icon(icon, size: 18, color: kGold), const SizedBox(width: 6)],
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white70))),
          if (trailing != null) trailing!,
        ]),
      );
}

/// شكل "مفيش حاجة هنا" بأيقونة كبيرة
class StbSaved {
  String name, ip, sn, model;
  /// v-ch: الاسم اتعمل لوحده (مش اسم كتبه بإيده) → بيتعرض باسم الريسيفر الحقيقي
  bool auto;
  StbSaved(this.name, this.ip, this.sn, this.model, {this.auto = true});
  Map<String, dynamic> toJson() => {'n': name, 'ip': ip, 'sn': sn, 'm': model, 'a': auto};
  static StbSaved fromJson(Map m) {
    final n = '${m['n'] ?? ''}';
    // النسخ القديمة مكانش فيها 'a': «ريسيفر 1/2» أو فاضي = اسم اتعمل لوحده
    final a = m['a'] is bool ? m['a'] as bool : stbIsAutoName(n);
    return StbSaved(n, '${m['ip'] ?? ''}', '${m['sn'] ?? ''}', '${m['m'] ?? ''}', auto: a);
  }
}

/// v-ch: «ريسيفر 1» / «ريسيفر ٢» / فاضي = اسم اتعمل لوحده
bool stbIsAutoName(String n) => RegExp(r'^\s*(ريسيفر|رسيفر)\s*[0-9٠-٩]*\s*$').hasMatch(n) || n.trim().isEmpty;

/// v-ch: اسم الريسيفر الحقيقي (الموديل اللي بيرجّعه زي «H8 mini XR»). لو ريسيفر تاني بنفس الموديل
/// يتزوّد آخر رقم في العنوان «H8 mini XR (.107)». لو مفيش موديل يفضل «ريسيفر N»
String stbAutoName(String model, String ip, List<String> otherModels, int n) {
  final m = model.trim();
  if (m.isEmpty) return 'ريسيفر $n';
  final dup = otherModels.any((o) => o.trim().toLowerCase() == m.toLowerCase());
  if (!dup) return m;
  final oct = ip.contains('.') ? ip.split('.').last : '';
  return oct.isEmpty ? m : '$m (.$oct)';
}

// ---------- chapply: اتصال تلقائي بآخر ريسيفر ----------
/// بيزيد كل ما تبويب الريسيفر يتفتح
final ValueNotifier<int> kRxTabOpened = ValueNotifier<int>(0);

String normAr(String s) {
  var t = s.toLowerCase();
  t = t.replaceAll(RegExp('[\u064B-\u0652\u0640]'), ''); // تشكيل وتطويل
  t = t.replaceAll(RegExp('[أإآٱ]'), 'ا').replaceAll('ة', 'ه').replaceAll('ى', 'ي').replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
  const ind = '٠١٢٣٤٥٦٧٨٩', per = '۰۱۲۳۴۵۶۷۸۹';
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ind[i], '$i').replaceAll(per[i], '$i');
  }
  t = t.replaceAll(RegExp(r'[^\w\s\u0600-\u06FF]'), ' ');
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}
String normMac(String m) {
  final hex = m.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').toUpperCase();
  if (hex.length != 12) return m.toUpperCase();
  return List.generate(6, (i) => hex.substring(i * 2, i * 2 + 2)).join(':');
}
bool isIpv4(String s) {
  final p = s.trim().split('.');
  if (p.length != 4) return false;
  for (final x in p) {
    if (x.isEmpty || x.length > 3 || !RegExp(r'^\d+$').hasMatch(x)) return false;
    final n = int.parse(x);
    if (n > 255) return false;
    if (x.length > 1 && x.startsWith('0')) return false;
  }
  return p.first != '0';
}
bool isBadHostName(String? s) {
  final t = (s ?? '').trim().toLowerCase();
  if (t.isEmpty) return true;
  const bad = {'--', '-', '*', '?', 'unknown', 'null', '(null)', 'none', 'n/a', 'localhost', 'anonymous', 'android', 'espressif'};
  if (bad.contains(t)) return true;
  if (RegExp(r'^[-*_.\s]+$').hasMatch(t)) return true;
  if (RegExp(r'^\d{1,3}([.-]\d{1,3}){3}$').hasMatch(t)) return true; // عنوان IP مش اسم
  if (RegExp(r'^([0-9a-f]{2}[:-]){5}[0-9a-f]{2}$').hasMatch(t)) return true; // MAC مش اسم
  return false;
}
final RegExp kMacRe = RegExp(r'\b([0-9A-Fa-f]{2}[:\-]){5}[0-9A-Fa-f]{2}\b|\b[0-9A-Fa-f]{12}\b');



List<ChApplyCh> chfApplyList(ChFDoc d) => [
      for (final p in [...d.tv, ...d.radio]) ChApplyCh(p.uid, d.idOf(p), d.nameOf(p), p.radio, lock: d.flagOf(p, 'Lock')),
    ];



String chBackupName(StbInfo? i, String ext) {
  final n = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final model = (i?.model ?? 'receiver').replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
  return 'a2r-channels-$model-${n.year}${two(n.month)}${two(n.day)}-${two(n.hour)}${two(n.minute)}.$ext';
}

String chJson(List<StbChannel> list, StbInfo? i) => const JsonEncoder.withIndent('  ').convert({
      'app': 'A2R Home',
      'saved': DateTime.now().toIso8601String(),
      'model': i?.model ?? '',
      'serial': i?.serial ?? '',
      'count': list.length,
      'channels': [
        for (var k = 0; k < list.length; k++) {'pos': k + 1, 'id': list[k].id, 'name': list[k].name, 'radio': list[k].radio, 'index': list[k].index, 'raw': list[k].raw}
      ],
    });

String chCsv(List<StbChannel> list) {
  String q(String s) => '"${s.replaceAll('"', '""')}"';
  final b = StringBuffer('\uFEFFpos,id,name,type,hd,scrambled,locked\n');
  for (var k = 0; k < list.length; k++) {
    final c = list[k];
    b.writeln('${k + 1},${q(c.id)},${q(c.name)},${c.radio ? 'radio' : 'tv'},${c.hd ? 1 : 0},${c.scrambled ? 1 : 0},${c.locked ? 1 : 0}');
  }
  return b.toString();
}

String _stripNoise(String s) => normAr(s).replaceAll(_noiseWords, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

/// v12: كلمات الأرقام (عربي ونطق إنجليزي بالعربي) لو جت بعد اسم: «دريم واحد» → «دريم 1»
Map<String, String> _tailNums = {
  'واحد': '1', 'واحده': '1', 'وان': '1', 'اتنين': '2', 'اثنين': '2', 'تو': '2', 'تلاته': '3', 'ثلاثه': '3', 'ثري': '3', 'تري': '3',
  'اربعه': '4', 'فور': '4', 'خمسه': '5', 'فايف': '5', 'سته': '6', 'سيكس': '6', 'سبعه': '7', 'تمانيه': '8', 'تسعه': '9',
};

final RegExp _noiseWords = RegExp(r'\b(hd|sd|fhd|uhd|tv|channel)\b');

bool listEquals<T>(List<T>? a, List<T>? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null || a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) { if (a[i] != b[i]) return false; }
  return true;
}

bool mapEquals<K, V>(Map<K, V>? a, Map<K, V>? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null || a.length != b.length) return false;
  for (final k in a.keys) { if (!b.containsKey(k) || b[k] != a[k]) return false; }
  return true;
}

class Badge2 extends StatelessWidget {
  final String text;
  const Badge2(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: kSurface2, borderRadius: BorderRadius.circular(6)),
        child: Text(text, style: const TextStyle(fontSize: 9.5, color: kMuted)),
      );
}

// منظم القنوات من A2R Home: ChannelOrganizerPage + القواميس والتصنيفات + ChEditStore.
class ChCat {
  final String name;
  final List<String> words;
  const ChCat(this.name, this.words);
  Map<String, dynamic> toJson() => {'n': name, 'w': words};
  static ChCat? fromJson(dynamic j) {
    if (j is! Map || '${j['n'] ?? ''}'.trim().isEmpty) return null;
    return ChCat('${j['n']}'.trim(), [for (final w in (j['w'] is List ? j['w'] as List : const [])) if ('$w'.trim().isNotEmpty) '$w'.trim()]);
  }
}

const List<ChCat> kChDefaultCats = [
  ChCat('قرآن / ديني', ['quran', 'قران', 'قرآن', 'sunnah', 'السنه', 'iqraa', 'iqra', 'اقرا', 'majd', 'المجد', 'resalah', 'الرساله', 'huda', 'الهدي', 'azhari', 'ازهري', 'azhar', 'الازهر', 'makkah', 'مكه', 'madinah', 'المدينه', 'islam', 'اسلام', 'al nas', 'الناس', 'rahma', 'الرحمه', 'ديني']),
  ChCat('أخبار', ['news', 'اخبار', 'الاخباريه', 'jazeera', 'الجزيره', 'arabiya', 'العربيه', 'hadath', 'الحدث', 'bbc', 'france 24', 'فرانس', 'rt arabic', 'cnn', 'ghad', 'الغد', 'asharq', 'الشرق', 'mayadeen', 'الميادين', 'ekhbariya', 'mubasher', 'مباشر', 'extra news', 'qahera news']),
  ChCat('أطفال', ['kids', 'kid', 'اطفال', 'cartoon', 'كرتون', 'spacetoon', 'space toon', 'سبيستون', 'سبيس تون', 'toyor', 'طيور', 'jeem', 'majid', 'ماجد', 'baraem', 'براعم', 'karameesh', 'كراميش', 'mbc 3', 'mbc3', 'nickelodeon', 'nick', 'disney', 'cn arabia', 'semsem', 'سمسم', 'koogi', 'baby', 'بيبي']),
  ChCat('رياضة', ['sport', 'sports', 'رياضه', 'الرياضيه', 'سبورت', 'bein', 'ssc', 'kass', 'الكاس', 'koora', 'كوره', 'ahly', 'الاهلي', 'zamalek', 'الزمالك', 'yas', 'goal', 'ملاعب']),
  ChCat('دراما / مسلسلات', ['drama', 'دراما', 'series', 'مسلسلات', 'musalsalat', 'hekayat', 'حكايات', 'alwan', 'الوان', 'mbc 4', 'mbc4', 'wanasah', 'وناسه', 'turk', 'تركي', 'novela']),
  ChCat('أفلام', ['movie', 'movies', 'film', 'films', 'افلام', 'فيلم', 'cinema', 'سينما', 'cima', 'سيما', 'aflam', 'action', 'اكشن', 'mbc 2', 'mbc2', 'mbc max', 'box office', 'comedy', 'كوميدي', 'classic', 'كلاسيك']),
  ChCat('أغاني', ['music', 'موسيقي', 'اغاني', 'aghani', 'songs', 'song', 'mazzika', 'مزيكا', 'clip', 'كليب', 'hits', 'هيتس', 'tarab', 'طرب', 'fm', 'mawwal', 'موال', 'shaabi', 'شعبي', 'nogoum', 'نجوم']),
  ChCat('وثائقي', ['documentary', 'وثائقي', 'الوثائقيه', 'wathaeq', 'geographic', 'nat geo', 'ناشيونال', 'discovery', 'ديسكفري', 'history', 'animal', 'planet', 'science', 'علوم', 'cultur', 'الثقافيه']),
  ChCat('طبخ', ['cooking', 'cook', 'طبخ', 'food', 'fatafeat', 'فتافيت', 'chef', 'شيف', 'sofra', 'سفره', 'matbakh', 'مطبخ', 'samira', 'سميره']),
  ChCat('عام', ['mbc 1', 'mbc1', 'mbc masr', 'cbc', 'dmc', 'on e', 'hayah', 'hayat', 'الحياه', 'nahar', 'النهار', 'sada', 'صدي البلد', 'mehwar', 'المحور', 'ten', 'nile', 'النيل', 'نايل', 'masriya', 'المصريه', 'rotana', 'روتانا', 'dubai', 'دبي', 'abu dhabi', 'ابوظبي', 'saudi', 'السعوديه', 'tv']),
];

/// التصنيف بتاع الاسم: أطول كلمة بتطابق تكسب، ولو متساويين الأقدم في القايمة. -1 = مالوش تصنيف
int chCatOf(String name, List<ChCat> cats) {
  final k = chKey(name);
  if (k.isEmpty) return -1;
  var best = -1, bestLen = 0;
  for (var i = 0; i < cats.length; i++) {
    for (final w in cats[i].words) {
      final ww = chKey(w);
      if (ww.length > bestLen && _hasWord(k, ww)) {
        best = i;
        bestLen = ww.length;
      }
    }
  }
  return best;
}

/// يرتّب [scope] بس (لو null = كل القايمة) جوه الأماكن اللي هما فيها، والباقي مكانه ثابت
List<StbChannel> chReorderScope(List<StbChannel> plan, Set<String>? scope, List<StbChannel> Function(List<StbChannel>) sorter) {
  if (scope == null) return sorter([...plan]);
  final picked = [for (final c in plan) if (scope.contains(c.id)) c];
  final sorted = sorter(picked);
  var k = 0;
  return [for (final c in plan) scope.contains(c.id) ? sorted[k++] : c];
}

/// ترتيب بالتصنيفات: حسب ترتيب التصنيفات، واللي مالوش تصنيف في الآخر — وجوه كل تصنيف الترتيب القديم زي ما هو
List<StbChannel> chSortByCats(List<StbChannel> list, List<ChCat> cats, {Map<String, String>? names}) {
  final pos = {for (var i = 0; i < list.length; i++) list[i].id: i};
  int g(StbChannel c) {
    final x = chCatOf(names?[c.id] ?? c.name, cats);
    return x < 0 ? cats.length : x;
  }

  final gs = {for (final c in list) c.id: g(c)};
  final out = [...list]..sort((a, b) {
      final d = gs[a.id]!.compareTo(gs[b.id]!);
      return d != 0 ? d : pos[a.id]!.compareTo(pos[b.id]!);
    });
  return out;
}

/// ترتيب حسب القمر: بترتيب الأقمار في الريسيفر (طلب 22)، ولو مش معروف بترتيب رقم القمر. اللي مالهاش قمر في الآخر
List<StbChannel> chSortBySat(List<StbChannel> list, List<StbSat> sats) {
  final rank = {for (var i = 0; i < sats.length; i++) sats[i].index: i};
  final pos = {for (var i = 0; i < list.length; i++) list[i].id: i};
  int r(StbChannel c) {
    final s = gmSatOf(c.id);
    if (s == null) return 1 << 30;
    return rank[s] ?? (100000 + s);
  }

  final out = [...list]..sort((a, b) {
      final d = r(a).compareTo(r(b));
      return d != 0 ? d : pos[a.id]!.compareTo(pos[b.id]!);
    });
  return out;
}

// ----- حركات صغيرة -----
/// كل قناة متحددة تطلع خطوة لفوق (لو اللي فوقها مش متحددة)
List<StbChannel> chStepUp(List<StbChannel> plan, Set<String> ids) {
  final out = [...plan];
  for (var i = 1; i < out.length; i++) {
    if (ids.contains(out[i].id) && !ids.contains(out[i - 1].id)) {
      final t = out[i - 1];
      out[i - 1] = out[i];
      out[i] = t;
    }
  }
  return out;
}

/// كل قناة متحددة تنزل خطوة لتحت (لو اللي تحتها مش متحددة)
List<StbChannel> chStepDown(List<StbChannel> plan, Set<String> ids) {
  final out = [...plan];
  for (var i = out.length - 2; i >= 0; i--) {
    if (ids.contains(out[i].id) && !ids.contains(out[i + 1].id)) {
      final t = out[i + 1];
      out[i + 1] = out[i];
      out[i] = t;
    }
  }
  return out;
}

/// المتحدد لآخر القايمة (ورا بعض بنفس ترتيبهم)
List<StbChannel> chMoveBottom(List<StbChannel> plan, Set<String> ids) => chBlockMove(plan, ids, plan.length - plan.where((c) => ids.contains(c.id)).length + 1);

/// تقدير وقت الحركات (تقريبي): حوالي نص ثانية للحركة
String chMovesEta(int moves) {
  if (moves <= 0) return '';
  final sec = (moves * 0.5).round();
  if (sec < 60) return 'أقل من دقيقة';
  final m = (sec / 60).ceil();
  return 'حوالي $m دقيقة (تقدير)';
}

// ---------- v-ch5: كل قمر لوحده + تطبيق الملف على الريسيفر (حسابات بس — من غير ريسيفر) ----------
/// ترتيب جوه قمر واحد: القنوات اللي في [ids] بتتبدل بين أماكنها بس، وأي قناة تانية مكانها ثابت.
/// لو [f] رجّعت قنوات مختلفة (زيادة/ناقصة) الخطة بترجع زي ما هي.
List<StbChannel> chPermuteWithin(List<StbChannel> plan, Set<String> ids, List<StbChannel> Function(List<StbChannel>) f) {
  final picked = [for (final c in plan) if (ids.contains(c.id)) c];
  final out = f([...picked]);
  // v-ch6: بالقناة نفسها مش بالرقم — الريسيفر فيه قنوات بنفس الرقم (5 أزواج في H8 بتاعه)، وكان أي قمر فيه
  // زوج منهم (نايل سات مثلاً) الترتيب جواه بيرجع زي ما هو من غير ما حاجة تتغير
  final want = Set<StbChannel>.identity()..addAll(picked);
  final got = Set<StbChannel>.identity()..addAll(out);
  if (out.length != picked.length || got.length != want.length || !got.every(want.contains)) return [...plan];
  var k = 0;
  return [for (final c in plan) ids.contains(c.id) ? out[k++] : c];
}

/// صف في صفحة الأقمار: القمر (null = من غير قمر)، مكانه في قايمة الأقمار (-1 لو مش فيها)، عدد قنواته هنا + في النوع التاني

class ChSaved {
  final int at;
  final List<StbChannel> list;
  final List<StbSat> sats;
  const ChSaved(this.at, this.list, this.sats);
}


class ChListCache {
  static String? dirOverride; // للاختبار
  static Future<File> _f(String key) async {
    final d = dirOverride ?? (await getApplicationSupportDirectory()).path;
    final safe = key.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
    return File('$d/stb_chlist_${safe.isEmpty ? 'x' : safe}.json');
  }

  static Map<String, dynamic> toJson(int at, List<StbChannel> l, List<StbSat> sats) => {
        'v': 1,
        't': at,
        'sats': [for (final x in sats) {'i': x.index, 'n': x.name, 'a': x.angle, 'd': x.dir}],
        'ch': [for (final c in l) {'i': c.id, 'n': c.name, 'r': c.radio ? 1 : 0, 'x': c.index, 'raw': c.raw}],
      };

  static ChSaved? fromJson(dynamic m) {
    if (m is! Map || m['v'] != 1 || m['ch'] is! List) return null;
    final sats = <StbSat>[
      for (final e in (m['sats'] as List? ?? const []))
        if (e is Map) StbSat((e['i'] as num?)?.toInt() ?? 0, '${e['n'] ?? ''}', (e['a'] as num?)?.toInt() ?? 0, (e['d'] as num?)?.toInt() ?? 0),
    ];
    final l = <StbChannel>[
      for (final e in m['ch'] as List)
        if (e is Map && e['i'] != null)
          StbChannel('${e['i']}', '${e['n'] ?? ''}', e['r'] == 1, (e['x'] as num?)?.toInt() ?? 0, e['raw'] is Map ? Map<String, dynamic>.from(e['raw'] as Map) : <String, dynamic>{}),
    ];
    return ChSaved((m['t'] as num?)?.toInt() ?? 0, l, sats);
  }

  static Future<void> save(String key, List<StbChannel> l, List<StbSat> sats, {int? at}) async {
    if (key.isEmpty || l.isEmpty) return;
    try {
      final f = await _f(key);
      final txt = jsonEncode(toJson(at ?? DateTime.now().millisecondsSinceEpoch, l, sats));
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(txt, flush: true);
      await tmp.rename(f.path);
    } catch (e) {
      AppLog.add('STB', 'حفظ نسخة القنوات على الموبايل ✗ $e');
    }
  }

  static Future<ChSaved?> load(String key) async {
    if (key.isEmpty) return null;
    try {
      final f = await _f(key);
      if (!await f.exists()) return null;
      return fromJson(jsonDecode(await f.readAsString()));
    } catch (e) {
      AppLog.add('STB', 'قراية نسخة القنوات المحفوظة ✗ $e');
      return null;
    }
  }

  /// القمر اللي اخترته للريسيفر ده: null = لسه ماخترتش، -1 = كل الأقمار
  static int? satSel(String key) => Store.p.getInt('stb_satsel_$key');
  static Future<void> setSat(String key, int i) => Store.p.setInt('stb_satsel_$key', i);
}

// ----- التخزين على الموبايل (مفيش نت) -----

class ChEditStore {
  static Map<String, String> userDict() {
    try {
      return Map<String, String>.from((jsonDecode(Store.p.getString('ch_ar_dict') ?? '{}') as Map).map((k, v) => MapEntry('$k', '$v')));
    } catch (_) {
      return {};
    }
  }

  static Future<void> setUserDict(Map<String, String> m) => Store.p.setString('ch_ar_dict', jsonEncode(m));
  static Map<String, String> dict() => chArDictMerge(userDict());

  static List<ChCat> cats() {
    try {
      final l = jsonDecode(Store.p.getString('ch_cats') ?? '') as List;
      final out = [for (final e in l) ChCat.fromJson(e)].whereType<ChCat>().toList();
      return out.isEmpty ? [...kChDefaultCats] : out;
    } catch (_) {
      return [...kChDefaultCats];
    }
  }

  static Future<void> setCats(List<ChCat>? l) async => l == null ? Store.p.remove('ch_cats') : Store.p.setString('ch_cats', jsonEncode([for (final c in l) c.toJson()]));

  static ChFmtOpts fmt() {
    try {
      return ChFmtOpts.fromJson(jsonDecode(Store.p.getString('ch_fmt') ?? '{}'));
    } catch (_) {
      return const ChFmtOpts();
    }
  }

  static Future<void> setFmt(ChFmtOpts o) => Store.p.setString('ch_fmt', jsonEncode(o.toJson()));

  /// الوصفة الشهرية: ar / fmt / cat / clean + أنواع التنظيف
  static Map<String, dynamic> recipe() {
    try {
      return Map<String, dynamic>.from(jsonDecode(Store.p.getString('ch_recipe') ?? '{}') as Map);
    } catch (_) {
      return {};
    }
  }

  static Future<void> setRecipe(Map<String, dynamic> m) => Store.p.setString('ch_recipe', jsonEncode(m));
}

/// v-ch: زرار «سات» — كل الأقمار اللي على الريسيفر (طلب 22، قراية بس) وعدد القنوات على كل قمر
Future<StbSat?> pickSatSheet(BuildContext context, GmClient gm, List<StbChannel> list, {String hint = 'دوس على قمر عشان تشوف قنواته'}) async {
  var sats = <StbSat>[];
  String note = '';
  try {
    sats = await gm.satellites();
    AppLog.add('STB', 'سات: الريسيفر رجّع ${sats.length} قمر');
  } catch (e) {
    AppLog.add('STB', 'سات ✗ $e');
    note = 'الريسيفر مرجّعش أسماء الأقمار ($e) — بعرض أرقام الأقمار من القنوات نفسها';
  }
  if (sats.isEmpty && note.isEmpty) note = 'الريسيفر مرجّعش أسماء الأقمار — بعرض أرقام الأقمار من القنوات نفسها';
  final rows = chSatCounts(list, sats);
  if (!context.mounted) return null;
  return showModalBottomSheet<StbSat>(
    context: context,
    backgroundColor: kSurface,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (c, sc) => ListView(controller: sc, children: [
        SectionTitle('الأقمار اللي على الريسيفر (${rows.length})', icon: Icons.satellite_alt_rounded),
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 6), child: Text(hint, style: const TextStyle(fontSize: 12, color: kMuted))),
        if (note.isNotEmpty) Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 6), child: Text(note, style: TextStyle(fontSize: 12, color: kGold))),
        if (rows.isEmpty) Padding(padding: EdgeInsets.all(16), child: Text('مفيش أقمار ظاهرة — حمّل القنوات الأول', style: TextStyle(color: kMuted))),
        for (final r in rows)
          ListTile(
            leading: Icon(Icons.satellite_alt_rounded, color: kGold),
            title: Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.centerLeft, child: Text('${satDisplay(satNamesRead(stbSnKey(gm)), r.$1)}${r.$1.pos.isEmpty ? '' : '  ${r.$1.pos}'}'))),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(r.$2 == 0 ? 'مفيش قنوات' : '${r.$2} قناة', style: TextStyle(color: r.$2 == 0 ? kMuted : null, fontSize: 12)),
              IconButton(tooltip: 'الترددات', icon: const Icon(Icons.info_outline_rounded, size: 20), onPressed: () => showTpsSheet(c, gm, list, r.$1)),
            ]),
            onTap: r.$2 == 0 ? null : () => Navigator.pop(c, r.$1),
          ),
      ]),
    ),
  );
}

/// v-ch2: ترددات القمر — طلب 24 (قراية بس) مرة واحدة لكل فتحة، ولو مردش بنعرضها من القنوات نفسها
List<StbTp>? _tpCache;
String _tpCacheHost = '';
Future<void> showTpsSheet(BuildContext context, GmClient gm, List<StbChannel> list, StbSat sat) async {
  var tps = <StbTp>[];
  var note = '';
  try {
    if (_tpCache == null || _tpCacheHost != gm.host) {
      _tpCache = await gm.transponders();
      _tpCacheHost = gm.host;
      AppLog.add('STB', 'ترددات: الريسيفر رجّع ${_tpCache!.length} ترددة');
    }
    tps = _tpCache!.where((t) => t.sat == sat.index).toList();
    if (_tpCache!.isEmpty) _tpCache = null; // نجرب تاني المرة الجاية
  } catch (e) {
    AppLog.add('STB', 'ترددات ✗ $e');
    _tpCache = null;
  }
  final fromCh = chTpsFromChannels(list, sat.index);
  if (tps.isEmpty) {
    tps = fromCh;
    note = tps.isEmpty ? 'الريسيفر مرجّعش ترددات للقمر ده، ومفيش قنوات عليه أعرف منها' : 'الريسيفر مرجّعش ترددات — دي الترددات اللي عليها قنوات (من أرقام القنوات نفسها)';
  } else {
    final cnt = {for (final t in fromCh) t.index: t.channels};
    tps = [for (final t in tps) StbTp(t.index, t.sat, t.freq, t.sym, t.pol, channels: cnt[t.index] ?? 0)];
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: kSurface,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (c, sc) => ListView(controller: sc, children: [
        SectionTitle('ترددات ${satDisplay(satNamesRead(stbSnKey(gm)), sat)}${sat.pos.isEmpty ? '' : ' ${sat.pos}'} (${tps.length})', icon: Icons.settings_input_antenna_rounded),
        if (note.isNotEmpty) Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 6), child: Text(note, style: TextStyle(fontSize: 12, color: kGold))),
        Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 6), child: Text('التردد • الاستقطاب • معدل الترميز', style: TextStyle(fontSize: 11, color: kMuted))),
        for (final t in tps)
          ListTile(
            dense: true,
            leading: Icon(Icons.graphic_eq_rounded, color: kGold),
            title: Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.centerLeft, child: Text(t.label))),
            trailing: Text(t.channels == 0 ? '' : '${t.channels} قناة', style: const TextStyle(fontSize: 12)),
          ),
      ]),
    ),
  );
}


class ChannelOrganizerPage extends StatefulWidget {
  final GmClient gm;
  final List<StbChannel> channels;
  final bool radio;
  final Future<void> Function() onChanged;
  /// sortfix: بعد الترتيب على الريسيفر: القايمة كلها (اللي اتأكدنا منها) بتتسلم هنا بدل قراية كاملة تانية
  final void Function(List<StbChannel> full)? onList;
  /// v-ch: يفتح على وضع الاختيار، ولو [preselect] فيها قنوات بتبقى متعلّم عليها
  final bool select;
  final Set<String> preselect;
  /// v-ch5: صفحة الأقمار الأول (لو في أكتر من قمر)، والقناة الشغالة دلوقتي على الريسيفر (بتتعلّم وبنروح لها)
  final bool hub;
  final String? playingId;
  /// v-ch5: «طبّق الملف على الريسيفر»: الترتيب المطلوب بأرقام الريسيفر، ولو [autoApply] بيسأل «تطبيق» على طول
  final List<String>? wantIds;
  final bool autoApply;
  const ChannelOrganizerPage(
      {super.key,
      required this.gm,
      required this.channels,
      required this.radio,
      required this.onChanged,
      this.onList,
      this.select = false,
      this.preselect = const {},
      this.hub = true,
      this.playingId,
      this.wantIds,
      this.autoApply = false});
  /// chedit7: كام صفحة ترتيب مفتوحة (علشان طلب 3 كل 10 ثواني يشتغل وهي مفتوحة بس)
  static int openCount = 0;
  @override
  State<ChannelOrganizerPage> createState() => _ChannelOrganizerPageState();
}


class _ChannelOrganizerPageState extends State<ChannelOrganizerPage> {
  /// v-file: على الملف كل حاجة فورية — مفيش انتظار للريسيفر
  bool get _file => widget.gm is FileGm;
  Future<void> _wait(int ms) => _file ? Future<void>.value() : Future<void>.delayed(Duration(milliseconds: ms));
  late List<StbChannel> orig, plan;
  bool busy = false, cancel = false;
  String progress = '';
  // v-ch: اختيار أكتر من قناة
  bool selMode = false;
  final Set<String> sel = {};
  // chsearch: دوّر وحدد، ودوّر تاني وحدد (التحديد بيفضل بالقناة نفسها)
  final TextEditingController _q = TextEditingController();
  String _qs = '';
  bool _onlySel = false;
  final GlobalKey _rowFocus = GlobalKey();
  String? _focusId;
  bool get _filterOn => _qs.trim().isNotEmpty || _onlySel;
  void _clearSearch() {
    _q.clear();
    _qs = '';
    _onlySel = false;
  }

  /// satname: أسامي الأقمار في التطبيق بس (كاش حسب الريسيفر)
  String _satNamesK = '';
  Map<int, String> _satNamesC = {};
  Map<int, String> get _satNames {
    final k = stbSnKey(widget.gm);
    if (_satNamesK != k) {
      _satNamesK = k;
      _satNamesC = satNamesRead(k);
    }
    return _satNamesC;
  }

  String _satLabel(StbSat s) => satDisplay(_satNames, s);
  Future<bool> _renameSatApp(StbSat s) async {
    final res = await satRenameDialog(context, s, _satLabel(s));
    if (res == null || !mounted) return false;
    final names = satNamesRead(stbSnKey(widget.gm));
    if (res.isEmpty) {
      names.remove(s.index);
    } else {
      names[s.index] = res;
    }
    await satNamesSave(stbSnKey(widget.gm), names);
    _satNamesK = '';
    return true;
  }

  /// sortfix: التخطيط الآمن (الأقصر، والنقل لأول القايمة لتحت بس — شوف chPlanMovesSafe)
  List<(StbChannel, StbChannel)> _moves(List<StbChannel> o, List<StbChannel> p) => chPlanMovesSafe(widget.gm, o, p);

  // ---------- v-ch5: كل قمر لوحده ----------
  /// null = صفحة الأقمار، -1 = كل القنوات، -2 = من غير قمر، غير كده = رقم القمر
  int? view;
  String viewName = '';
  List<StbSat> sats = [];
  final ScrollController _sc = ScrollController(), _hubSc = ScrollController();
  final GlobalKey _row0 = GlobalKey(), _rowPlay = GlobalKey(), _hub0 = GlobalKey(), _hubPlay = GlobalKey();
  bool get _sub => view != null && view != -1;
  bool _inView(StbChannel c) => !_sub || (view == -2 ? gmSatOf(c.id) == null : gmSatOf(c.id) == view);
  List<StbChannel> get _view => _sub ? [for (final c in plan) if (_inView(c)) c] : plan;
  Set<String> get _viewIds => {for (final c in _view) c.id};
  /// أي تغيير في الترتيب بيعدّي من هنا: في صفحة قمر بيتغير ترتيب قنوات القمر ده بس في أماكنها
  List<StbChannel> _within(List<StbChannel> Function(List<StbChannel>) f) => _sub ? chPermuteWithin(plan, _viewIds, f) : f([...plan]);
  ChFDoc? get _doc => widget.gm is FileGm ? (widget.gm as FileGm).doc : null;

  @override
  void initState() {
    super.initState();
    orig = widget.channels.where((c) => c.radio == widget.radio).toList();
    plan = widget.wantIds == null ? [...orig] : chOrderByIds(orig, widget.wantIds!);
    selMode = widget.select;
    sel.addAll(widget.preselect.where((id) => orig.any((c) => c.id == id)));
    // صفحة الأقمار بس لو القنوات على أكتر من قمر (وإلا القايمة على طول زي الأول)
    final satIds = {for (final c in orig) gmSatOf(c.id)};
    view = widget.hub && !widget.select && widget.wantIds == null && satIds.where((x) => x != null).length > 1 ? null : -1;
    unawaited(_loadSats());
    unawaited(_checkEditLock());
    ChannelOrganizerPage.openCount++;
    AppLog.add('STB', 'صفحة الترتيب: ${orig.length} قناة • ${view == null ? 'صفحة الأقمار' : 'كل القنوات'}'); // chsearch2
    AppLog.flush(sync: true);
    _scW.attach(_sc);
    _hubW.attach(_hubSc);
    if (!_file) kStbPlaying.addListener(_onLivePlaying);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (view == null) {
        _jumpHub();
      } else {
        _jumpPlaying();
      }
      if (widget.autoApply && movesCount > 0) _apply();
    });
  }

  @override
  void dispose() {
    ChannelOrganizerPage.openCount--;
    kStbPlaying.removeListener(_onLivePlaying);
    _sc.dispose();
    _hubSc.dispose();
    _q.dispose();
    super.dispose();
  }

  // ---------- chedit7: القناة الشغالة لايف ----------
  final _scW = ChScrollWatch(), _hubW = ChScrollWatch();
  bool _dragging = false;

  void _onLivePlaying() {
    final v = kStbPlaying.value;
    if (!mounted || v == null || v == _playing) return;
    setState(() => _playing = v);
    if (!orig.any((c) => c.id == v)) return; // راديو والصفحة تلفزيون (أو العكس)
    final ok = chLiveJumpOk(dragging: _dragging, dirty: movesCount > 0, selecting: selMode, filtered: _filterOn, userScrolled: view == null ? _hubW.recent : _scW.recent, busy: busy);
    if (!ok) return;
    if (view == null) {
      _jumpHub();
    } else {
      _jumpPlaying();
    }
  }

  Future<void> _loadSats() async {
    try {
      final l = await widget.gm.satellites();
      if (mounted) setState(() => sats = l);
    } catch (e) {
      AppLog.add('STB', 'صفحة الأقمار: سات ✗ $e');
    }
  }

  late String? _playing = widget.playingId ?? chListPlaying(widget.channels); // chedit7: بيتغير لايف

  void _jumpPlaying() {
    final id = _playing;
    if (id == null || view == null) return;
    final i = _view.indexWhere((c) => c.id == id);
    if (i < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) chJumpToRow(_sc, i == 0 ? _rowPlay : _row0, _rowPlay, i, guess: 58, extra: 6);
    });
  }

  void _jumpHub() {
    final id = _playing;
    if (id == null) return;
    final s = gmSatOf(id);
    final rows = chSatRows(widget.channels, widget.radio, sats);
    final i = rows.indexWhere((r) => r.sat == null ? s == null : r.sat!.index == s);
    if (i < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) chJumpToRow(_hubSc, i == 0 ? _hubPlay : _hub0, _hubPlay, i, guess: 64);
    });
  }

  void _openView(int v, String name) {
    AppLog.add('STB', 'صفحة الترتيب: فتحت $name'); // chsearch2
    AppLog.flush(sync: true);
    setState(() {
      view = v;
      viewName = name;
      sel.clear();
      selMode = false;
      _clearSearch();
    });
    if (_sc.hasClients) _sc.jumpTo(0);
    _jumpPlaying();
  }

  void _backToHub() {
    setState(() {
      view = null;
      sel.clear();
      selMode = false;
      _clearSearch();
    });
    _jumpHub();
  }

  // عدد الحركات بيتحسب مرة واحدة لكل خطة (مش مع كل رسمة) — مهم مع 4,800 قناة
  Object? _mcKey;
  int _mc = 0;
  int get movesCount {
    final k = Object.hash(identityHashCode(orig), identityHashCode(plan), plan.length, chUpBadCount(widget.gm));
    if (k != _mcKey) {
      _mcKey = k;
      _mc = _moves(orig, plan).length;
    }
    return _mc;
  }

  // ---------- v-ch: الاختيار + نقل/مسح المتحدد ----------
  void _toggle(StbChannel c) => setState(() {
        selMode = true; // chsearch: الضغط على نتيجة بحث بيفتح الاختيار لوحده
        sel.contains(c.id) ? sel.remove(c.id) : sel.add(c.id);
        if (sel.isEmpty && _onlySel) _onlySel = false;
      });

  Future<void> _moveSelected() async {
    if (sel.isEmpty) return;
    final ctrl = TextEditingController();
    final vw = _view;
    final first = vw.indexWhere((c) => sel.contains(c.id));
    final v = await showDialog<int>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('انقل ${sel.length} قناة'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('هيتحطوا ورا بعض بنفس ترتيبهم، وأولهم في الرقم اللي هتكتبه. أول واحدة دلوقتي في المكان ${first + 1}', style: const TextStyle(color: kMuted, fontSize: 12)),
          const SizedBox(height: 10),
          Directionality(
            textDirection: TextDirection.ltr,
            child: TextField(controller: ctrl, autofocus: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: '${_sub ? 'جوه القمر ' : ''}من رقم (1 إلى ${vw.length - sel.length + 1})', border: const OutlineInputBorder(), isDense: true)),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, int.tryParse(ctrl.text.trim())), child: const Text('انقل')),
        ],
      ),
    );
    if (v == null || !mounted) return;
    final maxN = vw.length - sel.length + 1;
    if (v < 1 || v > maxN) {
      toast(context, 'اكتب رقم من 1 لـ $maxN');
      return;
    }
    setState(() {
      plan = _within((l) => chBlockMove(l, sel, v));
      _clearSearch(); // chsearch: يشوف النتيجة في مكانها
    });
    _jumpToFirstSel();
    await _apply();
  }

  /// chsearch: روح لأول قناة متحددة في القايمة الظاهرة
  void _jumpToFirstSel() {
    final vw = _view;
    final i = vw.indexWhere((c) => sel.contains(c.id));
    if (i < 0) return;
    _focusId = vw[i].id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) chJumpToRow(_sc, i == 0 ? _rowFocus : _row0, _rowFocus, i, guess: 58, count: vw.length);
    });
  }

  Future<void> _deleteSelected() async {
    final list = [for (final c in plan) if (sel.contains(c.id)) c];
    if (list.isEmpty) return;
    final names = list.take(6).map((c) => '• ${c.name}').join('\n');
    final pending = movesCount;
    final ok = await confirm(context,
        '${_file ? 'هتتمسح ${list.length} قناة من الملف الجديد (الملف الأصلي بتاعك زي ما هو).' : 'هتتمسح ${list.length} قناة من على الريسيفر نهائي — مش هترجع غير لو عملت بحث تاني على القمر.'}\n\n$names${list.length > 6 ? '\n… و${list.length - 6} كمان' : ''}${pending > 0 ? '\n\nفي ترتيب في الخطة لسه متطبقش ($pending حركة) — هيتلغي وهتحدّث القايمة من الريسيفر.' : ''}\n\nهحفظ نسخة احتياطي الأول. تمسحهم؟');
    if (!ok || !mounted) return;
    setState(() {
      busy = true;
      progress = 'بحفظ نسخة احتياطي…';
    });
    try {
      await chWriteFiles(orig, widget.gm.info);
      for (var k = 0; k < list.length; k += 50) {
        final part = list.sublist(k, min(k + 50, list.length));
        setState(() => progress = 'بمسح ${min(k + 50, list.length)} من ${list.length}');
        await widget.gm.deleteChannels(part);
        await _wait(400);
      }
      final got = await _fresh();
      final left = list.where((c) => got.any((g) => g.id == c.id)).length;
      AppLog.add('STB', 'مسح مجموعة: ${list.length} اتبعتت، فاضل منهم $left');
      orig = got;
      plan = [...got];
      sel.clear();
      await widget.onChanged();
      msg(left == 0 ? 'اتمسحوا ✓ (${list.length} قناة)' : 'اتبعت، بس $left قناة لسه موجودة على الريسيفر — ابعتلي السجل');
    } catch (e) {
      AppLog.add('STB', 'مسح مجموعة ✗ $e');
      msg('خطأ وقفني: $e');
      try {
        final got = await _fresh();
        orig = got;
        plan = [...got];
        sel.removeWhere((id) => !got.any((g) => g.id == id));
      } catch (_) {}
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _sat() async {
    final s = await pickSatSheet(context, widget.gm, plan, hint: 'دوس على قمر عشان تختار كل قنواته');
    if (s == null || !mounted) return;
    final ids = [for (final c in plan) if (gmSatOf(c.id) == s.index) c.id];
    setState(() {
      selMode = true;
      sel.addAll(ids);
    });
    toast(context, 'اتحدد ${ids.length} قناة من ${_satLabel(s)}');
  }

  // ---------- v-ch2: اختيار سريع ----------
  Future<(int, int)?> _askRange() async {
    final a = TextEditingController(), b = TextEditingController();
    return showDialog<(int, int)>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('اختار من رقم لرقم'),
        content: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(children: [
            Expanded(child: TextField(controller: a, autofocus: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'من', border: OutlineInputBorder(), isDense: true))),
            const SizedBox(width: 10),
            Expanded(child: TextField(controller: b, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'لحد (${_view.length})', border: const OutlineInputBorder(), isDense: true))),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              final x = int.tryParse(a.text.trim()), y = int.tryParse(b.text.trim());
              Navigator.pop(d, x == null || y == null ? null : (x, y));
            },
            child: const Text('اختار'),
          ),
        ],
      ),
    );
  }

  Future<void> _quickSelect() async {
    final vw = _view;
    final scr = vw.where((c) => c.scrambled).length, noName = vw.where(chNoName).length, locked = vw.where((c) => c.locked).length;
    final r = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kSurface,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SectionTitle('اختيار سريع (بيتضاف على اللي متحدد)', icon: Icons.checklist_rounded),
            ListTile(leading: Icon(Icons.lock_outline_rounded, color: kGold), title: Text('كل القنوات المشفرة ($scr)'), enabled: scr > 0, onTap: () => Navigator.pop(c, 'scr')),
            ListTile(leading: Icon(Icons.label_off_outlined, color: kGold), title: Text('كل القنوات اللي من غير اسم ($noName)'), enabled: noName > 0, onTap: () => Navigator.pop(c, 'noname')),
            ListTile(leading: Icon(Icons.format_list_numbered_rounded, color: kGold), title: const Text('من رقم لرقم'), onTap: () => Navigator.pop(c, 'range')),
            ListTile(leading: Icon(Icons.search_rounded, color: kGold), title: const Text('اللي في اسمها كلمة…'), subtitle: const Text('زي نتيجة البحث', style: TextStyle(fontSize: 11)), onTap: () => Navigator.pop(c, 'word')),
            if (!_sub) ListTile(leading: Icon(Icons.satellite_alt_rounded, color: kGold), title: const Text('كل قنوات قمر'), onTap: () => Navigator.pop(c, 'sat')),
            ListTile(leading: Icon(Icons.key_rounded, color: kGold), title: Text('كل القنوات المقفولة ($locked)'), enabled: locked > 0, onTap: () => Navigator.pop(c, 'locked')),
            ListTile(leading: Icon(Icons.flip_rounded, color: kGold), title: const Text('اعكس الاختيار'), onTap: () => Navigator.pop(c, 'inv')),
            SizedBox(height: 8),
          ]),
        ),
      ),
    );
    if (r == null || !mounted) return;
    Set<String> ids = {};
    switch (r) {
      case 'scr':
        ids = {for (final c in vw) if (c.scrambled) c.id};
      case 'noname':
        ids = {for (final c in vw) if (chNoName(c)) c.id};
      case 'locked':
        ids = {for (final c in vw) if (c.locked) c.id};
      case 'range':
        final x = await _askRange();
        if (x == null || !mounted) return;
        ids = chRangeIds(vw, x.$1, x.$2);
      case 'word':
        final w = await askText(context, 'اختار القنوات اللي في اسمها', hint: 'مثلاً: MBC');
        if (w == null || w.trim().isEmpty || !mounted) return;
        final q = w.trim().toLowerCase();
        ids = {for (final c in vw) if (c.name.toLowerCase().contains(q)) c.id};
      case 'sat':
        return _sat();
      case 'inv':
        final all = {for (final c in vw) c.id};
        setState(() {
          final now = {...sel};
          sel
            ..clear()
            ..addAll(all.difference(now));
        });
        return;
    }
    final before = sel.length;
    setState(() => sel.addAll(ids));
    toast(context, ids.isEmpty ? 'مفيش قنوات كده' : 'اتحدد ${sel.length - before} قناة زيادة (الإجمالي ${sel.length})');
  }

  /// v-ch2: انقل المتحدد لأول القايمة (نفس طريق «نقل» لرقم 1)
  Future<void> _moveTop() async {
    if (sel.isEmpty) return;
    setState(() => plan = _within((l) => chBlockMove(l, sel, 1)));
    if (movesCount == 0) {
      toast(context, 'هما أصلاً في أول القايمة');
      return;
    }
    await _apply();
  }

  /// بعد أي تعديل بالاسم/القفل: القايمة من الريسيفر، والترتيب اللي في الخطة (لو لسه متطبقش) بيفضل
  Future<List<StbChannel>> _refreshKeepPlan() async {
    final got = await _fresh();
    final want = [...plan];
    orig = got;
    plan = chReorderLike(got, want);
    sel.removeWhere((id) => !got.any((g) => g.id == id));
    await widget.onChanged();
    return got;
  }

  // ---------- v-ch2: تغيير أسامي المتحدد ----------
  Future<void> _renameSelected() async {
    final list = [for (final c in plan) if (sel.contains(c.id)) c];
    if (list.isEmpty) return;
    final toks = <String>{'HD', 'FHD'};
    final findC = TextEditingController(), replC = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, ss) => AlertDialog(
          title: Text('غيّر أسامي ${list.length} قناة'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('شيل الكلمات دي من الاسم:', style: TextStyle(fontSize: 12, color: kMuted)),
              Wrap(spacing: 6, children: [
                for (final t in kChQualityTokens)
                  FilterChip(label: Text(t), selected: toks.contains(t), onSelected: (v) => ss(() => v ? toks.add(t) : toks.remove(t))),
              ]),
              const SizedBox(height: 10),
              const Text('أو بدّل كلمة بكلمة (اختياري):', style: TextStyle(fontSize: 12, color: kMuted)),
              const SizedBox(height: 6),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Column(children: [
                  TextField(controller: findC, decoration: const InputDecoration(labelText: 'الكلمة', border: OutlineInputBorder(), isDense: true)),
                  const SizedBox(height: 6),
                  TextField(controller: replC, decoration: const InputDecoration(labelText: 'تتغير لـ (سيبها فاضية = تتشال)', border: OutlineInputBorder(), isDense: true)),
                ]),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('شوف التغيير')),
          ],
        ),
      ),
    );
    if (go != true || !mounted) return;
    final f = findC.text, rp = replC.text;
    final renames = chRenamePlan(list, (n) => chReplaceText(chStripTokens(n, toks), f, rp));
    if (renames.isEmpty) {
      toast(context, 'مفيش ولا اسم هيتغير');
      return;
    }
    final longer = renames.where((r) => r.$2.length > r.$1.name.length).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('${renames.length} اسم هيتغير'),
        content: SizedBox(
          width: double.maxFinite,
          height: 320,
          child: Column(children: [
            if (longer > 0) Text('⚠️ $longer اسم هيبقى أطول من الأول — الريسيفر ممكن يقصّه', style: TextStyle(fontSize: 12, color: kGold)),
            if (list.length > renames.length) Text('${list.length - renames.length} قناة مش هتتغير (مفيهاش الكلمة، أو الاسم كان هيبقى فاضي)', style: TextStyle(fontSize: 12, color: kMuted)),
            Expanded(
              child: ListView(children: [
                for (final r in renames)
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('${r.$1.name}  →  ${r.$2}', style: const TextStyle(fontSize: 12))),
                  ),
              ]),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(_file ? 'غيّرهم في الملف' : 'غيّرهم على الريسيفر')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      busy = true;
      cancel = false;
      progress = 'بحفظ نسخة احتياطي…';
    });
    var sent = 0;
    try {
      await chWriteFiles(orig, widget.gm.info);
      for (final r in renames) {
        if (cancel) break;
        setState(() => progress = 'اسم ${sent + 1} من ${renames.length}');
        await widget.gm.renameChannel(r.$1, r.$2);
        sent++;
        await _wait(300);
      }
      final got = await _refreshKeepPlan();
      final done = renames.take(sent).where((r) => got.any((g) => g.id == r.$1.id && g.name == r.$2)).length;
      AppLog.add('STB', 'أسامي: اتبعت $sent من ${renames.length}، اتأكد $done');
      msg(cancel ? 'وقفت بإيدك — اتغير $done اسم' : done == sent ? 'اتغيروا ✓ ($done اسم)' : 'اتبعت $sent، واللي اتأكد منه من الريسيفر $done بس — ابعتلي السجل');
    } catch (e) {
      AppLog.add('STB', 'أسامي ✗ $e');
      msg('خطأ وقفني بعد $sent اسم: $e');
      try {
        await _refreshKeepPlan();
      } catch (_) {}
    }
    if (mounted) setState(() => busy = false);
  }

  // ---------- v-ch2: قفل/فتح المتحدد (تجريبي) ----------
  Future<void> _lockSelected() async {
    final list = [for (final c in plan) if (sel.contains(c.id)) c];
    if (list.isEmpty) return;
    final lock = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: kSurface,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SectionTitle('قفل ${list.length} قناة (تجريبي)', icon: Icons.lock_rounded),
          ListTile(leading: const Icon(Icons.lock_rounded, color: kLock), title: const Text('اقفلهم'), subtitle: Text('${chLockTargets(list, true).length} منهم مش مقفولين', style: const TextStyle(fontSize: 11)), onTap: () => Navigator.pop(c, true)),
          ListTile(leading: const Icon(Icons.lock_open_rounded, color: kLock), title: const Text('افتح القفل'), subtitle: Text('${chLockTargets(list, false).length} منهم مقفولين', style: const TextStyle(fontSize: 11)), onTap: () => Navigator.pop(c, false)),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (lock == null || !mounted) return;
    final targets = chLockTargets(list, lock);
    if (targets.isEmpty) {
      toast(context, lock ? 'كلهم مقفولين أصلاً' : 'ولا واحدة فيهم مقفولة');
      return;
    }
    final p = _file ? 'ملف' : await askText(context, 'باسورد الريسيفر', obscure: true, type: TextInputType.number);
    if (p == null || p.isEmpty || !mounted) return;
    setState(() {
      busy = true;
      cancel = false;
      progress = 'بتأكد من الباسورد…';
    });
    try {
      if (!await widget.gm.passwordOk(p)) {
        msg('الباسورد غلط — مبعتش حاجة');
        setState(() => busy = false);
        return;
      }
      for (var k = 0; k < targets.length; k += 50) {
        if (cancel) break;
        final part = targets.sublist(k, min(k + 50, targets.length));
        setState(() => progress = '${lock ? 'بقفل' : 'بفتح'} ${min(k + 50, targets.length)} من ${targets.length}');
        await widget.gm.lockChannels(part);
        await _wait(500);
      }
      final got = await _refreshKeepPlan();
      final done = targets.where((c) => got.any((g) => g.id == c.id && g.locked == lock)).length;
      final flipped = targets.where((c) => got.any((g) => g.id == c.id && g.locked == c.locked)).length;
      AppLog.add('STB', 'قفل: ${lock ? 'قفل' : 'فتح'} ${targets.length}، اتأكد $done، متغيرش $flipped');
      msg(done == targets.length ? (lock ? 'اتقفلوا ✓ ($done قناة)' : 'القفل اتشال ✓ ($done قناة)') : 'اتأكد $done من ${targets.length} بس — ابعتلي السجل.$_lockHint');
    } catch (e) {
      AppLog.add('STB', 'قفل ✗ $e');
      msg('خطأ: $e');
      try {
        await _refreshKeepPlan();
      } catch (_) {}
    }
    if (mounted) setState(() => busy = false);
  }

  // ---------- v-ch2: القنوات المكررة ----------
  Future<void> _duplicates() async {
    var ignoreQ = false;
    final vw = _view;
    var groups = chDuplicateGroups(vw);
    final pick = <String>{for (final g in groups) for (final c in g.skip(1)) c.id};
    final pos = {for (var i = 0; i < vw.length; i++) vw[i].id: i + 1};
    final r = await showDialog<String>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, ss) => AlertDialog(
          title: Text('القنوات المكررة (${groups.length} مجموعة)'),
          content: SizedBox(
            width: double.maxFinite,
            height: 380,
            child: Column(children: [
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text('اعتبر «X HD» و«X» نفس القناة', style: TextStyle(fontSize: 13)),
                value: ignoreQ,
                onChanged: (v) => ss(() {
                  ignoreQ = v;
                  groups = chDuplicateGroups(vw, ignoreQuality: v);
                  pick
                    ..clear()
                    ..addAll({for (final g in groups) for (final c in g.skip(1)) c.id});
                }),
              ),
              const Text('متعلّم على كل نسخة غير الأولى. غيّر اللي عايزه.', style: TextStyle(fontSize: 11, color: kMuted)),
              Expanded(
                child: groups.isEmpty
                    ? const Center(child: Text('مفيش قنوات مكررة ✓'))
                    : ListView(children: [
                        for (final g in groups) ...[
                          const Divider(height: 10),
                          for (final c in g)
                            CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              value: pick.contains(c.id),
                              onChanged: (v) => ss(() => v == true ? pick.add(c.id) : pick.remove(c.id)),
                              title: Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.centerLeft, child: Text('${pos[c.id]}. ${c.name}', style: const TextStyle(fontSize: 13)))),
                              subtitle: Text([if (c.scrambled) 'مشفرة', if (c.hd) 'HD', if (gmSatOf(c.id) != null) 'قمر ${gmSatOf(c.id)! + 1}'].join(' • '), style: const TextStyle(fontSize: 10)),
                            ),
                        ],
                      ]),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('إغلاق')),
            TextButton(onPressed: pick.isEmpty ? null : () => Navigator.pop(d, 'sel'), child: Text('حددهم (${pick.length})')),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: kBad), onPressed: pick.isEmpty ? null : () => Navigator.pop(d, 'del'), child: Text('امسحهم (${pick.length})')),
          ],
        ),
      ),
    );
    if (r == null || !mounted) return;
    setState(() {
      selMode = true;
      sel
        ..clear()
        ..addAll(pick);
    });
    if (r == 'del') await _deleteSelected();
  }

  // ---------- v-ch3: أدوات التحرير (كلها على الموبايل + الريسيفر على شبكة البيت، من غير نت) ----------
  List<StbChannel> get _selList => [for (final c in plan) if (sel.contains(c.id)) c];

  /// النطاق: المتحدد لو فيه، وإلا كل القنوات
  List<StbChannel> get _scopeList => selMode && sel.isNotEmpty ? _selList : [..._view];
  String get _scopeLabel => selMode && sel.isNotEmpty ? 'المتحدد (${sel.length})' : _sub ? '$viewName (${_view.length})' : 'كل القنوات (${plan.length})';

  Future<void> _toolsSheet() async {
    Widget head(String t, IconData i) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
          child: Row(children: [Icon(i, size: 16, color: kGold), SizedBox(width: 6), Flexible(child: Text(t, style: TextStyle(fontWeight: FontWeight.w800, color: kGold, fontSize: 13)))]),
        );
    Widget item(BuildContext c, IconData i, String t, String sub, String v) => ListTile(
          dense: true,
          leading: Icon(i, color: kGold),
          title: Text(t),
          subtitle: sub.isEmpty ? null : Text(sub, style: const TextStyle(fontSize: 11)),
          onTap: () => Navigator.pop(c, v),
        );
    final r = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kSurface,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SectionTitle('أدوات تحرير القنوات', icon: Icons.auto_fix_high_rounded),
            Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 2), child: Text('بتشتغل على: $_scopeLabel. كله بيتعرض عليك الأول قبل ما يتبعت${_file ? ' (الملف بيتعدل على طول)' : ' للريسيفر'}.', style: const TextStyle(fontSize: 11, color: kMuted))),
            item(c, Icons.auto_awesome_rounded, 'الوصفة الشهرية', 'بعد كل بحث جديد: دوسة واحدة تعمل كله', 'recipe'),
            head('ترتيب القنوات', Icons.swap_vert_rounded),
            item(c, Icons.sort_by_alpha_rounded, 'أبجدي', 'A إلى Z أو أ إلى ي', 'alpha'),
            item(c, Icons.category_rounded, 'ترتيب بالتصنيفات', 'قرآن، أخبار، أطفال، رياضة… بالترتيب اللي تحبه', 'cat'),
            if (!_sub) item(c, Icons.satellite_alt_rounded, 'ترتيب حسب القمر', 'كل قمر قنواته ورا بعض بترتيب الأقمار', 'sat'),
            if (!_sub) item(c, Icons.upload_file_rounded, 'استرجع الترتيب من نسخة احتياطي', 'ملف .json اتحفظ قبل كده', 'restore'),
            item(c, Icons.list_alt_rounded, 'التصنيفات وكلماتها', '', 'cats'),
            head('الأسامي', Icons.drive_file_rename_outline_rounded),
            item(c, Icons.translate_rounded, 'تعريب تلقائي', 'al jazeera ← الجزيرة (من القاموس بتاعك)', 'ar'),
            item(c, Icons.format_paint_rounded, 'تنسيق الأسامي', 'مسافات ورموز زيادة، التطويل، تساوي الأطوال', 'fmt'),
            item(c, Icons.menu_book_rounded, 'قاموس التعريب', '', 'dict'),
            head('التنظيف والمسح', Icons.cleaning_services_rounded),
            item(c, Icons.cleaning_services_rounded, 'تنظيف', 'قنوات التجربة، الكبار، من غير اسم، المشفرة', 'clean'),
            item(c, Icons.content_copy_rounded, 'القنوات المكررة', 'نفس الاسم أكتر من مرة', 'dup'),
            head('الملف والنسخ', Icons.folder_rounded),
            if (!_file) item(c, Icons.save_alt_rounded, 'احفظ نسخة احتياطي من القايمة', 'ملف على الموبايل', 'save'),
            item(c, Icons.compare_arrows_rounded, 'قارن بملف قنوات وانسخ منه', _file ? 'الأسامي / الترتيب / القفل / التخطي / الترددات الناقصة' : 'الأسامي / الترتيب / القفل من ملف .sdx/.chl على الريسيفر نفسه', 'cmpfile'),
            if (!_file) item(c, Icons.usb_rounded, 'تعديل ملف القنوات (فلاشة)', '.sdx / .chl — على الموبايل من غير الريسيفر', 'chfile'),
            head(_file ? 'الأقمار والترددات (في الملف)' : 'الأقمار والترددات (بالملف بس)', Icons.satellite_alt_rounded),
            if (_file && _doc != null) item(c, Icons.satellite_alt_rounded, 'الأقمار والترددات', 'اسم القمر ✎ / ترتيب / مسح / إضافة / ترددات / اقتراح أسامي', 'satspage'),
            if (!_file) ...[
              Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 2), child: Text('$kChFileOnlyNote.', style: const TextStyle(fontSize: 11, color: Colors.orangeAccent))),
              for (final (t, sub) in const [
                ('تغيير اسم القمر + اقتراح أسامي الأقمار', 'جدول الأقمار (61 مكان) — في الملف'),
                ('ترتيب الأقمار / مسح / إضافة قمر', 'في الملف'),
                ('الترددات: إضافة / مسح / الناقصة من ملف تاني', 'في الملف'),
                ('تخطي / إخفاء القنوات', 'في الملف (مفيش أمر شبكة معروف)'),
              ])
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.usb_rounded, color: kMuted),
                  title: Text(t, style: const TextStyle(color: kMuted)),
                  subtitle: Text('$sub • دوس تفتح تعديل الملف', style: const TextStyle(fontSize: 11, color: kMuted)),
                  onTap: () => Navigator.pop(c, 'fo:$t'),
                ),
            ],
            if (_file) const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 6), child: Text('الحفظ والتحميل على الريسيفر من صفحة الملف (ارجع لورا).', style: TextStyle(fontSize: 11, color: kMuted))),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
    if (r == null || !mounted) return;
    if (r.startsWith('fo:')) return chFileOnlyDialog(context, r.substring(3), note: r.contains('تخطي') ? 'التخطي والإخفاء بالملف والفلاشة بس — الريسيفر مش بيقبله بالشبكة' : null);
    switch (r) {
      case 'chfile':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const ChFileScreen()));
        return;
      case 'satspage':
        return _satsPage();
      case 'cmpfile':
        return _cmpFile();
      case 'clean':
        return _cleanup();
      case 'ar':
        return _arabize();
      case 'fmt':
        return _formatNames();
      case 'cat':
        return _sortCats();
      case 'sat':
        return _sortSat();
      case 'recipe':
        return _recipe();
      case 'alpha':
        return _sortSheet();
      case 'restore':
        return _restoreFromFile();
      case 'dup':
        return _duplicates();
      case 'save':
        await chExportShare(orig, widget.gm.info);
        return;
      case 'dict':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const ChDictPage()));
      case 'cats':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const ChCatsPage()));
    }
  }

  static const Map<String, String> _cleanKinds = {'test': 'قنوات التجربة (test / service / spare …)', 'adult': 'قنوات الكبار', 'noname': 'من غير اسم', 'scr': 'المشفرة'};

  Future<void> _cleanup() async {
    final base = _scopeList;
    final kinds = <String>{'test', 'noname'};
    var pick = chCleanIds(base, kinds);
    final pv = _view;
    final pos = {for (var i = 0; i < pv.length; i++) pv[i].id: i + 1};
    final r = await showDialog<String>(
      context: context,
      builder: (d) => StatefulBuilder(builder: (d, ss) {
        final hits = [for (final c in base) if (chCleanIds([c], kinds).isNotEmpty) c];
        return AlertDialog(
          title: const Text('تنظيف'),
          content: SizedBox(
            width: double.maxFinite,
            height: 420,
            child: Column(children: [
              Wrap(spacing: 6, runSpacing: 4, children: [
                for (final e in _cleanKinds.entries)
                  FilterChip(
                    label: Text('${e.value} (${chCleanIds(base, {e.key}).length})', style: const TextStyle(fontSize: 11)),
                    selected: kinds.contains(e.key),
                    onSelected: (v) => ss(() {
                      v ? kinds.add(e.key) : kinds.remove(e.key);
                      pick = chCleanIds(base, kinds);
                    }),
                  ),
              ]),
              const SizedBox(height: 4),
              const Text('شيل العلامة من أي قناة عايز تسيبها.', style: TextStyle(fontSize: 11, color: kMuted)),
              Expanded(
                child: hits.isEmpty
                    ? const Center(child: Text('مفيش قنوات كده ✓'))
                    : ListView(children: [
                        for (final c in hits)
                          CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: pick.contains(c.id),
                            onChanged: (v) => ss(() => v == true ? pick.add(c.id) : pick.remove(c.id)),
                            title: Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.centerLeft, child: Text('${pos[c.id]}. ${c.name.isEmpty ? '(من غير اسم)' : c.name}', style: const TextStyle(fontSize: 13)))),
                            subtitle: Text([if (chIsTest(c)) 'تجربة', if (chIsAdult(c)) 'كبار', if (chNoName(c)) 'من غير اسم', if (c.scrambled) 'مشفرة'].join(' • '), style: const TextStyle(fontSize: 10)),
                          ),
                      ]),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('إغلاق')),
            TextButton(onPressed: pick.isEmpty ? null : () => Navigator.pop(d, 'sel'), child: Text('حددهم (${pick.length})')),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: kBad), onPressed: pick.isEmpty ? null : () => Navigator.pop(d, 'del'), child: Text('امسحهم (${pick.length})')),
          ],
        );
      }),
    );
    if (r == null || !mounted) return;
    setState(() {
      selMode = true;
      sel
        ..clear()
        ..addAll(pick);
    });
    if (r == 'del') await _deleteSelected(); // فيه تحذير إن المسح نهائي + نسخة احتياطي الأول
  }

  /// معاينة قديم ← جديد، وكل سطر عليه علامة. بيرجّع اللي فضل متعلّم
  Future<List<(StbChannel, String)>?> _previewRenames(String title, List<(StbChannel, String)> renames, {Widget? extra}) async {
    final keep = <String>{for (final r in renames) r.$1.id};
    return showDialog<List<(StbChannel, String)>>(
      context: context,
      builder: (d) => StatefulBuilder(builder: (d, ss) {
        final longer = renames.where((r) => keep.contains(r.$1.id) && r.$2.length > r.$1.name.length).length;
        return AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: Column(children: [
              if (extra != null) extra,
              if (longer > 0) Text('⚠️ $longer اسم هيبقى أطول من الأول — الريسيفر ممكن يقصّه', style: TextStyle(fontSize: 12, color: kGold)),
              Row(children: [
                TextButton(onPressed: () => ss(() => keep.addAll(renames.map((r) => r.$1.id))), child: const Text('الكل')),
                TextButton(onPressed: () => ss(keep.clear), child: const Text('ولا حاجة')),
              ]),
              Expanded(
                child: ListView(children: [
                  for (final r in renames)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: keep.contains(r.$1.id),
                      onChanged: (v) => ss(() => v == true ? keep.add(r.$1.id) : keep.remove(r.$1.id)),
                      title: Text(r.$2, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      subtitle: Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.centerLeft, child: Text('كان: ${r.$1.name}', style: const TextStyle(fontSize: 11)))),
                    ),
                ]),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
            FilledButton(onPressed: keep.isEmpty ? null : () => Navigator.pop(d, [for (final r in renames) if (keep.contains(r.$1.id)) r]), child: Text('غيّر ${keep.length} ${_file ? 'في الملف' : 'على الريسيفر'}')),
          ],
        );
      }),
    );
  }

  /// يبعت الأسامي (1001) واحدة واحدة + نسخة احتياطي الأول + تأكيد من الريسيفر
  Future<void> _runRenames(List<(StbChannel, String)> renames, {bool backup = true}) async {
    if (renames.isEmpty) return;
    setState(() {
      busy = true;
      cancel = false;
      progress = 'بحفظ نسخة احتياطي…';
    });
    var sent = 0;
    try {
      if (backup) await chWriteFiles(orig, widget.gm.info);
      for (final r in renames) {
        if (cancel) break;
        setState(() => progress = 'اسم ${sent + 1} من ${renames.length}');
        await widget.gm.renameChannel(r.$1, r.$2);
        sent++;
        await _wait(300);
      }
      final got = await _refreshKeepPlan();
      final done = renames.take(sent).where((r) => got.any((g) => g.id == r.$1.id && g.name == r.$2)).length;
      AppLog.add('STB', 'أدوات/أسامي: اتبعت $sent من ${renames.length}، اتأكد $done');
      msg(cancel ? 'وقفت بإيدك — اتغير $done اسم' : done == sent ? 'اتغيروا ✓ ($done اسم)' : 'اتبعت $sent، واللي اتأكد منه من الريسيفر $done بس — ابعتلي السجل.$_lockHint');
    } catch (e) {
      AppLog.add('STB', 'أدوات/أسامي ✗ $e');
      msg('خطأ وقفني بعد $sent اسم: $e');
      try {
        await _refreshKeepPlan();
      } catch (_) {}
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _arabize() async {
    final dict = ChEditStore.dict();
    final renames = <(StbChannel, String)>[
      for (final c in _scopeList)
        if (chArabize(c.name, dict) case final a?) (c, a)
    ];
    if (renames.isEmpty) {
      toast(context, 'مفيش أسامي لقيتها في القاموس — زوّد عليه من «قاموس التعريب»');
      return;
    }
    final ok = await _previewRenames('تعريب ${renames.length} اسم', renames,
        extra: Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () async {
              Navigator.pop(context);
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const ChDictPage()));
              if (mounted) await _arabize();
            },
            icon: const Icon(Icons.menu_book_rounded, size: 18),
            label: const Text('عدّل القاموس'),
          ),
        ));
    if (ok == null || !mounted) return;
    await _runRenames(ok);
  }

  Future<ChFmtOpts?> _askFmt(List<StbChannel> base) async {
    var o = ChEditStore.fmt();
    return showDialog<ChFmtOpts>(
      context: context,
      builder: (d) => StatefulBuilder(builder: (d, ss) {
        final n = chFormatPlan(base, o).length;
        return AlertDialog(
          title: const Text('تنسيق الأسامي'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('دايماً: يشيل المسافات الزيادة، والرموز (* # ~ |) والعلامات اللي في أول وآخر الاسم، والحروف المخفية.', style: TextStyle(fontSize: 12, color: kMuted)),
              SwitchListTile(dense: true, contentPadding: EdgeInsets.zero, title: const Text('شيل التطويل (ـ)'), value: o.removeTatweel, onChanged: (v) => ss(() => o = ChFmtOpts(removeTatweel: v, titleCase: o.titleCase, even: o.even, maxLen: o.maxLen))),
              SwitchListTile(dense: true, contentPadding: EdgeInsets.zero, title: const Text('أول حرف كابيتال في الكلام الإنجليزي الصغير'), subtitle: const Text('nile drama ← Nile Drama (الكلام الكابيتال زي MBC مبيتلمسش)', style: TextStyle(fontSize: 10)), value: o.titleCase, onChanged: (v) => ss(() => o = ChFmtOpts(removeTatweel: o.removeTatweel, titleCase: v, even: o.even, maxLen: o.maxLen))),
              SwitchListTile(dense: true, contentPadding: EdgeInsets.zero, title: const Text('ساوي أطوال الأسامي العربي بالتطويل'), subtitle: const Text('الأسامي تبان على الريسيفر بنفس الطول', style: TextStyle(fontSize: 10)), value: o.even, onChanged: (v) => ss(() => o = ChFmtOpts(removeTatweel: o.removeTatweel, titleCase: o.titleCase, even: v, maxLen: o.maxLen))),
              if (o.even) ...[
                Text('أقصى طول: ${o.maxLen} حرف (الأطول من كده مبيتطولش)', style: const TextStyle(fontSize: 12)),
                Slider(value: o.maxLen.toDouble(), min: 8, max: 40, divisions: 32, label: '${o.maxLen}', onChanged: (v) => ss(() => o = ChFmtOpts(removeTatweel: o.removeTatweel, titleCase: o.titleCase, even: o.even, maxLen: v.round()))),
                Text('⚠️ الريسيفر ممكن يقص الأسامي الطويلة — 20 أمان', style: TextStyle(fontSize: 11, color: kGold)),
              ],
              const SizedBox(height: 6),
              Text('هيتغير $n اسم', style: TextStyle(fontWeight: FontWeight.w800, color: kGold)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(d, o), child: const Text('شوف التغيير')),
          ],
        );
      }),
    );
  }

  Future<void> _formatNames() async {
    final base = _scopeList;
    final o = await _askFmt(base);
    if (o == null || !mounted) return;
    await ChEditStore.setFmt(o);
    final renames = chFormatPlan(base, o);
    if (renames.isEmpty) {
      toast(context, 'الأسامي متظبطة أصلاً ✓');
      return;
    }
    final ok = await _previewRenames('تنسيق ${renames.length} اسم', renames);
    if (ok == null || !mounted) return;
    await _runRenames(ok);
  }

  /// النطاق للترتيب: (اتلغى؟، القنوات — null = كل القايمة)
  Future<(bool, Set<String>?, String)> _pickSortScope() async {
    if (_sub) return (true, sel.isNotEmpty ? {...sel} : _viewIds, sel.isNotEmpty ? 'المتحدد' : viewName);
    final r = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kSurface,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SectionTitle('ترتّب إيه؟', icon: Icons.filter_alt_rounded),
          const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 6), child: Text('قمر واحد (زي النايل سات) أسرع بكتير من القايمة كلها', style: TextStyle(fontSize: 11, color: kMuted))),
          ListTile(leading: Icon(Icons.satellite_alt_rounded, color: kGold), title: const Text('قنوات قمر واحد'), subtitle: const Text('بيترتبوا جوه أماكنهم، والباقي ثابت', style: TextStyle(fontSize: 11)), onTap: () => Navigator.pop(c, 'sat')),
          if (sel.isNotEmpty) ListTile(leading: Icon(Icons.check_box_rounded, color: kGold), title: Text('المتحدد بس (${sel.length})'), onTap: () => Navigator.pop(c, 'sel')),
          ListTile(leading: Icon(Icons.list_rounded, color: kGold), title: Text('كل القنوات (${plan.length})'), onTap: () => Navigator.pop(c, 'all')),
          SizedBox(height: 8),
        ]),
      ),
    );
    if (r == null || !mounted) return (false, null, '');
    if (r == 'all') return (true, null, 'كل القنوات');
    if (r == 'sel') return (true, {...sel}, 'المتحدد');
    final s = await pickSatSheet(context, widget.gm, plan, hint: 'دوس على القمر اللي عايز ترتّب قنواته');
    if (s == null) return (false, null, '');
    return (true, {for (final c in plan) if (gmSatOf(c.id) == s.index) c.id}, _satLabel(s));
  }

  /// يعرض عدد الحركات والوقت التقريبي، ولو وافق يحط الخطة ويطبّق
  Future<void> _offerPlan(String title, List<StbChannel> next, {String details = ''}) async {
    final moves = _moves(orig, next).length;
    if (moves == 0) {
      toast(context, 'الترتيب ده موجود أصلاً ✓');
      return;
    }
    final big = !_file && moves > 300;
    final r = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (details.isNotEmpty) Text(details, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 8),
          Text('$moves حركة — ${_file ? 'فوري (ملف)' : chMovesEta(moves)}', style: TextStyle(fontWeight: FontWeight.w800, color: kGold)),
          if (big) Padding(padding: EdgeInsets.only(top: 6), child: Text('⚠️ كتير. الأسرع ترتّب قمر واحد بس (زي النايل سات). وتقدر توقّف في النص، واللي اتبعت بيفضل.', style: TextStyle(fontSize: 12, color: kGold))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(d, 'plan'), child: const Text('حطه في الخطة بس')),
          FilledButton(onPressed: () => Navigator.pop(d, 'go'), child: const Text('طبّق')),
        ],
      ),
    );
    if (r == null || !mounted) return;
    setState(() => plan = next);
    if (r == 'go') {
      await _apply();
    } else {
      toast(context, 'الخطة اتغيرت. راجعها ودوس «${_file ? 'طبّق' : 'طبّق على الريسيفر'}» تحت');
    }
  }

  Future<void> _sortCats() async {
    final sc = await _pickSortScope();
    if (!sc.$1 || !mounted) return;
    final cats = ChEditStore.cats();
    final next = chReorderScope(plan, sc.$2, (l) => chSortByCats(l, cats));
    final scoped = sc.$2 == null ? plan : [for (final c in plan) if (sc.$2!.contains(c.id)) c];
    final cnt = List<int>.filled(cats.length + 1, 0);
    for (final c in scoped) {
      final x = chCatOf(c.name, cats);
      cnt[x < 0 ? cats.length : x]++;
    }
    final details = [for (var i = 0; i < cats.length; i++) if (cnt[i] > 0) '${cats[i].name}: ${cnt[i]}', if (cnt[cats.length] > 0) 'من غير تصنيف (في الآخر): ${cnt[cats.length]}'].join('\n');
    await _offerPlan('ترتيب ${sc.$3} بالتصنيفات', next, details: details);
  }

  Future<void> _sortSat() async {
    var sats = <StbSat>[];
    try {
      sats = await widget.gm.satellites();
    } catch (e) {
      AppLog.add('STB', 'ترتيب حسب القمر: سات ✗ $e');
    }
    if (!mounted) return;
    final next = chSortBySat(plan, sats);
    await _offerPlan('ترتيب حسب القمر', next, details: sats.isEmpty ? 'الريسيفر مرجّعش ترتيب الأقمار — هرتّب برقم القمر' : 'بترتيب الأقمار اللي على الريسيفر (${sats.length} قمر)');
  }

  // ---------- حركات صغيرة ----------
  Future<void> _moveBottom() async {
    if (sel.isEmpty) return;
    setState(() => plan = _within((l) => chMoveBottom(l, sel)));
    if (movesCount == 0) {
      toast(context, 'هما أصلاً في آخر القايمة');
      return;
    }
    await _apply();
  }

  void _step(bool up) {
    if (sel.isEmpty) return;
    _setPlan(_within((l) => up ? chStepUp(l, sel) : chStepDown(l, sel)), 'خطوة ${up ? 'لفوق' : 'لتحت'} (${sel.length} متحدد)');
    // v-ch6: من غير رسالة — الرسالة كانت بتغطي زرار «تطبيق» تحت 4 ثواني مع كل خطوة
  }

  // ---------- الوصفة الشهرية ----------
  Future<void> _recipe() async {
    final rc = ChEditStore.recipe();
    var doClean = rc['clean'] == true, doAr = rc['ar'] != false, doFmt = rc['fmt'] != false, doCat = rc['cat'] != false;
    final kinds = <String>{...((rc['kinds'] is List ? rc['kinds'] as List : const ['test', 'noname']).map((e) => '$e'))};
    final go = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, ss) => AlertDialog(
          title: const Text('الوصفة الشهرية'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('بعد كل بحث جديد على الريسيفر. اختياراتك بتتحفظ للمرة الجاية، وكله بيتعرض عليك قبل ما يتبعت.', style: TextStyle(fontSize: 12, color: kMuted)),
              CheckboxListTile(dense: true, contentPadding: EdgeInsets.zero, value: doClean, onChanged: (v) => ss(() => doClean = v == true), title: const Text('1. تنظيف (مسح نهائي)')),
              if (doClean)
                Wrap(spacing: 6, children: [
                  for (final e in _cleanKinds.entries) FilterChip(label: Text(e.value, style: const TextStyle(fontSize: 10)), selected: kinds.contains(e.key), onSelected: (v) => ss(() => v ? kinds.add(e.key) : kinds.remove(e.key))),
                ]),
              CheckboxListTile(dense: true, contentPadding: EdgeInsets.zero, value: doAr, onChanged: (v) => ss(() => doAr = v == true), title: const Text('2. تعريب تلقائي')),
              CheckboxListTile(dense: true, contentPadding: EdgeInsets.zero, value: doFmt, onChanged: (v) => ss(() => doFmt = v == true), title: const Text('3. تنسيق الأسامي'), subtitle: const Text('بآخر اختيارات حفظتها في «تنسيق الأسامي»', style: TextStyle(fontSize: 10))),
              CheckboxListTile(dense: true, contentPadding: EdgeInsets.zero, value: doCat, onChanged: (v) => ss(() => doCat = v == true), title: const Text('4. ترتيب بالتصنيفات'), subtitle: Text('على $_scopeLabel', style: const TextStyle(fontSize: 10))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('شوف اللي هيحصل')),
          ],
        ),
      ),
    );
    if (go != true || !mounted) return;
    await ChEditStore.setRecipe({'clean': doClean, 'ar': doAr, 'fmt': doFmt, 'cat': doCat, 'kinds': kinds.toList()});
    final scope = _scopeList;
    final scopeIds = {for (final c in scope) c.id};
    final del = doClean ? chCleanIds(scope, kinds) : <String>{};
    final keep = [for (final c in scope) if (!del.contains(c.id)) c];
    final dict = ChEditStore.dict();
    final names = <String, String>{for (final c in keep) c.id: doAr ? (chArabize(c.name, dict) ?? c.name) : c.name};
    if (doFmt) {
      final f = chFormatPlan(keep, ChEditStore.fmt(), pre: names);
      for (final r in f) {
        names[r.$1.id] = r.$2;
      }
    }
    final renames = [for (final c in keep) if (names[c.id] != c.name && names[c.id]!.trim().isNotEmpty) (c, names[c.id]!)];
    final cats = ChEditStore.cats();
    final afterDel = [for (final c in plan) if (!del.contains(c.id)) c];
    final sortScope = (selMode && sel.isNotEmpty) || _sub ? scopeIds.difference(del) : null;
    final sorted = doCat ? chReorderScope(afterDel, sortScope, (l) => chSortByCats(l, cats, names: names)) : afterDel;
    final mv = doCat ? _moves(afterDel, sorted).length : 0;
    if (del.isEmpty && renames.isEmpty && mv == 0) {
      toast(context, 'مفيش حاجة تتغير ✓');
      return;
    }
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('الوصفة الشهرية'),
        content: SizedBox(
          width: double.maxFinite,
          height: 380,
          child: ListView(children: [
            if (del.isNotEmpty) ...[
              Text('🗑 هيتمسح ${del.length} قناة نهائي (مبترجعش غير ببحث جديد):', style: const TextStyle(fontWeight: FontWeight.w800, color: kBad)),
              for (final c in scope.where((c) => del.contains(c.id)).take(30)) Directionality(textDirection: TextDirection.ltr, child: Text('• ${c.name.isEmpty ? '(من غير اسم)' : c.name}', style: const TextStyle(fontSize: 12))),
              if (del.length > 30) Text('… و${del.length - 30} كمان', style: const TextStyle(fontSize: 12, color: kMuted)),
              const Divider(),
            ],
            if (renames.isNotEmpty) ...[
              Text('✏️ هيتغير ${renames.length} اسم:', style: TextStyle(fontWeight: FontWeight.w800, color: kGold)),
              for (final r in renames.take(40)) Text('${r.$1.name}  ←  ${r.$2}', style: TextStyle(fontSize: 12)),
              if (renames.length > 40) Text('… و${renames.length - 40} كمان', style: const TextStyle(fontSize: 12, color: kMuted)),
              const Divider(),
            ],
            if (mv > 0) ...[
              Text('↕️ الترتيب: حوالي $mv حركة — ${_file ? 'فوري (ملف)' : chMovesEta(mv)}', style: TextStyle(fontWeight: FontWeight.w800, color: kGold)),
              if (mv > 300) Text('⚠️ كتير — الأسرع تختار قنوات قمر واحد الأول (زرار «سات») وتشغّل الوصفة عليها.', style: TextStyle(fontSize: 12, color: kGold)),
            ],
            const SizedBox(height: 6),
            const Text('هحفظ نسخة احتياطي الأول. تقدر توقّف في أي وقت.', style: TextStyle(fontSize: 11, color: kMuted)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('ابدأ')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      busy = true;
      cancel = false;
      progress = 'بحفظ نسخة احتياطي…';
    });
    try {
      final f = await chWriteFiles(orig, widget.gm.info);
      AppLog.add('STB', 'وصفة: نسخة احتياطي ${f.first.path} — مسح ${del.length}، أسامي ${renames.length}، حركات ~$mv');
      if (del.isNotEmpty) {
        final list = [for (final c in plan) if (del.contains(c.id)) c];
        for (var k = 0; k < list.length; k += 50) {
          if (cancel) break;
          final part = list.sublist(k, min(k + 50, list.length));
          setState(() => progress = 'بمسح ${min(k + 50, list.length)} من ${list.length}');
          await widget.gm.deleteChannels(part);
          await _wait(400);
        }
        final got = await _fresh();
        orig = got;
        plan = [...got];
        sel.removeWhere((id) => !got.any((g) => g.id == id));
        await widget.onChanged();
      }
      if (cancel) {
        msg('وقفت بإيدك');
      } else {
        final live = {for (final c in plan) c.id: c};
        final rn = [for (final r in renames) if (live[r.$1.id] != null) (live[r.$1.id]!, r.$2)];
        setState(() => busy = false);
        if (rn.isNotEmpty) await _runRenames(rn, backup: false);
        if (!cancel && doCat && mounted) {
          final ids = sortScope?.where((id) => plan.any((c) => c.id == id)).toSet();
          final next = chReorderScope(plan, ids, (l) => chSortByCats(l, cats));
          if (_moves(orig, next).isNotEmpty) {
            setState(() => plan = next);
            await _apply(again: true);
          } else {
            msg('الوصفة خلصت ✓');
          }
        } else if (!cancel) {
          msg('الوصفة خلصت ✓');
        }
        return;
      }
    } catch (e) {
      AppLog.add('STB', 'وصفة ✗ $e');
      msg('خطأ وقفني: $e');
      try {
        await _refreshKeepPlan();
      } catch (_) {}
    }
    if (mounted) setState(() => busy = false);
  }

  /// v-file: تخطي / إخفاء على الملف (لو كلهم متعلّمين → بيشيلها، وإلا بيحطها)
  Future<void> _fileFlag(String k) async {
    final g = widget.gm as FileGm;
    final list = [for (final c in plan) if (sel.contains(c.id)) c];
    if (list.isEmpty) return;
    final on = !list.every((c) => g.flag(c, k));
    final (n, err) = g.setFlags(list, k, on);
    await _refreshKeepPlan();
    if (!mounted) return;
    setState(() {});
    final what = k == 'Skip' ? (on ? 'اتعلّموا تخطي' : 'التخطي اتشال') : (on ? 'اتخفوا' : 'ظهروا');
    toast(context, err != null && n == 0 ? err : '$what ✓ ($n قناة)${err != null ? ' — $err' : ''}');
  }

  Widget _selBar() => Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 6),
        padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
        decoration: BoxDecoration(color: kSurface2, borderRadius: BorderRadius.circular(12), border: Border.all(color: kGold.withValues(alpha: 0.5))),
        child: Column(children: [
          Row(children: [
            Expanded(child: Text('متحدد: ${sel.length} من ${_view.length}', style: TextStyle(fontWeight: FontWeight.w800, color: kGold))),
            TextButton(onPressed: busy ? null : () => setState(() => sel.addAll((_filterOn ? _shownRows().map((r) => r.$2) : _view).map((c) => c.id))), child: Text('الكل')),
            TextButton(onPressed: busy || sel.isEmpty ? null : () => setState(() { sel.clear(); _onlySel = false; }), child: const Text('ولا حاجة')),
            IconButton(tooltip: 'اختيار سريع', onPressed: busy ? null : _quickSelect, icon: Icon(Icons.checklist_rounded, color: kGold)),
          ]),
          Row(children: [
            Expanded(child: FilledButton.icon(onPressed: busy || sel.isEmpty ? null : _moveSelected, icon: const Icon(Icons.drive_file_move_rounded), label: const Text('نقل'))),
            const SizedBox(width: 6),
            Expanded(child: OutlinedButton.icon(onPressed: busy || sel.isEmpty ? null : _moveTop, icon: const Icon(Icons.vertical_align_top_rounded, size: 18), label: FittedBox(child: Text(_sub ? 'لأول القمر' : 'لأول القايمة')))),
            const SizedBox(width: 6),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: kBad),
                onPressed: busy || sel.isEmpty ? null : _deleteSelected,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('مسح'),
              ),
            ),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: busy || sel.isEmpty ? null : _renameSelected, icon: const Icon(Icons.drive_file_rename_outline_rounded, size: 18), label: const FittedBox(child: Text('الأسامي')))),
            const SizedBox(width: 6),
            Expanded(child: OutlinedButton.icon(onPressed: busy || sel.isEmpty ? null : _lockSelected, icon: const Icon(Icons.lock_outline_rounded, size: 18), label: const FittedBox(child: Text('قفل/فتح')))),
            const SizedBox(width: 6),
            Expanded(child: OutlinedButton.icon(onPressed: busy || _view.isEmpty ? null : _duplicates, icon: const Icon(Icons.content_copy_rounded, size: 18), label: const FittedBox(child: Text('المكرر')))),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: busy || sel.isEmpty ? null : _moveBottom, icon: const Icon(Icons.vertical_align_bottom_rounded, size: 18), label: FittedBox(child: Text(_sub ? 'لآخر القمر' : 'لآخر القايمة')))),
            const SizedBox(width: 6),
            Expanded(child: OutlinedButton.icon(onPressed: busy || sel.isEmpty ? null : () => _step(true), icon: const Icon(Icons.arrow_upward_rounded, size: 18), label: const FittedBox(child: Text('خطوة لفوق')))),
            const SizedBox(width: 6),
            Expanded(child: OutlinedButton.icon(onPressed: busy || sel.isEmpty ? null : () => _step(false), icon: const Icon(Icons.arrow_downward_rounded, size: 18), label: const FittedBox(child: Text('خطوة لتحت')))),
          ]),
          if (_file) ...[
            const SizedBox(height: 4),
            Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: busy || sel.isEmpty ? null : () => _fileFlag('Skip'), icon: const Icon(Icons.skip_next_rounded, size: 18), label: const FittedBox(child: Text('تخطي/رجّع')))),
              const SizedBox(width: 6),
              Expanded(child: OutlinedButton.icon(onPressed: busy || sel.isEmpty ? null : () => _fileFlag('Hide'), icon: const Icon(Icons.visibility_off_rounded, size: 18), label: const FittedBox(child: Text('إخفاء/إظهار (تجريبي)')))),
            ]),
          ] else ...[
            // chedit6: باينين بس رمادي — بالملف بس
            const SizedBox(height: 4),
            Row(children: [
              Expanded(
                  child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: kMuted, side: BorderSide(color: kMuted.withValues(alpha: 0.3))),
                      onPressed: busy ? null : () => chFileOnlyDialog(context, 'تخطي / إخفاء', note: 'التخطي والإخفاء بالملف والفلاشة بس — الريسيفر مش بيقبله بالشبكة'),
                      icon: const Icon(Icons.usb_rounded, size: 18),
                      label: const FittedBox(child: Text('تخطي / إخفاء — بالملف بس')))),
            ]),
          ],
        ]),
      );

  /// [from]/[to] = أماكن في القايمة الظاهرة (القمر لوحده أو كل القنوات)
  void _moveTo(int from, int to) {
    if (from == to) return;
    _setPlan(
        _within((l) {
          if (from < 0 || from >= l.length) return l;
          final c = l.removeAt(from);
          l.insert(to.clamp(0, l.length), c);
          return l;
        }),
        'نقل ${from + 1} ← ${to + 1}');
  }

  Future<void> _askNumber(int i) async {
    final vw = _view;
    final c = vw[i];
    final ctrl = TextEditingController();
    final v = await showDialog<int>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('انقل «${c.name}»'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_sub ? 'دلوقتي رقم ${i + 1} في القمر ده (رقم ${plan.indexOf(c) + 1} في القايمة كلها)' : 'دلوقتي في المكان ${i + 1}', style: const TextStyle(color: kMuted, fontSize: 12)),
          const SizedBox(height: 10),
          Directionality(
            textDirection: TextDirection.ltr,
            child: TextField(controller: ctrl, autofocus: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: '${_sub ? 'المكان الجديد جوه القمر' : 'المكان الجديد'} (1 إلى ${vw.length})', border: const OutlineInputBorder(), isDense: true)),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, int.tryParse(ctrl.text.trim())), child: const Text('انقل')),
        ],
      ),
    );
    if (v == null || !mounted) return;
    if (v < 1 || v > vw.length) {
      toast(context, 'اكتب رقم من 1 لـ ${vw.length}');
      return;
    }
    _moveTo(i, v - 1);
  }

  Future<void> _sortSheet() async {
    final r = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kSurface,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SectionTitle(_sub ? 'رتّب $viewName أبجدي' : 'رتّب أبجدي', icon: Icons.sort_by_alpha_rounded),
          ListTile(leading: Icon(Icons.sort_by_alpha_rounded, color: kGold), title: const Text('A إلى Z (إنجليزي الأول، بعدين العربي)'), subtitle: const Text('بالتطبيق: حركات قناة قناة، فيه شريط تقدم', style: TextStyle(fontSize: 11)), onTap: () => Navigator.pop(c, 'en')),
          ListTile(leading: Icon(Icons.sort_by_alpha_rounded, color: kGold), title: Text('أ إلى ي (العربي الأول، بعدين الإنجليزي)'), onTap: () => Navigator.pop(c, 'ar')),
          if (!_sub && !_file)
            ListTile(
              enabled: _rxSortTypes?.isNotEmpty ?? true,
              leading: Icon(Icons.memory_rounded, color: kGold),
              title: Text('ترتيب الريسيفر نفسه'),
              subtitle: Text(_rxSortTypes != null && _rxSortTypes!.isEmpty ? 'الريسيفر ده مبيرجّعش أنواع ترتيب — استخدم ترتيب التطبيق (أبجدي / التصنيفات / حسب القمر)' : 'الأنواع اللي الريسيفر بيرجّعها', style: const TextStyle(fontSize: 11)),
              onTap: () => Navigator.pop(c, 'rx'),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (r == null || !mounted) return;
    if (r == 'rx') {
      await _receiverSort();
    } else {
      setState(() => plan = _within((l) => chSorted(l, arabicFirst: r == 'ar')));
      toast(context, 'الخطة اتغيرت. راجعها ودوس «${_file ? 'طبّق' : 'طبّق على الريسيفر'}» تحت');
    }
  }

  /// v-ch5: أنواع ترتيب الريسيفر (طلب 18). null = لسه مسألناش. فاضية = الريسيفر مبيرجّعش SortTypeList (زي H8 mini XR)
  static List<String>? _rxSortTypes;

  /// v-ch5: لما الريسيفر مبيرجّعش أنواع ترتيب — بدل ما نقف، بنعرض ترتيب التطبيق نفسه
  Future<void> _appSortsInstead() async {
    final r = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kSurface,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SectionTitle('رتّب بالتطبيق', icon: Icons.sort_rounded),
          const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text('الريسيفر ده مرجّعش أنواع ترتيب (طلب 18 رجع من غير SortTypeList)، فمش هنخمّن أوامر. التطبيق يقدر يرتب بنفسه وبعدين يطبّق الحركات:', style: TextStyle(fontSize: 12, color: kMuted))),
          ListTile(leading: Icon(Icons.sort_by_alpha_rounded, color: kGold), title: const Text('أ إلى ي (العربي الأول)'), onTap: () => Navigator.pop(c, 'ar')),
          ListTile(leading: Icon(Icons.sort_by_alpha_rounded, color: kGold), title: Text('A إلى Z (الإنجليزي الأول)'), onTap: () => Navigator.pop(c, 'en')),
          ListTile(leading: Icon(Icons.category_rounded, color: kGold), title: const Text('ترتيب بالتصنيفات'), onTap: () => Navigator.pop(c, 'cat')),
          if (!_sub) ListTile(leading: Icon(Icons.satellite_alt_rounded, color: kGold), title: const Text('ترتيب حسب القمر'), onTap: () => Navigator.pop(c, 'sat')),
          if (_hubOk) ListTile(leading: Icon(Icons.satellite_alt_rounded, color: kGold), title: const Text('رتّب قمر قمر (صفحة الأقمار)'), onTap: () => Navigator.pop(c, 'hub')),
          SizedBox(height: 8),
        ]),
      ),
    );
    if (r == null || !mounted) return;
    switch (r) {
      case 'ar':
      case 'en':
        setState(() => plan = _within((l) => chSorted(l, arabicFirst: r == 'ar')));
        toast(context, 'الخطة اتغيرت. راجعها ودوس «${_file ? 'طبّق' : 'طبّق على الريسيفر'}» تحت');
      case 'cat':
        return _sortCats();
      case 'sat':
        return _sortSat();
      case 'hub':
        _backToHub();
    }
  }

  Future<void> _receiverSort() async {
    try {
      if (_rxSortTypes != null && _rxSortTypes!.isEmpty) return await _appSortsInstead();
      final (types, cur) = await widget.gm.sortTypes();
      _rxSortTypes = types;
      if (types.isEmpty) {
        AppLog.add('STB', 'sort types: الريسيفر رجّع من غير SortTypeList — بنعرض ترتيب التطبيق بدلها');
        if (mounted) await _appSortsInstead();
        return;
      }
      if (!mounted) return;
      final i = await showModalBottomSheet<int>(
        context: context,
        backgroundColor: kSurface,
        showDragHandle: true,
        builder: (c) => ListView(shrinkWrap: true, children: [
          SectionTitle(widget.radio ? 'ترتيب الريسيفر: الراديو' : 'ترتيب الريسيفر: التلفزيون', icon: Icons.memory_rounded),
          for (var k = 0; k < types.length; k++) ListTile(title: Text(types[k]), trailing: k == cur ? const Icon(Icons.check_rounded) : null, onTap: () => Navigator.pop(c, k)),
        ]),
      );
      if (i == null || !mounted) return;
      if (!await confirm(context, 'الترتيب هيتغير على الريسيفر نفسه (${types[i]}). هحفظ نسخة احتياطي قبلها. تكمل؟')) return;
      await chWriteFiles(orig, widget.gm.info);
      await widget.gm.sortBy(i, widget.radio);
      await _wait(900);
      await widget.onChanged();
      if (!mounted) return;
      final fresh = (await widget.gm.channels()).where((c) => c.radio == widget.radio).toList();
      setState(() {
        orig = fresh;
        plan = [...fresh];
      });
      toast(context, 'اتبعت. القايمة اتحدّثت من الريسيفر');
    } catch (e) {
      if (mounted) toast(context, 'خطأ: $e');
    }
  }

  // ---------- chedit6: «قارن بملف قنوات» ----------
  Future<void> _cmpFile() async {
    final d = _doc;
    if (d != null) {
      // ملف: صفحة المقارنة الكاملة (فيها التخطي والترددات كمان)
      if (!await _flushFilePlan() || !mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => ChFComparePage(doc: d)));
      if (mounted) await _reloadFile();
      return;
    }
    final r = await FilePicker.pickFile(type: FileType.any);
    if (r == null || !mounted) return;
    final b = await r.readAsBytes();
    if (!mounted) return;
    final x = ChFDoc.parse(r.name, b);
    if ((x.fmt != 'sdx' && x.fmt != 'chl') || x.tv.length + x.radio.length == 0) {
      toast(context, 'ده مش ملف قنوات أعرف أقراه (${x.readOnly ?? x.fmt})');
      return;
    }
    final file = [for (final c in chfApplyList(x)) if (c.radio == widget.radio) c];
    await cmpWith(r.name, file);
  }

  /// [file] = قنوات الملف (من نفس النوع تلفزيون/راديو) — منفصلة علشان الاختبار
  @visibleForTesting
  Future<void> cmpWith(String fileName, List<ChApplyCh> file) async {
    final vw = _view;
    final m = chMatchRxFile(vw, file);
    final ren = <(StbChannel, String)>[
      for (final c in vw)
        if (m[c] case final p? when p.name.trim().isNotEmpty && p.name.trim() != c.name.trim()) (c, p.name.trim())
    ];
    final locks = [for (final c in vw) if (m[c] case final p? when p.lock != c.locked) c];
    final next = _within((l) => chOrderLikeFile(l, m, file));
    final mv = _moves(orig, next).length;
    AppLog.add('SORT', 'مقارنة بملف $fileName: ${_sub ? 'قمر $viewName' : 'كل القنوات'} ${vw.length} • اتطابق ${m.length} • أسامي ${ren.length} • قفل ${locks.length} • ترتيب $mv حركة');
    if (!mounted) return;
    final low = vw.isNotEmpty && m.length < vw.length * 0.5;
    final pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kSurface,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SectionTitle('قارن بـ $fileName', icon: Icons.compare_arrows_rounded),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Text('${_sub ? 'قنوات $viewName' : 'كل القنوات'}: ${vw.length} • اتطابق مع الملف ${m.length}${low ? '\n⚠️ أقل من النص اتطابق — غالباً الملف من ريسيفر/بحث مختلف. راجع قبل ما تبعت.' : ''}\nالريسيفر بيتغير بالأوامر المعروفة بس (1001 أسامي / 1003 قفل / 1005 ترتيب)، وكل حاجة بتتعرض عليك الأول.',
                  style: TextStyle(fontSize: 11.5, color: low ? Colors.orangeAccent : kMuted)),
            ),
            ListTile(
              enabled: ren.isNotEmpty,
              leading: Icon(Icons.drive_file_rename_outline_rounded, color: kGold),
              title: Text('انسخ الأسامي منه (${ren.length})'),
              subtitle: const Text('بتختار اللي عايزه قبل ما يتبعت', style: TextStyle(fontSize: 11)),
              onTap: () => Navigator.pop(c, 'ren'),
            ),
            ListTile(
              enabled: mv > 0,
              leading: Icon(Icons.sort_rounded, color: kGold),
              title: Text('رتّب زيه ($mv حركة)'),
              subtitle: const Text('بيتحط في الخطة — وبعدين «طبّق على الريسيفر»', style: TextStyle(fontSize: 11)),
              onTap: () => Navigator.pop(c, 'ord'),
            ),
            ListTile(
              enabled: locks.isNotEmpty,
              leading: Icon(Icons.lock_rounded, color: kGold),
              title: Text('انسخ القفل منه (${locks.length}) — تجريبي'),
              subtitle: const Text('بالباسورد', style: TextStyle(fontSize: 11)),
              onTap: () => Navigator.pop(c, 'lock'),
            ),
            ListTile(
              leading: const Icon(Icons.usb_rounded, color: kMuted),
              title: const Text('التخطي / الترددات الناقصة / أسامي الأقمار', style: TextStyle(color: kMuted)),
              subtitle: const Text('بالملف والفلاشة بس — الريسيفر مش بيقبله بالشبكة', style: TextStyle(fontSize: 11, color: kMuted)),
              onTap: () => Navigator.pop(c, 'fo'),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
    if (pick == null || !mounted) return;
    switch (pick) {
      case 'ren':
        final keep = await _previewRenames('الأسامي من $fileName', ren);
        if (keep == null || keep.isEmpty || !mounted) return;
        AppLog.add('STB', 'مقارنة بملف: هبعت ${keep.length} اسم (1001)');
        await _runRenames(keep);
      case 'ord':
        await _offerPlan('رتّب زي $fileName', next, details: '${m.length} قناة بترتيبهم في الملف، والباقي (${vw.length - m.length}) في الآخر بنفس ترتيبهم.');
      case 'lock':
        await _lockFlip(locks, 'القفل من $fileName');
      case 'fo':
        await chFileOnlyDialog(context, 'التخطي / الترددات / الأقمار');
    }
  }

  /// بيقلب قفل [targets] (1003 بيقلب الحالة) — بعد باسورد، ويتأكد من الريسيفر
  Future<void> _lockFlip(List<StbChannel> targets, String what) async {
    if (targets.isEmpty) return;
    final on = targets.where((c) => !c.locked).length;
    if (!await confirm(context, '$what: هقفل $on وهفتح ${targets.length - on} قناة على ${_file ? 'الملف' : 'الريسيفر'}. تكمل؟') || !mounted) return;
    final p = _file ? 'ملف' : await askText(context, 'باسورد الريسيفر', obscure: true, type: TextInputType.number);
    if (p == null || p.isEmpty || !mounted) return;
    setState(() {
      busy = true;
      cancel = false;
      progress = 'بتأكد من الباسورد…';
    });
    try {
      if (!await widget.gm.passwordOk(p)) {
        msg('الباسورد غلط — مبعتش حاجة');
        setState(() => busy = false);
        return;
      }
      for (var k = 0; k < targets.length; k += 50) {
        if (cancel) break;
        final part = targets.sublist(k, min(k + 50, targets.length));
        setState(() => progress = 'قفل/فتح ${min(k + 50, targets.length)} من ${targets.length}');
        await widget.gm.lockChannels(part);
        await _wait(500);
      }
      final got = await _refreshKeepPlan();
      final done = targets.where((c) => got.any((g) => g.id == c.id && g.locked != c.locked)).length;
      AppLog.add('STB', '$what: ${targets.length} قناة، اتأكد $done');
      msg(done == targets.length ? 'اتغير القفل ✓ ($done قناة)' : 'اتأكد $done من ${targets.length} بس — ابعتلي السجل.$_lockHint');
    } catch (e) {
      AppLog.add('STB', '$what ✗ $e');
      msg('خطأ: $e');
      try {
        await _refreshKeepPlan();
      } catch (_) {}
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _restoreFromFile() async {
    try {
      final r = await FilePicker.pickFile(type: FileType.any);
      if (r == null) return;
      final j = jsonDecode(utf8.decode(await r.readAsBytes(), allowMalformed: true));
      final list = (j['channels'] as List).map((e) => '${(e as Map)['id']}').toList();
      final next = chOrderByIds(plan, list);
      final ids = list.toSet();
      final hit = plan.where((c) => ids.contains(c.id)).length;
      final rest = plan.length - hit;
      if (hit == 0) {
        if (mounted) toast(context, 'الملف مفيهوش قنوات موجودة على الريسيفر');
        return;
      }
      _setPlan(next, 'استرجاع من نسخة');
      if (mounted) toast(context, 'رجّعت ترتيب $hit قناة في الخطة (الأسماء والأقفال مبترجعش). ${rest == 0 ? '' : '$rest قناة مش في الملف اتحطت في الآخر. '}دوس «${_file ? 'طبّق' : 'طبّق على الريسيفر'}» تحت');
    } catch (e) {
      if (mounted) toast(context, 'الملف مش مفهوم: $e');
    }
  }

  List<String> _ids(List<StbChannel> l) => [for (final c in l) c.id];

  Future<List<StbChannel>> _fresh() async {
    await _wait(900);
    final all = await widget.gm.channels();
    _full = all;
    return all.where((c) => c.radio == widget.radio).toList();
  }

  /// sortfix: القايمة كلها بترتيب الريسيفر (تلفزيون + راديو) — بنحدّثها بالصفحات اللي بنقراها
  late List<StbChannel> _full = [...widget.channels];

  /// القراية الجزئية تنفع؟ (التلفزيون أول القايمة بنفس ترتيب orig، والراديو بعده) — غير كده قراية كاملة زي الأول
  bool _partialOk(int n) {
    if (_file || widget.radio || _full.length < n || orig.length != n) return false;
    for (var k = 0; k < _full.length; k++) {
      if (_full[k].radio != (k >= n)) return false;
      if (k < n && _full[k].id != orig[k].id) return false;
    }
    return true;
  }

  /// sortfix: بعد الحركة نقرا الصفحات اللي اتأثرت بس (lo..hi = الأماكن قبل الحركة) — كان بيقرا الـ4,700 قناة كلهم
  Future<List<StbChannel>> _readBack(int lo, int hi, int n) async {
    if (!_partialOk(n) || hi < 0) {
      AppLog.add('SORT', 'بقرا القايمة كلها (القراية الجزئية مش متاحة هنا)');
      return _freshSane(n);
    }
    await _wait(900);
    final pages = chPagesFor(lo, hi, _full.length);
    final got = <((int, int), List<StbChannel>)>[];
    try {
      for (final pg in pages) {
        got.add((pg, await widget.gm.channelsRange(pg.$1, pg.$2)));
      }
    } catch (e) {
      AppLog.add('SORT', 'قراية الصفحات ✗ $e — بقرا القايمة كلها');
      return _freshSane(n);
    }
    final m = chMergePages(_full, got);
    if (m == null) {
      AppLog.add('SORT', 'الصفحات اللي اتقرت مش متطابقة مع اللي معايا — بقرا القايمة كلها مرة واحدة');
      return _freshSane(n);
    }
    _full = m;
    AppLog.add('SORT', 'قريت ${pages.length} صفحة بس (${pages.first.$1}–${pages.last.$2}) بدل القايمة كلها');
    return m.where((c) => c.radio == widget.radio).toList();
  }

  /// sortfix: بعد الترتيب: القايمة اللي معانا بتتسلم لصفحة القنوات (ونتجاهل notify 2002 الجاية من حركاتنا)
  Future<void> _handOver() async {
    if (!_file) widget.gm.ownUntil = DateTime.now().millisecondsSinceEpoch + 6000;
    if (widget.onList != null && !_file && _full.isNotEmpty) {
      widget.onList!(_full);
      AppLog.add('SORT', 'القايمة الجديدة اتسلمت لصفحة القنوات (من غير قراية تانية)');
      return;
    }
    await widget.onChanged();
  }

  /// chedit8: قراية بعد الحركة — لو العدد مش زي الأول (قراية ناقصة/متلخبطة) نقرا تاني (لحد مرتين)
  Future<List<StbChannel>> _freshSane(int n) async {
    var got = await _fresh();
    for (var k = 0; k < 2 && got.length != n; k++) {
      AppLog.add('SORT', 'القايمة اللي اتقرت ${got.length} قناة بدل $n — بقراها تاني');
      got = await _fresh();
    }
    return got;
  }

  Future<void> _apply({bool again = false}) async {
    final moves = _moves(orig, plan);
    AppLog.add('SORT', 'طبّق: ${moves.length} حركة${_sub ? ' • قمر $viewName' : ''}${_file ? ' (ملف)' : ''}${again ? ' (تاني)' : ''}');
    if (moves.isEmpty) {
      msg('مفيش تغيير في الترتيب يتبعت');
      return;
    }
    final dupIds = <String>{}, seenIds = <String>{};
    for (final c in orig) {
      if (!seenIds.add(c.id)) dupIds.add(c.id);
    }
    final amb = moves.where((m) => dupIds.contains(m.$1.id) || dupIds.contains(m.$2.id)).length;
    if (amb > 0) AppLog.add('SORT', '$amb حركة فيها قناة رقمها مكرر على الريسيفر (${dupIds.take(5).join(',')}) — اتأكدت إن الريسيفر هيلاقي نفس القناة');
    if (!again && !await confirm(context, _file ? 'هغيّر ترتيب ${moves.length} حركة في الملف (على طول). الملف الأصلي بيفضل زي ما هو لحد ما تحفظ نسخة جديدة. تكمل؟' : 'هبعت ${moves.length} حركة للريسيفر${moves.length > 100 ? ' (${chMovesEta(moves.length)})' : ''} وهيتغير ترتيب القنوات عليه نفسه. هحفظ نسخة احتياطي الأول، وأول حركة هتتجرب لوحدها وأتأكد منها. تكمل؟')) {
      AppLog.add('SORT', 'اتلغى من رسالة التأكيد');
      return;
    }
    final want = [...plan];
    final firstDown = chMoveIsDown(orig, moves.first);
    setState(() {
      busy = true;
      cancel = false;
      progress = 'بحفظ نسخة احتياطي…';
    });
    final sim = [...orig];
    // sortfix: المدى اللي اتأثر علشان نقرا صفحاته بس (مش القايمة كلها)
    var spanLo = 1 << 30, spanHi = -1;
    Future<void> send((StbChannel, StbChannel) m) async {
      final from = chIdx(sim, m.$1), to = chIdx(sim, m.$2);
      if (from >= 0 && to >= 0) {
        spanLo = min(spanLo, min(from, to));
        spanHi = max(spanHi, max(from, to));
      }
      await widget.gm.moveChannel(m.$1, m.$2); // 1005 زي الأول: MoveToPosition = القناة الهدف
    }

    /// sortfix: أول حركة مااتطبقتش → منوقفش: نعيد التخطيط لتحت بس من القايمة الحقيقية ونكمل بيها
    Future<List<(StbChannel, StbChannel)>> replanDown(List<StbChannel> real) async {
      if (!_file) {
        final n = chUpBadCount(widget.gm) + 1;
        await Store.p.setString(chUpBadKey(widget.gm), '$n');
        AppLog.add('SORT', 'أول حركة مااتطبقتش — هعيد التخطيط لتحت بس من القايمة الحقيقية (مرة رقم $n للريسيفر ده${n >= 2 ? ' — من هنا ورايح كل الترتيب لتحت بس' : ''})');
      } else {
        AppLog.add('SORT', 'أول حركة مااتطبقتش في الملف — هعيد التخطيط لتحت بس ونكمل');
      }
      orig = real;
      plan = chReorderLike(real, want);
      sim
        ..clear()
        ..addAll(real);
      return chPlanMovesDown(real, plan);
    }

    void simMove((StbChannel, StbChannel) m) {
      final from = chIdx(sim, m.$1), to = chIdx(sim, m.$2);
      final c = sim.removeAt(from);
      sim.insert(to, c);
    }

    var q8 = false;
    void unq8() {
      if (q8) {
        q8 = false;
        widget.gm.quiet--;
      }
    }

    try {
      final f = await chWriteFiles(orig, widget.gm.info);
      AppLog.add('STB', 'ترتيب: نسخة احتياطي ${f.first.path}');
      // أول حركة لوحدها
      setState(() => progress = 'بجرّب أول حركة…');
      AppLog.add('SORT', 'أول حركة: «${moves.first.$1.name}» (${moves.first.$1.id}) لمكان «${moves.first.$2.name}» (${moves.first.$2.id}) • ${firstDown ? 'لتحت' : 'لفوق'}');
      widget.gm.quiet++;
      q8 = true;
      await send(moves.first);
      simMove(moves.first);
      var got = await _readBack(spanLo, spanHi, orig.length);
      final exact = listEquals(_ids(got), _ids(sim));
      final landed = exact || chMoveLanded(got, moves.first.$1, moves.first.$2, down: firstDown);
      AppLog.add('SORT', 'أول حركة: ${exact ? 'مطابقة بالظبط' : landed ? 'القناة اتنقلت لمكانها ✓ (فيه اختلاف في باقي القايمة — هكمل من القايمة الحقيقية)' : 'القناة مااتنقلتش للمكان المتوقع'}');
      var rest = moves.sublist(1);
      if (!landed) {
        // sortfix: أول حركة مااتطبقتش — منوقفش: خطة لتحت بس من القايمة الحقيقية ونكمل
        AppLog.add('STB', 'ترتيب: أول حركة مطابقتش. المتوقع ${_ids(sim).take(15).join(',')} | اللي حصل ${_ids(got).take(15).join(',')}');
        rest = await replanDown(got);
        AppLog.add('SORT', 'خطة جديدة لتحت بس: ${rest.length} حركة — مكمل من غير ما أوقف');
      } else if (!exact) {
        // القناة وصلت مكانها بس القايمة فيها فرق تاني → نقرا تاني نتأكد (ممكن القراية نفسها كانت متلخبطة)، ونخطط الباقي من اللي الريسيفر قاله فعلاً
        final again = await _freshSane(orig.length);
        AppLog.add('SORT', 'قراية تانية للتأكيد: ${listEquals(_ids(again), _ids(got)) ? 'نفس القايمة' : 'مختلفة عن الأولى — بعتمد التانية'}${listEquals(_ids(again), _ids(sim)) ? ' • ومطابقة للمتوقع ✓' : ''}');
        got = again;
        if (!listEquals(_ids(got), _ids(sim)) && !chMoveLanded(got, moves.first.$1, moves.first.$2, down: firstDown)) {
          AppLog.add('STB', 'ترتيب: أول حركة مطابقتش في القراية التانية. اللي حصل ${_ids(got).take(15).join(',')}');
          rest = await replanDown(got);
          AppLog.add('SORT', 'خطة جديدة لتحت بس: ${rest.length} حركة — مكمل من غير ما أوقف');
        } else {
          orig = got;
          sim
            ..clear()
            ..addAll(got);
          rest = _moves(got, chReorderLike(got, want));
          AppLog.add('SORT', 'خطة جديدة من القايمة الحقيقية: ${rest.length} حركة');
        }
      } else {
        orig = got; // sortfix: القايمة الحقيقية بعد أول حركة (علشان القراية الجزئية اللي بعدها تبقى صح)
      }
      final total = rest.length + 1;
      spanLo = 1 << 30;
      spanHi = -1;
      for (var k = 0; k < rest.length; k++) {
        if (cancel) break;
        setState(() => progress = 'حركة ${k + 2} من $total');
        if ((k + 1) % 50 == 0 || k == rest.length - 1) AppLog.add('SORT', 'حركة ${k + 2} من $total');
        await send(rest[k]);
        simMove(rest[k]);
        await _wait(300);
      }
      // sortfix: قراية نهائية بس لو اتبعت حركات بعد الأولى (الأولى اتأكدنا منها خلاص) — والصفحات اللي اتأثرت بس
      if (spanHi >= 0) {
        got = await _readBack(spanLo, spanHi, orig.length);
      } else {
        AppLog.add('SORT', 'مفيش حركات تانية — مش هقرا القايمة تاني (الأولى اتأكدت)');
      }
      unq8();
      final ok = listEquals(_ids(got), _ids(sim));
      AppLog.add('STB', 'ترتيب: خلص ${cancel ? '(اتوقف)' : ''} مطابق=$ok');
      orig = got;
      plan = [...got];
      await _handOver();
      msg(cancel
          ? 'وقفت بإيدك. اللي اتبعت اتطبق، والباقي لأ. القايمة دي من الريسيفر.'
          : ok
              ? 'تم ✓ الترتيب على الريسيفر مطابق للخطة'
              : 'خلصت بس الترتيب اللي رجع من الريسيفر مش مطابق للخطة بالظبط. القايمة دي من الريسيفر. النسخة الاحتياطي اتحفظت.');
    } catch (e) {
      unq8();
      AppLog.add('STB', 'ترتيب ✗ $e');
      AppLog.add('SORT', 'خطأ: $e');
      msg('خطأ وقفني: $e');
      try {
        final got = await _fresh();
        orig = got;
        plan = [...got];
      } catch (_) {}
    }
    if (mounted) setState(() => busy = false);
  }

  void msg(String m) {
    if (mounted) toast(context, m);
  }

  // ---------- v-ch6: تراجع + خروج من غير ما الخطة تضيع بالغلط ----------
  bool _leaveOk = false;
  void _undoAll() {
    AppLog.add('SORT', 'تراجع عن الكل ($movesCount حركة اتلغت)');
    setState(() => plan = [...orig]);
  }

  Future<void> _askLeave() async {
    final mc = movesCount;
    if (mc == 0) {
      setState(() => _leaveOk = true);
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    final r = await showDialog<int>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('الترتيب لسه متطبقش'),
        content: Text('غيّرت ترتيب ($mc حركة) ولسه ما${_file ? 'اتحطش في الملف' : 'تبعتش للريسيفر'}. لو خرجت دلوقتي التغيير هيضيع.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, 0), child: const Text('ارجع')),
          TextButton(onPressed: () => Navigator.pop(d, 1), child: const Text('اخرج من غير تطبيق')),
          FilledButton(onPressed: () => Navigator.pop(d, 2), child: Text(_file ? 'طبّق' : 'طبّق على الريسيفر')),
        ],
      ),
    );
    if (!mounted) return;
    if (r == 1) {
      AppLog.add('SORT', 'خرج من الترتيب من غير تطبيق ($mc حركة اتلغت)');
      setState(() => _leaveOk = true);
      Navigator.of(context).pop();
    } else if (r == 2) {
      await _apply();
    }
  }

  /// v-ch6: كل تغيير في الترتيب بيتسجّل، ولو الحركة متقدرش تتعمل بيقول
  void _setPlan(List<StbChannel> next, String what) {
    final before = movesCount;
    final same = listEquals(_idsOf(next), _idsOf(plan)) && next.length == plan.length && [for (var i = 0; i < next.length; i++) identical(next[i], plan[i])].every((x) => x);
    setState(() => plan = next);
    final after = movesCount;
    AppLog.add('SORT', '$what${_sub ? ' • قمر $viewName' : ''} → الخطة $after حركة (كانت $before)${same ? ' • مفيش تغيير' : ''}');
    if (same) {
      msg('الحركة دي ماتنفعش هنا');
    } else if (after == 0 && !listEquals(_idsOf(next), _idsOf(orig))) {
      msg('القناتين دول ليهم نفس الرقم على الريسيفر — تبديلهم ببعض مبيتبعتش. حرّك قناة تانية');
    }
  }

  List<String> _idsOf(List<StbChannel> l) => [for (final c in l) c.id];

  // ---------- v-ch5: صفحة الأقمار (أول ما تفتح) ----------
  bool _editLock = false;
  Future<void> _checkEditLock() async {
    final v = await gmEditLockOn(widget.gm);
    if (mounted) setState(() => _editLock = v == true);
  }
  String get _lockHint => _editLock ? ' ممكن السبب: «قفل تعديل القنوات» شغال على الريسيفر (افتحه من الأمان والرقابة).' : '';

  late final bool _hubOk = view == null;
  late List<StbChannel> _others = widget.channels.where((c) => c.radio != widget.radio).toList();

  /// على الملف: لو في ترتيب في الخطة لسه متطبقش بنطبّقه الأول (فوري) — لأن ترتيب الأقمار بيغيّر أرقام القنوات
  Future<bool> _flushFilePlan() async {
    if (movesCount == 0) return true;
    await _apply(again: true);
    return movesCount == 0;
  }

  Future<void> _reloadFile() async {
    final all = await widget.gm.channels();
    if (!mounted) return;
    setState(() {
      orig = all.where((c) => c.radio == widget.radio).toList();
      plan = [...orig];
      _others = all.where((c) => c.radio != widget.radio).toList();
      sel.clear();
    });
    await _loadSats();
  }

  String? _structErr() {
    final d = _doc;
    if (d == null) return 'تغيير اسم القمر وترتيب الأقمار من «تعديل ملف القنوات» بس (الريسيفر مالوش أمر نعرفه لكده)';
    if (!d.canStruct) return 'تعديل الأقمار مقفول: ${d.noStruct ?? d.readOnly}';
    return null;
  }

  Future<void> _renameSat(ChSatRow r) async {
    final e0 = _structErr();
    if (e0 != null) return toast(context, e0);
    final d = _doc!;
    if (r.pos < 0 || r.pos >= d.sats.length) return;
    final so = d.sats[r.pos];
    final x = await chfSatDialog(context, d, d.satInfo(so));
    if (x == null || !mounted) return;
    if (!await _flushFilePlan() || !mounted) return;
    final e = d.satEdit(so, name: x.$1, angle: x.$2, west: x.$3, low: x.$4, high: x.$5);
    await _reloadFile();
    if (!mounted) return;
    if (view != null && view != -1 && view != -2) viewName = d.satInfo(so).name;
    toast(context, e ?? d.satNameWarn(x.$1) ?? 'اتغير ✓ (في الملف)');
  }

  Future<void> _moveSat(int from, int to) async {
    final e0 = _structErr();
    if (e0 != null) return toast(context, e0);
    if (from == to) return;
    if (!await _flushFilePlan() || !mounted) return;
    final e = _doc!.satMove(from, to);
    await _reloadFile();
    if (mounted && e != null) toast(context, e);
  }

  Future<void> _satsPage() async {
    final d = _doc;
    if (d == null) return;
    if (!await _flushFilePlan() || !mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ChFSatsPage(doc: d)));
    if (mounted) await _reloadFile();
  }

  bool get _pidHere => _playing != null && orig.any((c) => c.id == _playing);
  Widget _hubTile(int i, ChSatRow r, {required bool drag}) {
    final pid = _playing;
    final here = pid != null && _pidHere && (r.sat == null ? gmSatOf(pid) == null : gmSatOf(pid) == r.sat!.index);
    final name = r.sat == null ? 'من غير قمر' : _satLabel(r.sat!);
    final canEdit = _doc != null && r.pos >= 0;
    final kind = widget.radio ? 'راديو' : 'قناة';
    return Padding(
      key: ValueKey('sat-${r.sat?.index ?? 'none'}-${r.pos}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: Material(
        key: here ? _hubPlay : (i == 0 ? _hub0 : null),
        color: here ? kGold.withValues(alpha: 0.12) : kSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: here ? kGold.withValues(alpha: 0.8) : kLine, width: here ? 1.5 : 1)),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          dense: true,
          enabled: !busy,
          leading: CircleAvatar(radius: 14, backgroundColor: kSurface2, child: Icon(r.sat == null ? Icons.help_outline_rounded : Icons.satellite_alt_rounded, size: 16, color: kGold)),
          title: Directionality(
            textDirection: TextDirection.ltr,
            child: Align(alignment: Alignment.centerLeft, child: Text('$name${(r.sat?.pos ?? '').isEmpty ? '' : '  ${r.sat!.pos}'}', overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: here ? kGold : null))),
          ),
          subtitle: Text(
              '${r.n == 0 ? 'مفيش $kind' : '${r.n} $kind'}${r.other > 0 ? ' • ${r.other} ${widget.radio ? 'تلفزيون' : 'راديو'}' : ''}${here ? ' • فيه القناة الشغالة دلوقتي' : ''}',
              style: TextStyle(fontSize: 11, color: here ? kGold : kMuted)),
          onTap: busy || r.n == 0 ? null : () => _openView(r.sat?.index ?? -2, name),
          onLongPress: !busy && r.sat != null ? () async {
            if (_doc != null) {
              if (canEdit) await _renameSat(r);
            } else if (await _renameSatApp(r.sat!)) setState(() {});
          } : null,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (canEdit) IconButton(tooltip: 'غيّر اسم القمر', visualDensity: VisualDensity.compact, icon: Icon(Icons.edit_rounded, size: 18, color: kGold), onPressed: busy ? null : () => _renameSat(r)),
            if (_doc == null && r.pos >= 0 && r.sat != null)
              IconButton(
                  tooltip: 'سمّي القمر (في التطبيق بس)',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.edit_rounded, size: 18, color: kGold),
                  onPressed: busy
                      ? null
                      : () async {
                          if (await _renameSatApp(r.sat!)) setState(() {});
                        }),
            if (drag) ReorderableDragStartListener(index: i, enabled: !busy, child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.drag_handle_rounded, color: kMuted))),
            if (!drag) const Icon(Icons.chevron_left_rounded, color: kMuted),
          ]),
        ),
      ),
    );
  }

  Widget _hubBody() {
    final rows = chSatRows([...plan, ..._others], widget.radio, sats);
    final satRows = [for (final r in rows) if (r.pos >= 0) r];
    final extra = [for (final r in rows) if (r.pos < 0) r];
    final d = _doc;
    final drag = d != null && d.canStruct;
    final head = Column(key: const ValueKey('hub-head'), mainAxisSize: MainAxisSize.min, children: [
      Container(
        margin: const EdgeInsets.fromLTRB(10, 10, 10, 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: kSurface2, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(Icons.info_outline_rounded, size: 18, color: kGold),
          SizedBox(width: 8),
          Expanded(
              child: Text(
                  d == null
                      ? 'دوس على القمر تشوف قنواته هو بس وترتبها براحتك (الباقي مكانه ثابت). كل أدوات القنوات (أسامي، ترتيب، مسح، قفل، تنظيف، تعريب، مقارنة بملف) شغالة على الريسيفر من ⋮ / ☐.\n$kChFileOnlyNote.'
                      : drag
                          ? 'دوس على القمر تشوف قنواته وترتبها. ✎ = غيّر الاسم (فيه اقتراحات)، واسحب ☰ عشان ترتب الأقمار. كله في الملف بس.'
                          : 'دوس على القمر تشوف قنواته وترتبها. تعديل الأقمار مقفول: ${d.noStruct ?? d.readOnly}',
                  style: const TextStyle(fontSize: 12))),
        ]),
      ),
      if (d == null)
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: busy ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChFileScreen())),
              icon: const Icon(Icons.usb_rounded, size: 18),
              label: const Text('افتح تعديل ملف القنوات (للأقمار والترددات)', style: TextStyle(fontSize: 12)),
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        child: Material(
          color: kSurface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: kLine)),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            dense: true,
            enabled: !busy,
            leading: CircleAvatar(radius: 14, backgroundColor: kSurface2, child: Icon(Icons.list_rounded, size: 16, color: kGold)),
            title: Text('كل القنوات', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${plan.length} ${widget.radio ? 'راديو' : 'قناة'} • القايمة كلها ورا بعض', style: const TextStyle(fontSize: 11, color: kMuted)),
            trailing: const Icon(Icons.chevron_left_rounded, color: kMuted),
            onTap: busy ? null : () => _openView(-1, 'كل القنوات'),
          ),
        ),
      ),
      if (sats.isEmpty && satRows.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('بحمّل الأقمار…', style: TextStyle(color: kMuted, fontSize: 12))),
    ]);
    final foot = Column(key: const ValueKey('hub-foot'), mainAxisSize: MainAxisSize.min, children: [for (var k = 0; k < extra.length; k++) _hubTile(satRows.length + k, extra[k], drag: false), const SizedBox(height: 12)]);
    if (!drag) {
      return ListView.builder(
        controller: _hubSc,
        itemCount: rows.length + 1,
        itemBuilder: (_, i) => i == 0 ? head : _hubTile(i - 1, rows[i - 1], drag: false),
      );
    }
    return ReorderableListView.builder(
      scrollController: _hubSc,
      buildDefaultDragHandles: false,
      header: head,
      footer: foot,
      itemCount: satRows.length,
      onReorderStart: (_) => _dragging = true,
      onReorderEnd: (_) => _dragging = false,
      onReorderItem: (a, b) => _moveSat(a, b),
      itemBuilder: (_, i) => _hubTile(i, satRows[i], drag: true),
    );
  }

  ChSatRow? get _curSatRow {
    if (!_sub) return null;
    for (final r in chSatRows([...plan, ..._others], widget.radio, sats)) {
      if (view == -2 ? r.sat == null : r.sat?.index == view) return r;
    }
    return null;
  }

  Widget _listBody(int mc) {
    // v-ch6: بالقناة نفسها (identity) — في قنوات بنفس الرقم
    final origPos = Map<StbChannel, int>.identity()..addAll({for (var i = 0; i < orig.length; i++) orig[i]: i});
    final vw = _view;
    final glob = Map<StbChannel, int>.identity();
    if (_sub) {
      for (var i = 0; i < plan.length; i++) {
        glob[plan[i]] = i;
      }
    }
    final pid = _playing;
    final playAt = pid == null ? -1 : vw.indexWhere((c) => c.id == pid);
    // chsearch: نفس الصف للقايمة العادية ولنتايج البحث (في البحث: مفيش سحب ولا ↑↓، والضغط = تحديد)
    // chsearch2: [proto] = الصف النموذجي (من غير keys) — كل الصفوف بنفس طوله، فالقفز في آلاف القنوات فوري
    Widget row(int i, bool filtered, {bool proto = false}) {
      final ch = vw[i];
      final g = _sub ? (glob[ch] ?? i) : i;
      final was = origPos[ch] ?? g;
      final on = !proto && i == playAt;
  return Padding(
                    key: proto ? null : ObjectKey(ch), // v-ch6: مش بالرقم — في قنوات بنفس الرقم
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    child: Material(
                      key: proto ? null : on ? _rowPlay : (ch.id == _focusId ? _rowFocus : (i == 0 ? _row0 : null)),
                      color: on ? kGold.withValues(alpha: 0.12) : kSurface,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: on ? kGold : was != g ? kGold.withValues(alpha: 0.6) : kLine, width: on ? 1.5 : 1)),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        dense: true,
                        onTap: busy ? null : () => selMode || filtered ? _toggle(ch) : _askNumber(i),
                        leading: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (selMode || filtered) Checkbox(value: sel.contains(ch.id), onChanged: busy ? null : (_) => _toggle(ch), visualDensity: VisualDensity.compact),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: SizedBox(
                              width: 40,
                              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${i + 1}', style: TextStyle(color: kGold, fontWeight: FontWeight.w800)),
                                if (_sub) Text('${g + 1}', style: TextStyle(color: kMuted, fontSize: 9)),
                              ]),
                            ),
                          ),
                        ]),
                        title: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Row(children: [
                              Flexible(child: Text(ch.name, overflow: TextOverflow.ellipsis, style: TextStyle(color: on ? kGold : null, fontWeight: on ? FontWeight.w700 : null))),
                              if (on || proto) const Badge2('شغالة'), // chsearch2: جوه السطر علشان كل الصفوف بنفس الطول
                            ])),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (was != g) Text('كان ${was + 1}', style: const TextStyle(color: kMuted, fontSize: 11)),
                          if (!selMode && !filtered) ...[
                            IconButton(tooltip: 'لفوق', visualDensity: VisualDensity.compact, padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 30, minHeight: 30), icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20), onPressed: busy || i == 0 ? null : () => _moveTo(i, i - 1)),
                            IconButton(tooltip: 'لتحت', visualDensity: VisualDensity.compact, padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 30, minHeight: 30), icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20), onPressed: busy || i == vw.length - 1 ? null : () => _moveTo(i, i + 1)),
                          ],
                          if (!filtered) const Icon(Icons.drag_handle_rounded, color: kMuted),
                        ]),
                      ),
                    ),
                  );
    }

    return Column(children: [
      if (!_filterOn && !selMode) // chsearch: وقت البحث/الاختيار المساحة للقنوات (شريط الاختيار فيه الشرح)
      Container(
        margin: const EdgeInsets.all(10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: kSurface2, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(Icons.info_outline_rounded, size: 18, color: kGold),
          SizedBox(width: 8),
          Expanded(
              child: Text(
                  selMode
                      ? 'علّم على القنوات اللي عايزها، وبعدين «نقل» واكتب الرقم، أو «مسح». ☑ = اختيار سريع (مشفرة، من غير اسم، من رقم لرقم…).${_sub ? '' : ' «سات» فوق بيختار كل قنوات قمر.'}'
                      : _sub
                          ? 'قنوات $viewName بس (${vw.length}). اسحب، أو ↑↓، أو دوس واكتب رقمها جوه القمر. قنوات الأقمار التانية مكانها ثابت. الرقم الصغير = مكانها في القايمة كلها.'
                          : 'امسك القناة مطوّلاً واسحبها، أو ↑↓، أو اضغط عليها واكتب رقم المكان. التغيير مبيتبعتش للريسيفر غير لما تدوس «تطبيق». ☐ فوق = اختار كذا قناة مرة واحدة',
                  style: TextStyle(fontSize: 12))),
        ]),
      ),
      _searchBar(),
      if (selMode) _selBar(),
      Expanded(child: _filterOn ? _filteredList(row) : vw.isEmpty
            ? Center(child: Text('مفيش قنوات هنا', style: TextStyle(color: kMuted)))
            : ReorderableListView.builder(
                scrollController: _sc,
                buildDefaultDragHandles: !busy,
                itemCount: vw.length,
                onReorderStart: (_) => _dragging = true,
                onReorderEnd: (_) => _dragging = false,
                onReorder: (a, b) {
                  if (busy) return;
                  _moveTo(a, b > a ? b - 1 : b);
                },
                prototypeItem: row(0, false, proto: true), // chsearch2
                itemBuilder: (c, i) => row(i, false),
              ),
      ),
    ]);
  }

  /// chsearch: الصفوف اللي طالعة في البحث / «المتحدد بس» — (مكانها في القايمة الظاهرة، القناة)
  List<(int, StbChannel)> _shownRows() {
    final vw = _view;
    final k = chSearchKey(_qs);
    return [
      for (var i = 0; i < vw.length; i++)
        if ((!_onlySel || sel.contains(vw[i].id)) && chSearchHitKey(vw[i].name, i + 1, k)) (i, vw[i])
    ];
  }

  Widget _filteredList(Widget Function(int, bool, {bool proto}) row) {
    final rows = _shownRows();
    return Column(children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(14, 0, 14, 4),
        child: Row(children: [
          Icon(Icons.info_outline_rounded, size: 14, color: kMuted),
          SizedBox(width: 6),
          Expanded(child: Text('دوس على القناة تحددها • امسح البحث علشان تسحب أو ↑↓', style: TextStyle(fontSize: 11, color: kMuted))),
        ]),
      ),
      Expanded(
        child: rows.isEmpty
            ? Center(child: Text(_onlySel && _qs.trim().isEmpty ? 'مفيش قنوات متحددة' : 'مفيش قناة بالاسم ده', style: const TextStyle(color: kMuted)))
            : ListView.builder(itemCount: rows.length, prototypeItem: row(rows.first.$1, true, proto: true), itemBuilder: (c, k) => row(rows[k].$1, true)),
      ),
    ]);
  }

  /// chsearch: خانة البحث + «متحدد N» (يعرض المتحدد بس) + «شيل التحديد»
  Widget _searchBar() {
    final n = sel.length;
    return Padding(
      padding: EdgeInsets.fromLTRB(10, _filterOn || selMode ? 10 : 0, 10, 6),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: _q,
            enabled: !busy,
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() => _qs = v),
            decoration: InputDecoration(
              hintText: 'دوّر على قناة…',
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _qs.isEmpty
                  ? null
                  : IconButton(tooltip: 'امسح البحث', icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => setState(() {
                        _q.clear();
                        _qs = '';
                      })),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        if (n > 0) ...[
          const SizedBox(width: 6),
          FilterChip(
            selected: _onlySel,
            showCheckmark: false,
            selectedColor: kGold.withValues(alpha: 0.25),
            side: BorderSide(color: kGold.withValues(alpha: 0.7)),
            label: Text('متحدد $n', style: TextStyle(color: kGold, fontWeight: FontWeight.w800)),
            tooltip: _onlySel ? 'اعرض الكل' : 'اعرض المتحدد بس',
            onSelected: busy ? null : (v) => setState(() => _onlySel = v),
          ),
          IconButton(
            tooltip: 'شيل التحديد',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.deselect_rounded, color: kMuted),
            onPressed: busy ? null : () => setState(() {
                  sel.clear();
                  _onlySel = false;
                }),
          ),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mc = movesCount;
    final rx = StbBook.byIp(widget.gm.host)?.name ?? widget.gm.host;
    final kind = widget.radio ? 'الراديو' : 'القنوات';
    final cur = _curSatRow;
    return PopScope(
      canPop: (view == null || !_hubOk) && (mc == 0 || _leaveOk),
      onPopInvokedWithResult: (did, _) {
        if (did || busy) return;
        if (view != null && _hubOk) {
          _backToHub();
        } else {
          _askLeave();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(view == null
              ? 'أقمار $kind • $rx'
              : _sub
                  ? '$viewName • ${_view.length}'
                  : '${widget.radio ? 'ترتيب الراديو' : 'ترتيب القنوات'} • $rx'),
          actions: view == null
              ? [
                  if (_doc != null) IconButton(tooltip: 'الأقمار والترددات (اقترح أسامي، ترددات…)', icon: Icon(Icons.settings_input_antenna_rounded, color: kGold), onPressed: busy ? null : _satsPage),
                  IconButton(tooltip: 'أدوات التحرير', icon: Icon(Icons.auto_fix_high_rounded, color: kGold), onPressed: busy || plan.isEmpty ? null : _toolsSheet),
                ]
              : [
                  if (_hubOk) IconButton(tooltip: 'الأقمار', icon: const Icon(Icons.satellite_alt_rounded), onPressed: busy ? null : _backToHub),
                  if (!_hubOk && !_sub) TextButton.icon(onPressed: busy || plan.isEmpty ? null : _sat, icon: const Icon(Icons.satellite_alt_rounded, size: 18), label: const Text('سات')),
                  if (_sub && _doc != null && cur != null && cur.pos >= 0) IconButton(tooltip: 'غيّر اسم القمر', icon: Icon(Icons.edit_rounded, color: kGold), onPressed: busy ? null : () => _renameSat(cur)),
                  IconButton(
                    tooltip: selMode ? 'اقفل الاختيار' : 'اختار كذا قناة',
                    icon: Icon(selMode ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: selMode ? kGold : null),
                    onPressed: busy || plan.isEmpty
                        ? null
                        : () => setState(() {
                              selMode = !selMode;
                              if (!selMode) {
                                sel.clear();
                                _onlySel = false;
                              }
                            }),
                  ),
                  IconButton(tooltip: 'أدوات التحرير', icon: Icon(Icons.auto_fix_high_rounded, color: kGold), onPressed: busy || plan.isEmpty ? null : _toolsSheet),
                ],
        ),
        body: orig.isEmpty
            ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('قايمة القنوات فاضية. الريسيفر مردّش بقنوات. اتأكد إنه شغّال واضغط «حدّث القنوات» الأول.', textAlign: TextAlign.center)))
            : Column(children: [
                if (_editLock) chEditLockBanner(context, widget.gm, after: _checkEditLock),
                Expanded(child: view == null ? _hubBody() : _listBody(mc)),
                if (busy)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Row(children: [
                      const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 10),
                      Expanded(child: Text(progress, style: const TextStyle(fontSize: 12))),
                      TextButton(onPressed: () => setState(() => cancel = true), child: const Text('وقّف')),
                    ]),
                  ),
                if (view != null || mc > 0)
                  SafeArea(
                    child: Container(
                      // v-ch6: شريط واضح ثابت تحت — الترتيب مبيتبعتش للريسيفر غير من هنا
                      margin: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                      decoration: BoxDecoration(
                          color: mc > 0 ? kGold.withValues(alpha: 0.14) : kSurface2,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: mc > 0 ? kGold : kLine, width: mc > 0 ? 1.5 : 1)),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(
                            mc > 0
                                ? (_file ? 'اتغيّر الترتيب ($mc حركة) — دوس «طبّق» عشان يتحط في الملف' : 'اتغيّر الترتيب ($mc حركة) — لسه متبعتش للريسيفر، دوس «طبّق على الريسيفر»')
                                : 'اسحب أو ↑↓ أو دوس على القناة واكتب رقمها — وبعدين «طبّق» من هنا',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, fontWeight: mc > 0 ? FontWeight.w700 : FontWeight.w400, color: mc > 0 ? kGold : kMuted)),
                        const SizedBox(height: 6),
                        Row(children: [
                          Expanded(child: OutlinedButton.icon(onPressed: busy || mc == 0 ? null : _undoAll, icon: const Icon(Icons.undo_rounded, size: 18), label: const Text('تراجع'))),
                          const SizedBox(width: 10),
                          Expanded(
                              flex: 2,
                              child: FilledButton.icon(
                                  onPressed: busy || mc == 0 ? null : _apply,
                                  icon: const Icon(Icons.send_rounded, size: 18),
                                  label: FittedBox(child: Text(_file ? (mc == 0 ? 'طبّق' : 'طبّق ($mc حركة)') : (mc == 0 ? 'طبّق على الريسيفر' : 'طبّق على الريسيفر ($mc)'))))),
                        ]),
                      ]),
                    ),
                  ),
              ]),
      ),
    );
  }
}

// ---------- v-ch3: قاموس التعريب (على الموبايل بس) ----------

class ChDictPage extends StatefulWidget {
  const ChDictPage({super.key});
  @override
  State<ChDictPage> createState() => _ChDictPageState();
}


class _ChDictPageState extends State<ChDictPage> {
  String q = '';
  Map<String, String> get user => ChEditStore.userDict();

  Future<void> _edit({String? key}) async {
    final d = ChEditStore.dict();
    final k = TextEditingController(text: key ?? ''), v = TextEditingController(text: key == null ? '' : d[key] ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(key == null ? 'كلمة جديدة' : 'تعديل'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Directionality(textDirection: TextDirection.ltr, child: TextField(controller: k, enabled: key == null, autofocus: key == null, decoration: const InputDecoration(labelText: 'الاسم بالإنجليزي (زي ما على الريسيفر)', border: OutlineInputBorder(), isDense: true))),
          const SizedBox(height: 8),
          TextField(controller: v, autofocus: key != null, decoration: const InputDecoration(labelText: 'يتغير لـ (عربي)', border: OutlineInputBorder(), isDense: true)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('احفظ')),
        ],
      ),
    );
    if (ok != true) return;
    final kk = chKey(k.text), vv = v.text.trim();
    if (kk.isEmpty || vv.isEmpty) {
      if (mounted) toast(context, 'اكتب الاسمين');
      return;
    }
    final u = user..[kk] = vv;
    await ChEditStore.setUserDict(u);
    if (mounted) setState(() {});
  }

  Future<void> _delete(String key) async {
    final u = user;
    if (kChArDict.keys.map(chKey).contains(key)) {
      u[key] = ''; // من القاموس الأصلي → نعلّم إنه اتمسح
    } else {
      u.remove(key);
    }
    await ChEditStore.setUserDict(u);
    if (mounted) setState(() {});
  }

  Future<void> _export() async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/a2r-ar-dict.json');
    await f.writeAsString(const JsonEncoder.withIndent(' ').convert({'app': 'A2R Home', 'kind': 'ar-dict', 'dict': ChEditStore.dict()}));
    await Clipboard.setData(ClipboardData(text: 'A2R-SAT'));
  }

  Future<void> _import() async {
    try {
      final r = await FilePicker.pickFile(type: FileType.any);
      if (r == null) return;
      final j = jsonDecode(utf8.decode(await r.readAsBytes(), allowMalformed: true));
      final m = (j is Map && j['dict'] is Map) ? j['dict'] as Map : j as Map;
      final u = user;
      var n = 0;
      m.forEach((k, v) {
        final kk = chKey('$k'), vv = '$v'.trim();
        if (kk.isNotEmpty && vv.isNotEmpty) {
          u[kk] = vv;
          n++;
        }
      });
      await ChEditStore.setUserDict(u);
      if (mounted) {
        setState(() {});
        toast(context, 'اتضاف/اتحدّث $n كلمة');
      }
    } catch (e) {
      if (mounted) toast(context, 'الملف مش مفهوم: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = ChEditStore.dict();
    final u = user;
    final keys = d.keys.where((k) => q.isEmpty || k.contains(chKey(q)) || d[k]!.contains(q.trim())).toList()..sort();
    return Scaffold(
      appBar: AppBar(title: Text('قاموس التعريب (${d.length})'), actions: [
        PopupMenuButton<String>(
          onSelected: (v) async {
            if (v == 'exp') await _export();
            if (v == 'imp') await _import();
            if (v == 'reset' && await confirm(context, 'ترجّع القاموس للأصلي؟ الكلمات اللي زوّدتها هتتمسح.')) {
              await ChEditStore.setUserDict({});
              if (mounted) setState(() {});
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'exp', child: Text('ابعت القاموس كملف')),
            PopupMenuItem(value: 'imp', child: Text('زوّد من ملف')),
            PopupMenuItem(value: 'reset', child: Text('رجّعه للأصلي')),
          ],
        ),
      ]),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(), icon: const Icon(Icons.add_rounded), label: const Text('كلمة جديدة')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'دوّر', border: OutlineInputBorder(), isDense: true), onChanged: (v) => setState(() => q = v)),
        ),
        const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 6), child: Text('الاسم لازم يطابق كله (مسموح HD أو +1 في الآخر). محفوظ على الموبايل بس.', style: TextStyle(fontSize: 11, color: kMuted))),
        Expanded(
          child: ListView.builder(
            itemCount: keys.length,
            itemBuilder: (c, i) {
              final k = keys[i];
              return ListTile(
                dense: true,
                title: Text(d[k]!),
                subtitle: Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.centerLeft, child: Text(k))),
                leading: u.containsKey(k) ? Icon(Icons.edit_note_rounded, color: kGold, size: 20) : null,
                trailing: IconButton(icon: Icon(Icons.delete_outline_rounded, color: kBad), onPressed: () => _delete(k)),
                onTap: () => _edit(key: k),
              );
            },
          ),
        ),
      ]),
    );
  }
}

// ---------- v-ch3: التصنيفات وكلماتها (على الموبايل بس) ----------

class ChCatsPage extends StatefulWidget {
  const ChCatsPage({super.key});
  @override
  State<ChCatsPage> createState() => _ChCatsPageState();
}


class _ChCatsPageState extends State<ChCatsPage> {
  late List<ChCat> cats = ChEditStore.cats();

  Future<void> _save() async {
    await ChEditStore.setCats(cats);
    if (mounted) setState(() {});
  }

  Future<void> _edit([int? i]) async {
    final n = TextEditingController(text: i == null ? '' : cats[i].name), w = TextEditingController(text: i == null ? '' : cats[i].words.join('، '));
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(i == null ? 'تصنيف جديد' : 'تعديل التصنيف'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: n, decoration: const InputDecoration(labelText: 'الاسم', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 8),
            TextField(controller: w, minLines: 3, maxLines: 8, decoration: const InputDecoration(labelText: 'الكلمات (افصل بفاصلة)', hintText: 'sport، رياضه، bein', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 6),
            const Text('القناة بتروح للتصنيف اللي فيه أطول كلمة لقيناها في اسمها', style: TextStyle(fontSize: 11, color: kMuted)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('احفظ')),
        ],
      ),
    );
    if (ok != true || n.text.trim().isEmpty) return;
    final words = [for (final x in w.text.split(RegExp('[,،\n]'))) if (x.trim().isNotEmpty) x.trim()];
    final cat = ChCat(n.text.trim(), words);
    if (i == null) {
      cats.add(cat);
    } else {
      cats[i] = cat;
    }
    await _save();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('التصنيفات'), actions: [
          IconButton(
            tooltip: 'رجّعها للأصلي',
            icon: Icon(Icons.restore_rounded),
            onPressed: () async {
              if (!await confirm(context, 'ترجّع التصنيفات للأصلي؟')) return;
              await ChEditStore.setCats(null);
              setState(() => cats = ChEditStore.cats());
            },
          ),
        ]),
        floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(), icon: Icon(Icons.add_rounded), label: Text('تصنيف جديد')),
        body: Column(children: [
          Padding(padding: EdgeInsets.all(12), child: Text('الترتيب هنا = ترتيب القنوات على الريسيفر. اسحب عشان تغيّره. القنوات اللي مالهاش تصنيف بتروح في الآخر.', style: TextStyle(fontSize: 12, color: kMuted))),
          Expanded(
            child: ReorderableListView.builder(
              itemCount: cats.length,
              onReorder: (a, b) async {
                final c = cats.removeAt(a);
                cats.insert(b > a ? b - 1 : b, c);
                await _save();
              },
              itemBuilder: (c, i) => ListTile(
                key: ValueKey('${cats[i].name}#$i'),
                leading: CircleAvatar(radius: 14, backgroundColor: kSurface2, child: Text('${i + 1}', style: TextStyle(color: kGold, fontSize: 12, fontWeight: FontWeight.w800))),
                title: Text(cats[i].name),
                subtitle: Text(cats[i].words.take(8).join('، '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                onTap: () => _edit(i),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: kBad),
                    onPressed: () async {
                      if (!await confirm(context, 'تمسح «${cats[i].name}»؟')) return;
                      cats.removeAt(i);
                      await _save();
                    },
                  ),
                  const Icon(Icons.drag_handle_rounded, color: kMuted),
                ]),
              ),
            ),
          ),
        ]),
      );
}

// ======================= v-file: تعديل ملف القنوات (USB) =======================
// ملف القنوات اللي الريسيفر بيطلّعه على الفلاشة: GX «.sdx» (أوبجكتات JSON ورا بعض — اتأكدنا منه على ملف
// H8 mini XR سوفت 2.09) أو CHMax «.chl» (برضه JSON). كله على الموبايل: بيقرا الملف ويكتب نسخة جديدة في
// Download/A2R — مفيش أي نت ولا أي حاجة بتتبعت لحد. الأصل مبيتلمسش أبدًا.
// القواعد: أي مفتاح منعرفوش بيفضل زي ما هو وبنفس الترتيب، مفيش مفتاح جديد بيتضاف، والملف بيتحفظ بنفس نسخته.
// الأوبجكت اللي ماتغيرش بيتكتب بنفس البايتات بالظبط (حتى لو فيه حروف مكسورة).

// ================= الأمان والرقابة =================
class SecurityPage extends StatefulWidget {
  const SecurityPage({super.key});
  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  Map<String, dynamic> cs = const {};
  bool loading = false;
  bool saving = false;
  String? note;

  static const _locks = <(String, String, String)>[
    ('PasswordLock', 'قفل القوايم', 'أي قايمة في الريسيفر تطلب باسورد'),
    ('ServiceLock', 'قفل البحث', 'منع البحث اليدوي'),
    ('InstallationLock', 'قفل التركيب', 'منع تركيب قمر جديد'),
    ('EditChannelLock', 'قفل التعديل', 'منع تعديل القنوات'),
    ('SettingsLock', 'قفل الإعدادات', 'منع فتح إعدادات الريسيفر'),
    ('NetworkLock', 'قفل الشبكة', 'منع تغيير إعدادات الشبكة'),
  ];

  @override
  void initState() {
    super.initState();
    if (Rx.i.ok) _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final s = await Rx.i.controlState();
      if (mounted) setState(() => cs = Map<String, dynamic>.from(s));
    } catch (e) {
      if (mounted) setState(() => note = errText(e));
    }
    if (mounted) setState(() => loading = false);
  }

  int _v(String k) => int.tryParse('${cs[k] ?? ''}') ?? 0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Rx.i,
      builder: (context, _) {
        final rx = Rx.i;
        if (!rx.ok) return _needRx(context);
        final locked = [for (final c in rx.chans) if (c.locked) c];
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
          children: [
            Row(
              children: [
                Text(cs.isEmpty ? 'لسه مقرتش حالة الريسيفر' : 'حالة الرقابة من الريسيفر', style: const TextStyle(fontSize: 10.5, color: kMuted)),
                const Spacer(),
                if (loading)
                  const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                else
                  TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded, size: 15), label: const Text('اقرا', style: TextStyle(fontSize: 11))),
              ],
            ),
            const Hdr('أقفال الريسيفر'),
            Card2(
              child: Column(
                children: [
                  for (final l in _locks)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 1),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l.$2, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
                                Text(l.$3, style: const TextStyle(fontSize: 9.5, color: kMuted)),
                              ],
                            ),
                          ),
                          Switch(
                            value: _v(l.$1) == 1,
                            onChanged: cs.isEmpty
                                ? null
                                : (v) => setState(() => cs = {...cs, l.$1: v ? 1 : 0}),
                          ),
                        ],
                      ),
                    ),
                  const Divider(height: 14),
                  Row(
                    children: [
                      const Expanded(child: Text('حد العمر (Age)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white))),
                      for (final a in [0, 7, 12, 15, 18])
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: ChoiceChip(
                            label: Text(a == 0 ? 'مفتوح' : '$a', style: const TextStyle(fontSize: 10.5)),
                            selected: _v('AgeRating') == a,
                            onSelected: cs.isEmpty ? null : (_) => setState(() => cs = {...cs, 'AgeRating': a}),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: cs.isEmpty || saving ? null : () => _saveLocks(),
                child: Text(saving ? 'بيحفظ…' : 'احفظ الأقفال على الريسيفر', style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
            const Hdr('القنوات المقفولة'),
            Card2(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(locked.isEmpty ? 'مفيش قنوات مقفولة' : '${locked.length} قناة مقفولة', style: const TextStyle(fontSize: 11.5, color: Colors.white)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _pickChannels(true),
                          child: const Text('اقفل قنوات', style: TextStyle(fontSize: 11.5)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: locked.isEmpty ? null : () => _pickChannels(false),
                          child: const Text('افتح قفل قنوات', style: TextStyle(fontSize: 11.5)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Hdr('قفل الشاشة والباسورد'),
            Card2(
              child: Column(
                children: [
                  Row(
                    children: [
                      const Expanded(child: Text('اقفل شاشة الريسيفر', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white))),
                      TextButton(
                        onPressed: () => _screenLock(true),
                        child: const Text('اقفل', style: TextStyle(fontSize: 11.5)),
                      ),
                      TextButton(
                        onPressed: () => _screenLock(false),
                        child: const Text('افتح', style: TextStyle(fontSize: 11.5)),
                      ),
                    ],
                  ),
                  const Divider(height: 12),
                  Row(
                    children: [
                      const Expanded(child: Text('كلمة سر الريسيفر', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white))),
                      TextButton(onPressed: _changePwd, child: const Text('غيّرها', style: TextStyle(fontSize: 11.5))),
                      TextButton(onPressed: _testPwd, child: const Text('جرّبها', style: TextStyle(fontSize: 11.5))),
                    ],
                  ),
                ],
              ),
            ),
            const Hdr('إرجاع ضبط المصنع'),
            Card2(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('مسح القنوات من على الريسيفر — مفيش تراجع، ومحتاج تأكيد بالكتابة.',
                      style: TextStyle(fontSize: 10.5, color: kMuted, height: 1.5)),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(foregroundColor: kBad, side: BorderSide(color: kBad.withValues(alpha: 0.5))),
                    onPressed: _factory,
                    child: const Text('ضبط المصنع', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
            if (note != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(note!, style: const TextStyle(fontSize: 10.5, color: kMuted, height: 1.5)),
              ),
          ],
        );
      },
    );
  }

  Future<void> _saveLocks() async {
    final on = [for (final l in _locks) if (_v(l.$1) == 1) l.$2];
    final go = await confirmWrite(
      context,
      title: 'حفظ الأقفال على الريسيفر',
      summary: 'الحالة دي هتتكتب على الريسيفر، وأي حد يستخدمه هيحتاج الباسورد للأقفال اللي شغالة.',
      changes: [if (on.isEmpty) 'كل الأقفال مقفولة (مفتوحة)' else ...on.map((e) => 'مقفول: $e'), if (_v('AgeRating') > 0) 'حد العمر: ${_v('AgeRating')}'],
    );
    if (!go) return;
    setState(() => saving = true);
    try {
      await Rx.i.saveLocks(cs);
      if (mounted) snack(context, 'اتحفظت الأقفال');
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e));
    }
    if (mounted) setState(() => saving = false);
  }

  Future<void> _pickChannels(bool lock) async {
    final rx = Rx.i;
    final src = lock ? rx.chans : [for (final c in rx.chans) if (c.locked) c];
    if (src.isEmpty) {
      snack(context, 'مفيش قنوات');
      return;
    }
    final picked = <String>{};
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.7,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Row(
                    children: [
                      Text(lock ? 'اختار القنوات اللي تتقفل' : 'اختار القنوات اللي تتفتح', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                      const Spacer(),
                      Text('${picked.length}', style: TextStyle(fontSize: 12, color: kGold)),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: src.length,
                    itemBuilder: (c2, i) {
                      final ch = src[i];
                      final sel = picked.contains(ch.id);
                      return CheckboxListTile(
                        dense: true,
                        value: sel,
                        onChanged: (v) => setSheet(() => v == true ? picked.add(ch.id) : picked.remove(ch.id)),
                        title: Text(ch.name, style: const TextStyle(fontSize: 12, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('قناة ${rx.numOf(ch)}', style: const TextStyle(fontSize: 9, color: kMuted)),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: picked.isEmpty ? null : () => Navigator.of(c).pop(true),
                      child: Text('تمام (${picked.length})', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final pwd = await askPassword(context, 'باسورد الريسيفر');
    if (pwd == null || pwd.isEmpty || !mounted) return;
    if (!await Rx.i.passwordOk(pwd)) {
      if (mounted) snack(context, 'الباسورد غلط');
      return;
    }
    if (!mounted) return;
    final list = [for (final c in src) if (picked.contains(c.id)) c];
    final go = await confirmWrite(
      context,
      title: lock ? 'قفل قنوات' : 'فتح قفل قنوات',
      summary: '${list.length} قناة هتتغير حالتها على الريسيفر.',
      changes: [for (final c in list.take(10)) '${c.name} (${rx.numOf(c)})', if (list.length > 10) '…و${list.length - 10} كمان'],
    );
    if (!go) return;
    try {
      await Rx.i.setLock(list);
      await Rx.i.refresh();
      if (mounted) snack(context, 'اتعمل');
    } catch (e) {
      if (mounted) snack(context, errText(e));
    }
  }

  Future<void> _screenLock(bool on) async {
    if (on) {
      final go = await confirmWrite(
        context,
        title: 'قفل شاشة الريسيفر',
        summary: 'الشاشة هتتقفل لحد ما تدخل الباسورد من الريموت.',
        ok: 'اقفل',
      );
      if (!go) return;
      try {
        await Rx.i.screenLock(true);
        if (mounted) snack(context, 'اتقفلت الشاشة');
      } catch (e) {
        if (mounted) snack(context, errText(e));
      }
      return;
    }
    final pwd = await askPassword(context, 'باسورد الريسيفر (لفتح الشاشة)');
    if (pwd == null || pwd.isEmpty) return;
    try {
      await Rx.i.screenLock(false, pwd: pwd);
      if (mounted) snack(context, 'اتفتحت الشاشة');
    } catch (e) {
      if (mounted) snack(context, errText(e));
    }
  }

  Future<void> _changePwd() async {
    final oldCtl = TextEditingController();
    final newCtl = TextEditingController();
    final repCtl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تغيير كلمة السر', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: oldCtl, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الباسورد الحالي')),
            const SizedBox(height: 8),
            TextField(controller: newCtl, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الباسورد الجديد')),
            const SizedBox(height: 8),
            TextField(controller: repCtl, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'كرر الجديد')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('تمام')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (newCtl.text.trim().length < 4) {
      snack(context, 'الباسورد الجديد قصير');
      return;
    }
    if (newCtl.text.trim() != repCtl.text.trim()) {
      snack(context, 'الجديد مش متطابق');
      return;
    }
    final go = await confirmWrite(
      context,
      title: 'تغيير كلمة سر الريسيفر',
      summary: 'الباسورد بيتغير على الريسيفر. لو نسيته هتحتاج ترجّعه من الريسيفر نفسه.',
      changes: ['الباسورد هيتغير للي كتبته'],
    );
    if (!go) return;
    try {
      await Rx.i.changePassword(oldCtl.text.trim(), newCtl.text.trim());
      if (mounted) snack(context, 'اتغيرت كلمة السر');
    } catch (e) {
      if (mounted) snack(context, errText(e));
    }
  }

  Future<void> _testPwd() async {
    final pwd = await askPassword(context, 'جرّب كلمة السر');
    if (pwd == null || pwd.isEmpty) return;
    final ok = await Rx.i.passwordOk(pwd);
    if (mounted) snack(context, ok ? 'كلمة السر صح' : 'كلمة السر غلط');
  }

  Future<void> _factory() async {
    const scopes = <(int, String)>[(1031, 'قنوات التلفزيون'), (1032, 'قنوات الراديو'), (1033, 'القنوات المشفرة'), (1030, 'كل حاجة')];
    final pick = await showModalBottomSheet<(int, String)>(
      context: context,
      backgroundColor: kSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 6), child: Hdr('هتمسح إيه؟')),
            for (final s in scopes)
              ListTile(
                dense: true,
                leading: const Icon(Icons.delete_forever_rounded, size: 18, color: kBad),
                title: Text(s.$2, style: const TextStyle(fontSize: 12.5, color: Colors.white)),
                onTap: () => Navigator.of(c).pop(s),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (pick == null || !mounted) return;
    final ctl = TextEditingController();
    final typed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تأكيد أخير', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('هتمسح ${pick.$2} من على الريسيفر نهائي. اكتب «امسح» عشان تكمل.',
                style: const TextStyle(fontSize: 11.5, color: kMuted, height: 1.5)),
            const SizedBox(height: 8),
            TextField(controller: ctl, autofocus: true, decoration: const InputDecoration(hintText: 'امسح')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kBad),
            onPressed: () => Navigator.of(c).pop(ctl.text.trim() == 'امسح'),
            child: const Text('امسح'),
          ),
        ],
      ),
    );
    if (typed != true || !mounted) return;
    final go = await confirmWrite(
      context,
      title: 'ضبط المصنع',
      summary: 'ده بيمسح ${pick.$2} من على الريسيفر. مفيش تراجع.',
      changes: [pick.$2],
      ok: 'امسح دلوقتي',
      danger: true,
    );
    if (!go) return;
    try {
      await Rx.i.factoryReset(pick.$1);
      await Rx.i.refresh();
      if (mounted) snack(context, 'اتبعت الأمر');
    } catch (e) {
      if (mounted) snack(context, errText(e));
    }
  }
}

// ================= المشاهدة =================
class PlaybackPage extends StatefulWidget {
  const PlaybackPage({super.key});
  @override
  State<PlaybackPage> createState() => _PlaybackPageState();
}

class _PlaybackPageState extends State<PlaybackPage> {
  String? url;
  bool busy = false;
  String? err;
  int sleep = 0;
  DateTime? stbNow;
  List<GmTimer> timers = const [];
  final castCtl = TextEditingController();
  GmCastInfo? cast;
  int? satMeter;

  @override
  void initState() {
    super.initState();
    if (Rx.i.ok) _loadExtras();
  }

  Future<void> _loadExtras() async {
    try {
      final t = await Rx.i.stbTime();
      if (mounted) setState(() => stbNow = t);
    } catch (_) {}
    try {
      final l = await Rx.i.timers();
      if (mounted) setState(() => timers = l);
    } catch (_) {}
    try {
      final c = await Rx.i.castInfo();
      if (mounted) setState(() => cast = c);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Rx.i,
      builder: (context, _) {
        final rx = Rx.i;
        if (!rx.ok) return _needRx(context);
        final cur = rx.current;
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
          children: [
            Card2(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cur == null ? 'مفيش قناة شغالة على الريسيفر' : 'القناة الشغالة: ${cur.name}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
                  const SizedBox(height: 4),
                  Text(
                    cur == null ? 'افتح قناة من تاب القنوات الأول' : 'قناة ${rx.numOf(cur)} · ${cur.radio ? 'راديو' : 'تلفزيون'}',
                    style: const TextStyle(fontSize: 10, color: kMuted),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: cur == null || busy ? null : () => _play(cur),
                          icon: busy
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF1A1405)))
                              : const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text('شغّل جوه التطبيق', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () async {
                          try {
                            await rx.stopStream();
                            if (mounted) setState(() => url = null);
                          } catch (_) {}
                        },
                        child: const Text('وقف', style: TextStyle(fontSize: 11.5)),
                      ),
                    ],
                  ),
                  if (url != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: OutlinedButton.icon(
                        onPressed: () => _openExternal(url!),
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('مشغل خارجي', style: TextStyle(fontSize: 11.5)),
                      ),
                    ),
                  if (url != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                      decoration: BoxDecoration(color: kBg, borderRadius: BorderRadius.circular(10), border: Border.all(color: kLine)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(url!, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 9.5, color: kMuted), maxLines: 2, overflow: TextOverflow.ellipsis),
                          ),
                          InkWell(
                            onTap: () async {
                              await Clipboard.setData(ClipboardData(text: url!));
                              if (mounted) snack(context, 'اتنسخ الرابط');
                            },
                            child: Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.copy_rounded, size: 15, color: kGold)),
                          ),
                          InkWell(
                            onTap: () => _openExternal(url!),
                            child: Icon(Icons.open_in_new_rounded, size: 15, color: kGold),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (err != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(err!, style: const TextStyle(fontSize: 10.5, color: kBad, height: 1.45)),
                    ),
                  const SizedBox(height: 8),
                  const Text('البث بيتطلب من الريسيفر وبيفتح في مشغّل الموبايل — القناة على التلفزيون مش بتتغير.',
                      style: TextStyle(fontSize: 9.5, color: kMuted, height: 1.5)),
                ],
              ),
            ),
            const Hdr('مؤقت النوم'),
            Card2(
              child: Wrap(
                spacing: 6,
                children: [
                  for (final m in [0, 30, 60, 90, 120])
                    ChoiceChip(
                      label: Text(m == 0 ? 'مقفول' : '$m دقيقة', style: const TextStyle(fontSize: 11)),
                      selected: sleep == m,
                      onSelected: (_) => _setSleep(m),
                    ),
                ],
              ),
            ),
            const Hdr('وقت الريسيفر'),
            Card2(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      stbNow == null ? 'لسه مقرتش' : '${stbNow!.year}/${stbNow!.month}/${stbNow!.day} — ${stbNow!.hour.toString().padLeft(2, '0')}:${stbNow!.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                      textDirection: TextDirection.ltr,
                    ),
                  ),
                  TextButton(onPressed: _loadExtras, child: const Text('اقرا', style: TextStyle(fontSize: 11))),
                ],
              ),
            ),
            const Hdr('مؤقتات التسجيل على الريسيفر'),
            Card2(
              child: timers.isEmpty
                  ? const Text('مفيش مؤقتات على الريسيفر', style: TextStyle(fontSize: 11.5, color: kMuted))
                  : Column(
                      children: [
                        for (final t in timers)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Icon(t.record ? Icons.fiber_manual_record_rounded : Icons.alarm_rounded, size: 14, color: t.record ? kBad : kGold),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(t.programName.isEmpty ? t.programId : t.programName,
                                          style: const TextStyle(fontSize: 11.5, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                                      Text(
                                        '${t.startH}:${t.startM.toString().padLeft(2, '0')} → ${t.endH}:${t.endM.toString().padLeft(2, '0')} · ${kTimerRepeats[t.repeat.clamp(0, kTimerRepeats.length - 1)]}',
                                        style: const TextStyle(fontSize: 9.5, color: kMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                InkWell(
                                  onTap: () => _delTimer(t),
                                  child: const Icon(Icons.close_rounded, size: 16, color: kBad),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
            const Hdr('اعرض رابط على التلفزيون'),
            Card2(
              child: Column(
                children: [
                  TextField(
                    controller: castCtl,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(hintText: 'https://…', labelText: 'رابط فيديو'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _cast(0),
                          child: const Text('شغّل على التلفزيون', style: TextStyle(fontSize: 11.5)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => _cast(3),
                        child: const Text('وقف', style: TextStyle(fontSize: 11.5)),
                      ),
                    ],
                  ),
                  if (cast != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('التلفزيون: ${cast!.stateName}${cast!.title.isEmpty ? '' : ' · ${cast!.title}'}',
                          style: const TextStyle(fontSize: 10, color: kMuted), maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _play(StbChannel ch) async {
    setState(() {
      busy = true;
      err = null;
      url = null;
    });
    try {
      final u = await Rx.i.streamUrl(ch);
      if (!mounted) return;
      setState(() {
        url = u;
        busy = false;
        err = u == null ? 'الريسيفر مردّش برابط بث للقناة دي' : null;
      });
      if (u != null && mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) {
            final pl = Rx.i.chans.where((c) => c.radio == ch.radio).toList();
            final pi = pl.indexWhere((c) => c.id == ch.id);
            final cl = Rx.i.client;
            if (cl == null) return const SizedBox.shrink();
            return StbPlayerPage(gm: cl, list: pl, index: pi < 0 ? 0 : pi);
          }),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          err = errText(e);
        });
      }
    }
  }

  Future<void> _openExternal(String u) async {
    final ok = await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      await Clipboard.setData(ClipboardData(text: u));
      if (mounted) snack(context, 'مفيش مشغّل يفتح الرابط — الرابط اتنسخ');
    }
  }

  Future<void> _setSleep(int m) async {
    if (m == 0) {
      try {
        await Rx.i.setSleep(0);
        if (mounted) setState(() => sleep = 0);
      } catch (e) {
        if (mounted) snack(context, errText(e));
      }
      return;
    }
    final go = await confirmWrite(
      context,
      title: 'مؤقت النوم',
      summary: 'الريسيفر هيقف لوحده بعد $m دقيقة.',
      changes: ['مؤقت النوم: $m دقيقة'],
      ok: 'اضبط المؤقت',
    );
    if (!go) return;
    try {
      await Rx.i.setSleep(m);
      if (mounted) setState(() => sleep = m);
    } catch (e) {
      if (mounted) snack(context, errText(e));
    }
  }

  Future<void> _delTimer(GmTimer t) async {
    final go = await confirmWrite(
      context,
      title: 'حذف مؤقت',
      summary: 'المؤقت هيتشال من على الريسيفر.',
      changes: [t.programName.isEmpty ? t.programId : t.programName],
      ok: 'احذف',
      danger: true,
    );
    if (!go) return;
    try {
      await Rx.i.deleteTimer(t);
      await _loadExtras();
    } catch (e) {
      if (mounted) snack(context, errText(e));
    }
  }

  Future<void> _cast(int action) async {
    final u = castCtl.text.trim();
    if (u.isEmpty) {
      snack(context, 'اكتب رابط الأول');
      return;
    }
    final go = await confirmWrite(
      context,
      title: action == 0 ? 'عرض على التلفزيون' : 'إيقاف العرض',
      summary: action == 0 ? 'الرابط هيتفتح على شاشة الريسيفر.' : 'العرض على الريسيفر هيقف.',
      changes: [if (action == 0) u],
      ok: action == 0 ? 'اعرض' : 'وقف',
    );
    if (!go) return;
    try {
      await Rx.i.castSend(0, action, u);
      await Future.delayed(const Duration(milliseconds: 800));
      await _loadExtras();
    } catch (e) {
      if (mounted) snack(context, errText(e));
    }
  }
}

// ================= محرك بديل: مشغل الموبايل (ExoPlayer) =================
// زي Home بالظبط: نفس اليوزر-إيجنت بتاع G-MScreen، ونفس اختيار تراكات الصوت،
// بس من غير تسجيل ومن غير تصليح PMT (دي حاجات مشغل mpv بس).


class PlayerPageExo extends StatefulWidget {
  final String url;
  final String title;
  const PlayerPageExo({super.key, required this.url, required this.title});
  @override
  State<PlayerPageExo> createState() => _PlayerPageExoState();
}

class _PlayerPageExoState extends State<PlayerPageExo> {
  VideoPlayerController? _c;
  String? _err;
  bool _ready = false;
  List<ChAudio> _tracks = const [];
  String? _sel;

  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    setState(() {
      _err = null;
      _ready = false;
    });
    try {
      final c = VideoPlayerController.networkUrl(
        Uri.parse(widget.url),
        formatHint: widget.url.contains('.m3u8') ? VideoFormat.hls : VideoFormat.other,
        httpHeaders: const {'User-Agent': kGmStreamUA},
      );
      _c = c;
      await c.initialize().timeout(const Duration(seconds: 25), onTimeout: () => throw TimeoutException('مهلة'));
      c.addListener(_tick);
      await c.play();
      if (!mounted) return;
      setState(() => _ready = true);
      AppLog.add('PLAYER', 'ExoPlayer بدأ ${widget.title}');
      _loadTracks();
    } catch (e) {
      AppLog.add('PLAYER', 'ExoPlayer مقدرش يبدأ: $e');
      if (mounted) setState(() => _err = 'مشغل الموبايل مقدرش يفتح البث: $e');
    }
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  Future<void> _loadTracks() async {
    final c = _c;
    if (c == null) return;
    try {
      if (!c.isAudioTrackSupportAvailable()) return;
      final raw = await c.getAudioTracks();
      final got = <ChAudio>[];
      for (final dynamic x in raw) {
        if (x == null) continue;
        got.add(ChAudio('${x.id}', label: x.label, language: x.language, codec: x.codec, channels: x.channelCount, selected: x.isSelected == true));
      }
      if (!mounted) return;
      setState(() {
        _tracks = got;
        _sel = _tracks.where((x) => x.selected).map((x) => x.id).firstOrNull;
      });
      AppLog.add('PLAYER', 'ExoPlayer ${chAudioLogLine(_tracks)}');
    } catch (_) {}
  }

  @override
  void dispose() {
    _c?.removeListener(_tick);
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final v = c?.value;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: kBg,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            const Text('مشغل الموبايل (ExoPlayer)', style: TextStyle(fontSize: 10.5, color: kMuted)),
          ]),
          actions: [
            IconButton(
              tooltip: 'المشغل الخارجي',
              onPressed: () async {
                final ok = await launchUrl(Uri.parse(widget.url), mode: LaunchMode.externalApplication);
                if (!ok && context.mounted) toast(context, 'مفيش تطبيق على الموبايل يقدر يفتح الرابط ده');
              },
              icon: const Icon(Icons.open_in_new_rounded, size: 20),
            ),
          ],
        ),
        body: Column(children: [
          Expanded(
            child: Center(
              child: _err != null
                  ? Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.error_outline_rounded, color: kGold, size: 40),
                        const SizedBox(height: 10),
                        Text(_err!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: kMuted, height: 1.5)),
                        const SizedBox(height: 14),
                        FilledButton.icon(onPressed: _go, icon: const Icon(Icons.refresh_rounded, size: 18), label: const Text('جرّب تاني')),
                      ]),
                    )
                  : (c == null || !_ready)
                      ? CircularProgressIndicator(color: kGold)
                      : VideoPlayer(c),
            ),
          ),
          if (_tracks.length > 1)
            Container(
              width: double.infinity,
              color: kSurface,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < _tracks.length; i++)
                    ChoiceChip(
                      label: Text(chAudioName(_tracks[i], i), style: const TextStyle(fontSize: 11)),
                      selected: _sel == _tracks[i].id,
                      onSelected: (_) async {
                        await c?.selectAudioTrack(_tracks[i].id);
                        if (mounted) setState(() => _sel = _tracks[i].id);
                      },
                    ),
                ],
              ),
            ),
          Container(
            color: kSurface,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(children: [
              IconButton(
                onPressed: () => (v?.isPlaying ?? false) ? c?.pause() : c?.play(),
                icon: Icon((v?.isPlaying ?? false) ? Icons.pause_rounded : Icons.play_arrow_rounded, color: kGold),
              ),
              const SizedBox(width: 4),
              Text('مشغل الموبايل', style: const TextStyle(fontSize: 10.5, color: kMuted)),
              const Spacer(),
              if (v != null && v.hasError)
                Text('خطأ', style: const TextStyle(fontSize: 10.5, color: kBad)),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ===== تراكات الصوت (Home 31720-31799) =====
extension _IfEmpty on String {
  String ifEmptyS(String v) => isEmpty ? v : this;}

class ChAudio {
  final String id;
  final String? label, language, codec;
  final int? channels;
  final bool selected;
  const ChAudio(this.id, {this.label, this.language, this.codec, this.channels, this.selected = false});
}

/// chedit9: اسم تراك الصوت للعرض والسجل
String chAudioName(ChAudio t, int i) => [t.label, t.language].whereType<String>().map((x) => x.trim()).where((x) => x.isNotEmpty).join(' • ').ifEmpty('صوت ${i + 1}');

/// chedit9: سطر السجل لكل قناة بتفتح: [PLAYER] الصوت: N تراك — …، المختار X
String chAudioLogLine(List<ChAudio> t) {
  if (t.isEmpty) return 'الصوت: القناة مبعتتش معلومات تراكات الصوت (0 تراك)';
  final sel = t.indexWhere((x) => x.selected);
  return 'الصوت: ${t.length} تراك — ${[for (var i = 0; i < t.length; i++) chAudioName(t[i], i)].join(' | ')}، المختار ${sel < 0 ? 'مش معروف' : chAudioName(t[sel], sel)}';
}

const Map<String, String> _kLang3 = {
  'ara': 'ar', 'arb': 'ar', 'eng': 'en', 'fre': 'fr', 'fra': 'fr', 'tur': 'tr', 'ger': 'de', 'deu': 'de', 'spa': 'es', 'ita': 'it',
  'per': 'fa', 'fas': 'fa', 'urd': 'ur', 'hin': 'hi', 'rus': 'ru', 'por': 'pt', 'kur': 'ku', 'aze': 'az', 'heb': 'he', 'qaa': 'qaa',
};

String chLangNorm(String? l) {
  final v = (l ?? '').trim().toLowerCase();
  return _kLang3[v] ?? v;
}

bool chLangSame(String? a, String? b) {
  final x = chLangNorm(a), y = chLangNorm(b);
  return x.isNotEmpty && x == y;
}

/// chedit9: التراك اللي هيتختار لوحده: المحفوظ للقناة (اللغة ← الاسم ← الترتيب)، وبعده لغتك المفضلة، وإلا null (اللي المشغّل اختاره)
String? chAudioPick(List<ChAudio> tracks, Map<String, dynamic>? pref, {String favLang = ''}) {
  if (tracks.length < 2) return null;
  String n(String? x) => (x ?? '').trim().toLowerCase();
  if (pref != null) {
    final l = '${pref['l'] ?? ''}', lb = n('${pref['n'] ?? ''}');
    final i = (pref['i'] as num?)?.toInt();
    if (l.trim().isNotEmpty) {
      final m = tracks.where((t) => chLangSame(t.language, l)).toList();
      if (m.length == 1) return m.first.id;
      if (m.length > 1) {
        final byLabel = lb.isEmpty ? null : m.where((t) => n(t.label) == lb).firstOrNull;
        if (byLabel != null) return byLabel.id;
        if (i != null && i >= 0 && i < tracks.length && m.contains(tracks[i])) return tracks[i].id;
        return m.first.id;
      }
    }
    if (lb.isNotEmpty) {
      final m = tracks.where((t) => n(t.label) == lb).firstOrNull;
      if (m != null) return m.id;
    }
    if (i != null && i >= 0 && i < tracks.length) return tracks[i].id;
  }
  if (favLang.trim().isNotEmpty) {
    final m = tracks.where((t) => chLangSame(t.language, favLang)).firstOrNull;
    if (m != null) return m.id;
  }
  return null;
}

/// chedit9: تراك الصوت اللي اخترته لكل قناة (بالـServiceID) + لغة مفضلة عامة — على الموبايل بس
class ChAudioPref {
  static Map<String, dynamic>? of(String id) {
    try {
      final m = jsonDecode(Store.p.getString('stb_aud_$id') ?? '');
      return m is Map ? Map<String, dynamic>.from(m) : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> set(String id, ChAudio t, int index) => Store.p.setString('stb_aud_$id', jsonEncode({'l': t.language ?? '', 'n': t.label ?? '', 'i': index}));
  static String get favLang => Store.p.getString('stb_aud_lang') ?? '';
  static Future<void> setFavLang(String v) => v.isEmpty ? Store.p.remove('stb_aud_lang') : Store.p.setString('stb_aud_lang', v);
}

/// واجهة واحدة للمشغلين علشان صفحة القنوات متتغيرش

class ExtAudio {
  final String name, url;
  const ExtAudio(this.name, this.url);
  Map<String, dynamic> toJson() => {'n': name, 'u': url};
  static ExtAudio? fromJson(dynamic m) {
    if (m is! Map) return null;
    final u = '${m['u'] ?? ''}'.trim();
    if (u.isEmpty) return null;
    final n = '${m['n'] ?? ''}'.trim();
    return ExtAudio(n.isEmpty ? extAudioNameFromUrl(u) : n, u);
  }

  @override
  bool operator ==(Object o) => o is ExtAudio && o.name == name && o.url == url;
  @override
  int get hashCode => Object.hash(name, url);
}

/// الرابط من غير الـ query/fragment/اليوزر — ده اللي يتكتب في السجل أو يظهر تحت الاسم
String extAudioSafe(String url) {
  var s = url.trim();
  final q = s.indexOf(RegExp(r'[?#]'));
  if (q >= 0) s = s.substring(0, q);
  s = s.replaceFirstMapped(RegExp(r'^([a-zA-Z][a-zA-Z0-9+.-]*://)[^/@]*@'), (m) => m[1]!);
  return s;
}

bool extAudioIsUrl(String s) => RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://\S+$').hasMatch(s.trim());

/// اسم من الرابط لو الملف مافيهوش اسم: آخر جزء في المسار (من غير query)
String extAudioNameFromUrl(String u) {
  final s = extAudioSafe(u).replaceFirst(RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://'), '');
  final parts = s.split('/').where((x) => x.isNotEmpty).toList();
  if (parts.isEmpty) return 'صوت';
  if (parts.length == 1) return parts.first;
  return parts.sublist(max(1, parts.length - 2)).join(' ');
}

/// قراية ملف الأصوات: سطر اسم وسطر رابط (زي ملف Anis-FM-Playlist)، أو m3u (#EXTM3U / #EXTINF:...,الاسم)،
/// أو «الاسم,الرابط» في سطر واحد. السطور الفاضية بتتشال، والرابط المكرر بيتاخد مرة واحدة.
List<ExtAudio> extAudioParse(String text) {
  final out = <ExtAudio>[];
  final seen = <String>{};
  String? pending;
  var t = text;
  if (t.startsWith('\uFEFF')) t = t.substring(1);
  for (final raw in t.split(RegExp(r'\r\n|\r|\n'))) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#')) {
      if (line.toUpperCase().startsWith('#EXTINF')) {
        final c = line.indexOf(',');
        final n = c >= 0 ? line.substring(c + 1).trim() : '';
        pending = n.isEmpty ? null : n;
      }
      continue; // #EXTM3U وأي تعليق تاني
    }
    String? url;
    String? name;
    if (extAudioIsUrl(line)) {
      url = line;
      name = pending;
    } else {
      // «الاسم,الرابط» أو «الاسم | الرابط» في سطر واحد
      final m = RegExp(r'^(.*?)[,|;\t]\s*([a-zA-Z][a-zA-Z0-9+.-]*://\S+)$').firstMatch(line);
      if (m != null && m[1]!.trim().isNotEmpty) {
        name = m[1]!.trim();
        url = m[2]!;
      } else {
        pending = line;
        continue;
      }
    }
    pending = null;
    if (!seen.add(url)) continue;
    out.add(ExtAudio((name ?? '').trim().isEmpty ? extAudioNameFromUrl(url) : name!.trim(), url));
  }
  return out;
}

/// دمج المستورد مع القايمة: اللي رابطه موجود بيتساب (القديم بإسمه زي ما هو) → (القايمة الجديدة، عدد اللي اتضاف)
(List<ExtAudio>, int) extAudioMerge(List<ExtAudio> cur, List<ExtAudio> add) {
  final urls = {for (final e in cur) e.url};
  final out = [...cur];
  var n = 0;
  for (final e in add) {
    if (urls.add(e.url)) {
      out.add(e);
      n++;
    }
  }
  return (out, n);
}

/// التأخير: موجب = الصوت الخارجي متأخر عن الصورة • سالب = الصورة متأخرة عن الصوت.
/// التنفيذ الحقيقي على بث حي: مفيش «نرجع لورا» — بنعمل وقفة قصيرة للمشغّل اللي لازم يتأخر (والبث بيتخزن في الرام وهو واقف)،
/// ولو عايز تقلل التأخير: المشغّل ده يشتغل أسرع (×2) لحد ما يلحق. الدالة دي بتحسب الخطوات بس (علشان الاختبار).
const double kExtDelayStep = 0.5, kExtDelayMax = 30, kExtDelayMin = -8; // الصورة: الحجز بتاعها 8 ثواني بس

class ExtDelayStep {
  final String who; // 'ext' الصوت الخارجي • 'vid' صورة الريسيفر
  final String kind; // 'pause' وقفة • 'fast' أسرع ×2
  final double sec; // مدة الوقفة / مدة التشغيل الأسرع (×2 لمدة X ثانية = بيلحق X ثانية)
  const ExtDelayStep(this.who, this.kind, this.sec);
  @override
  String toString() => '$who:$kind:${sec.toStringAsFixed(1)}';
}

double extDelayClamp(double d) => (((d.clamp(kExtDelayMin, kExtDelayMax)) / kExtDelayStep).round() * kExtDelayStep).toDouble();

/// [extBehind]/[vidBehind] = قد إيه كل واحد متأخر دلوقتي (ثواني) • [target] التأخير المطلوب
List<ExtDelayStep> extDelayPlan({required double extBehind, required double vidBehind, required double target}) {
  final t = extDelayClamp(target);
  final wantExt = t > 0 ? t : 0.0, wantVid = t < 0 ? -t : 0.0;
  final out = <ExtDelayStep>[];
  void one(String who, double cur, double want) {
    final d = want - cur;
    if (d.abs() < 0.05) return;
    out.add(ExtDelayStep(who, d > 0 ? 'pause' : 'fast', d.abs()));
  }

  // الأول اللي هيلحق (أسرع) وبعدين اللي هيقف — علشان مايبقوش الاتنين متأخرين على الفاضي
  one('ext', extBehind, wantExt);
  one('vid', vidBehind, wantVid);
  out.sort((a, b) => a.kind == b.kind ? 0 : (a.kind == 'fast' ? -1 : 1));
  return out;
}

String extDelayLabel(double d) => d == 0 ? 'من غير تأخير' : d > 0 ? 'الصوت متأخر ${d.toStringAsFixed(1)} ث' : 'الصورة متأخرة ${(-d).toStringAsFixed(1)} ث';

/// التخزين: القايمة + اختيار كل قناة (بالـ ServiceID): {u: الرابط، d: التأخير بالمللي}
class ExtAudioStore {
  static const kList = 'ext_audio_list';
  static String chKey(String id) => 'ext_aud_ch_$id';

  static List<ExtAudio> decodeList(String? s) {
    if (s == null || s.isEmpty) return [];
    try {
      final j = jsonDecode(s);
      if (j is! List) return [];
      return j.map(ExtAudio.fromJson).whereType<ExtAudio>().toList();
    } catch (_) {
      return [];
    }
  }

  static String encodeList(List<ExtAudio> l) => jsonEncode([for (final e in l) e.toJson()]);

  static List<ExtAudio> load() => decodeList(_spGet(() => Store.p.getString(kList)));
  static Future<void> save(List<ExtAudio> l) => l.isEmpty ? Store.p.remove(kList) : Store.p.setString(kList, encodeList(l));

  static ({String url, double delay})? chOf(String id) {
    try {
      final m = jsonDecode(_spGet(() => Store.p.getString(chKey(id))) ?? '');
      if (m is! Map) return null;
      final u = '${m['u'] ?? ''}';
      final d = m['d'] is num ? (m['d'] as num) / 1000.0 : 0.0;
      return (url: u, delay: extDelayClamp(d.toDouble()));
    } catch (_) {
      return null;
    }
  }

  /// [url] فاضي = صوت القناة الأصلي (بس التأخير بيفضل محفوظ)
  static Future<void> chSet(String id, String url, double delay) => url.isEmpty && delay == 0
      ? Store.p.remove(chKey(id))
      : Store.p.setString(chKey(id), jsonEncode({'u': url, 'd': (extDelayClamp(delay) * 1000).round()}));
}

/// مشغّل صوت بس (mpv تاني) للرابط الخارجي
class ExtAudioPlayer {
  static bool _libReady = false;
  final ExtAudio a;
  mk.Player? _p;
  final List<StreamSubscription> _subs = [];
  bool _closed = false;
  String? lastError;
  void Function(String)? onError;
  ExtAudioPlayer(this.a);

  static Map<String, String> props() => {
        'vid': 'no',
        'cache': 'yes',
        'cache-on-disk': 'no',
        'cache-secs': '${(kExtDelayMax + 15).round()}', // الوقفة بتاعة التأخير محتاجة البث يفضل يتخزن
        'demuxer-readahead-secs': '${(kExtDelayMax + 15).round()}',
        'demuxer-max-bytes': '${16 * 1024 * 1024}',
        'demuxer-max-back-bytes': '${1024 * 1024}',
        'network-timeout': '20',
        'stream-lavf-o': 'reconnect=1,reconnect_streamed=1,reconnect_delay_max=5',
      };

  Future<void> start(double volume) async {
    if (!_libReady) {
      mk.MediaKit.ensureInitialized();
      _libReady = true;
    }
    final p = mk.Player(configuration: const mk.PlayerConfiguration(title: 'A2R Home صوت خارجي', bufferSize: 4 * 1024 * 1024, logLevel: mk.MPVLogLevel.warn));
    _p = p;
    final np = p.platform;
    if (np is mk.NativePlayer) {
      for (final e in props().entries) {
        try {
          await np.setProperty(e.key, e.value);
        } catch (_) {}
      }
    }
    _subs.add(p.stream.error.listen((e) {
      if (_closed) return;
      final m = '$e'.replaceAll(a.url, extAudioSafe(a.url));
      lastError = m;
      AppLog.add('PLAYER', 'صوت خارجي: ${a.name} ✗ $m');
      onError?.call(m);
    }));
    await p.setVolume((volume * 100).clamp(0, 100).toDouble());
    await p.open(mk.Media(a.url), play: true);
  }

  Future<void> setVolume(double v) async => _p?.setVolume((v * 100).clamp(0, 100).toDouble());
  Future<void> pause() async => _p?.pause();
  Future<void> play() async => _p?.play();
  Future<void> setSpeed(double s) async => _p?.setRate(s);
  bool get playing => _p?.state.playing ?? false;

  /// الصوت بدأ فعلاً (مش لسه بيحمّل) — قبل وقفة التأخير
  Future<bool> waitStarted({int ms = 15000}) async {
    final sw = Stopwatch()..start();
    while (!_closed && sw.elapsedMilliseconds < ms) {
      final p = _p;
      if (p != null && p.state.position > Duration.zero && !p.state.buffering) return true;
      await Future.delayed(const Duration(milliseconds: 200));
    }
    return false;
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    for (final s in _subs) {
      await s.cancel();
    }
    final p = _p;
    _p = null;
    try {
      await p?.dispose();
    } catch (_) {}
  }
}

/// شاشة إدارة الأصوات: استيراد من ملف، إضافة، تعديل الاسم والرابط، مسح، ترتيب بالسحب، امسح الكل
class ExtAudioPage extends StatefulWidget {
  const ExtAudioPage({super.key});
  @override
  State<ExtAudioPage> createState() => _ExtAudioPageState();
}

class _ExtAudioPageState extends State<ExtAudioPage> {
  List<ExtAudio> list = ExtAudioStore.load();

  Future<void> _save() async {
    await ExtAudioStore.save(list);
    if (mounted) setState(() {});
  }

  Future<void> _import() async {
    final r = await FilePicker.pickFile(type: FileType.any);
    if (r == null || !mounted) return;
    final b = await r.readAsBytes();
    if (!mounted) return;
    final add = extAudioParse(utf8.decode(b, allowMalformed: true));
    if (add.isEmpty) {
      toast(context, 'ملقتش روابط في الملف ده (لازم سطر اسم وتحته سطر الرابط، أو ملف m3u)');
      return;
    }
    final (nl, n) = extAudioMerge(list, add);
    list = nl;
    await _save();
    AppLog.add('PLAYER', 'صوت خارجي: استيراد ${r.name} — اتضاف $n من ${add.length}');
    if (mounted) toast(context, n == 0 ? 'كل الأصوات اللي في الملف موجودة أصلاً' : 'اتضاف $n صوت${add.length > n ? ' (و${add.length - n} كانوا موجودين)' : ''}');
  }

  Future<ExtAudio?> _edit({ExtAudio? e}) async {
    final n = TextEditingController(text: e?.name ?? ''), u = TextEditingController(text: e?.url ?? '');
    String? bad;
    final r = await showDialog<ExtAudio>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, ss) => AlertDialog(
          title: Text(e == null ? 'صوت جديد' : 'تعديل الصوت'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: n, autofocus: e == null, decoration: const InputDecoration(labelText: 'الاسم', hintText: 'مثلاً Anis Max 1')),
              const SizedBox(height: 8),
              Directionality(
                textDirection: TextDirection.ltr,
                child: TextField(controller: u, keyboardType: TextInputType.url, maxLines: 3, minLines: 1, decoration: InputDecoration(labelText: 'الرابط', hintText: 'http://...', errorText: bad)),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                final url = u.text.trim();
                if (!extAudioIsUrl(url)) {
                  ss(() => bad = 'الرابط لازم يبدأ بـ http:// أو https://');
                  return;
                }
                if (list.any((x) => x.url == url && !identical(x, e))) {
                  ss(() => bad = 'الرابط ده موجود في القايمة');
                  return;
                }
                Navigator.pop(d, ExtAudio(n.text.trim().isEmpty ? extAudioNameFromUrl(url) : n.text.trim(), url));
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    return r;
  }

  Future<void> _rename(int i) async {
    final old = list[i];
    final r = await _edit(e: old);
    if (r == null || !mounted) return;
    list[i] = r;
    await _save();
    if (r.url != old.url) await _moveChoices(old.url, r.url);
  }

  /// القنوات اللي كانت مختارة الرابط القديم تاخد الجديد
  Future<void> _moveChoices(String from, String to) async {
    for (final k in Store.p.getKeys().where((k) => k.startsWith('ext_aud_ch_')).toList()) {
      try {
        final m = jsonDecode(Store.p.getString(k) ?? '');
        if (m is Map && m['u'] == from) {
          m['u'] = to;
          await Store.p.setString(k, jsonEncode(m));
        }
      } catch (_) {}
    }
  }

  Future<void> _add() async {
    final r = await _edit();
    if (r == null || !mounted) return;
    list.add(r);
    await _save();
  }

  Future<void> _del(int i) async {
    if (!await confirm(context, 'أمسح «${list[i].name}»؟')) return;
    list.removeAt(i);
    await _save();
  }

  Future<void> _clear() async {
    if (list.isEmpty) return;
    if (!await confirm(context, 'أمسح كل الأصوات الخارجية (${list.length})؟')) return;
    list = [];
    await _save();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('أصوات خارجية'), actions: [
          IconButton(tooltip: 'استيراد من ملف', icon: const Icon(Icons.file_open_rounded), onPressed: _import),
          IconButton(tooltip: 'ضيف صوت', icon: const Icon(Icons.add_rounded), onPressed: _add),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'clear') _clear();
            },
            itemBuilder: (_) => [PopupMenuItem(value: 'clear', enabled: list.isNotEmpty, child: const Text('امسح الكل'))],
          ),
        ]),
        body: Column(children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Text('أصوات من النت (زي تعليق Anis) بتشتغل على الموبايل فوق صورة الريسيفر، من «الصوت / اللغة» في المشغّل. الروابط محفوظة على الموبايل ده بس. اسحب من ≡ علشان ترتّب.',
                style: TextStyle(fontSize: 12, color: kMuted)),
          ),
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('مفيش أصوات لسه', style: TextStyle(color: kMuted)),
                      const SizedBox(height: 12),
                      FilledButton.icon(onPressed: _import, icon: const Icon(Icons.file_open_rounded), label: const Text('استيراد من ملف')),
                      const SizedBox(height: 6),
                      TextButton.icon(onPressed: _add, icon: const Icon(Icons.add_rounded), label: const Text('ضيف صوت بإيدك')),
                    ]),
                  )
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    itemCount: list.length,
                    onReorderItem: (a, b) async {
                      final e = list.removeAt(a);
                      list.insert(b, e);
                      await _save();
                    },
                    itemBuilder: (_, i) => ListTile(
                      key: ValueKey('ea_${list[i].url}'),
                      leading: ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_handle_rounded)),
                      title: Text(list[i].name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(extAudioSafe(list[i].url), maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 11, color: kMuted)),
                      onTap: () => _rename(i),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(tooltip: 'تعديل', icon: const Icon(Icons.edit_rounded, size: 20), onPressed: () => _rename(i)),
                        IconButton(tooltip: 'مسح', icon: const Icon(Icons.delete_outline_rounded, size: 20), onPressed: () => _del(i)),
                      ]),
                    ),
                  ),
          ),
        ]),
      );
}

// ================= LG TLL — محرر ملفات LG (TLL) =================
// ميناء أمين لـ Tll.java من تطبيق Sunplus (نفس الشكل، نفس الحقول):
// ملف XML (<TLLDATA>/<ModelInfo>) جواه <CHANNEL><DTV><ITEM>…</ITEM></DTV>، وكل قناة اسمها
// متخزّن UTF-16BE متبادل البايتات (أو <hexVchName> نص UTF-8)، ورقمها في <prNum>
// (البِت 16384 = راديو)، والمخفي في <isInvisable>. التعديل بيتم في نفس الـ raw بتاع القناة
// (regex زي الأصل) والباقي من الملف بيتكتب زي ما هو بالحرف.

class TllCh {
  String raw;
  int number;
  bool radio;
  bool hidden;
  String name;
  TllCh({this.raw = '', this.number = 0, this.radio = false, this.hidden = false, this.name = ''});
}

class TllFile {
  String prefix = '', suffix = '', model = 'LG';
  final List<TllCh> channels = [];
  final List<TllCh> tv = [];
  final List<TllCh> radio = [];
  bool jsonMode = false;
  /// اللي بعد قايمة القنوات جوه <legacybroadcast> (أقمار/ترددات/إلخ) — بيتكتب زي ما هو
  String jsonTail = '';
  /// الفواصل بين قنوات JSON (بتتكتب زي ما هي) — أول فاصل بيتكرر
  String jsonSep = ',';

  static final RegExp _item = RegExp(r'<ITEM>.*?</ITEM>', caseSensitive: false, dotAll: true);
  static final RegExp _tagPr = RegExp(r'<prNum>(-?\d+)</prNum>');
  static final RegExp _tagInvis = RegExp(r'<isInvisable>(-?\d+)</isInvisable>');
  static final RegExp _tagService = RegExp(r'<serviceType>(-?\d+)</serviceType>');

  // ---- أدوات ----
  static List<int> utf16be(String s) {
    final o = <int>[];
    for (final u in s.codeUnits) {
      o.add((u >> 8) & 0xFF);
      o.add(u & 0xFF);
    }
    return o;
  }

  static String fromUtf16be(List<int> b) {
    final sb = StringBuffer();
    for (var i = 0; i + 1 < b.length; i += 2) {
      sb.writeCharCode(((b[i] & 0xFF) << 8) | (b[i + 1] & 0xFF));
    }
    return sb.toString();
  }

  static void _swap(List<int> b) {
    for (var i = 0; i + 1 < b.length; i += 2) {
      final t = b[i];
      b[i] = b[i + 1];
      b[i + 1] = t;
    }
  }

  static bool looksByteSwapped(String s) {
    if (s.isEmpty) return false;
    var hi = 0;
    for (final u in s.codeUnits) {
      if (u >= 11776) hi++;
    }
    return hi * 2 >= s.length;
  }

  static String stripNamePadding(String s) {
    var n = s.length;
    while (n > 0 && s.codeUnitAt(n - 1) == 0) {
      n--;
    }
    return s.substring(0, n).trim();
  }

  static String _escapeXml(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
  static String _unescapeXml(String s) => s.replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&amp;', '&');

  static String _hex(List<int> b) {
    final sb = StringBuffer();
    for (final x in b) {
      sb.write(x.toRadixString(16).toUpperCase().padLeft(2, '0'));
    }
    return sb.toString();
  }

  static String lgSwapDecode(String s) {
    final b = utf16be(s);
    _swap(b);
    final t = fromUtf16be(b);
    if (looksByteSwapped(t)) {
      try {
        final u = utf8.decode(b);
        if (!looksByteSwapped(u)) return u;
      } catch (_) {}
    }
    return t;
  }

  static String lgSwapEncode(List<int> bytes) {
    final b = List<int>.filled((bytes.length + 1) & ~1, 0);
    for (var i = 0; i < bytes.length; i++) {
      b[i] = bytes[i];
    }
    _swap(b);
    return fromUtf16be(b);
  }

  static String readableName(String s) {
    final a = stripNamePadding(s);
    if (looksByteSwapped(a)) {
      final d = stripNamePadding(lgSwapDecode(a));
      if (!looksByteSwapped(d)) return d;
    }
    return a;
  }

  static List<int> lgNameBytes(String s) {
    for (final u in s.codeUnits) {
      if (u > 127) return utf16be(s);
    }
    return ascii.encode(s);
  }

  static List<int> _pad32(List<int> b) {
    final o = List<int>.filled(32, 0);
    var n = b.length < 32 ? b.length : 32;
    while (n > 0 && (b[n - 1] & 192) == 128) {
      n--;
    }
    for (var i = 0; i < n; i++) {
      o[i] = b[i];
    }
    return o;
  }

  static int _intTag(String raw, RegExp p) {
    final m = p.firstMatch(raw);
    if (m == null) return 0;
    return int.tryParse(m.group(1) ?? '') ?? 0;
  }

  static String _replaceIntTag(String s, RegExp p, String v) => s.replaceFirst(p, v);

  static String _replaceTag(String s, String tag, String val) {
    final p = RegExp('(<$tag[^>]*>)(.*?)(</$tag>)', caseSensitive: false, dotAll: true);
    final m = p.firstMatch(s);
    if (m == null) return s;
    return s.replaceFirst(p, '${m.group(1)}$val${m.group(3)}');
  }

  static String tagValue(String s, String tag) {
    final m = RegExp('<$tag[^>]*>(.*?)</$tag>', caseSensitive: false, dotAll: true).firstMatch(s);
    if (m == null) return 'LG';
    return _unescapeXml((m.group(1) ?? '').trim());
  }

  static String xmlName(String raw) {
    final hexM = RegExp(r'<hexVchName[^>]*>(.*?)</hexVchName>', caseSensitive: false, dotAll: true).firstMatch(raw);
    final nm = RegExp(r'<vchName[^>]*>(.*?)</vchName>', caseSensitive: false, dotAll: true).firstMatch(raw);
    if (nm == null) return '';
    final v = _unescapeXml(nm.group(1) ?? '');
    return hexM == null ? lgSwapDecode(v) : v;
  }

  static String setXmlName(String raw, String name) {
    final hexM = RegExp(r'(<hexVchName[^>]*>)(.*?)(</hexVchName>)', caseSensitive: false, dotAll: true).firstMatch(raw);
    if (hexM == null) {
      final nb = lgNameBytes(name);
      return _replaceTag(_replaceTag(raw, 'vchName', _escapeXml(lgSwapEncode(nb))), 'lengthOfVchName', '${nb.length}');
    }
    final u = utf8.encode(name);
    final withHex = raw.replaceFirst(
        RegExp(r'(<hexVchName[^>]*>)(.*?)(</hexVchName>)', caseSensitive: false, dotAll: true), '${hexM.group(1)}${_hex(u)}${hexM.group(3)}');
    return _replaceTag(
        _replaceTag(_replaceTag(withHex, 'notConvertedLengthOfVchName', '${u.length}'), 'lengthOfVchName', '${u.length}'),
        'vchName',
        _escapeXml(name));
  }

  // ---- قراية ----
  static bool looksLike(List<int> b) {
    if (b.length < 32) return false;
    final head = utf8.decode(b.sublist(0, min(b.length, 4096)), allowMalformed: true);
    return head.contains('<TLLDATA>') && head.contains('<ModelInfo>');
  }

  static TllFile parse(List<int> bytes) {
    if (!looksLike(bytes)) throw const FormatException('مش ملف LG TLL معروف');
    final t = TllFile();
    final txt = utf8.decode(bytes, allowMalformed: true);
    t.model = tagValue(txt, 'ModelName');
    final lb = txt.indexOf('<legacybroadcast>');
    final ch = txt.indexOf('<CHANNEL>');
    if (lb < 0 || (ch >= 0 && lb <= ch)) {
      t._parseXml(txt);
    } else {
      t._parseJson(txt, lb);
    }
    if (t.channels.isEmpty) throw const FormatException('مفيش قنوات جوه ملف LG');
    return t;
  }

  void _parseXml(String s) {
    final ch = s.indexOf('<CHANNEL>');
    var dtv = -1;
    if (ch >= 0) dtv = s.indexOf('<DTV>', ch);
    var end = -1;
    if (dtv >= 0) end = s.indexOf('</DTV>', dtv);
    if (dtv < 0 || end < 0) throw const FormatException('بنية LG TLL غير مفهومة');
    final body = s.substring(dtv, end);
    final ranges = <List<int>>[];
    for (final m in _item.allMatches(body)) {
      ranges.add([m.start, m.end]);
    }
    if (ranges.isEmpty) throw const FormatException('مفيش قنوات جوه ملف LG');
    for (var i = 0; i < ranges.length; i++) {
      final to = i + 1 >= ranges.length ? ranges[i][1] : ranges[i + 1][0];
      final c = TllCh(raw: body.substring(ranges[i][0], to));
      c.number = _intTag(c.raw, _tagPr);
      c.radio = (c.number & 16384) != 0;
      c.hidden = _intTag(c.raw, _tagInvis) != 0;
      c.name = readableName(xmlName(c.raw));
      channels.add(c);
    }
    prefix = s.substring(0, ranges.first[0] + dtv);
    suffix = s.substring(dtv + ranges.last[1]);
    regroup();
  }

  /// نسخ LG الجديدة: القنوات جوه <legacybroadcast> كـ JSON — بنمسك مكان كل قناة في النص
  /// بالحرف (عدّ أقواس مع احترام النصوص) فالتعديل بيغيّر الحقل المطلوب بس والباقي زي ما هو.
  void _parseJson(String s, int lbAt) {
    jsonMode = true;
    final bodyStart = lbAt + '<legacybroadcast>'.length;
    final bodyEnd = s.indexOf('</legacybroadcast>', bodyStart);
    if (bodyEnd < 0) throw const FormatException('بنية LG TLL غير مفهومة');
    final body = s.substring(bodyStart, bodyEnd);
    final keyAt = body.indexOf('"channelList"');
    if (keyAt < 0) throw const FormatException('مفيش قنوات جوه ملف LG');
    final arrAt = body.indexOf('[', keyAt);
    if (arrAt < 0) throw const FormatException('بنية LG TLL غير مفهومة');
    var i = arrAt + 1;
    var depth = 0;
    var objStart = -1;
    final spans = <List<int>>[];
    var inStr = false;
    while (i < body.length) {
      final c = body[i];
      if (inStr) {
        if (c.codeUnitAt(0) == 92) {
          i += 2;
          continue;
        }
        if (c == '"') inStr = false;
        i++;
        continue;
      }
      if (c == '"') {
        inStr = true;
        i++;
        continue;
      }
      if (c == '{') {
        if (depth == 0) objStart = i;
        depth++;
      } else if (c == '}') {
        depth--;
        if (depth == 0 && objStart >= 0) {
          spans.add([objStart, i + 1]);
          final raw = body.substring(objStart, i + 1);
          final c2 = TllCh(raw: raw);
          Map<String, dynamic> m = const {};
          try {
            final j = jsonDecode(raw);
            if (j is Map) m = Map<String, dynamic>.from(j);
          } catch (_) {}
          c2.number = (m['majorNumber'] is num) ? (m['majorNumber'] as num).toInt() : 0;
          c2.radio = (c2.number & 16384) != 0;
          final inv = m['Invisible'];
          c2.hidden = inv is bool ? inv : '${inv ?? ''}' == '1';
          c2.name = readableName('${m['channelName'] ?? ''}');
          channels.add(c2);
          objStart = -1;
        }
      } else if (c == ']' && depth == 0) {
        if (spans.isNotEmpty) jsonTail = body.substring(spans.last[1]);
        break;
      }
      i++;
    }
    if (channels.isEmpty) throw const FormatException('مفيش قنوات جوه ملف LG');
    if (spans.isNotEmpty) {
      prefix = s.substring(0, bodyStart + spans.first[0]);
      if (spans.length > 1) jsonSep = body.substring(spans[0][1], spans[1][0]);
    } else {
      prefix = s.substring(0, bodyStart);
    }
    suffix = s.substring(bodyEnd);
    regroup();
  }

  static String _jsonStr(String v) => jsonEncode(v);

  static String _setJsonField(String raw, String key, String valueLiteral) {
    final p = RegExp('"' + key + r'"\s*:\s*("(?:[^"\\]|\\.)*"|true|false|-?\d+)');
    final m = p.firstMatch(raw);
    if (m == null) return raw;
    return raw.replaceFirst(p, '"$key":$valueLiteral');
  }

  void regroup() {
    tv.clear();
    radio.clear();
    for (final c in channels) {
      (c.radio ? radio : tv).add(c);
    }
  }

  void syncGroups() {
    channels
      ..clear()
      ..addAll(tv)
      ..addAll(radio);
  }

  void renumberGroup(List<TllCh> g) {
    if (g.isEmpty) return;
    var start = g.first.number & 16383;
    if (start <= 0) start = 1;
    for (var i = 0; i < g.length; i++) {
      setNumber(g[i], (g[i].radio ? 16384 : 0) + start + i);
    }
  }

  void renumber() {
    renumberGroup(tv);
    renumberGroup(radio);
  }

  static void setNumber(TllCh c, int n) {
    c.number = n;
    c.raw = c.raw.trimLeft().startsWith('{')
        ? _setJsonField(c.raw, 'majorNumber', '$n')
        : _replaceIntTag(c.raw, _tagPr, '<prNum>$n</prNum>');
  }

  static void setHidden(TllCh c, bool v) {
    c.hidden = v;
    c.raw = c.raw.trimLeft().startsWith('{')
        ? _setJsonField(c.raw, 'Invisible', '$v')
        : _replaceIntTag(c.raw, _tagInvis, '<isInvisable>$v</isInvisable>');
  }

  static void setName(TllCh c, String name) {
    final n = stripNamePadding(name);
    c.name = n;
    if (c.raw.trimLeft().startsWith('{')) {
      var raw = _setJsonField(c.raw, 'channelName', _jsonStr(n));
      final b64 = base64Encode(_pad32(utf8.encode(n)));
      raw = _setJsonField(raw, 'chNameBase64', _jsonStr(b64));
      c.raw = raw;
    } else {
      c.raw = setXmlName(c.raw, n);
    }
  }

  void move(TllCh c, int to) {
    final g = c.radio ? radio : tv;
    final i = g.indexOf(c);
    if (i < 0) return;
    if (to < 0) to = 0;
    if (to >= g.length) to = g.length - 1;
    if (i == to) return;
    g.removeAt(i);
    g.insert(to, c);
    syncGroups();
    renumber();
  }

  void remove(TllCh c) {
    channels.remove(c);
    tv.remove(c);
    radio.remove(c);
    syncGroups();
    renumber();
  }

  String describe() => '$model • تلفزيون ${tv.length} • راديو ${radio.length}';

  List<int> write() {
    if (!jsonMode) return utf8.encode(prefix + channels.map((c) => c.raw).join() + suffix);
    final sb = StringBuffer(prefix);
    for (var i = 0; i < channels.length; i++) {
      if (i > 0) sb.write(jsonSep);
      sb.write(channels[i].raw);
    }
    sb.write(jsonTail);
    sb.write(suffix);
    return utf8.encode(sb.toString());
  }
}

// ================= شاشة محرر LG (TLL) =================
class TllPage extends StatefulWidget {
  /// ملف جاي من المكتبة (مش من بيكر الملفات)
  final Uint8List? initialBytes;
  final String initialName;
  const TllPage({super.key, this.initialBytes, this.initialName = ''});
  @override
  State<TllPage> createState() => _TllPageState();
}

class _TllPageState extends State<TllPage> {
  TllFile? _t;
  String _src = '';
  String _tab = 'tv';

  @override
  void initState() {
    super.initState();
    final b = widget.initialBytes;
    if (b != null) {
      try {
        final t = TllFile.parse(b);
        _t = t;
        _src = widget.initialName;
        _tab = t.tv.isNotEmpty ? 'tv' : 'radio';
      } on FormatException catch (e) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) toast(context, e.message);
        });
      }
    }
  }

  Future<void> _open() async {
    try {
      final r = await FilePicker.pickFile(type: FileType.any);
      if (r == null) return;
      final bytes = await r.readAsBytes();
      final t = TllFile.parse(bytes);
      setState(() {
        _t = t;
        _src = r.name;
        _tab = t.tv.isNotEmpty ? 'tv' : 'radio';
      });
      AppLog.add('TLL', 'اتفتح $_src — ${t.describe()}');
    } on FormatException catch (e) {
      toast(context, e.message);
    } catch (e) {
      toast(context, 'مش قادر أفتح الملف: $e');
    }
  }

  Future<void> _save() async {
    final t = _t;
    if (t == null) return;
    final ok = await confirm(context,
        'هيتحفظ ملف جديد فيه ${t.channels.length} قناة (تلفزيون ${t.tv.length} • راديو ${t.radio.length}).\nالملف الأصلي مش هيتغيّر — التطبيق بيحفظ نسخة معدّلة.');
    if (!ok) return;
    try {
      final base = _src.contains('.') ? _src.substring(0, _src.lastIndexOf('.')) : _src;
      final name = '$base-a2r.TLL';
      await FilePicker.saveFile(
        fileName: name,
        bytes: Uint8List.fromList(t.write()),
        mimeType: 'application/octet-stream',
        dialogTitle: 'حفظ $name',
      );
      AppLog.add('TLL', 'اتحفظ: $name');
      if (mounted) snack(context, 'اتحفظت نسخة جديدة: $name');
    } catch (e) {
      if (mounted) toast(context, 'مش قادر أحفظ: $e');
    }
  }

  Future<void> _rename(TllCh c) async {
    final ctl = TextEditingController(text: c.name);
    final v = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('اسم القناة', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: TextField(controller: ctl, autofocus: true, style: const TextStyle(fontSize: 13)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, ctl.text), child: const Text('تم')),
        ],
      ),
    );
    if (v == null) return;
    setState(() => TllFile.setName(c, v));
  }

  Future<void> _menu(TllCh c, int i, List<TllCh> g) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kSurface,
      builder: (s) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.edit_rounded), title: const Text('غيّر الاسم'), onTap: () => Navigator.pop(s, 'name')),
          ListTile(
            leading: Icon(c.hidden ? Icons.visibility_rounded : Icons.visibility_off_rounded),
            title: Text(c.hidden ? 'خلّيه ظاهر' : 'خلّيه مخفي'),
            onTap: () => Navigator.pop(s, 'hide'),
          ),
          ListTile(leading: const Icon(Icons.arrow_upward_rounded), title: const Text('طلّع فوق'), enabled: i > 0, onTap: () => Navigator.pop(s, 'up')),
          ListTile(leading: const Icon(Icons.arrow_downward_rounded), title: const Text('نزّل تحت'), enabled: i < g.length - 1, onTap: () => Navigator.pop(s, 'down')),
          ListTile(leading: Icon(Icons.delete_outline_rounded, color: kBad), title: const Text('امسح القناة'), onTap: () => Navigator.pop(s, 'del')),
        ]),
      ),
    );
    if (v == null || !mounted) return;
    if (v == 'name') return _rename(c);
    if (v == 'hide') setState(() => TllFile.setHidden(c, !c.hidden));
    if (v == 'up') setState(() => _t!.move(c, i - 1));
    if (v == 'down') setState(() => _t!.move(c, i + 1));
    if (v == 'del') {
      final ok = await confirm(context, 'أمسح «${c.name}» من الملف؟ (بيتحفظ في نسخة جديدة بس)');
      if (ok) setState(() => _t!.remove(c));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    final g = t == null ? const <TllCh>[] : (_tab == 'tv' ? t.tv : t.radio);
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('محرر LG (TLL)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          if (t != null) Text(_src, style: const TextStyle(fontSize: 10, color: kMuted)),
        ]),
        actions: [
          IconButton(tooltip: 'افتح ملف TLL', onPressed: _open, icon: const Icon(Icons.file_open_rounded)),
          IconButton(tooltip: 'احفظ نسخة معدّلة', onPressed: t == null ? null : _save, icon: const Icon(Icons.save_alt_rounded)),
        ],
      ),
      body: t == null
          ? Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.live_tv_rounded, size: 40, color: kGold),
                const SizedBox(height: 10),
                const Text('افتح ملف .TLL بتاع تلفزيون LG', style: TextStyle(fontSize: 13)),
                const SizedBox(height: 6),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 30),
                  child: Text('بتعدّل الأسماء والترتيب والإخفاء وتحفظ نسخة جديدة — الملف الأصلي مش بيتغيّر.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: kMuted, height: 1.5)),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(onPressed: _open, icon: const Icon(Icons.file_open_rounded), label: const Text('افتح ملف')),
              ]),
            )
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
                child: Row(children: [
                  Text(t.describe(), style: const TextStyle(fontSize: 11.5, color: kMuted)),
                  const Spacer(),
                  SegmentedButton<String>(
                    style: const ButtonStyle(visualDensity: VisualDensity.compact),
                    segments: [
                      ButtonSegment(value: 'tv', label: Text('تلفزيون ${t.tv.length}', style: const TextStyle(fontSize: 11))),
                      ButtonSegment(value: 'radio', label: Text('راديو ${t.radio.length}', style: const TextStyle(fontSize: 11))),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (s) => setState(() => _tab = s.first),
                  ),
                ]),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: g.length,
                  itemBuilder: (_, i) {
                    final c = g[i];
                    return ListTile(
                      dense: true,
                      leading: Text('${i + 1}', style: const TextStyle(fontSize: 11, color: kMuted)),
                      title: Text(c.name.isEmpty ? '—' : c.name, style: const TextStyle(fontSize: 12.5)),
                      subtitle: Text('رقم ${c.number & 16383}${c.hidden ? ' • مخفي' : ''}', style: const TextStyle(fontSize: 10, color: kMuted)),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (c.hidden) Icon(Icons.visibility_off_rounded, size: 15, color: kMuted),
                        IconButton(icon: const Icon(Icons.more_vert_rounded, size: 18), onPressed: () => _menu(c, i, g)),
                      ]),
                      onTap: () => _rename(c),
                    );
                  },
                ),
              ),
            ]),
    );
  }
}

// ================= المشاهدة جوه التطبيق (media_kit / libmpv) =================
// المنطق والإعدادات من A2R Home (MpvTune + MpvChEngine) — نفس المكتبة ونفس ضبط الفك،
// من غير البروكسي المحلي والتسجيل اللي في Home.

/// ضبط mpv زي A2R Home بالظبط.

class PlayerPage extends StatefulWidget {
  final String url;
  final String title;
  final String receiver;

  /// بيانات القناة زي ما جت من الريسيفر (فيها VideoPID/AudioArray/PMTPID) — بيها يتصلّح الـ PMT لو ناقص
  final Map<String, dynamic>? chRaw;
  final String chId;
  /// قايمة القنوات اللي بنتنقل بينها جوه المشغل (زي A2R-Home). فاضية = قناة واحدة.
  final List<StbChannel>? list;
  final int index;
  const PlayerPage(
      {super.key,
      required this.url,
      required this.title,
      this.receiver = '',
      this.chRaw,
      this.chId = '',
      this.list,
      this.index = 0});
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  late String _url = widget.url;
  late int _idx = widget.index;
  bool _switching = false;
  bool _autoSw = false;
  bool _autoExo = false;
  StbChannel? get _ch {
    final l = widget.list;
    if (l == null || _idx < 0 || _idx >= l.length) return null;
    return l[_idx];
  }

  mk.Player? _p;
  mkv.VideoController? _vc;
  final _subs = <StreamSubscription>[];
  String? _err;
  bool _starting = true;
  bool _playing = false;
  bool _muted = false;
  String _mode = 'auto';
  StreamTeeProxy? _px;
  bool _rec = false;
  int _recBytes = 0;
  Timer? _recTick;

  /// 0 = محاولة عادية (البروكسي بيتفرج على الـ PMT) • >0 = محاولة بتصليح الـ PMT
  int _try = 0;
  bool _needFix = false;
  ExtAudioPlayer? _ext;
  ExtAudio? _extOn;
  String _extErr = '';
  TsFixSpec? get _spec => widget.chRaw == null ? null : TsFixSpec.fromRaw(widget.chRaw!);
  bool get _fixNow => _try > 0 || StbPmtFixMemo.has(widget.chId);

  @override
  void initState() {
    super.initState();
    _mode = Store.p.getString('player_mode') ?? 'auto';
    _start();
  }

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _err = null;
    });
    try {
      mk.MediaKit.ensureInitialized();
      final ram = MpvTune.ramMb();
      final p = mk.Player(
        configuration: mk.PlayerConfiguration(
          title: 'A2R-SAT',
          bufferSize: MpvTune.bufBytes(ram),
          logLevel: mk.MPVLogLevel.warn,
        ),
      );
      _p = p;
      final vc = mkv.VideoController(
        p,
        configuration: mkv.VideoControllerConfiguration(
          hwdec: MpvTune.hwdecFor(_mode),
          vo: MpvTune.voFor(_mode),
        ),
      );
      _vc = vc;
      await vc.platform.future.timeout(const Duration(seconds: 12));
      _subs.add(p.stream.playing.listen((v) {
        if (mounted) setState(() => _playing = v);
      }));
      _subs.add(p.stream.error.listen((e) {
        if (mounted && e.isNotEmpty) setState(() => _err = e);
      }));
      var play = _url;
      try {
        final spec = _spec;
        final px = StreamTeeProxy(
          widget.url,
          log: (m) => AppLog.add('PROXY', m),
          fix: _fixNow ? (spec ?? const TsFixSpec()) : null,
          watch: _fixNow ? null : spec,
          onNeedFix: (why) {
            AppLog.add('PROXY', 'الـ PMT مش موجود في البث ($why) — محتاج تصليح');
            if (mounted) setState(() => _needFix = true);
          },
        );
        await px.start();
        _px = px;
        play = px.localUrl;
      } catch (e) {
        AppLog.add('PROXY', 'البروكسي مش شغال: $e — بفتح البث مباشر');
      }
      await p.open(mk.Media(play), play: true);
      if (_fixNow && widget.chId.isNotEmpty) StbPmtFixMemo.set(widget.chId, true);
      AppLog.add('PLAYER', 'بدأ ${widget.title} — فك التشفير $_mode${_fixNow ? ' • بتصليح الـ PMT' : ''}');
    } catch (e) {
      AppLog.add('PLAYER', 'فشل البدء ($_mode): $e');
      // سلسلة احتياط زي A2R-Home: هاردوير ← سوفتوير ← مشغل تاني (video_player)
      if (!_autoSw && _mode != 'sw') {
        _autoSw = true;
        await _disposePlayer();
        if (mounted) {
          setState(() {
            _mode = 'sw';
            _err = null;
          });
        }
        AppLog.add('PLAYER', 'بحاول تاني بفك الترميز بالسوفتوير');
        await _start();
        return;
      }
      if (!_autoExo) {
        _autoExo = true;
        AppLog.add('PLAYER', 'بفتح المشغل التاني (video_player)');
        if (mounted) {
          await _disposePlayer();
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => PlayerPageExo(url: _url, title: _title)),
          );
          return;
        }
      }
      if (mounted) setState(() => _err = 'المشغل مقدرش يبدأ: $e');
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  /// محاولة تانية بتصليح الـ PMT (زي Home: deep retry بـ fix بدل watch)
  Future<void> _retryFix() async {
    await _disposePlayer();
    setState(() {
      _try++;
      _err = null;
      _needFix = false;
    });
    await _start();
  }

  Future<void> _restart(String mode) async {
    Store.p.setString('player_mode', mode);
    await _disposePlayer();
    setState(() {
      _mode = mode;
      _err = null;
    });
    await _start();
  }

  Future<void> _disposePlayer() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    try {
      await _p?.dispose();
    } catch (_) {}
    _p = null;
    _vc = null;
  }

  Future<void> _extStop() async {
    final e = _ext;
    _ext = null;
    if (mounted) setState(() => _extOn = null);
    await e?.close();
  }

  Future<void> _extPlay(ExtAudio a) async {
    await _extStop();
    final pl = ExtAudioPlayer(a);
    _ext = pl;
    pl.onError = (m) {
      if (mounted) setState(() => _extErr = m);
    };
    setState(() {
      _extOn = a;
      _extErr = '';
    });
    try {
      await pl.start(1);
      AppLog.add('PLAYER', 'صوت خارجي: ${a.name}');
    } catch (e) {
      if (mounted) setState(() => _extErr = '$e');
    }
  }

  /// ورقة الصوت: تراكات القناة من mpv + الأصوات الخارجية (زي Home)
  Future<void> _audioSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: kSurface,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) {
          final tracks = _p?.state.tracks.audio ?? const <mk.AudioTrack>[];
          final ext = ExtAudioStore.load();
          return Directionality(
            textDirection: TextDirection.rtl,
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('الصوت / اللغة', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 8),
                    if (tracks.isNotEmpty) ...[
                      const Text('تراكات القناة', style: TextStyle(fontSize: 11, color: kMuted)),
                      const SizedBox(height: 4),
                      for (final t in tracks)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(t.title ?? t.language ?? t.id, style: const TextStyle(fontSize: 12.5)),
                          subtitle: Text('${t.language ?? ''} ${t.codec ?? ''}'.trim(), style: const TextStyle(fontSize: 10.5, color: kMuted)),
                          trailing: (_p?.state.track.audio.id == t.id) ? Icon(Icons.check_rounded, color: kGold, size: 18) : null,
                          onTap: () async {
                            try {
                              await _p?.setAudioTrack(t);
                              setSheet(() {});
                            } catch (e) {
                              toast(c, 'مش قادر يغيّر التراك: $e');
                            }
                          },
                        ),
                      const SizedBox(height: 6),
                    ],
                    Row(children: [
                      const Text('أصوات خارجية', style: TextStyle(fontSize: 11, color: kMuted)),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () async {
                          Navigator.pop(c);
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => const ExtAudioPage()));
                          if (mounted) setState(() {});
                        },
                        icon: const Icon(Icons.playlist_add_rounded, size: 16),
                        label: const Text('إدارة', style: TextStyle(fontSize: 11)),
                      ),
                    ]),
                    if (ext.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text('مفيش أصوات مضافة. ضيفها من «إدارة» (ملف أو رابط).', style: TextStyle(fontSize: 11.5, color: kMuted)),
                      )
                    else
                      for (final a in ext)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(a.name, style: const TextStyle(fontSize: 12.5)),
                          subtitle: Text(extAudioSafe(a.url), maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 10, color: kMuted)),
                          trailing: _extOn == a ? Icon(Icons.stop_circle_rounded, color: kBad, size: 18) : Icon(Icons.play_circle_outline_rounded, color: kGold, size: 18),
                          onTap: () async {
                            if (_extOn == a) {
                              await _extStop();
                            } else {
                              await _extPlay(a);
                            }
                            setSheet(() {});
                          },
                        ),
                    if (_extOn != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(children: [
                          Icon(Icons.graphic_eq_rounded, size: 16, color: kGold),
                          const SizedBox(width: 6),
                          Expanded(child: Text('شغّال: ${_extOn!.name}', style: const TextStyle(fontSize: 11.5))),
                          TextButton(onPressed: () async {
                            await _extStop();
                            setSheet(() {});
                          }, child: const Text('وقّف', style: TextStyle(fontSize: 11.5))),
                        ]),
                      ),
                    if (_extErr.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('الصوت الخارجي: $_extErr', style: const TextStyle(fontSize: 11, color: kBad)),
                      ),
                    const SizedBox(height: 6),
                    const Text('الصوت الخارجي بيشتغل فوق صورة الريسيفر — لو مش متزامن، جرّب تراك تاني أو المشغل الخارجي.',
                        style: TextStyle(fontSize: 10.5, color: kMuted, height: 1.45)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _recTick?.cancel();
    _ext?.close();
    _px?.close();
    _disposePlayer();
    super.dispose();
  }

  Future<void> _toggleRec() async {
    final px = _px;
    if (px == null) return;
    if (_rec) {
      await px.recStop();
      _recTick?.cancel();
      if (mounted) setState(() => _rec = false);
      AppLog.add('REC', 'اتوقف — ${px.recBytes} بايت');
      return;
    }
    try {
      final d = await getApplicationDocumentsDirectory();
      final path = '${d.path}/a2r-${DateTime.now().millisecondsSinceEpoch}.ts';
      await px.recStart(path);
      if (mounted) setState(() { _rec = true; _recBytes = 0; });
      _recTick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _px != null) setState(() => _recBytes = _px!.recBytes);
      });
      AppLog.add('REC', 'بدأ التسجيل في $path');
    } catch (e) {
      if (mounted) toast(context, 'التسجيل مش متاح: $e');
    }
  }

  String get _title => _ch != null && _ch!.name.isNotEmpty ? _ch!.name : widget.title;

  /// تبديل القناة جوه المشغل: بنجيب رابط البث الجديد من الريسيفر وبعدين بنعيد التشغيل.
  Future<void> _go(int d) async {
    final l = widget.list;
    if (l == null || _switching) return;
    final n = _idx + d;
    if (n < 0 || n >= l.length) {
      toast(context, d > 0 ? 'دي آخر قناة في القايمة' : 'دي أول قناة في القايمة');
      return;
    }
    setState(() => _switching = true);
    try {
      final u = await Rx.i.streamUrl(l[n]);
      if (u == null) {
        if (mounted) toast(context, 'الريسيفر مردّش برابط بث للقناة دي');
        return;
      }
      await _disposePlayer();
      if (!mounted) return;
      setState(() {
        _idx = n;
        _url = u;
        _err = null;
        _needFix = false;
        _try = 0;
        _autoSw = false;
        _autoExo = false;
      });
      await _start();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  Future<void> _pick() async {
    final l = widget.list;
    if (l == null) return;
    final k = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: kSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: ListView.builder(
          itemCount: l.length,
          itemBuilder: (c, i) => ListTile(
            dense: true,
            leading: Text('${i + 1}', style: const TextStyle(fontSize: 11, color: kMuted)),
            title: Text(l[i].name.isEmpty ? '(بدون اسم)' : l[i].name, style: TextStyle(fontSize: 12.5, color: i == _idx ? kGold : Colors.white)),
            onTap: () => Navigator.of(c).pop(i),
          ),
        ),
      ),
    );
    if (k == null || k == _idx) return;
    await _go(k - _idx);
  }

  Future<void> _external() async {
    final ok = await launchUrl(Uri.parse(_url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) toast(context, 'مفيش تطبيق على الموبايل يقدر يفتح الرابط ده');
  }

  @override
  Widget build(BuildContext context) {
    final vc = _vc;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: kBg,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              if (widget.receiver.isNotEmpty)
                Text(widget.receiver, style: const TextStyle(fontSize: 10.5, color: kMuted)),
            ],
          ),
          actions: [
            if (widget.list != null) ...[
              IconButton(
                tooltip: 'القناة اللي قبل',
                onPressed: _switching ? null : () => _go(-1),
                icon: const Icon(Icons.skip_previous_rounded, size: 22),
              ),
              IconButton(
                tooltip: 'القناة اللي بعد',
                onPressed: _switching ? null : () => _go(1),
                icon: const Icon(Icons.skip_next_rounded, size: 22),
              ),
              IconButton(
                tooltip: 'قايمة القنوات',
                onPressed: _switching ? null : _pick,
                icon: const Icon(Icons.list_rounded, size: 22),
              ),
            ],
            IconButton(
              tooltip: 'المشغل الخارجي',
              onPressed: _external,
              icon: const Icon(Icons.open_in_new_rounded, size: 20),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: Center(
                child: _err != null
                    ? Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.error_outline_rounded, color: kGold, size: 40),
                            SizedBox(height: 10),
                            Text(_err!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: kMuted, height: 1.5)),
                            const SizedBox(height: 14),
                            if (_needFix && !_fixNow)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Text('الـ PMT (جدول القناة) مش موجود في البث — التطبيق يقدر يعيد بناءه من الـ PIDs اللي في القايمة.',
                                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: kMuted, height: 1.45)),
                              ),
                            FilledButton.icon(
                              onPressed: _start,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('جرّب تاني'),
                            ),
                            if (_needFix && !_fixNow) ...[
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                onPressed: _retryFix,
                                style: FilledButton.styleFrom(backgroundColor: kGoldLight, foregroundColor: Colors.black),
                                icon: const Icon(Icons.build_circle_rounded, size: 18),
                                label: const Text('صلّح الـ PMT وجرّب'),
                              ),
                            ],
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: _external,
                              icon: const Icon(Icons.open_in_new_rounded, size: 18),
                              label: const Text('افتح في مشغل الموبايل'),
                            ),
                          ],
                        ),
                      )
                    : vc == null || _starting
                        ? CircularProgressIndicator(color: kGold)
                        : mkv.Video(controller: vc),
              ),
            ),
            Container(
              color: kSurface,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => _p?.playOrPause(),
                    icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: kGold),
                  ),
                  IconButton(
                    onPressed: () {
                      _p?.setVolume(_muted ? 100 : 0);
                      setState(() => _muted = !_muted);
                    },
                    icon: Icon(_muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: kMuted),
                  ),
                  IconButton(
                    tooltip: 'الصوت / اللغة',
                    onPressed: _audioSheet,
                    icon: Icon(_extOn == null ? Icons.record_voice_over_rounded : Icons.graphic_eq_rounded, color: _extOn == null ? kMuted : kGold),
                  ),
                  IconButton(
                    tooltip: _rec ? 'وقّف التسجيل' : 'سجّل البث',
                    onPressed: _px == null ? null : _toggleRec,
                    icon: Icon(_rec ? Icons.stop_circle_rounded : Icons.fiber_manual_record_rounded, color: _rec ? kBad : kMuted),
                  ),
                  if (_rec)
                    Text('${(_recBytes / 1048576).toStringAsFixed(1)} MB', style: const TextStyle(fontSize: 10, color: kBad)),
                  const Spacer(),
                  Text(
                    _mode == 'sw' ? 'فك بالمعالج' : (_mode == 'hw' ? 'فك بالكارت' : 'فك تلقائي'),
                    style: const TextStyle(fontSize: 10.5, color: kMuted),
                  ),
                  const SizedBox(width: 6),
                  PopupMenuButton<String>(
                    tooltip: 'طريقة فك التشفير',
                    color: kSurface2,
                    onSelected: (v) {
                      if (v == 'exo') {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerPageExo(url: widget.url, title: widget.title)));
                      } else {
                        _restart(v);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'auto', child: Text('تلقائي (زي A2R Home)', style: TextStyle(fontSize: 12))),
                      PopupMenuItem(value: 'hw', child: Text('كارت الجرافيك مباشر', style: TextStyle(fontSize: 12))),
                      PopupMenuItem(value: 'sw', child: Text('معالج (لو الصورة مش ظاهرة)', style: TextStyle(fontSize: 12))),
                      PopupMenuItem(value: 'exo', child: Text('مشغل الموبايل (ExoPlayer)', style: TextStyle(fontSize: 12))),
                    ],
                    child: const Icon(Icons.tune_rounded, size: 20, color: kMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// بروكسي البث المحلي وتصليح PMT — منقولين من A2R Home زي ما هم.

T? _spGet<T>(T? Function() f) {
  try {
    return f();
  } catch (_) {
    return null;
  }
}
class TsStream {
  final int pid, type;
  const TsStream(this.pid, this.type);
}


class TsInfo {
  int offset = -1, pktSize = 0, packets = 0, scrambled = 0, pmtPid = -1, program = -1, pcrPid = -1;
  final List<TsStream> streams = [];
  final Map<int, int> pidCount = {};
  final Map<int, int> pidScrambled = {};
  bool videoSps = false, videoIdr = false;
  int videoPesStarts = 0;
  bool get synced => offset >= 0;

  /// hd2: الـ PMT وصل واتقرا (حتى لو فاضي) + أول 64 بايت منه hex
  bool pmtSeen = false;
  String pmtHex = '';

  /// hd2: لكل PID: stream_id بتاع الـ PES، والنوع اللي باين من البيانات، وعدد مرات الـ PCR
  final Map<int, int> pidSid = {};
  final Map<int, int> pidType = {};
  final Map<int, int> pcrCount = {};

  /// hd2: PID الصورة اللي متوقعينه (من قايمة الريسيفر) — لو الـ PMT مفيهوش صورة
  int videoHint = -1;

  /// الـ PID بتاع أول تراك صورة في الـ PMT، وإلا (hd2) PID القايمة لو ليه باكتات، وإلا أول PID باين إنه صورة (أو -1)
  int get videoPid {
    final p = streams.where((s) => tsStreamKind(s.type) == 'video').map((s) => s.pid).firstOrNull;
    if (p != null) return p;
    if (videoHint > 0 && (pidCount[videoHint] ?? 0) > 0) return videoHint;
    return pidType.entries.where((e) => tsStreamKind(e.value) == 'video').map((e) => e.key).firstOrNull ?? -1;
  }

  /// البث متشفّر: أكتر من 20% من باكتات تراكات الـ PMT (أو كل الباكتات لو مفيش PMT) عليها بتات التشفير
  bool get isScrambled {
    if (packets == 0) return false;
    if (streams.isEmpty) return scrambled * 5 > packets;
    var n = 0, s = 0;
    for (final st in streams) {
      n += pidCount[st.pid] ?? 0;
      s += pidScrambled[st.pid] ?? 0;
    }
    return n > 0 && s * 5 > n;
  }
}

/// نوع التراك من stream_type في الـ PMT
String tsStreamKind(int t) {
  switch (t) {
    case 0x01:
    case 0x02:
    case 0x10:
    case 0x1B:
    case 0x24:
    case 0x42:
    case 0xEA:
      return 'video';
    case 0x03:
    case 0x04:
    case 0x0F:
    case 0x11:
    case 0x81:
    case 0x87:
      return 'audio';
    default:
      return 'other';
  }
}

String tsStreamName(int t) {
  const m = {
    0x01: 'MPEG-1 فيديو',
    0x02: 'MPEG-2 فيديو',
    0x10: 'MPEG-4 فيديو',
    0x1B: 'H.264',
    0x24: 'HEVC/H.265',
    0x42: 'AVS',
    0xEA: 'VC-1',
    0x03: 'MPEG-1 صوت',
    0x04: 'MPEG-2 صوت',
    0x0F: 'AAC',
    0x11: 'AAC-LATM',
    0x81: 'AC-3',
    0x87: 'E-AC-3',
    0x06: 'خاص (ترجمة/تيليتكست/AC-3؟)',
  };
  return m[t] ?? '0x${t.toRadixString(16).padLeft(2, '0')}';
}

/// أول مكان فيه sync TS (0x47) متكرر 5 مرات ورا بعض بحجم باكت 188/192/204 → (offset, size) أو (-1, 0)
(int, int) tsFindSync(Uint8List a) {
  for (final p in [188, 192, 204]) {
    for (var i = 0; i < p && i + 4 * p < a.length; i++) {
      var ok = true;
      for (var k = 0; k < 5; k++) {
        if (a[i + k * p] != 0x47) {
          ok = false;
          break;
        }
      }
      if (ok) return (i, p);
    }
  }
  return (-1, 0);
}

TsInfo tsAnalyze(Uint8List a, {int videoHint = -1}) {
  final r = TsInfo()..videoHint = videoHint;
  final (off, size) = tsFindSync(a);
  if (off < 0) return r;
  r.offset = off;
  r.pktSize = size;
  // في 192 (M2TS) الـ sync بعد 4 بايت timecode — بنحسب من الـ sync نفسه؛ 204 فيها 16 بايت RS في الآخر
  final psi = <int, BytesBuilder>{}; // تجميع جدول PSI لو أطول من باكت
  final pmtDone = <int>{};
  var patDone = false;
  int zeros = 0, lastNal = -1;
  void scanVideo(Uint8List p, int from, int to) {
    for (var i = from; i < to; i++) {
      final b = p[i];
      if (zeros >= 2 && b == 1) {
        lastNal = i + 1;
      } else if (lastNal == i) {
        final avc = b & 0x1f, hevc = (b >> 1) & 0x3f;
        if (avc == 7 || hevc == 33) r.videoSps = true;
        if (avc == 5 || hevc == 19 || hevc == 20) r.videoIdr = true;
      }
      zeros = b == 0 ? zeros + 1 : 0;
    }
  }

  void parseSection(int pid, Uint8List s) {
    if (s.length < 8) return;
    final tid = s[0];
    final len = ((s[1] & 0x0f) << 8) | s[2];
    if (len + 3 > s.length || len < 9) return;
    final end = 3 + len - 4; // من غير CRC
    if (pid == 0 && tid == 0 && !patDone) {
      for (var i = 8; i + 4 <= end; i += 4) {
        final prog = (s[i] << 8) | s[i + 1];
        final pp = ((s[i + 2] & 0x1f) << 8) | s[i + 3];
        if (prog != 0) {
          r.program = prog;
          r.pmtPid = pp;
          break; // الريسيفر بيبعت برنامج واحد (القناة اللي شغالة)
        }
      }
      patDone = true;
    } else if (tid == 2 && pid == r.pmtPid && !pmtDone.contains(pid)) {
      pmtDone.add(pid);
      r.pmtSeen = true;
      r.pmtHex = s.take(64).map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
      r.pcrPid = ((s[8] & 0x1f) << 8) | s[9];
      final pil = ((s[10] & 0x0f) << 8) | s[11];
      var i = 12 + pil;
      while (i + 5 <= end) {
        final t = s[i];
        final ep = ((s[i + 1] & 0x1f) << 8) | s[i + 2];
        final il = ((s[i + 3] & 0x0f) << 8) | s[i + 4];
        r.streams.add(TsStream(ep, t));
        i += 5 + il;
      }
    }
  }

  for (var i = off; i + 188 <= a.length; i += size) {
    if (a[i] != 0x47) {
      // اتلخبط: ندوّر على sync تاني من هنا
      final rest = Uint8List.sublistView(a, i);
      final (o2, _) = tsFindSync(rest);
      if (o2 < 0) break;
      i += o2 - size;
      continue;
    }
    r.packets++;
    final pusi = (a[i + 1] & 0x40) != 0;
    final pid = ((a[i + 1] & 0x1f) << 8) | a[i + 2];
    final tsc = (a[i + 3] >> 6) & 3;
    final afc = (a[i + 3] >> 4) & 3;
    r.pidCount[pid] = (r.pidCount[pid] ?? 0) + 1;
    if (tsc != 0) {
      r.scrambled++;
      r.pidScrambled[pid] = (r.pidScrambled[pid] ?? 0) + 1;
    }
    var p = i + 4;
    // hd2: الـ PCR في الـ adaptation field
    if ((afc & 2) != 0 && a[i + 4] > 0 && (a[i + 5] & 0x10) != 0) r.pcrCount[pid] = (r.pcrCount[pid] ?? 0) + 1;
    if (afc == 2 || afc == 0) continue; // مفيش payload
    if (afc == 3) p += 1 + a[i + 4];
    final end = i + 188;
    if (p >= end) continue;
    if (tsc != 0) continue; // متشفّر: مش هنقرا جواه
    final isPsi = pid == 0 || (pid == r.pmtPid && r.pmtPid >= 0);
    if (isPsi) {
      if (pusi) {
        final ptr = a[p];
        final st = p + 1 + ptr;
        if (st >= end) continue;
        psi[pid] = BytesBuilder()..add(Uint8List.sublistView(a, st, end));
      } else if (psi[pid] != null) {
        psi[pid]!.add(Uint8List.sublistView(a, p, end));
      }
      final bb = psi[pid];
      if (bb != null && bb.length >= 3) {
        final s = bb.toBytes();
        final len = ((s[1] & 0x0f) << 8) | s[2];
        if (s.length >= len + 3) {
          parseSection(pid, s);
          psi.remove(pid);
        }
      }
      continue;
    }
    // hd2: stream_id بتاع الـ PES ونوع البث من أول البيانات (لكل PID)
    if (pusi && end - p >= 9 && a[p] == 0 && a[p + 1] == 0 && a[p + 2] == 1 && pid != 0x1FFF) {
      final sid = a[p + 3];
      r.pidSid.putIfAbsent(pid, () => sid);
      if ((r.pidType[pid] ?? 0) == 0) {
        final t = tsGuessType(sid, a, min(end, p + 9 + a[p + 8]), end);
        if (t != 0) r.pidType[pid] = t;
      }
    }
    final vp = r.videoPid;
    if (vp >= 0 && pid == vp) {
      if (pusi && end - p >= 9 && a[p] == 0 && a[p + 1] == 0 && a[p + 2] == 1) {
        r.videoPesStarts++;
        zeros = 0;
        lastNal = -1;
        final hl = a[p + 8];
        scanVideo(a, min(end, p + 9 + hl), end);
      } else {
        scanVideo(a, p, end);
      }
    }
  }
  return r;
}

/// سطر السجل بالعربي
String tsSummary(TsInfo r, int bytes) {
  if (!r.synced) return 'مش لاقي sync بتاع MPEG-TS في أول ${(bytes / 1024).round()} KB (البث مش TS أو متلخبط)';
  final sb = StringBuffer('TS: باكت ${r.pktSize} من بايت ${r.offset} • ${r.packets} باكت');
  if (r.pmtPid < 0) {
    sb.write(' • مفيش PAT/PMT');
  } else {
    sb.write(' • برنامج ${r.program} PMT=${r.pmtPid}');
    for (final s in r.streams) {
      sb.write(' • ${tsStreamName(s.type)} PID ${s.pid}: ${r.pidCount[s.pid] ?? 0} باكت');
      if ((r.pidScrambled[s.pid] ?? 0) > 0) sb.write(' (${r.pidScrambled[s.pid]} متشفّر)');
    }
    if (r.streams.isEmpty) {
      // hd2: فاضي فعلًا ولا موصلش خالص؟
      if (r.pmtSeen) {
        sb.write(' • الـ PMT فاضي (${r.pmtHex})');
      } else {
        sb.write(' • الـ PMT مش موجود في البث (PID ${r.pmtPid}: ${r.pidCount[r.pmtPid] ?? 0} باكت)');
      }
    }
  }
  // hd2: أكتر الـ PIDs دايمًا: عدد الباكتات + stream_id + النوع اللي باين + المتشفّر
  final top = r.pidCount.entries.toList()..sort((x, y) => y.value.compareTo(x.value));
  if (top.isNotEmpty) {
    sb.write(' • PIDs: ');
    sb.write(top.take(8).map((e) {
      final sid = r.pidSid[e.key];
      final t = r.pidType[e.key];
      final sc = r.pidScrambled[e.key] ?? 0;
      return '${e.key}×${e.value}${sid == null ? '' : ' sid=${sid.toRadixString(16).toUpperCase()}'}${t == null ? '' : ' ${tsCodecName(t)}'}${sc > 0 ? ' متشفّر $sc' : ''}';
    }).join('، '));
  }
  if (r.pcrCount.isNotEmpty) {
    final pc = r.pcrCount.entries.reduce((x, y) => x.value >= y.value ? x : y);
    sb.write(' • PCR على ${pc.key}');
  }
  if (r.videoHint > 0 && (r.pidCount[r.videoHint] ?? 0) == 0) sb.write(' • PID الصورة ${r.videoHint} (من القايمة) مش موجود في البث');
  if (r.videoPid >= 0) {
    sb.write(' • الصورة: ${r.videoPesStarts} بداية PES، SPS ${r.videoSps ? 'موجود' : 'مش موجود'}، IDR ${r.videoIdr ? 'موجود' : 'مش موجود'}');
    if ((r.pidCount[r.videoPid] ?? 0) == 0) sb.write(' • الريسيفر مش باعت باكتات الصورة خالص');
  } else if (r.pmtPid >= 0 && r.streams.isNotEmpty) {
    sb.write(' • مفيش تراك صورة في الـ PMT');
  }
  if (r.isScrambled) sb.write(' • البث متشفّر');
  return sb.toString();
}

/// hd2: نوع التراك من أول بيانات الـ PES (بعد هيدر الـ PES) → stream_type بتاع الـ PMT، أو 0 لو مش واضح
/// sid = stream_id بتاع الـ PES (0xE0.. صورة، 0xC0.. صوت MPEG، 0xBD خاص — غالبًا AC-3)
int tsGuessType(int sid, Uint8List p, int from, int to) {
  if (from < 0) from = 0;
  if (to > p.length) to = p.length;
  if (sid >= 0xE0 && sid <= 0xEF) {
    for (var i = from; i + 4 < to; i++) {
      if (p[i] != 0 || p[i + 1] != 0 || p[i + 2] != 1) continue;
      final b = p[i + 3], b2 = p[i + 4];
      if (b == 0xB3) return 0x02; // MPEG-2 sequence header
      if ((b == 0x40 || b == 0x42 || b == 0x46) && b2 == 0x01) return 0x24; // HEVC VPS/SPS/AUD
      if (b == 0x09 || ((b & 0x80) == 0 && (b & 0x1f) == 7 && (b & 0x60) != 0)) return 0x1B; // H.264 AUD/SPS
      if ((b & 0x80) == 0 && (b & 0x1f) == 5 && (b & 0x60) != 0) return 0x1B; // H.264 IDR
    }
    return 0;
  }
  if ((sid >= 0xC0 && sid <= 0xDF) || sid == 0xBD) {
    for (var i = from; i + 6 < to && i < from + 64; i++) {
      final a = p[i], b = p[i + 1];
      if (a == 0x0B && b == 0x77) return (p[i + 5] >> 3) > 10 ? 0x87 : 0x81; // AC-3 / E-AC-3
      if (a == 0x56 && (b & 0xE0) == 0xE0) return 0x11; // AAC-LATM
      if (a == 0xFF && (b & 0xE0) == 0xE0) {
        final layer = (b >> 1) & 3, ver = (b >> 3) & 3;
        if (layer == 0 && (b & 0xF6) == 0xF0) return 0x0F; // AAC ADTS
        if (layer != 0 && ver != 1) return ver == 3 ? 0x03 : 0x04; // MPEG-1 / MPEG-2 صوت
      }
    }
  }
  return 0;
}

String tsCodecName(int t) {
  const m = {0x02: 'mpeg2', 0x1B: 'h264', 0x24: 'hevc', 0x03: 'mp2', 0x04: 'mp2', 0x0F: 'aac', 0x11: 'aac-latm', 0x81: 'ac3', 0x87: 'eac3'};
  return m[t] ?? '?';
}

/// CRC32/MPEG-2 بتاع جداول PSI
int tsCrc32(List<int> d) {
  var crc = 0xFFFFFFFF;
  for (final b in d) {
    crc ^= (b & 0xff) << 24;
    for (var k = 0; k < 8; k++) {
      crc = (crc & 0x80000000) != 0 ? ((crc << 1) ^ 0x04C11DB7) : (crc << 1);
      crc &= 0xFFFFFFFF;
    }
  }
  return crc;
}

/// جدول PSI كامل (هيدر + body + CRC)
Uint8List tsSection(int tid, int ext, List<int> body) {
  final len = 5 + body.length + 4;
  final s = <int>[tid, 0xB0 | ((len >> 8) & 0x0f), len & 0xff, (ext >> 8) & 0xff, ext & 0xff, 0xC1, 0, 0, ...body];
  final c = tsCrc32(s);
  s.addAll([(c >> 24) & 0xff, (c >> 16) & 0xff, (c >> 8) & 0xff, c & 0xff]);
  return Uint8List.fromList(s);
}

/// باكت TS فيه جدول واحد (pointer_field = 0)
Uint8List tsPsiPacket(int pid, int cc, Uint8List section) {
  final p = Uint8List(188)..fillRange(0, 188, 0xFF);
  p[0] = 0x47;
  p[1] = 0x40 | ((pid >> 8) & 0x1f);
  p[2] = pid & 0xff;
  p[3] = 0x10 | (cc & 0x0f);
  p[4] = 0;
  p.setRange(5, 5 + section.length, section);
  return p;
}

Uint8List tsBuildPat(int program, int pmtPid, {int tsId = 1}) =>
    tsSection(0x00, tsId, [(program >> 8) & 0xff, program & 0xff, 0xE0 | ((pmtPid >> 8) & 0x1f), pmtPid & 0xff]);

Uint8List tsBuildPmt(int program, int pcrPid, List<TsStream> es) => tsSection(0x02, program, [
      0xE0 | ((pcrPid >> 8) & 0x1f), pcrPid & 0xff, 0xF0, 0x00,
      for (final s in es) ...[s.type, 0xE0 | ((s.pid >> 8) & 0x1f), s.pid & 0xff, 0xF0, 0x00],
    ]);

/// hd2: PIDs القناة من قايمة الريسيفر (طلب 0): VideoPID / AudioArray[{PID}] / PMTPID

class TsFixSpec {
  final int videoPid, pmtPid;
  final List<int> audioPids;
  const TsFixSpec({this.videoPid = -1, this.audioPids = const [], this.pmtPid = -1});
  static int _pid(dynamic v) {
    final n = int.tryParse('${v ?? ''}'.trim()) ?? -1;
    return n > 0 && n < 0x1FFF ? n : -1;
  }

  factory TsFixSpec.fromRaw(Map<String, dynamic> raw) {
    final a = <int>[];
    final aa = raw['AudioArray'];
    if (aa is List) {
      for (final e in aa) {
        final p = _pid(e is Map ? e['PID'] : e);
        if (p > 0 && !a.contains(p)) a.add(p);
      }
    }
    return TsFixSpec(videoPid: _pid(raw['VideoPID']), audioPids: a, pmtPid: _pid(raw['PMTPID']));
  }
  @override
  String toString() => 'صورة $videoPid • صوت ${audioPids.isEmpty ? '-' : audioPids.join('،')} • PMT $pmtPid';
}

/// hd2: لو الـ PMT اللي الريسيفر باعته فاضي/مش موجود، بنحط PAT/PMT صح (من PIDs القايمة + نوع البث اللي
/// اتعرف من الـ PES) في البث اللي رايح لـ mpv والتسجيل. بيستخدم في «الفحص الأعمق» بس.
/// hold: بنمسك أول البث (لحد ~1.5 MB) لحد ما نعرف نوع الصورة/الصوت → pass (زي ما هو) أو inject.

class TsPmtFixer {
  final TsFixSpec spec;
  final void Function(String)? log;
  static int kHoldMax = 1536 * 1024, kStep = 128 * 1024, kTablesEvery = 300;
  TsPmtFixer(this.spec, {this.log});

  String state = 'hold';
  final BytesBuilder _hold = BytesBuilder(copy: true);
  int _nextCheck = kStep;
  Uint8List _carry = Uint8List(0);
  int program = 1, pmtPid = -1, rxPmtPid = -1, pcrPid = -1;
  final List<TsStream> es = [];
  int _patCc = 0, _pmtCc = 0, _since = 0, tablesOut = 0;
  Uint8List? _pat, _pmt;
  String reason = '';

  /// بيرجع البايتات اللي تتبعت دلوقتي (ممكن فاضي وهو ماسك أول البث)
  Uint8List feed(List<int> b) {
    if (state == 'pass') return b is Uint8List ? b : Uint8List.fromList(b);
    if (state == 'hold') {
      _hold.add(b);
      if (_hold.length < _nextCheck && _hold.length < kHoldMax) return Uint8List(0);
      _nextCheck = _hold.length + kStep;
      final data = _hold.toBytes();
      if (!_decide(data, data.length >= kHoldMax)) return Uint8List(0);
      _hold.clear();
      return state == 'pass' ? data : _rewrite(data, first: true);
    }
    return _rewrite(b);
  }

  void _pass(String why) {
    state = 'pass';
    reason = why;
    log?.call('proxy: $why');
  }

  bool _decide(Uint8List data, bool force) {
    final r = tsAnalyze(data, videoHint: spec.videoPid);
    if (!r.synced || r.pktSize != 188) {
      if (force || data.length >= 256 * 1024) {
        _pass('البث مش TS عادي (باكت ${r.pktSize}) — من غير تعديل');
        return true;
      }
      return false;
    }
    if (r.streams.any((s) => tsStreamKind(s.type) == 'video')) {
      _pass('الـ PMT بتاع الريسيفر فيه صورة — مش هغيّر حاجة');
      return true;
    }
    if (r.isScrambled) {
      _pass('البث متشفّر — تصليح الـ PMT مش هيفيد');
      return true;
    }
    // الصورة: PID القايمة لو ليه باكتات، وإلا أول PID باين إنه صورة
    var vp = spec.videoPid > 0 && (r.pidCount[spec.videoPid] ?? 0) > 0 ? spec.videoPid : -1;
    if (vp < 0) {
      vp = r.pidType.entries.where((e) => tsStreamKind(e.value) == 'video').map((e) => e.key).firstOrNull ?? -1;
    }
    if (vp < 0) {
      if (!force && data.length < 768 * 1024) return false;
      _pass(spec.videoPid > 0
          ? 'الريسيفر مش باعت الصورة للقناة دي خالص (PID ${spec.videoPid} مش موجود في البث) — ${tsSummary(r, data.length)}'
          : 'مفيش PID صورة في البث ولا في قايمة الريسيفر — ${tsSummary(r, data.length)}');
      return true;
    }
    var vt = r.pidType[vp] ?? 0;
    final aps = <int>[
      for (final p in spec.audioPids)
        if ((r.pidCount[p] ?? 0) > 0) p,
    ];
    if (aps.isEmpty) {
      aps.addAll(r.pidType.entries.where((e) => tsStreamKind(e.value) == 'audio').map((e) => e.key));
    }
    final waiting = vt == 0 || aps.any((p) => (r.pidType[p] ?? 0) == 0);
    if (waiting && !force) return false;
    final notes = <String>[];
    if (vt == 0) {
      vt = 0x1B;
      notes.add('نوع الصورة مش واضح — افترضت h264');
    }
    es
      ..clear()
      ..add(TsStream(vp, vt));
    for (final p in aps) {
      var t = r.pidType[p] ?? 0;
      if (t == 0) {
        t = 0x03;
        notes.add('نوع صوت $p مش واضح — افترضت mp2');
      }
      es.add(TsStream(p, t));
    }
    program = r.program > 0 ? r.program : 1;
    rxPmtPid = r.pmtPid;
    final used = es.map((s) => s.pid).toSet();
    pmtPid = r.pmtPid > 0 ? r.pmtPid : (spec.pmtPid > 0 && !used.contains(spec.pmtPid) ? spec.pmtPid : 0x100);
    while (used.contains(pmtPid)) {
      pmtPid++;
    }
    // الـ PCR: أكتر PID عليه PCR في البث، وإلا الصورة
    pcrPid = vp;
    var best = 0;
    r.pcrCount.forEach((pid, n) {
      if (n > best) {
        best = n;
        pcrPid = pid;
      }
    });
    _pat = tsBuildPat(program, pmtPid);
    _pmt = tsBuildPmt(program, pcrPid, es);
    state = 'inject';
    final auds = es.skip(1).map((s) => '${s.pid} ${tsCodecName(s.type)}').join('، ');
    reason = 'الـ PMT بتاع الريسيفر ${r.pmtSeen ? 'فاضي' : 'مش موجود'} — حطّيت PMT صح: صورة PID $vp ${tsCodecName(vt)}${auds.isEmpty ? '' : '، صوت $auds'}'
        '${pcrPid != vp ? ' • PCR $pcrPid' : ''}${notes.isEmpty ? '' : ' (${notes.join('، ')})'}';
    log?.call('proxy: $reason');
    log?.call('proxy: البث الخام قبل التصليح — ${tsSummary(r, data.length)}');
    return true;
  }

  void _tables(BytesBuilder out) {
    out.add(tsPsiPacket(0, _patCc++, _pat!));
    out.add(tsPsiPacket(pmtPid, _pmtCc++, _pmt!));
    _since = 0;
    tablesOut++;
  }

  Uint8List _rewrite(List<int> b, {bool first = false}) {
    final a = _carry.isEmpty ? (b is Uint8List ? b : Uint8List.fromList(b)) : (Uint8List(_carry.length + b.length)..setAll(0, _carry)..setAll(_carry.length, b));
    final out = BytesBuilder(copy: false);
    if (first) _tables(out);
    var i = 0;
    while (i + 188 <= a.length) {
      if (a[i] != 0x47) {
        // ندوّر على sync تاني (باكتين ورا بعض)
        var j = i + 1;
        while (j + 188 < a.length && !(a[j] == 0x47 && a[j + 188] == 0x47)) {
          j++;
        }
        if (j + 188 >= a.length) break; // نستنى بيانات أكتر
        i = j;
        continue;
      }
      final pid = ((a[i + 1] & 0x1f) << 8) | a[i + 2];
      if (pid == 0) {
        _tables(out); // مكان الـ PAT بتاع الريسيفر
      } else if (pid == pmtPid || pid == rxPmtPid) {
        // الـ PMT بتاع الريسيفر — بيتشال
      } else {
        out.add(Uint8List.sublistView(a, i, i + 188));
        if (++_since >= kTablesEvery) _tables(out);
      }
      i += 188;
    }
    _carry = i < a.length ? Uint8List.fromList(Uint8List.sublistView(a, i)) : Uint8List(0);
    if (_carry.length > 64 * 1024) _carry = Uint8List(0); // متلخبط خالص — منحجزش رام
    return out.takeBytes();
  }
}

/// hd3: 'add' = التصليح اشتغل وجاب صورة → نسجّل القناة • 'remove' = الـ PMT بتاع الريسيفر بقى فيه صورة → نشيلها • '' = سيبها
String pmtMemoAction({required String state, required String reason, required bool picture, required bool remembered}) {
  if (state == 'inject' && picture && !remembered) return 'add';
  if (state == 'pass' && reason.contains('فيه صورة') && remembered) return 'remove';
  return '';
}

/// hd3: رسالة mpv مش عطل في بث مباشر (الريسيفر مش بيترجّع لورا)
bool mpvNonFatal(String e) => e.contains('Cannot seek') || e.contains('force-seekable') || e.contains('force it with');

/// hd3: المحاولة العادية اكتشفت إن الـ PMT مش موجود → نفتح تاني بالتصليح على طول

class TsNeedFix implements Exception {
  final String why;
  TsNeedFix(this.why);
  @override
  String toString() => 'الريسيفر مش باعت جدول القناة (PMT)';
}

/// hd3: 'need' = مفيش PMT خالص (ولا PAT بيشاور على PID ليه باكتات) والصورة موجودة • 'ok' = سيبه • 'wait' = لسه
String tsNeedsPmtFix(TsInfo r, TsFixSpec spec) {
  if (!r.synced || r.pktSize != 188) return 'ok';
  if (r.isScrambled) return 'ok';
  if (r.pmtSeen || r.streams.isNotEmpty) return 'ok'; // الريسيفر باعت PMT (حتى لو فاضي) → الفحص الأعمق بيتعامل معاه
  if (r.pmtPid > 0 && (r.pidCount[r.pmtPid] ?? 0) > 0) return 'ok';
  var vp = spec.videoPid > 0 && (r.pidCount[spec.videoPid] ?? 0) > 0 ? spec.videoPid : -1;
  if (vp < 0) vp = r.pidType.entries.where((e) => tsStreamKind(e.value) == 'video').map((e) => e.key).firstOrNull ?? -1;
  return vp < 0 ? 'wait' : 'need';
}

/// hd3: مراقبة أول البث في المحاولة العادية (من غير ما نمسك ولا نغيّر بايت) — من 512 KB لحد 1 MB

class TsPmtWatch {
  final TsFixSpec spec;
  static int kMin = 512 * 1024, kStep = 256 * 1024, kMax = 1024 * 1024;
  final BytesBuilder _b = BytesBuilder(copy: true);
  int _next = kMin;
  String state = 'watch'; // watch • ok • need
  String why = '';
  TsPmtWatch(this.spec);

  /// true أول مرة يقرر إن القناة محتاجة تصليح
  bool feed(List<int> b) {
    if (state != 'watch') return false;
    _b.add(b);
    if (_b.length < _next) return false;
    _next = _b.length + kStep;
    final data = _b.toBytes();
    final r = tsAnalyze(data, videoHint: spec.videoPid);
    final d = tsNeedsPmtFix(r, spec);
    if (d == 'need') {
      state = 'need';
      why = tsSummary(r, data.length);
      _b.clear();
      return true;
    }
    if (d == 'ok' || data.length >= kMax) {
      state = 'ok';
      _b.clear();
    }
    return false;
  }
}

/// hd3: القنوات اللي اشتغلت بتصليح الـ PMT (بالـ ServiceID) → بتتفتح بيه من أول محاولة

class StbPmtFixMemo {
  static const _k = 'stb_pmtfix_ids';
  static Set<String>? _ids;
  static Set<String> get _s {
    final c = _ids;
    if (c != null) return c;
    Set<String> v;
    try {
      v = (Store.p.getStringList(_k) ?? const <String>[]).toSet();
    } catch (_) {
      v = <String>{};
    }
    return _ids = v;
  }

  static bool has(String id) => id.isNotEmpty && _s.contains(id);
  static void set(String id, bool on) {
    if (id.isEmpty) return;
    final s = _s;
    if (on ? s.add(id) : s.remove(id)) {
      try {
        Store.p.setStringList(_k, s.toList());
      } catch (_) {}
    }
  }

  /// للتجارب
  static void resetForTest() => _ids = <String>{};
}



/// pmtproxy: إمتى البث يعدّي على التطبيق (البروكسي) وإمتى مباشر من الريسيفر.
/// قبل كده: البروكسي لو فشل مرة واحدة → الجلسة كلها مباشر لحد ما التطبيق يتقفل (ده اللي وقّف تصليح الـ PMT لـ 5 KIDS).
/// دلوقتي: الفشل بيرجّع مباشر للفتحة دي بس + القناة دي كام دقيقة؛ القناة التانية بتجرب البروكسي تاني،
/// والقنوات اللي محتاجة تصليح الـ PMT دايماً على البروكسي (التصليح مش بيتعمل غير فيه).

class RelayPolicy {
  static final Map<String, DateTime> _directUntil = {};
  static DateTime? _lastSwitch;
  static const directFor = Duration(minutes: 3);
  static const normalWait = Duration(seconds: 6);
  static const slowWait = Duration(seconds: 12);
  static const afterSwitch = Duration(seconds: 15);
  static const fixRetries = 2;

  /// الريسيفر لسه متغيّر لقناة تانية (ممكن يتأخر شوية قبل ما يبعت)
  static void noteSwitch([DateTime? now]) => _lastSwitch = now ?? DateTime.now();

  /// البروكسي مجابش ولا بايت للقناة دي → القناة دي بس مباشر كام دقيقة
  static void noteFail(String url, [DateTime? now]) => _directUntil[url] = (now ?? DateTime.now()).add(directFor);

  /// القناة اشتغلت على البروكسي → نشيلها من المباشر
  static void noteOk(String url) => _directUntil.remove(url);

  static void reset() {
    _directUntil.clear();
    _lastSwitch = null;
  }

  static bool justSwitched([DateTime? now]) {
    final t = _lastSwitch;
    return t != null && (now ?? DateTime.now()).difference(t) < afterSwitch;
  }

  /// (بروكسي ولا لأ، السبب للسجل)
  static (bool, String) decide(String url, {required bool fixNeeded, DateTime? now}) {
    if (fixNeeded) return (true, 'القناة محتاجة تصليح الـ PMT — لازم تعدّي على التطبيق');
    final until = _directUntil[url];
    final n = now ?? DateTime.now();
    if (until != null && n.isBefore(until)) {
      return (false, 'القناة دي منفعتش على التطبيق من شوية — مباشر لحد ${until.hour.toString().padLeft(2, '0')}:${until.minute.toString().padLeft(2, '0')}');
    }
    if (until != null) _directUntil.remove(url);
    return (true, 'عادي');
  }

  /// مهلة أول بايت: أطول لو الريسيفر لسه متغيّر أو القناة محتاجة تصليح
  static Duration firstByteWait({required bool fixNeeded, DateTime? now}) => fixNeeded || justSwitched(now) ? slowWait : normalWait;
}


class StreamTeeProxy {
  final String upstream;
  final Map<String, String> headers;
  final void Function(String)? log;
  final Duration firstByteTimeout;

  /// chedit8 كان: فشل مرة → الجلسة كلها مباشر. pmtproxy: اتلغى (شوف RelayPolicy) — false = امسح الذاكرة
  static bool get sessionBroken => false;
  static set sessionBroken(bool v) {
    if (!v) RelayPolicy.reset();
  }

  ServerSocket? _srv;
  late final Uri _up = Uri.parse(upstream);
  Socket? _upSock, _down;
  StreamSubscription<Uint8List>? _cur; // الاتصال الحالي بالريسيفر (واحد بس في أي وقت)
  StreamController<List<int>>? _curCtl;
  Timer? _dog;
  int _gen = 0;
  IOSink? _rec;
  String? _recPath;
  bool _recSynced = false;
  Uint8List _carry = Uint8List(0);
  int recBytes = 0, served = 0, opens = 0;
  bool _closed = false;

  /// hd1: أول ~3 MB من البث بتتحلل مرة واحدة (TS/PAT/PMT/تشفير) وبتتكتب في السجل
  BytesBuilder? _probe = BytesBuilder(copy: true);
  static int kProbeBytes = 3 * 1024 * 1024;
  TsInfo? tsInfo;
  int _lastUpMs = 0, _connBytes = 0;

  /// وصل أي بايت من الريسيفر (في أي اتصال)
  bool gotBytes = false;

  /// الريسيفر باعت Transfer-Encoding: chunked → mpv بياخده زي ما هو، والتسجيل بيشيل علامات الـ chunk
  bool chunked = false;
  int _ckLeft = -1; // -1 بيقرا سطر الحجم • >0 بيانات • -2 مستني نهاية السطر بعد البيانات • -3 خلص
  final _ckLine = StringBuffer();
  final _fail = Completer<String>();

  /// بيكمّل بالسبب لو البروكسي فشل قبل أول بايت (مااتوصلش للريسيفر / الريسيفر مبعتش حاجة)
  Future<String> get failed => _fail.future;
  /// hd2: في الفحص الأعمق بس — لو الـ PMT بتاع الريسيفر فاضي بنحط PMT صح (null = البث زي ما هو بالظبط)
  final TsFixSpec? fix;
  TsPmtFixer? fixer; // بتاع آخر اتصال

  /// hd3: مراقبة بس (البث بيعدّي زي ما هو بالظبط) — بتنادي onNeedFix مرة لو الـ PMT مش موجود
  final TsFixSpec? watch;
  final void Function(String why)? onNeedFix;
  TsPmtWatch? _watch;
  StreamTeeProxy(this.upstream, {this.headers = const {}, this.log, this.firstByteTimeout = const Duration(seconds: 6), this.fix, this.watch, this.onNeedFix}) {
    if (fix == null && watch != null) _watch = TsPmtWatch(watch!);
  }

  String get _path {
    final p = _up.path.isEmpty ? '/' : _up.path;
    return _up.hasQuery ? '$p?${_up.query}' : p;
  }

  /// نفس مسار الريسيفر بالظبط (player.N) — عنوان محلي بس
  String get localUrl => 'http://127.0.0.1:${_srv!.port}$_path';
  bool get recording => _rec != null;
  bool get canRecord => true;

  Future<void> start() async {
    _srv = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    _srv!.listen(_serve, onError: (Object e) => log?.call('proxy server: $e'));
  }

  void _failNow(String why) {
    if (gotBytes || _fail.isCompleted) return;
    log?.call('proxy: $why');
    _fail.complete(why);
  }

  /// آخر الهيدر: \r\n\r\n أو \n\n — بيرجع أول بايت بعده، أو -1
  static int headEnd(List<int> a) {
    for (var i = 0; i + 1 < a.length; i++) {
      if (a[i] == 10 && a[i + 1] == 10) return i + 2;
      if (i + 3 < a.length && a[i] == 13 && a[i + 1] == 10 && a[i + 2] == 13 && a[i + 3] == 10) return i + 4;
    }
    return -1;
  }

  /// طلب mpv زي ما هو، بس Host بتاع الريسيفر (وUser-Agent لو mpv مبعتهوش)
  Uint8List rewriteRequest(Uint8List head) {
    final txt = latin1.decode(head, allowInvalid: true);
    final lines = txt.split(RegExp(r'\r?\n'));
    while (lines.isNotEmpty && lines.last.isEmpty) {
      lines.removeLast();
    }
    final host = _up.hasPort && _up.port != 80 ? '${_up.host}:${_up.port}' : _up.host;
    final out = <String>[];
    var hasUa = false;
    for (var i = 0; i < lines.length; i++) {
      final l = lines[i];
      if (i == 0) {
        final p = l.split(' ');
        out.add(p.length >= 3 ? '${p[0]} $_path ${p.sublist(2).join(' ')}' : 'GET $_path HTTP/1.1');
        continue;
      }
      final k = l.split(':').first.trim().toLowerCase();
      if (k == 'host') continue;
      if (k == 'user-agent') hasUa = true;
      out.add(l);
    }
    out.insert(1, 'Host: $host');
    if (!hasUa) headers.forEach((k, v) => out.add('$k: $v'));
    return Uint8List.fromList(latin1.encode('${out.join('\r\n')}\r\n\r\n'));
  }

  Future<void> _serve(Socket down) async {
    final my = ++_gen;
    // mpv بيعيد الاتصال لو البث وقف: نقفل القديم الأول → عمر ما يبقى فيه اتصالين بالريسيفر
    _dropUpstream();
    _down = down;
    final buf = BytesBuilder(copy: true);
    final headDone = Completer<Uint8List?>();
    down.listen((b) {
      if (headDone.isCompleted) return; // GET مفيهوش body
      buf.add(b);
      final all = buf.toBytes();
      final k = headEnd(all);
      if (k >= 0) {
        headDone.complete(Uint8List.sublistView(all, 0, k));
      } else if (all.length > 32768) {
        headDone.complete(null);
      }
    }, onError: (Object _) {
      if (!headDone.isCompleted) headDone.complete(null);
    }, onDone: () {
      if (!headDone.isCompleted) headDone.complete(null);
      if (identical(_down, down)) _dropUpstream(); // mpv قفل (غيّرت القناة/قفلت)
    }, cancelOnError: true);
    final head = await headDone.future.timeout(const Duration(seconds: 5), onTimeout: () => null);
    if (head == null || my != _gen || _closed) {
      down.destroy();
      return;
    }
    final Socket up;
    try {
      up = await Socket.connect(_up.host, _up.hasPort ? _up.port : 80, timeout: const Duration(seconds: 6));
    } catch (e) {
      _failNow('مقدرتش أوصل للريسيفر: $e');
      if (!gotBytes) return; // البروكسي هيتقفل والتشغيل يرجع مباشر
      down.destroy();
      return;
    }
    if (my != _gen || _closed) {
      up.destroy();
      down.destroy();
      return;
    }
    opens++;
    if (opens > 1) {
      // hd1: ليه mpv فتح الرابط تاني؟ (طلبه + Range + كام بايت وصل في الاتصال اللي فات + من إمتى الريسيفر مبعتش)
      final rq = latin1.decode(head, allowInvalid: true).split(RegExp(r'\r?\n'));
      final range = rq.where((l) => l.toLowerCase().startsWith('range:')).map((l) => l.substring(6).trim()).firstOrNull ?? '-';
      final idle = _lastUpMs == 0 ? '-' : '${DateTime.now().millisecondsSinceEpoch - _lastUpMs}ms';
      log?.call('proxy: اتصال جديد بالريسيفر (#$opens) — القديم اتقفل • طلب mpv: ${rq.first} • Range=$range • الاتصال اللي فات وصّل ${(_connBytes / 1024).round()} KB • آخر بايت من الريسيفر من $idle');
    }
    _connBytes = 0;
    _upSock = up;
    up.add(rewriteRequest(head));
    var mine = false; // الاتصال ده وصّل بايتات
    _dog?.cancel();
    _dog = Timer(firstByteTimeout, () {
      if (mine || my != _gen || _closed) return;
      if (!gotBytes) {
        _failNow('الريسيفر مبعتش ولا بايت خلال ${firstByteTimeout.inSeconds} ثواني');
      } else {
        log?.call('proxy: الريسيفر مبعتش بايتات للاتصال الجديد — بقفله');
        up.destroy();
        down.destroy();
      }
    });
    // هيدر الرد (لو فيه) بيعدّي لـ mpv زي ما هو؛ التسجيل بياخد البث بس
    final upHead = BytesBuilder(copy: true);
    var hdrDone = false;
    final ctl = StreamController<List<int>>();
    // hd2: تصليح الـ PMT (الفحص الأعمق بس) — اتصال جديد = بداية بث جديدة
    TsPmtFixer? fx = fix == null ? null : TsPmtFixer(fix!, log: opens <= 1 ? log : null);
    fixer = fx;
    void outBody(List<int> body) {
      final f = fx;
      if (f == null) {
        _body(body);
        return;
      }
      final o = f.feed(body);
      if (o.isEmpty) return;
      ctl.add(o);
      _tee(o);
    }

    final sub = up.listen((b) {
      if (!mine) {
        mine = true;
        gotBytes = true;
      }
      served += b.length;
      _connBytes += b.length;
      _lastUpMs = DateTime.now().millisecondsSinceEpoch;
      if (fx == null) ctl.add(b);
      if (hdrDone) {
        outBody(b);
        return;
      }
      upHead.add(b);
      final all = upHead.toBytes();
      final isHttp = all.length >= 4 && (latin1.decode(all.sublist(0, 4), allowInvalid: true) == 'HTTP' || latin1.decode(all.sublist(0, 4), allowInvalid: true) == 'ICY ');
      if (all.length >= 4 && !isHttp) {
        hdrDone = true;
        log?.call('proxy: الريسيفر بيبعت البث من غير هيدر HTTP (خام)');
        outBody(all);
        return;
      }
      if (all.length < 4) return;
      final k = headEnd(all);
      if (k < 0) {
        if (all.length > 16384) {
          hdrDone = true;
          log?.call('proxy: هيدر رد الريسيفر طويل/غريب — بعدّيه زي ما هو');
          if (fx != null) {
            fx = null; // من غير تصليح
            fixer = null;
            ctl.add(all);
          }
        }
        return;
      }
      hdrDone = true;
      final h = latin1.decode(all.sublist(0, k), allowInvalid: true);
      final lines = h.split(RegExp(r'\r?\n')).where((l) => l.isNotEmpty).toList();
      String hv(String key) {
        for (final l in lines.skip(1)) {
          final i = l.indexOf(':');
          if (i > 0 && l.substring(0, i).trim().toLowerCase() == key) return l.substring(i + 1).trim();
        }
        return '-';
      }

      chunked = hv('transfer-encoding').toLowerCase().contains('chunked');
      _ckLeft = -1;
      _ckLine.clear();
      if (opens <= 1) log?.call('proxy: رد الريسيفر: ${lines.isEmpty ? '-' : lines.first} • type=${hv('content-type')} • len=${hv('content-length')} • te=${hv('transfer-encoding')}');
      if (fx != null) {
        if (chunked) {
          // chunked: مش هنعدّل جوه علامات الـ chunk — البث زي ما هو
          log?.call('proxy: الريسيفر باعت chunked — تصليح الـ PMT مش هيشتغل هنا');
          fx = null;
          fixer = null;
          ctl.add(all);
          if (k < all.length) _body(Uint8List.sublistView(all, k));
          return;
        }
        ctl.add(Uint8List.sublistView(all, 0, k));
      }
      if (k < all.length) outBody(Uint8List.sublistView(all, k));
    }, onError: (Object e) {
      if (!ctl.isClosed) ctl.close();
    }, onDone: () {
      if (!ctl.isClosed) ctl.close();
    }, cancelOnError: true);
    // backpressure: لو mpv بطيء نوقف القراية من الريسيفر
    ctl
      ..onPause = sub.pause
      ..onResume = sub.resume
      ..onCancel = () => sub.cancel();
    _cur = sub;
    _curCtl = ctl;
    try {
      await down.addStream(ctl.stream);
      await down.flush();
    } catch (_) {
      // mpv قفل — عادي
    }
    if (identical(_cur, sub)) _dropUpstream();
    try {
      await down.close();
    } catch (_) {}
  }

  void _dropUpstream() {
    final u = _cur, c = _curCtl, s = _upSock;
    _cur = null;
    _curCtl = null;
    _upSock = null;
    _dog?.cancel();
    if (u != null) u.cancel().catchError((_) {});
    if (c != null && !c.isClosed) c.close().catchError((_) {});
    s?.destroy();
  }

  void _body(List<int> b) {
    if (!chunked) return _tee(b);
    var i = 0;
    while (i < b.length) {
      if (_ckLeft > 0) {
        final n = min(_ckLeft, b.length - i);
        _tee(b.sublist(i, i + n));
        _ckLeft -= n;
        i += n;
        if (_ckLeft == 0) _ckLeft = -2;
      } else if (_ckLeft == -2) {
        if (b[i] == 10) _ckLeft = -1;
        i++;
      } else if (_ckLeft == -1) {
        final c = b[i++];
        if (c == 10) {
          final t = _ckLine.toString().split(';').first.trim();
          _ckLine.clear();
          final n = int.tryParse(t, radix: 16) ?? 0;
          _ckLeft = n == 0 ? -3 : n;
        } else if (c != 13) {
          _ckLine.writeCharCode(c);
        }
      } else {
        return;
      }
    }
  }

  /// hd1: بنجمع أول 3 MB (من الاتصال الأول بس) ونحللهم مرة واحدة — للسجل بس، البث نفسه مبيتغيرش
  void _probeAdd(List<int> b) {
    final p = _probe;
    if (p == null) return;
    if (opens > 1 && p.length == 0) {
      _probe = null;
      return;
    }
    p.add(b.length > kProbeBytes - p.length ? b.sublist(0, kProbeBytes - p.length) : b);
    if (p.length < kProbeBytes) return;
    _probe = null;
    final data = p.takeBytes();
    final r = tsAnalyze(data);
    tsInfo = r;
    log?.call('proxy: تحليل أول ${(data.length / 1048576).toStringAsFixed(1)} MB من البث — ${tsSummary(r, data.length)}');
  }

  void _tee(List<int> b) {
    _probeAdd(b); // hd1: بعد شيل علامات الـ chunk
    final w = _watch;
    if (w != null && w.feed(b)) {
      _watch = null;
      onNeedFix?.call(w.why);
    } else if (w != null && w.state != 'watch') {
      _watch = null;
    }
    final s = _rec;
    if (s == null) return;
    if (_recSynced) {
      s.add(b);
      recBytes += b.length;
      return;
    }
    // أول الملف يبدأ من أول باكت TS سليم (0x47 كل 188 بايت) علشان أي مشغّل يفتحه من غير ما يتلخبط
    final all = Uint8List(_carry.length + b.length)
      ..setAll(0, _carry)
      ..setAll(_carry.length, b);
    final k = tsSyncAt(all);
    if (k < 0) {
      _carry = all.length > 188 * 3 ? Uint8List.sublistView(all, all.length - 188 * 3) : all;
      if (recBytes == 0 && all.length > 64 * 1024) {
        // مش لاقي sync (مش TS؟) → نكتب زي ما هو
        _recSynced = true;
        s.add(all);
        recBytes += all.length;
        _carry = Uint8List(0);
      }
      return;
    }
    _recSynced = true;
    _carry = Uint8List(0);
    final out = Uint8List.sublistView(all, k);
    s.add(out);
    recBytes += out.length;
  }

  /// أول مكان فيه 3 باكتات TS ورا بعض
  static int tsSyncAt(Uint8List a) {
    for (var i = 0; i < 188 && i + 376 < a.length; i++) {
      if (a[i] == 0x47 && a[i + 188] == 0x47 && a[i + 376] == 0x47) return i;
    }
    return -1;
  }

  Future<void> recStart(String path) async {
    await recStop();
    final f = File(path);
    _rec = f.openWrite(); // IOSink بيكتب في الخلفية (buffered) — مبيعطلش البث
    _recPath = path;
    _recSynced = false;
    _carry = Uint8List(0);
    recBytes = 0;
  }

  Future<void> recStop() async {
    final s = _rec;
    _rec = null;
    _recPath = null;
    if (s != null) {
      try {
        await s.flush();
      } catch (_) {}
      await s.close();
    }
  }

  String? get recPath => _recPath;

  Future<void> close() async {
    _closed = true;
    await recStop();
    _dropUpstream();
    _down?.destroy();
    _down = null;
    await _srv?.close();
    _srv = null;
  }
}

/// chedit8: «تشغيل عن طريق التطبيق (علشان التسجيل)» — مفتوح افتراضي • مقفول = مباشر من الريسيفر زي chedit5 (من غير تسجيل)
bool stbRelayOn() => _spGet(() => Store.p.getBool('stb_relay')) ?? true;

/// الجديد: media_kit (libmpv + ffmpeg) — بيفك MPEG-2 وأي صورة بالسوفت وير لو الموبايل معندوش decoder (زي ijkplayer بتاع G-MScreen)

// ================= الهيكل =================
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  String sec = 'home';

  static const Map<String, (String, String)> _head = {
    'home': ('A2R-SAT', 'الريسيفر كله من الموبايل'),
    'remote': ('الريموت', 'كل زراير الريسيفر في شاشة واحدة'),
    'channels': ('القنوات', 'قايمة الريسيفر · بحث · تعديل'),
    'cleanup': ('تنضيف القنوات', 'مكرر · تسمية · ترتيب'),
    'organizer': ('منظم القنوات', 'ترتيب · تصنيف · قواميس'),
    'library': ('مكتبة الملفات', 'كل الملفات جوه التطبيق · دوّر وافتح'),
    'editor': ('محرر الملفات', 'افتح · عدّل · احفظ نسخة جديدة'),
    'sats': ('الأقمار', 'ترددات · ضبط الطبق'),
    'security': ('الأمان والرقابة', 'قفل وكلمة سر'),
    'playback': ('المشاهدة', 'بث القناة على الموبايل'),
    'settings': ('الإعدادات', 'المكتبة والتطبيق'),
  };

  @override
  void initState() {
    super.initState();
    sec = kSection.value;
    kSection.addListener(_onSec);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => Rx.i.loadSaved());
  }

  void _onSec() {
    if (kSection.value != sec && mounted) setState(() => sec = kSection.value);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    kSection.removeListener(_onSec);
    super.dispose();
  }

  /// الجلسة بتفضل مفتوحة طول ما التطبيق في المقدمة، وبتقف لما يروح في الخلفية.
  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (Rx.i.client == null) return;
    if (st == AppLifecycleState.resumed) {
      Rx.i.startKeepalive();
    } else if (st == AppLifecycleState.paused || st == AppLifecycleState.detached) {
      Rx.i.stopKeepalive();
    }
  }

  void _go(String key) {
    buzz();
    kSection.value = key;
  }

  Widget _body() {
    switch (sec) {
      case 'remote':
        return const RemotePage();
      case 'channels':
        return const ChannelsPage();
      case 'cleanup':
        return const CleanupPage();
      case 'library':
        return const LibraryPage();
      case 'editor':
        return const EditorPage();
      case 'organizer':
        final gmo = Rx.i.client;
        if (gmo == null) {
          return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('اتصل بالريسيفر الأول من تبويب القنوات', style: TextStyle(fontSize: 13, color: kMuted))));
        }
        return ChannelOrganizerPage(
          gm: gmo,
          channels: Rx.i.chans,
          radio: false,
          onChanged: () async {
            await Rx.i.refresh();
          },
        );
      case 'sats':
        return const SatsPage();
      case 'security':
        return const SecurityPage();
      case 'playback':
        return const PlaybackPage();
      case 'settings':
        return const SettingsPage();
      default:
        return const HomePage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final head = _head[sec] ?? _head['home']!;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            A2RBar(
              title: head.$1,
              sub: head.$2,
              actionIcon: sec == 'settings' ? Icons.arrow_forward_rounded : Icons.settings_rounded,
              onAction: () => _go(sec == 'settings' ? 'home' : 'settings'),
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
      bottomNavigationBar: _NavBar(
        current: sec,
        onPick: _go,
        onMore: () => _moreSheet(context),
      ),
    );
  }

  void _moreSheet(BuildContext context) {
    final items = <(String, IconData, String, String)>[
      ('library', Icons.video_library_rounded, 'المكتبة', 'الملفات الجاهزة'),
      ('editor', Icons.edit_document, 'المحرر', 'ملف القنوات'),
      ('cleanup', Icons.cleaning_services_rounded, 'تنضيف', 'مكرر وتسمية'),
      ('sats', Icons.satellite_alt_rounded, 'الأقمار', 'ترددات وضبط طبق'),
      ('security', Icons.lock_rounded, 'الأمان', 'قفل وكلمة سر'),
      ('playback', Icons.play_circle_fill_rounded, 'المشاهدة', 'بث على الموبايل'),
      ('settings', Icons.settings_rounded, 'الإعدادات', 'المكتبة والتطبيق'),
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(2))),
              ),
              const SizedBox(height: 14),
              const Hdr('المزيد'),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.05,
                children: [
                  for (final it in items)
                    Material(
                      color: kSurface2,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          Navigator.of(c).pop();
                          _go(it.$1);
                        },
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(it.$2, size: 22, color: kGold),
                            const SizedBox(height: 6),
                            Text(it.$3, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white)),
                            Text(it.$4, style: const TextStyle(fontSize: 8, color: kMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  final String current;
  final void Function(String) onPick;
  final VoidCallback onMore;
  const _NavBar({required this.current, required this.onPick, required this.onMore});

  static const _moreSections = {'cleanup', 'library', 'editor', 'sats', 'security', 'playback', 'settings'};

  @override
  Widget build(BuildContext context) {
    final items = <(String, IconData, String)>[
      ('home', Icons.home_rounded, 'الرئيسية'),
      ('channels', Icons.tv_rounded, 'القنوات'),
      ('remote', Icons.settings_remote_rounded, 'الريموت'),
      ('library', Icons.video_library_rounded, 'المكتبة'),
      ('more', Icons.more_horiz_rounded, 'المزيد'),
    ];
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF12151B),
        border: Border(top: BorderSide(color: kLine)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final it in items)
                Expanded(
                  child: InkWell(
                    onTap: it.$1 == 'more' ? onMore : () => onPick(it.$1),
                    child: Builder(builder: (c) {
                      final active = it.$1 == 'more' ? _moreSections.contains(current) : current == it.$1;
                      final col = active ? kGold : const Color(0xFF7D8595);
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(it.$2, size: 21, color: col),
                          const SizedBox(height: 3),
                          Text(it.$3, style: TextStyle(fontSize: 9.5, color: col, fontWeight: active ? FontWeight.w700 : FontWeight.w500)),
                        ],
                      );
                    }),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===== من A2R-Home: المشغّل والمحرّكات (منقول زي ما هو) =====
String fmtBytes(num b) {
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
  if (b < 1024 * 1024 * 1024) return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
  return '${(b / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
}

class Native4 {
  static const _ch = MethodChannel('a2r/native');

  static Future<T?> _call<T>(String m, [Map<String, dynamic>? a]) async {
    try {
      return await _ch.invokeMethod<T>(m, a);
    } catch (e) {
      AppLog.add('ERR', 'native $m ✗ $e');
      return null;
    }
  }

  /// بيرجع "exact" أو "inexact"
  static Future<String?> setAlarm(int id, DateTime at, Map<String, dynamic> task, {bool exact = true}) =>
      _call<String>('setAlarm', {'id': id, 'at': at.millisecondsSinceEpoch, 'task': jsonEncode(task), 'exact': exact});
  static Future<void> cancelAlarm(int id) => _call('cancelAlarm', {'id': id});

  // ---- v2.0: ملفات من الكمبيوتر
  static Future<String> deviceModel() async {
    final m = (await _call<String>('deviceModel') ?? '').trim();
    return m.isEmpty ? 'A2R Home' : m;
  }

  /// بينسخ الملف لـ Download/A2R (أندرويد 10+: MediaStore — أقدم: الفولدر العام لو فيه صلاحية، وإلا فولدر التطبيق)
  static Future<({String uri, String path, String mime})?> saveDownload(String src, String name) async {
    final r = await _call<Map<dynamic, dynamic>>('saveDownload', {'src': src, 'name': name});
    if (r == null || r['ok'] != true) return null;
    return (uri: '${r['uri'] ?? ''}', path: '${r['path'] ?? ''}', mime: '${r['mime'] ?? '*/*'}');
  }

  static Future<void> notifyFile(String title, String body, String uri, String mime) => _call('notifyFile', {'title': title, 'body': body, 'uri': uri, 'mime': mime});
  static Future<bool> openUri(String uri, String mime) async => await _call<bool>('openUri', {'uri': uri, 'mime': mime}) == true;
  static Future<void> askStorage() => _call('askStorage');
  static Future<void> remoteNotif(bool on, {String title = 'ريموت الريسيفر'}) => _call('remoteNotif', {'on': on, 'title': title});
  static Future<List<String>> voice({String prompt = 'قول الأمر', String lang = 'ar-EG'}) async {
    final r = await _call<List<dynamic>>('voice', {'lang': lang, 'prompt': prompt});
    return r?.map((e) => '$e').toList() ?? [];
  }

  static Future<bool> pinShortcut(String id, String label, String data) async => await _call<bool>('pinShortcut', {'id': id, 'label': label, 'data': data}) == true;
  static Future<String?> initialAction() => _call<String>('initialAction');

  /// الأوامر اللي جاية من أندرويد للتطبيق وهو مفتوح
  static void listen({required Future<void> Function(String data) openChannel, required Future<void> Function(int key) notifKey}) {
    _ch.setMethodCallHandler((c) async {
      if (c.method == 'openChannel') await openChannel('${c.arguments}');
      if (c.method == 'notifKey') await notifKey((c.arguments as num).toInt());
      if (c.method == 'pipChanged') kPip.value = c.arguments == true;
      return null;
    });
  }
}

String stbPlayerError(String raw) {
  final r = raw.toLowerCase();
  if (r.contains('timeout') || r.contains('مهلة')) return 'الريسيفر مبعتش صورة بعد ما استنيت 40 ثانية وحاولت مرتين — التفاصيل تحت';
  if (r.contains('decoder') || r.contains('codec') || r.contains('format_unsupported') || r.contains('unrecognizedinputformat')) {
    return 'الموبايل مش بيعرف يشغّل نوع الصورة/الصوت بتاع القناة دي — جرّب «مشغل خارجي» من ⋮ (VLC بيشغّلها)';
  }
  if (r.contains('connection') || r.contains('refused') || r.contains('unable to connect') || r.contains('http')) {
    return 'مقدرتش أوصل لبث الريسيفر — اتأكد إنك على نفس الواي فاي';
  }
  return 'القناة مشتغلتش — جرّب تاني أو «مشغل خارجي» من ⋮';
}

/// v6: أوامر أندرويد للمشغل (صورة جوه صورة + الإضاءة) — من MainActivity في build.yml
final ValueNotifier<bool> kPip = ValueNotifier<bool>(false);

class PlayerNative {
  static const _ch = MethodChannel('a2r/native');
  static Future<bool> pip(int w, int h) async {
    try {
      return await _ch.invokeMethod<bool>('pip', {'w': w, 'h': h}) == true;
    } catch (_) {
      return false;
    }
  }

  /// 0..1 ، أو -1 = إضاءة الموبايل العادية
  static Future<bool> brightness(double v) async {
    try {
      return await _ch.invokeMethod<bool>('brightness', {'v': v}) == true;
    } catch (_) {
      return false;
    }
  }
}

/// قراية من Store من غير ما تقع لو لسه متجهزش (الاختبارات)
T? _spGetH<T>(T? Function() f) {
  try {
    return f();
  } catch (_) {
    return null;
  }
}

/// شكل الصورة في المشغل
const kAspectModes = ['ملائم', 'ملء الشاشة', '16:9', '4:3'];
const kZoomSteps = [1.0, 1.15, 1.3, 1.5];

/// القناة اللي رقمها n في القايمة (رقم الريسيفر = index+1) — null لو مش موجودة
int? playerIndexOfNumber(List<StbChannel> list, int n) {
  final i = list.indexWhere((c) => c.index + 1 == n);
  return i < 0 ? null : i;
}

/// الفلتر بتاع قايمة القنوات جوه المشغل: all / fav / recent / group:<name>
List<int> playerFilter(List<StbChannel> list, String tab, String q, {Set<String> favs = const {}, List<String> recentKeys = const []}) {
  bool hit(StbChannel c) => q.isEmpty || c.name.toLowerCase().contains(q.toLowerCase()) || '${c.index + 1}' == q;
  if (tab == 'recent') {
    return [
      for (final k in recentKeys)
        for (var i = 0; i < list.length; i++)
          if (stbKey(list[i]) == k && hit(list[i])) i
    ];
  }
  return [
    for (var i = 0; i < list.length; i++)
      if (hit(list[i]) &&
          (tab == 'all' ||
              (tab == 'fav' && (favs.contains(list[i].id) || list[i].fav)) ||
              (tab.startsWith('group:') && StbPrefs.groupHas(tab.substring(6), list[i]))))
        i
  ];
}

/// الاستال: البث "شغال" بس الوقت مش بيتحرك — لازم نعيد الاتصال
bool playerStalled({required bool playing, required Duration pos, required Duration lastPos, required int sameForMs}) => playing && pos == lastPos && sameForMs >= 10000;

/// اليوزر-إيجنت اللي مشغل G-MScreen بيبعته للريسيفر وهو بيفتح رابط البث (mktvsmart.screen.ijk.c: setOption user_agent)
/// hd1: رابط بث من الريسيفر (http://<ip>:8085/player.N)
bool isStbStream(String u) => RegExp(r'^http://[^/]+:8085/player\.').hasMatch(u);

const String kGmStreamUA = 'AppleCoreMedia/1.0.0.9A405 (iPad; U; CPU OS 5_0_1 like Mac OS X; zh_cn)';

// ---------------- محرك تشغيل القنوات: الجديد (mpv/ffmpeg بيفك الصورة بنفسه) أو القديم (مشغل الموبايل) ----------------
/// المشغّل اللي بيشغّل قنوات الريسيفر: 'mpv' = الجديد (الافتراضي) • 'exo' = القديم
String stbEngineKind() => _spGetH(() => Store.p.getString('stb_engine')) == 'exo' ? 'exo' : 'mpv';

/// chedit7: فك تشفير الصورة في المشغّل الجديد — auto (كارت الشاشة ولو منفعش المعالج) / hw (كارت الشاشة مباشر، تجريبي) / sw (المعالج بس)
String stbHwdecMode() {
  final v = _spGetH(() => Store.p.getString('stb_hwdec'));
  return v == 'hw' || v == 'sw' ? v! : 'auto';
}

/// chedit7: الريسيفر فيه تيونر واحد → بيبث للموبايل القناة اللي شغالة عليه بس. قبل التشغيل نغيّرها عليه (1000) — auto / ask / no
String stbZapMode() {
  final v = _spGetH(() => Store.p.getString('stb_zap_first'));
  return v == 'ask' || v == 'no' ? v! : 'ask'; // A2R-SAT: الافتراضي «اسألني» بدل «تلقائي» — مفيش كتابة على الريسيفر من غير تأكيد
}

const kZapLabels = {
  'auto': 'تلقائي (يغيّرها لوحده)',
  'ask': 'اسألني كل مرة',
  'no': 'لا (شغّل من غير ما تغيّر)',
};

/// skip-same = الريسيفر شغال عليها أصلاً • skip-off = الإعداد «لا» • ask • zap
String zapDecision(String mode, String? current, String target) {
  if (mode == 'no') return 'skip-off';
  if (current != null && current == target) return 'skip-same';
  return mode == 'ask' ? 'ask' : 'zap';
}

const kHwdecLabels = {
  'auto': 'تلقائي (كارت الشاشة، ولو منفعش المعالج)',
  'hw': 'كارت الشاشة مباشر (أسرع — تجريبي)',
  'sw': 'المعالج بس',
};

/// chedit7: إعدادات mpv للبث الحي من الريسيفر — حجز أكبر في الرام + فك بكارت الشاشة بطريقة بتنفع مع خرج الصورة بتاع التطبيق
class MpvTune {
  /// media_kit على أندرويد بيستخدم vo=gpu: «mediacodec» العادي محتاج سطح مباشر (ده «Both surface and native_window are NULL» في اللوج)
  /// → «mediacodec-copy» بيفك بالكارت وينسخ الصورة؛ ولو فشل mpv بيرجع للمعالج لوحده
  static String hwdecFor(String mode) => mode == 'sw' ? 'no' : (mode == 'hw' ? 'mediacodec' : 'mediacodec-copy');
  static String? voFor(String mode) => mode == 'hw' ? 'mediacodec_embed' : null; // null = الافتراضي (gpu)

  /// حجم الحجز حسب رام الموبايل (MB)
  static int bufBytes(int? ramMb) {
    const mib = 1024 * 1024;
    if (ramMb == null || ramMb <= 0) return 32 * mib;
    if (ramMb <= 2048) return 24 * mib;
    if (ramMb <= 3072) return 40 * mib;
    return 64 * mib;
  }

  /// hd1: إعدادات الفحص الأعمق (مرة واحدة بعد ما الفحص العادي يفشل) — القنوات العادية مش بتشوفها خالص
  static Map<String, String> deepProbeProps(bool stb) => {
        if (stb) 'demuxer-lavf-format': 'mpegts',
        'demuxer-lavf-probesize': '10000000',
        'demuxer-lavf-analyzeduration': '10',
        'network-timeout': '30',
      };

  static Map<String, String> cacheProps(int? ramMb) => {
        'cache': 'yes',
        'cache-on-disk': 'no', // chedit6: «Failed to create file cache»
        'cache-secs': '8',
        'demuxer-readahead-secs': '8',
        'demuxer-max-bytes': '${bufBytes(ramMb)}',
        'demuxer-max-back-bytes': '${4 * 1024 * 1024}', // بث حي: مش محتاجين نرجع لورا كتير → رام أقل
        'cache-pause': 'yes',
        'cache-pause-initial': 'yes', // يستنى شوية بث في الأول قبل ما يبدأ → مايقطعش مع أول تهنيجة واي فاي
        'cache-pause-wait': '1.5',
        'framedrop': 'vo',
        'video-sync': 'audio',
        // المعالج: فك أسرع لقنوات HD (فرق الجودة بسيط) — مالهمش تأثير لما الكارت هو اللي بيفك
        'vd-lavc-fast': 'yes',
        'vd-lavc-skiploopfilter': 'nonref',
        'vd-lavc-threads': '0',
      };

  static int? ramMb() {
    try {
      for (final l in File('/proc/meminfo').readAsLinesSync()) {
        if (l.startsWith('MemTotal:')) {
          final kb = int.tryParse(l.replaceAll(RegExp(r'[^0-9]'), ''));
          return kb == null ? null : kb ~/ 1024;
        }
      }
    } catch (_) {}
    return null;
  }

  static String decLabel(String cur) {
    final c = cur.trim();
    if (c.isEmpty || c == 'no') return 'المعالج';
    return 'كارت الشاشة ($c)';
  }

  /// سطر الحالة اللي بيتكتب في اللوج كل 10 ثواني
  static String statLine({required String dec, required int drops, required int dDrops, required int newDrops, required double cacheSec, required double mbps, required int stalls}) =>
      'حالة: فك=$dec • فريمات وقعت ${drops + dDrops}${newDrops > 0 ? ' (+$newDrops)' : ''} • الحجز ${cacheSec.toStringAsFixed(1)}ث • البث ${mbps.toStringAsFixed(1)} Mbps • وقفات ${stalls}';
}

/// تراك صوت (لغة) بشكل واحد للمشغلين

abstract class ChEngine extends ChangeNotifier {
  String get kind; // 'mpv' / 'exo'
  bool get isInitialized;
  bool get isPlaying;
  bool get isBuffering;
  Size get size;
  double get aspectRatio;
  Duration get position;
  bool get hasError;
  String? get errorDescription;
  bool get audioTracksSupported;
  Future<void> initialize(Duration timeout);
  Future<void> setVolume(double v); // 0..1
  Future<void> play();
  Future<void> pause();
  Future<List<ChAudio>> audioTracks();
  Future<void> selectAudio(String id);
  Widget view(); // بيملا المساحة اللي يتحط فيها
  Future<void> close();
  /// v-ch5: تسجيل نفس البث اللي شغال (من غير اتصال تاني بالريسيفر). القديم (ExoPlayer) مبيعرفش
  bool get canRecord => false;
  /// [path] فاضي = وقّف التسجيل
  Future<void> recSet(String path) async => throw UnsupportedError('التسجيل بالمشغّل الجديد بس');
  /// extaudio: سرعة التشغيل (علشان الصورة تلحق لما التأخير يقل) — القديم مبيعرفش
  bool get canSpeed => false;
  Future<void> setSpeed(double s) async {}

  static ChEngine create(String kind, String url, {bool deep = false, TsFixSpec? fix, TsFixSpec? watch}) => kind == 'exo' ? ExoChEngine(url) : MpvChEngine(url, deep: deep, fix: fix, watch: watch);
}

/// القديم: video_player (ExoPlayer) — بيعتمد على decoder الموبايل
class ExoChEngine extends ChEngine {
  final VideoPlayerController c;
  ExoChEngine(String url)
      : c = VideoPlayerController.networkUrl(
          Uri.parse(url),
          formatHint: url.contains('.m3u8') ? VideoFormat.hls : VideoFormat.other,
          httpHeaders: const {'User-Agent': kGmStreamUA}, // نفس هوية مشغل G-MScreen (ijk user_agent)
        );
  @override
  String get kind => 'exo';
  @override
  bool get isInitialized => c.value.isInitialized;
  @override
  bool get isPlaying => c.value.isPlaying;
  @override
  bool get isBuffering => c.value.isBuffering;
  @override
  Size get size => c.value.size;
  @override
  double get aspectRatio => c.value.aspectRatio;
  @override
  Duration get position => c.value.position;
  @override
  bool get hasError => c.value.hasError;
  @override
  String? get errorDescription => c.value.errorDescription;
  @override
  bool get audioTracksSupported => c.isAudioTrackSupportAvailable();
  @override
  Future<void> initialize(Duration timeout) async {
    await c.initialize().timeout(timeout, onTimeout: () => throw TimeoutException('مهلة'));
    c.addListener(notifyListeners);
  }

  @override
  Future<void> setVolume(double v) => c.setVolume(v);
  @override
  Future<void> play() => c.play();
  @override
  Future<void> pause() => c.pause();
  @override
  Future<List<ChAudio>> audioTracks() async => [
        for (final t in await c.getAudioTracks()) ChAudio(t.id, label: t.label, language: t.language, codec: t.codec, channels: t.channelCount, selected: t.isSelected),
      ];
  @override
  Future<void> selectAudio(String id) => c.selectAudioTrack(id);
  @override
  Widget view() => VideoPlayer(c);
  bool _closed = false;
  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    c.removeListener(notifyListeners);
    await c.dispose();
  }
}

/// chedit6: تسجيل القنوات. mpv بتاع media_kit (libmpv v1.1.7) معندوش ولا muxer خالص (اتأكدنا من المكتبة نفسها: 74 demuxer و0 muxer)
/// → «stream-record» عمره ما هيشتغل («Output format not found» والملف 0 بايت).
/// الحل: التطبيق نفسه بيفتح اتصال واحد بس بالريسيفر، ويدّي البث لـ mpv من عنوان محلي (127.0.0.1)،
/// ولما تدوس ● نفس البايتات (MPEG-TS زي ما هي من الريسيفر) بتتكتب في ملف .ts — من غير اتصال تاني ومن غير تحويل.
/// chedit8: chedit7 كان بيستخدم HttpClient بتاع Dart وmpv مستني الهيدر — القناة مااشتغلتش خالص («Failed to open» بعد 15 ث).
/// دلوقتي «ريلاي شفاف»: طلب mpv نفسه بيروح للريسيفر (Host بس اتغيّر)، والرد كله (بهيدره أو من غيره) بيرجع لـ mpv زي ما هو
/// = نفس اللي mpv كان بيشوفه مباشر. ولو الريسيفر مبعتش حاجة خلال 6 ثواني → التشغيل يرجع مباشر لوحده.
/// hd1: تحليل بث MPEG-TS (للسجل بس — مبيغيّرش البث): مكان الـ sync، حجم الباكت، PAT/PMT، أنواع التراكات،
/// عدد الباكتات لكل PID، وهل البث متشفّر (transport_scrambling_control ≠ 0)، وهل فيه SPS للصورة.

class MpvChEngine extends ChEngine {
  static bool _libReady = false;
  final String url;
  mk.Player? _p;
  mkv.VideoController? _vc;
  final _subs = <StreamSubscription>[];
  bool _init = false, _closed = false;
  final _ready = Completer<void>();
  bool startFailed = false; // المكتبة/المشغّل نفسه مقدرش يبدأ (مش مشكلة بث) → الصفحة ترجع للقديم
  String? _err;
  int _w = 0, _h = 0;
  /// chedit7: وضع فك التشفير للمرة دي + لو «مباشر» فشل مرة يرجع تلقائي لحد ما التطبيق يتقفل
  static bool directBroken = false;
  late final String mode;
  Timer? _diag;
  int _stalls = 0, _lastDrops = 0, _lastServed = 0, _maxDrops = 0;
  double _sumMbps = 0, _minCache = 1e9;
  int _diagN = 0;
  String _dec = '-';
  final _sw = Stopwatch();
  /// hd1: محاولة «فحص أعمق» — بنفرض mpegts ونزوّد حجم/مدة الفحص (لقنوات HD اللي mpv ملقاش صورتها في الفحص العادي)
  final bool deep;

  /// hd2: PIDs القناة من القايمة — بتتستخدم في الفحص الأعمق بس (تصليح الـ PMT في البروكسي)
  final TsFixSpec? fix;

  /// hd3: في المحاولة العادية: البروكسي بيتفرج على أول البث (من غير ما يمسكه) — لو الـ PMT مش موجود → نفتح تاني بالتصليح
  final TsFixSpec? watch;

  /// hd3: حالة تصليح الـ PMT في آخر اتصال: '-' • 'hold' • 'pass' • 'inject'
  String get fixState => _px?.fixer?.state ?? '-';
  String get fixReason => _px?.fixer?.reason ?? '';
  MpvChEngine(this.url, {String? hwdec, this.deep = false, this.fix, this.watch}) {
    final m = hwdec ?? stbHwdecMode();
    mode = (m == 'hw' && directBroken) ? 'auto' : m;
  }

  @override
  String get kind => 'mpv';
  @override
  bool get isInitialized => _init;
  @override
  bool get isPlaying => _p?.state.playing ?? false;
  @override
  bool get isBuffering => _p?.state.buffering ?? false;
  @override
  Size get size => Size(_w.toDouble(), _h.toDouble());
  @override
  double get aspectRatio => _w > 0 && _h > 0 ? _w / _h : 0;
  @override
  Duration get position => _p?.state.position ?? Duration.zero;
  @override
  bool get hasError => _init && _err != null;
  @override
  String? get errorDescription => _err;
  @override
  bool get audioTracksSupported => true;
  /// chedit6: البث بيعدّي على بروكسي محلي (اتصال واحد بالريسيفر) — التسجيل = نفس البايتات في ملف
  StreamTeeProxy? _px;
  String? noRecWhy;
  @override
  bool get canRecord => _px != null && _px!.canRecord;
  bool _directUsed = false;
  DateTime? _ignoreErrUntil;
  int get recBytes => _px?.recBytes ?? 0;

  @override
  Future<void> recSet(String path) async {
    final px = _px;
    if (px == null || !px.canRecord) throw UnsupportedError(noRecWhy ?? 'التسجيل مش متاح على القناة دي دلوقتي');
    if (path.isEmpty) {
      await px.recStop();
    } else {
      await px.recStart(path);
    }
  }

  @override
  Future<void> initialize(Duration timeout) async {
    _ready.future.ignore(); // الخطأ بيوصل للي مستني — من غير «خطأ مش متعالج» لو اتقفل بدري
    final mk.Player p;
    try {
      if (!_libReady) {
        mk.MediaKit.ensureInitialized(); // بيحمّل libmpv مرة واحدة
        _libReady = true;
      }
      final ram = MpvTune.ramMb();
      p = mk.Player(configuration: mk.PlayerConfiguration(title: 'A2R Home', bufferSize: MpvTune.bufBytes(ram), logLevel: mk.MPVLogLevel.warn));
      _p = p;
      // chedit7: auto-safe كان بيجرب mediacodec المباشر ويفشل («surface NULL») → المعالج. دلوقتي mediacodec-copy (أو مباشر/معالج حسب الإعداد)
      final vc = mkv.VideoController(p,
          configuration: mkv.VideoControllerConfiguration(
            hwdec: MpvTune.hwdecFor(mode),
            vo: MpvTune.voFor(mode),
            enableHardwareAcceleration: mode != 'sw',
          ));
      AppLog.add('PLAYER', 'mpv إعداد: فك التشفير ${kHwdecLabels[mode]} (hwdec=${MpvTune.hwdecFor(mode)}${MpvTune.voFor(mode) == null ? '' : ', vo=${MpvTune.voFor(mode)}'}) • الحجز ${MpvTune.bufBytes(ram) ~/ (1024 * 1024)} MB${ram == null ? '' : ' (رام ${ram} MB)'} • 8ث');
      _vc = vc;
      await vc.platform.future.timeout(const Duration(seconds: 10)); // لو خرج الصورة نفسه مقدرش يتعمل → نعرف هنا
      final np = p.platform;
      if (np is mk.NativePlayer) {
        // نفس إعدادات مشغل G-MScreen (ijk): user_agent + reconnect + مهلة الشبكة
        await np.setProperty('user-agent', kGmStreamUA);
        await np.setProperty('network-timeout', '15');
        await np.setProperty('stream-lavf-o', 'reconnect=1,reconnect_streamed=1,reconnect_delay_max=5');
        if (deep) {
          // hd1: الفحص العادي (5 MB / 5 ث) ملقاش الصورة → نفرض mpegts (بث الريسيفر TS دايمًا) ونفحص أكتر.
          // ومهلة شبكة أطول علشان mpv مايقفلش ويفتح الرابط من الأول وسط الفحص
          for (final e in MpvTune.deepProbeProps(isStbStream(url)).entries) {
            try {
              await np.setProperty(e.key, e.value);
            } catch (err) {
              AppLog.add('PLAYER', 'mpv مقبلش ${e.key}=${e.value}: $err');
            }
          }
          AppLog.add('PLAYER', 'mpv: محاولة بفحص أعمق (${MpvTune.deepProbeProps(isStbStream(url)).entries.map((e) => '${e.key}=${e.value}').join(' ')})');
        }
        // «Failed to create file cache»: mpv بيحاول يعمل كاش على الديسك ومعندوش مكان → نقفله (الكاش في الرام كفاية)
        // chedit7: حجز أكبر في الرام + بداية بعد ثانية ونص بث علشان قنوات HD ماتقطعش
        for (final e in MpvTune.cacheProps(ram).entries) {
          try {
            await np.setProperty(e.key, e.value);
          } catch (err) {
            AppLog.add('PLAYER', 'mpv مقبلش ${e.key}=${e.value}: $err');
          }
        }
      }
    } catch (e) {
      if (_closed) rethrow; // اتقفل وهو بيفتح (غيّرت القناة) — مش عطل في المشغّل
      startFailed = true;
      AppLog.add('PLAYER', 'mpv مقدرش يبدأ: $e');
      rethrow;
    }
    final ready = _ready;
    Timer? audioOnly;
    void done() {
      if (!ready.isCompleted) ready.complete();
    }

    _subs.add(p.stream.width.listen((v) {
      _w = v ?? 0;
      if (_w > 0 && _h > 0) done();
      notifyListeners();
    }));
    _subs.add(p.stream.height.listen((v) {
      _h = v ?? 0;
      if (_w > 0 && _h > 0) done();
      notifyListeners();
    }));
    _subs.add(p.stream.position.listen((v) {
      // صوت شغال ولسه مفيش صورة: نستنى 6 ثواني كمان قبل ما نقول «من غير صورة»
      if (v > Duration.zero && audioOnly == null && !ready.isCompleted) audioOnly = Timer(const Duration(seconds: 6), done);
      notifyListeners();
    }));
    _subs.add(p.stream.playing.listen((_) => notifyListeners()));
    _subs.add(p.stream.buffering.listen((b) {
      if (b && _init && !_closed) {
        _stalls++;
        AppLog.add('PLAYER', 'وقف يستنى البث (الحجز خلص) • مرة $_stalls');
      }
      notifyListeners();
    }));
    // أخطاء mpv: أخطاء الشبكة/الفتح بتوقف (ونعيد زي القديم) • أخطاء فك فريم (vd/ad) بتتسجل بس — عادي تحصل في بث الريسيفر
    void fatal(String e) {
      // hd3: بث الريسيفر مباشر مش بيترجّع لورا — mpv بيقول «Cannot seek» وبيكمّل عادي → مش وقفة
      if (mpvNonFatal(e)) {
        AppLog.add('PLAYER', 'mpv (بث مباشر مش بيترجّع لورا — مش مشكلة، مكمّل): $e');
        return;
      }
      final ig = _ignoreErrUntil;
      if (e.contains('127.0.0.1') && _directUsed || (ig != null && DateTime.now().isBefore(ig))) {
        AppLog.add('PLAYER', 'mpv (من البروكسي اللي اتقفل — مش مهم): $e');
        return;
      }
      AppLog.add('PLAYER', 'mpv: $e');
      if (!ready.isCompleted) {
        ready.completeError(StateError('mpv: $e'));
      } else if (_init && !_closed) {
        _err = e;
        notifyListeners();
      }
    }

    _subs.add(p.stream.completed.listen((c) {
      if (c && _init && !_closed) {
        _err ??= 'البث خلص من الريسيفر';
        notifyListeners();
      }
    }));
    _subs.add(p.stream.log.listen((l) {
      if (l.level != 'error' && l.level != 'fatal') return;
      final t = l.text.trim();
      if (l.prefix == 'file' || l.prefix == 'stream' || l.prefix == 'cplayer' || (l.prefix == 'ffmpeg' && t.startsWith('tcp:')) || l.level == 'fatal') {
        fatal('${l.prefix}: $t');
      } else {
        AppLog.add('PLAYER', 'mpv ${l.prefix}: $t');
      }
    }));
    var openUrl = url;
    final fixNeeded = deep && isStbStream(url);
    final (useProxy, whyPath) = RelayPolicy.decide(url, fixNeeded: fixNeeded);
    if (url.startsWith('http://') && p.platform is mk.NativePlayer && stbRelayOn() && useProxy) {
      try {
        final px = await _newProxy();
        openUrl = px.localUrl;
        AppLog.add('PLAYER', 'mpv: البث بيعدّي على ${px.localUrl} (اتصال واحد بالريسيفر — علشان التسجيل) • السبب: $whyPath • مهلة أول بايت ${px.firstByteTimeout.inSeconds}ث');
      } catch (e) {
        _px = null;
        noRecWhy = 'البروكسي المحلي مااشتغلش ($e) — القناة شغالة مباشر بس من غير تسجيل';
        AppLog.add('PLAYER', 'mpv: $noRecWhy');
      }
    } else if (!url.startsWith('http://')) {
      noRecWhy = 'التسجيل للبث اللي جاي من الريسيفر بس';
    } else if (!stbRelayOn()) {
      noRecWhy = 'التسجيل محتاج «تشغيل عن طريق التطبيق» مفتوح في إعدادات مشغّل القنوات';
      if (deep) AppLog.add('PLAYER', 'mpv: تصليح الـ PMT محتاج «تشغيل عن طريق التطبيق» مفتوح — مش هيتعمل المرة دي');
      AppLog.add('PLAYER', 'mpv: تشغيل مباشر من الريسيفر (الإعداد مقفول) — من غير تسجيل');
    } else if (!useProxy) {
      noRecWhy = 'التسجيل مش متاح على القناة دي دلوقتي';
      AppLog.add('PLAYER', 'mpv: تشغيل مباشر من الريسيفر ($whyPath)');
    }
    if (_closed) {
      await _px?.close();
      _px = null;
      throw StateError('اتقفل');
    }
    await p.open(mk.Media(openUrl, httpHeaders: const {'User-Agent': kGmStreamUA}), play: true);
    try {
      await ready.future.timeout(timeout, onTimeout: () => throw TimeoutException('مهلة'));
    } catch (e) {
      if (!_closed) await logTracks(when: 'mpv فشل');
      rethrow;
    } finally {
      audioOnly?.cancel();
    }
    _err = null;
    _init = true;
    if (_px != null) RelayPolicy.noteOk(url);
    final v = p.state.track.video;
    AppLog.add('PLAYER', 'mpv شغال: صورة ${_w}x$_h${v.codec == null ? '' : ' • ${v.codec}'}${v.decoder == null ? '' : ' • ${v.decoder}'}');
    await logTracks();
    await _logDecoder(first: true);
    _sw.start();
    _lastServed = _px?.served ?? 0;
    _diag = Timer.periodic(const Duration(seconds: 10), (_) => _tick());
  }

  int _pxRetries = 0;

  /// pmtproxy: بروكسي جديد (أول مرة + إعادة المحاولة لقنوات التصليح)
  Future<StreamTeeProxy> _newProxy() async {
    final fixNeeded = deep && isStbStream(url);
    final px = StreamTeeProxy(url,
        headers: const {'User-Agent': kGmStreamUA},
        log: (t) => AppLog.add('PLAYER', t),
        firstByteTimeout: RelayPolicy.firstByteWait(fixNeeded: fixNeeded),
        fix: fixNeeded ? (fix ?? const TsFixSpec()) : null,
        watch: !deep && isStbStream(url) ? watch : null,
        onNeedFix: (why) {
          if (_closed || _w > 0 || _ready.isCompleted) return;
          AppLog.add('PLAYER', 'proxy: الريسيفر مش باعت جدول القناة (PMT) والصورة موجودة — ${why}');
          _ready.completeError(TsNeedFix(why));
        });
    if (fixNeeded && _pxRetries == 0) AppLog.add('PLAYER', 'mpv: تصليح الـ PMT جاهز لو الريسيفر باعته فاضي (من القايمة: ${fix ?? 'مفيش PIDs'})');
    await px.start();
    _px = px;
    px.failed.then((why) => _onProxyFail(px, why)).ignore();
    return px;
  }

  /// pmtproxy: البروكسي مجابش ولا بايت — قناة تصليح: نجرب البروكسي تاني (لحد مرتين)، غير كده مباشر للفتحة دي بس
  Future<void> _onProxyFail(StreamTeeProxy px, String why) async {
    if (_closed || _directUsed || _init || !identical(px, _px)) return;
    final fixNeeded = deep && isStbStream(url);
    if (fixNeeded && _pxRetries < RelayPolicy.fixRetries) {
      _pxRetries++;
      AppLog.add('PLAYER', 'mpv: البروكسي منفعش ($why) — القناة محتاجة تصليح الـ PMT فبجرب البروكسي تاني (محاولة $_pxRetries من ${RelayPolicy.fixRetries}) بدل المباشر');
      _ignoreErrUntil = DateTime.now().add(const Duration(milliseconds: 2500));
      _px = null;
      try {
        await px.close();
      } catch (_) {}
      if (_closed) return;
      try {
        final n = await _newProxy();
        if (_closed) {
          await n.close();
          return;
        }
        await _p?.open(mk.Media(n.localUrl, httpHeaders: const {'User-Agent': kGmStreamUA}), play: true);
      } catch (e) {
        AppLog.add('PLAYER', 'mpv: إعادة البروكسي ✗ $e — بشغّل مباشر');
        await _fallbackDirect(why, fixNeeded: true);
      }
      return;
    }
    await _fallbackDirect(why, fixNeeded: fixNeeded);
  }

  /// chedit8: البروكسي مجابش بث → نقفله ونشغّل الرابط المباشر بتاع الريسيفر (من غير تسجيل).
  /// pmtproxy: للفتحة دي بس + القناة دي كام دقيقة (مش الجلسة كلها)
  Future<void> _fallbackDirect(String why, {bool fixNeeded = false}) async {
    if (_closed || _directUsed || _init) return;
    _directUsed = true;
    if (!fixNeeded) RelayPolicy.noteFail(url);
    AppLog.add('PLAYER', fixNeeded
        ? 'mpv: البروكسي منفعش ($why) بعد ${RelayPolicy.fixRetries} محاولات تانية — بشغّل مباشر (من غير تصليح الـ PMT، غالباً من غير صورة). الفتحة الجاية هتجرب البروكسي تاني'
        : 'mpv: التشغيل عن طريق التطبيق منفعش ($why) — بشغّل القناة دي مباشر من الريسيفر (من غير تسجيل) ${RelayPolicy.directFor.inMinutes} دقايق؛ باقي القنوات بتجرب التطبيق عادي');
    _ignoreErrUntil = DateTime.now().add(const Duration(milliseconds: 2500));
    final px = _px;
    _px = null;
    noRecWhy = 'التسجيل مش متاح على القناة دي دلوقتي';
    try {
      await px?.close();
    } catch (_) {}
    if (_closed) return;
    try {
      await _p?.open(mk.Media(url, httpHeaders: const {'User-Agent': kGmStreamUA}), play: true);
    } catch (e) {
      AppLog.add('PLAYER', 'mpv: التشغيل المباشر ✗ $e');
    }
  }

  /// hd1: تراكات mpv من track-list: «تراك الصورة: h264 1920x1080» أو «مفيش تراك صورة»
  Future<void> logTracks({String when = ''}) async {
    try {
      final n = int.tryParse(await _prop('track-list/count')) ?? 0;
      final vids = <String>[], auds = <String>[];
      for (var i = 0; i < n && i < 16; i++) {
        final t = await _prop('track-list/$i/type');
        final codec = await _prop('track-list/$i/codec');
        if (t == 'video') {
          final w = await _prop('track-list/$i/demux-w'), h = await _prop('track-list/$i/demux-h');
          vids.add('${codec.isEmpty ? '?' : codec} ${w.isEmpty ? '?' : w}x${h.isEmpty ? '?' : h}');
        } else if (t == 'audio') {
          auds.add(codec.isEmpty ? '?' : codec);
        }
      }
      final ff = await _prop('file-format');
      AppLog.add('PLAYER', '${when.isEmpty ? '' : '$when: '}${vids.isEmpty ? 'مفيش تراك صورة' : 'تراك الصورة: ${vids.join('، ')}'} • تراكات الصوت: ${auds.isEmpty ? '-' : auds.join('، ')}${ff.isEmpty ? '' : ' • النوع: $ff'}');
      final ts = _px?.tsInfo;
      if (vids.isEmpty && ts != null && ts.videoPid >= 0) {
        AppLog.add('PLAYER', 'الـ PMT فيه صورة (${tsStreamName(ts.streams.firstWhere((s) => s.pid == ts.videoPid).type)} PID ${ts.videoPid}) بس mpv ملقاهاش${ts.isScrambled ? ' — البث متشفّر' : (ts.pidCount[ts.videoPid] ?? 0) == 0 ? ' — الريسيفر مش باعت باكتات الصورة' : ''}');
      }
    } catch (e) {
      AppLog.add('PLAYER', 'track-list ✗ $e');
    }
  }

  Future<String> _prop(String k) async {
    final np = _p?.platform;
    if (np is! mk.NativePlayer) return '';
    try {
      return await np.getProperty(k, waitForInitialization: false);
    } catch (_) {
      return '';
    }
  }

  Future<void> _logDecoder({bool first = false}) async {
    final cur = await _prop('hwdec-current');
    final d = MpvTune.decLabel(cur);
    if (d == _dec) return;
    final was = _dec;
    _dec = d;
    if (first) {
      AppLog.add('PLAYER', 'فك التشفير: $d${mode != 'sw' && d == 'المعالج' ? ' — الكارت منفعش مع القناة دي/الموبايل ده' : ''}');
    } else {
      AppLog.add('PLAYER', 'فك التشفير اتغير: $was → $d');
    }
  }

  Future<void> _tick() async {
    if (_closed || !_init) return;
    await _logDecoder();
    final drops = int.tryParse(await _prop('frame-drop-count')) ?? 0;
    final dDrops = int.tryParse(await _prop('decoder-frame-drop-count')) ?? 0;
    final cache = double.tryParse(await _prop('demuxer-cache-duration')) ?? 0;
    final served = _px?.served ?? 0;
    final mbps = served > _lastServed ? (served - _lastServed) * 8 / 10 / 1e6 : 0.0;
    _lastServed = served;
    final tot = drops + dDrops;
    final nd = tot - _lastDrops;
    _lastDrops = tot;
    _maxDrops = tot;
    _diagN++;
    if (mbps > 0) _sumMbps += mbps;
    if (cache < _minCache) _minCache = cache;
    if (_closed) return;
    AppLog.add('PLAYER', MpvTune.statLine(dec: _dec, drops: drops, dDrops: dDrops, newDrops: nd, cacheSec: cache, mbps: mbps, stalls: _stalls));
  }

  @override
  Future<void> setVolume(double v) async => _p?.setVolume((v * 100).clamp(0, 100).toDouble());
  @override
  bool get canSpeed => true;
  @override
  Future<void> setSpeed(double s) async => _p?.setRate(s);
  @override
  Future<void> play() async => _p?.play();
  @override
  Future<void> pause() async => _p?.pause();
  @override
  Future<List<ChAudio>> audioTracks() async {
    final p = _p;
    if (p == null) return const [];
    final sel = p.state.track.audio.id;
    return [
      for (final t in p.state.tracks.audio)
        if (t.id != 'auto' && t.id != 'no') ChAudio(t.id, label: t.title, language: t.language, codec: t.codec, channels: t.channelscount ?? t.audiochannels, selected: t.id == sel),
    ];
  }

  @override
  Future<void> selectAudio(String id) async {
    final p = _p;
    if (p == null) return;
    for (final t in p.state.tracks.audio) {
      if (t.id == id) await p.setAudioTrack(t);
    }
  }

  @override
  Widget view() {
    final vc = _vc;
    if (vc == null) return const SizedBox.shrink();
    // fill: الصفحة نفسها بتظبط الشكل (ملائم/ملء/16:9/4:3) زي المشغل القديم
    return mkv.Video(
      controller: vc,
      controls: mkv.NoVideoControls,
      fit: BoxFit.fill,
      fill: Colors.black,
      pauseUponEnteringBackgroundMode: false, // صورة جوه صورة تفضل شغالة
      resumeUponEnteringForegroundMode: false,
    );
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _diag?.cancel();
    if (_init && _sw.isRunning) {
      final secs = _sw.elapsed.inSeconds;
      AppLog.add('PLAYER', 'ملخص التشغيل: ${secs ~/ 60}د ${secs % 60}ث • فك=$_dec • فريمات وقعت $_maxDrops • وقفات $_stalls${_diagN > 0 ? ' • متوسط البث ${(_sumMbps / _diagN).toStringAsFixed(1)} Mbps • أقل حجز ${_minCache.toStringAsFixed(1)}ث' : ''}');
    }
    _closed = true;
    if (!_ready.isCompleted) _ready.completeError(StateError('اتقفل'));
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    final p = _p;
    _p = null;
    _vc = null;
    await p?.dispose();
    final px = _px;
    _px = null;
    await px?.close();
  }
}

class StbPlayerPage extends StatefulWidget {
  final GmClient gm;
  final List<StbChannel> list;
  final int index;
  final bool demo; // للصور التوضيحية بس: من غير اتصال
  const StbPlayerPage({super.key, required this.gm, required this.list, required this.index, this.demo = false});
  @override
  State<StbPlayerPage> createState() => _StbPlayerPageState();
}

class _StbPlayerPageState extends State<StbPlayerPage> {
  ChEngine? vc;
  ChEngine? _pending; // المشغّل اللي لسه بيفتح (علشان لو غيّرت القناة بسرعة نقفله وميفضلش صوته شغال)
  String engine = stbEngineKind(); // 'mpv' الجديد • 'exo' القديم
  late int idx = widget.index;
  String? err, url;
  String detail = ''; // v7: تفاصيل الخطأ الحقيقية (الرابط + رسالة المشغل)
  bool loading = true, overlay = true, full = false, noPicture = false, rotLock = false, listOpen = false;
  double vol = _spGetH(() => Store.p.getDouble('player_vol')) ?? 1, bright = -1;
  bool _dimOnly = false;
  int retries = 0, _gen = 0, aspect = _spGetH(() => Store.p.getInt('player_aspect')) ?? 0, zoom = 0;
  Timer? _hide, _watch, _hud;
  String hud = '';
  Duration _lastPos = Duration.zero;
  int _sameMs = 0, _goodMs = 0;
  String listTab = 'all', listQ = '';
  double? _dragStartX;
  double _dragAcc = 0;

  StbChannel get ch => widget.list[idx];

  // ---------- v-ch5: تسجيل القناة اللي شغالة ----------
  String? _recPath, _recName;
  ChEngine? _recEng;
  DateTime? _recAt;
  int _recBytes = 0, _recTicks = 0;
  Timer? _recTimer;
  ScaffoldMessengerState? _msgr;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _msgr = ScaffoldMessenger.maybeOf(context);
  }

  static Future<Directory> _recDir() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/rec');
    await d.create(recursive: true);
    return d;
  }

  /// تسجيلات فضلت في فولدر التطبيق (التطبيق اتقفل فجأة وهو بيسجل) → نحفظها في Download/A2R
  static Future<void> _salvage(Directory d, String skip, ScaffoldMessengerState? m) async {
    try {
      for (final f in d.listSync().whereType<File>()) {
        if (f.path == skip || !f.path.endsWith('.ts')) continue;
        AppLog.add('PLAYER', 'تسجيل قديم فضل في فولدر التطبيق: ${f.uri.pathSegments.last} — بحفظه');
        await _recSave(f.path, f.uri.pathSegments.last, m, why: 'تسجيل قديم مكانش اتحفظ');
      }
    } catch (e) {
      AppLog.add('PLAYER', 'تسجيلات قديمة ✗ $e');
    }
  }

  static Future<void> _recSave(String path, String name, ScaffoldMessengerState? m, {String why = ''}) async {
    void say(String t, {String? uri, String? mime}) {
      if (m == null || !m.mounted) return;
      m.hideCurrentSnackBar();
      m.showSnackBar(SnackBar(
        content: Text(t),
        duration: const Duration(seconds: 8),
        action: uri == null || uri.isEmpty ? null : SnackBarAction(label: 'افتحه', onPressed: () => Native4.openUri(uri, mime ?? 'video/*')),
      ));
    }

    final f = File(path);
    try {
      final len = f.existsSync() ? f.lengthSync() : 0;
      if (len == 0) {
        AppLog.add('PLAYER', 'تسجيل: الملف فاضي (0 بايت) — مااتحفظش${why.isEmpty ? '' : ' ($why)'}');
        if (f.existsSync()) await f.delete();
        say('التسجيل طلع فاضي — مااتحفظش. ابعتلي السجل');
        return;
      }
      final r = await Native4.saveDownload(path, name);
      AppLog.add('PLAYER', 'تسجيل: اتحفظ $name ${fmtBytes(len)} → ${r == null ? '✗ مقدرتش أحفظ' : r.path.isEmpty ? 'Download/A2R' : r.path}${why.isEmpty ? '' : ' ($why)'}');
      if (r == null) {
        say('مقدرتش أحفظ التسجيل في Download/A2R — هحاول تاني أول ما تسجّل تاني');
        return;
      }
      await f.delete();
      final mime = r.mime.startsWith('video') ? r.mime : 'video/*';
      say('اتحفظ: Download/A2R/$name (${fmtBytes(len)})${why.isEmpty ? '' : ' • $why'}', uri: r.uri, mime: mime);
      if (r.uri.isNotEmpty) unawaited(Native4.notifyFile('تسجيل اتحفظ', '$name • ${fmtBytes(len)} — دوس علشان تفتحه', r.uri, mime).catchError((_) {}));
    } catch (e) {
      AppLog.add('PLAYER', 'تسجيل: حفظ ✗ $e');
      say('خطأ في حفظ التسجيل: $e');
    }
  }

  Future<void> _recToggle() async => _recPath == null ? _recStart() : _recStop();

  Future<void> _recStart() async {
    final c = vc;
    if (c == null || loading || err != null) return toast(context, 'استنى القناة تشتغل الأول وبعدين سجّل');
    if (!c.canRecord) return toast(context, c is MpvChEngine && c.noRecWhy != null ? 'مقدرش أسجل: ${c.noRecWhy}' : 'التسجيل شغال على «المشغّل الجديد» بس — غيّره من ⋮ وجرّب تاني');
    final dir = await _recDir();
    final free = await chFreeMb(dir.path);
    if (!mounted) return;
    AppLog.add('PLAYER', 'تسجيل: المساحة الفاضية ${free == null ? 'مش معروفة' : '$free MB'}');
    if (free != null && free < 1500) {
      if (!await confirm(context, 'المساحة الفاضية على الموبايل حوالي $free ميجا بس. التسجيل بياخد تقريباً ١–٣ جيجا في الساعة (حسب القناة)، ولما يخلص بيتنسخ لـ Download/A2R (يعني محتاج قده مرة كمان لحظة الحفظ). تكمل؟')) return;
      if (!mounted) return;
    }
    final name = chRecName(ch.name, DateTime.now());
    final path = '${dir.path}/$name';
    try {
      await c.recSet(path);
    } catch (e) {
      AppLog.add('PLAYER', 'تسجيل: مقدرتش أبدأ $e');
      if (mounted) toast(context, 'مقدرتش أبدأ التسجيل: $e');
      return;
    }
    AppLog.add('PLAYER', 'تسجيل: بدأ ${ch.name} → $name (نفس بايتات البث من البروكسي المحلي، من غير اتصال تاني ومن غير تحويل)');
    unawaited(_salvage(dir, path, _msgr));
    setState(() {
      _recPath = path;
      _recName = name;
      _recEng = c;
      _recAt = DateTime.now();
      _recBytes = 0;
      _recTicks = 0;
    });
    _recTimer?.cancel();
    _recTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      final p = _recPath;
      if (p == null || !mounted) return;
      try {
        final f = File(p);
        _recBytes = f.existsSync() ? f.lengthSync() : 0;
      } catch (_) {}
      _recTicks++;
      if (_recTicks == 12 && _recBytes == 0) {
        AppLog.add('PLAYER', 'تسجيل: 12 ثانية ومفيش ولا بايت اتكتب');
        toast(context, 'التسجيل مش بيكتب حاجة لسه — لو فضل كده وقّفه وابعتلي السجل');
      }
      if (_recTicks % 30 == 0) {
        final fr = await chFreeMb(p.substring(0, p.lastIndexOf('/')));
        if (fr != null && fr < 400 && _recPath == p) {
          AppLog.add('PLAYER', 'تسجيل: المساحة قربت تخلص ($fr MB) — وقفته');
          await _recStop(why: 'وقف لوحده: المساحة قربت تخلص');
          return;
        }
      }
      if (mounted) setState(() {});
    });
    _poke();
  }

  Future<void> _recStop({String why = ''}) async {
    final p = _recPath, n = _recName, e = _recEng;
    if (p == null || n == null) return;
    _recTimer?.cancel();
    _recTimer = null;
    if (mounted) {
      setState(() {
        _recPath = null;
        _recName = null;
        _recEng = null;
      });
    } else {
      _recPath = null;
    }
    try {
      await e?.recSet('');
    } catch (x) {
      AppLog.add('PLAYER', 'تسجيل: وقف ✗ $x');
    }
    AppLog.add('PLAYER', 'تسجيل: وقف ${why.isEmpty ? 'بإيدك' : why} • ${_recAt == null ? '' : DateTime.now().difference(_recAt!).inSeconds}s');
    await Future.delayed(const Duration(milliseconds: 400)); // mpv يقفل الملف
    await _recSave(p, n, _msgr, why: why);
  }

  String get _recLabel {
    final s = _recAt == null ? 0 : DateTime.now().difference(_recAt!).inSeconds;
    final t = '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
    return '$t • ${(_recBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Widget _recPill() => Material(
        color: const Color(0xFFD32F2F),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _recStop(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.fiber_manual_record_rounded, color: Colors.white, size: 14),
                const SizedBox(width: 4),
                Text(_recLabel, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(width: 4),
                const Icon(Icons.stop_rounded, color: Colors.white, size: 16),
              ]),
            ),
          ),
        ),
      );

  @override
  void initState() {
    super.initState();
    if (!widget.demo) GmClient.playerOpen++;
    kPip.addListener(_onPip);
    _watch = Timer.periodic(const Duration(seconds: 2), (_) => _watchdog());
    if (widget.demo) {
      loading = false;
    } else {
      _open();
    }
  }

  @override
  void dispose() {
    if (!widget.demo) GmClient.playerOpen--;
    _gone = true;
    final ex = _ext;
    _ext = null;
    _extOp++;
    if (ex != null) {
      AppLog.add('PLAYER', 'صوت خارجي: ${ex.a.name} وقف (المشغّل اتقفل)');
      unawaited(ex.close());
    }
    kPip.removeListener(_onPip);
    _hide?.cancel();
    _watch?.cancel();
    _hud?.cancel();
    final c = vc;
    vc = null;
    c?.removeListener(_onTick);
    if (_recPath != null) {
      // v-ch5: المشغّل اتقفل وهو بيسجل → نوقف التسجيل الأول (الملف يتقفل صح)، وبعدين نقفل المشغّل ونحفظ
      final p = _recPath!, n = _recName ?? 'تسجيل.ts', e = _recEng, m = _msgr;
      _recTimer?.cancel();
      _recPath = null;
      unawaited(() async {
        try {
          await e?.recSet('');
        } catch (_) {}
        AppLog.add('PLAYER', 'تسجيل: وقف لوحده (المشغّل اتقفل)');
        await Future.delayed(const Duration(milliseconds: 400));
        try {
          await c?.close();
        } catch (_) {}
        await _recSave(p, n, m, why: 'المشغّل اتقفل');
      }());
    } else {
      c?.close();
    }
    _pending?.close();
    if (!widget.demo) widget.gm.stopStream().catchError((_) {});
    if (bright >= 0) PlayerNative.brightness(-1);
    if (full || rotLock) {
      SystemChrome.setPreferredOrientations(const []);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  void _onPip() {
    if (mounted) setState(() => overlay = !kPip.value);
  }

  void _poke() {
    _hide?.cancel();
    if (!overlay) setState(() => overlay = true);
    _hide = Timer(const Duration(seconds: 4), () {
      if (mounted && vc?.isPlaying == true && !listOpen) setState(() => overlay = false);
    });
  }

  void _showHud(String t) {
    _hud?.cancel();
    setState(() => hud = t);
    _hud = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => hud = '');
    });
  }

  int _audN = 0; // chedit9: عدد تراكات الصوت في القناة اللي شغالة (زرار الصوت بيظهر لو 2 أو أكتر)

  // ---------- extaudio: صوت خارجي من النت فوق صورة الريسيفر ----------
  ExtAudioPlayer? _ext;
  int _extCount = ExtAudioStore.load().length;
  double _extDelay = 0, _extBehind = 0, _vidBehind = 0; // التأخير المطلوب + قد إيه كل واحد متأخر فعلاً
  int _extOp = 0;
  bool _extRunning = false, _gone = false;

  /// الصوت: لو في صوت خارجي → صوت القناة مكتوم والسلايدر بيتحكم في الخارجي
  void _setVol(double v) {
    final e = _ext;
    if (e != null) {
      e.setVolume(v);
      vc?.setVolume(0);
    } else {
      vc?.setVolume(v);
    }
  }

  Future<void> _extStart(ExtAudio a, {required double delay}) async {
    await _extStop(log: false);
    if (!mounted) return;
    final p = ExtAudioPlayer(a);
    p.onError = (m) {
      if (mounted && identical(_ext, p)) _showHud('الصوت الخارجي وقف — شوف الرابط');
    };
    _ext = p;
    _extBehind = 0;
    _extDelay = extDelayClamp(delay);
    await vc?.setVolume(0);
    try {
      await p.start(vol);
    } catch (e) {
      AppLog.add('PLAYER', 'صوت خارجي: ${a.name} ✗ مقدرش يبدأ: ${'$e'.replaceAll(a.url, extAudioSafe(a.url))}');
      if (identical(_ext, p)) await _extStop(log: false);
      if (mounted) toast(context, 'الصوت الخارجي مااشتغلش — صوت القناة رجع');
      return;
    }
    if (!identical(_ext, p) || !mounted) return;
    AppLog.add('PLAYER', 'صوت خارجي: ${a.name} شغال (${extAudioSafe(a.url)}) على ${ch.name} • ${extDelayLabel(_extDelay)}');
    _showHud('صوت خارجي: ${a.name}');
    setState(() {});
    unawaited(_extApplyDelay(_extDelay));
  }

  Future<void> _extStop({bool log = true, String why = ''}) async {
    final e = _ext;
    if (e == null) return;
    _ext = null;
    _extOp++;
    _extBehind = 0;
    if (log) AppLog.add('PLAYER', 'صوت خارجي: ${e.a.name} وقف${why.isEmpty ? '' : ' ($why)'}');
    await e.close();
    if (!_gone) await vc?.setVolume(vol);
    if (mounted) setState(() {});
  }

  /// التأخير: وقفة قصيرة للي لازم يتأخر (البث بيتخزن وهو واقف) أو تشغيل أسرع ×2 للي لازم يلحق — خطوة خطوة،
  /// ولو غيّرت التأخير وسط خطوة: الخطوة بتقف وبنحسب من جديد من اللي اتعمل فعلاً
  Future<void> _extApplyDelay(double target) async {
    _extDelay = extDelayClamp(target);
    if (_extRunning) {
      _extOp++;
      return;
    }
    _extRunning = true;
    try {
      for (var guard = 0; guard < 30; guard++) {
        if (_ext == null || _gone) break;
        final op = _extOp;
        final steps = extDelayPlan(extBehind: _extBehind, vidBehind: _vidBehind, target: _extDelay);
        if (steps.isEmpty) break;
        final st = steps.first;
        final got = await _extDoStep(st, () => op != _extOp || _gone || _ext == null);
        final sign = st.kind == 'pause' ? 1 : -1;
        if (st.who == 'ext') {
          _extBehind = max(0, _extBehind + sign * got);
        } else {
          _vidBehind = max(0, _vidBehind + sign * got);
        }
        if (got <= 0 && op == _extOp) break; // مقدرش يعمل الخطوة دي
      }
      if (_ext != null && !_gone) AppLog.add('PLAYER', 'صوت خارجي: التأخير ${extDelayLabel(_extDelay)} (الصوت متأخر ${_extBehind.toStringAsFixed(1)} ث • الصورة ${_vidBehind.toStringAsFixed(1)} ث)');
    } finally {
      _extRunning = false;
    }
  }

  /// بترجع قد إيه اتعمل فعلاً (ثواني)
  Future<double> _extDoStep(ExtDelayStep st, bool Function() cancelled) async {
    final ext = _ext, v = vc;
    if (st.who == 'ext') {
      if (ext == null) return 0;
      if (!await ext.waitStarted()) return 0;
      if (cancelled() || !identical(_ext, ext)) return 0;
    } else {
      if (v == null) return 0;
      if (st.kind == 'fast' && !v.canSpeed) return 0;
    }
    final sw = Stopwatch()..start();
    try {
      if (st.who == 'ext') {
        st.kind == 'pause' ? await ext!.pause() : await ext!.setSpeed(2);
      } else {
        st.kind == 'pause' ? await v!.pause() : await v!.setSpeed(2);
      }
      while (sw.elapsedMilliseconds < st.sec * 1000 && !cancelled()) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
    } finally {
      try {
        if (st.who == 'ext') {
          st.kind == 'pause' ? await ext!.play() : await ext!.setSpeed(1);
        } else if (identical(vc, v)) {
          st.kind == 'pause' ? await v!.play() : await v!.setSpeed(1);
        }
      } catch (_) {}
    }
    return min(st.sec, sw.elapsedMilliseconds / 1000.0);
  }

  Future<void> _extNudge(double d) async {
    final t = extDelayClamp(_extDelay + d);
    if (t == _extDelay) {
      toast(context, d > 0 ? 'ده أقصى تأخير للصوت (${kExtDelayMax.toStringAsFixed(0)} ث)' : 'ده أقصى تأخير للصورة (${(-kExtDelayMin).toStringAsFixed(0)} ث)');
      return;
    }
    if (t < 0 && vc?.canSpeed != true) {
      toast(context, 'تأخير الصورة محتاج المشغّل الجديد');
      return;
    }
    await ExtAudioStore.chSet(ch.id, _ext?.a.url ?? '', t);
    _showHud(extDelayLabel(t));
    unawaited(_extApplyDelay(t));
  }

  /// بعد ما القناة تفتح: الصوت الخارجي شغال (نفس القناة اتفتحت تاني) → التأخير من جديد للصورة الجديدة؛
  /// غير كده: الصوت المحفوظ للقناة دي لو لسه في القايمة
  Future<void> _extAfterOpen() async {
    if (_ext != null) {
      unawaited(_extApplyDelay(_extDelay));
      return;
    }
    final m = ExtAudioStore.chOf(ch.id);
    _extDelay = m?.delay ?? 0;
    if (m == null || m.url.isEmpty) return;
    final l = ExtAudioStore.load();
    final i = l.indexWhere((x) => x.url == m.url);
    if (i < 0) return;
    AppLog.add('PLAYER', 'صوت خارجي: ${l[i].name} محفوظ للقناة ${ch.name} — بشغّله');
    await _extStart(l[i], delay: m.delay);
  }

  Future<void> _extManage() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ExtAudioPage()));
    if (!mounted) return;
    final l = ExtAudioStore.load();
    _extCount = l.length;
    final e = _ext;
    if (e != null) {
      final i = l.indexWhere((x) => x.url == e.a.url);
      if (i < 0) {
        await _extStop(why: 'اتمسح من القايمة');
      } else if (l[i].name != e.a.name) {
        await _extStart(l[i], delay: _extDelay);
      }
    }
    if (mounted) setState(() {});
  }

  /// chedit9: أول ما القناة تشتغل: نسجّل التراكات في السجل (علشان نعرف الريسيفر بيبعت كل الأصوات ولا لأ)،
  /// ونختار التراك اللي اخترته قبل كده للقناة دي (أو لغتك المفضلة). اختيار التراك ده على الموبايل بس — مفيش أمر معروف للريسيفر نفسه
  Future<void> _audioOnOpen(int gen, ChEngine nc) async {
    if (!nc.audioTracksSupported) {
      AppLog.add('PLAYER', 'الصوت: المشغّل ده مبيعرضش تراكات الصوت');
      return;
    }
    var t = <ChAudio>[];
    for (var k = 0; k < 8; k++) {
      // mpv بيعرف التراكات بعد ما البث يبدأ بشوية
      if (gen != _gen || !mounted || !identical(vc, nc)) return;
      try {
        t = await nc.audioTracks();
      } catch (_) {}
      if (t.length >= 2 || (t.isNotEmpty && k >= 3)) break;
      await Future.delayed(const Duration(milliseconds: 500));
    }
    if (gen != _gen || !mounted || !identical(vc, nc)) return;
    setState(() => _audN = t.length);
    AppLog.add('PLAYER', chAudioLogLine(t));
    final pref = ChAudioPref.of(ch.id);
    final pick = chAudioPick(t, pref, favLang: ChAudioPref.favLang);
    if (pick == null) return;
    final tr = t.firstWhere((x) => x.id == pick);
    if (tr.selected) {
      AppLog.add('PLAYER', 'الصوت: ${chAudioName(tr, t.indexOf(tr))} مختار أصلاً');
      return;
    }
    try {
      await nc.selectAudio(pick);
      AppLog.add('PLAYER', 'الصوت: اخترت لوحدي ${chAudioName(tr, t.indexOf(tr))} (${pref != null ? 'اللي اخترته للقناة دي قبل كده' : 'لغتك المفضلة'})');
      if (mounted) _showHud('الصوت: ${chAudioName(tr, t.indexOf(tr))}');
    } catch (e) {
      AppLog.add('PLAYER', 'الصوت: مقدرتش أختار التراك المحفوظ ✗ $e');
    }
  }

  /// hd1: المحاولة الجاية بفحص أعمق (mpegts + فحص أكبر) — مرة واحدة لكل قناة
  bool _deepNext = false, _deepTried = false;

  /// hd3: الافتح الجاي بتصليح الـ PMT على طول (المحاولة العادية اكتشفت إن الـ PMT مش موجود)
  bool _fixNext = false;

  Future<void> _open({bool retry = false, int attempt = 0}) async {
    final gen = ++_gen;
    _audN = 0;
    _vidBehind = 0; // extaudio: صورة جديدة = من غير تأخير
    if (!retry) await _extStop(why: 'القناة اتغيرت');
    if (!retry) {
      retries = 0;
      _deepNext = false;
      _deepTried = false;
      _fixNext = false;
    }
    _sameMs = 0;
    _goodMs = 0;
    ChEngine? c; // v7: برّه الـ try علشان نقفله لو المهلة خلصت
    setState(() {
      loading = true;
      err = null;
      detail = '';
      noPicture = false;
    });
    _spGetH(() => Store.p.setString('stb_last_play', jsonEncode({'id': ch.id, 'n': ch.name, 'r': ch.radio})));
    if (_recPath != null) await _recStop(why: retry ? 'البث اتقطع واتفتح تاني' : 'القناة اتغيرت');
    final old = vc;
    vc = null;
    old?.removeListener(_onTick);
    await old?.close();
    final pend = _pending;
    _pending = null;
    await pend?.close();
    try {
      // hd1: وقت تغيير القناة وطلب الرابط: قراية القايمة في الخلفية بتستنى (طلب واحد للريسيفر في المرة)
      GmClient.playerOps++;
      final String? u;
      try {
        if (!await _tuneReceiverFirst(gen)) return;
        u = await widget.gm.streamUrl(ch);
      } finally {
        GmClient.playerOps--;
      }
      if (gen != _gen || !mounted) return;
      if (u == null) throw StateError('الريسيفر مرجّعش رابط بث للقناة دي');
      url = u;
      AppLog.add('PLAYER', 'فتح ${ch.name} → ${u.split('?').first} • المشغّل: ${engine == 'mpv' ? 'الجديد' : 'القديم'}');
      // hd3: قناة اتسجّل إنها محتاجة تصليح الـ PMT (أو المحاولة العادية لسه مكتشفة ده) → بالتصليح من أول مرة،
      // وأي فتح تاني بعد وقفة بيفضل بالتصليح
      final memo = StbPmtFixMemo.has(ch.id);
      final fixOn = engine == 'mpv' && !ch.radio && (_fixNext || memo);
      if (fixOn && memo && !_fixNext && !retry) AppLog.add('PLAYER', '${ch.name}: محتاجة تصليح الـ PMT (اتسجّل قبل كده) — بفتحها بالتصليح على طول');
      final deep = (_deepNext || fixOn) && engine == 'mpv';
      if (deep) _deepTried = true;
      _deepNext = false;
      final spec = TsFixSpec.fromRaw(ch.raw);
      final nc = ChEngine.create(engine, u, deep: deep, fix: deep ? spec : null, watch: !deep && !ch.radio ? spec : null);
      c = nc;
      _pending = nc;
      // v7: مهلة 40 ثانية (القمر ممكن ياخد وقت يظبط القناة) + محاولة تانية أوتوماتيك لو خلصت
      await nc.initialize(const Duration(seconds: 40));
      if (identical(_pending, nc)) _pending = null;
      if (gen != _gen || !mounted) {
        await nc.close();
        return;
      }
      await nc.setVolume(_ext != null ? 0 : vol); // extaudio: الصوت الخارجي شغال → صوت القناة مكتوم
      await nc.play();
      nc.addListener(_onTick);
      setState(() {
        vc = nc;
        loading = false;
        noPicture = nc.size.width == 0;
      });
      if (noPicture) AppLog.add('PLAYER', 'صوت من غير صورة (size=0) — المشغّل ${engine == 'mpv' ? 'الجديد' : 'القديم'}');
      if (nc is MpvChEngine && nc.deep) {
        final m = pmtMemoAction(state: nc.fixState, reason: nc.fixReason, picture: !noPicture, remembered: StbPmtFixMemo.has(ch.id));
        if (m == 'add') {
          StbPmtFixMemo.set(ch.id, true);
          AppLog.add('PLAYER', 'اتسجّل: ${ch.name} محتاجة تصليح الـ PMT — هتتفتح بيه من أول مرة بعد كده');
        } else if (m == 'remove') {
          StbPmtFixMemo.set(ch.id, false);
          AppLog.add('PLAYER', 'الريسيفر بقى باعت PMT سليم لـ ${ch.name} — هترجع تتفتح عادي');
        }
      }
      if (noPicture && nc is MpvChEngine && !nc.deep && !_deepTried && !ch.radio && !(nc.mode == 'hw' && !MpvChEngine.directBroken)) {
        AppLog.add('PLAYER', 'صوت من غير صورة — هجرب تاني بفحص أعمق للبث');
        _deepNext = true;
        await _open(retry: true, attempt: attempt);
        return;
      }
      if (noPicture && nc is MpvChEngine && nc.deep) {
        AppLog.add('PLAYER', 'حتى بالفحص الأعمق mpv ملقاش صورة للقناة دي (شوف سطر «تحليل أول … MB» و«تراك الصورة» فوق)');
      }
      if (noPicture && nc is MpvChEngine && nc.mode == 'hw' && !MpvChEngine.directBroken) {
        MpvChEngine.directBroken = true;
        AppLog.add('PLAYER', 'كارت الشاشة المباشر من غير صورة — هجرب التلقائي');
        await _open(retry: true, attempt: attempt);
        return;
      }
      _poke();
      unawaited(_audioOnOpen(gen, nc)); // chedit9
      unawaited(_extAfterOpen()); // extaudio
    } catch (e) {
      if (identical(_pending, c)) _pending = null;
      final startFailed = c is MpvChEngine && c.startFailed;
      try {
        await c?.close();
      } catch (_) {}
      if (gen != _gen || !mounted) return;
      AppLog.add('PLAYER', 'خطأ ${ch.name} (محاولة ${attempt + 1}): $e');
      if (e is TsNeedFix && !_fixNext) {
        AppLog.add('PLAYER', '${ch.name}: هفتحها تاني بتصليح الـ PMT على طول (من غير ما أستنى المهلة)');
        _fixNext = true;
        return _open(retry: true, attempt: attempt);
      }
      if (c is MpvChEngine && c.mode == 'hw' && !MpvChEngine.directBroken) {
        // chedit7: «كارت الشاشة مباشر» منفعش → تلقائي لحد ما التطبيق يتقفل (من غير ما نغيّر الإعداد)
        MpvChEngine.directBroken = true;
        AppLog.add('PLAYER', 'كارت الشاشة المباشر منفعش — هجرب التلقائي');
        return _open(retry: true, attempt: attempt);
      }
      if (startFailed) {
        // المشغّل الجديد مقدرش يبدأ خالص على الموبايل ده → نرجع للقديم للمرة دي من غير ما نغيّر الاختيار
        AppLog.add('PLAYER', 'المشغّل الجديد مقدرش يبدأ — هجرب القديم');
        engine = 'exo';
        return _open(retry: true, attempt: attempt);
      }
      // hd1: mpv ملقاش تراكات/المهلة خلصت → مرة واحدة بفحص أعمق قبل أي حاجة تانية
      if (c is MpvChEngine && !c.deep && !_deepTried && !ch.radio && (e is TimeoutException || '$e'.contains('No video or audio streams'))) {
        AppLog.add('PLAYER', 'mpv ملقاش صورة/تراكات في الفحص العادي — هجرب تاني بفحص أعمق للبث');
        if (url != null) await _diagStream(url!);
        if (gen != _gen || !mounted) return;
        _deepNext = true;
        return _open(retry: true, attempt: attempt);
      }
      if (attempt == 0 && e is TimeoutException && url != null && !_deepTried) await _diagStream(url!);
      if (attempt == 0 && e is TimeoutException) {
        AppLog.add('PLAYER', 'المهلة خلصت — محاولة تانية أوتوماتيك');
        return _open(retry: true, attempt: 1);
      }
      final m = e is StateError ? e.message : stbPlayerError('$e');
      setState(() {
        loading = false;
        err = m;
        detail = [if (url != null) 'الرابط: ${url!.split('?').first}', 'المحاولات: ${attempt + 1}', 'الخطأ: $e'].join('\n');
      });
    }
  }

  /// chedit7: الريسيفر بيبث القناة اللي شغالة عليه بس (تيونر واحد) → نغيّرها عليه الأول بنفس أمر 1000 المجرّب، ونتأكد بطلب 3
  /// false = اتلغى (قناة تانية اتفتحت/الصفحة اتقفلت)
  Future<bool> _tuneReceiverFirst(int gen) async {
    final target = ch;
    final mode = stbZapMode();
    final cur = mode == 'no' ? null : await widget.gm.playingId();
    if (gen != _gen || !mounted) return false;
    final d = zapDecision(mode, cur, target.id);
    if (d == 'skip-off') {
      AppLog.add('PLAYER', 'تغيير القناة على الريسيفر: مقفول من الإعدادات');
      return true;
    }
    if (d == 'skip-same') {
      AppLog.add('PLAYER', 'الريسيفر شغال على ${target.name} أصلاً — مش محتاج أغيّر');
      return true;
    }
    if (d == 'ask') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('أغيّر القناة على الريسيفر؟'),
          content: Text('«${target.name}» مش شغالة على الريسيفر دلوقتي، والريسيفر بيبعت للموبايل القناة اللي شغال عليها بس (فيه تيونر واحد).\nالتلفزيون هيتغير لنفس القناة.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('شغّل من غير تغيير')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('غيّرها')),
          ],
        ),
      );
      if (gen != _gen || !mounted) return false;
      if (ok != true) {
        AppLog.add('PLAYER', 'تغيير القناة على الريسيفر: اخترت من غير تغيير');
        return true;
      }
    }
    AppLog.add('PLAYER', 'بغيّر الريسيفر لـ ${target.name} (1000) — كان على ${cur ?? '-'}');
    try {
      await widget.gm.zap(target);
    } catch (e) {
      AppLog.add('PLAYER', 'تغيير القناة على الريسيفر فشل: $e');
      if (mounted) toast(context, 'مقدرتش أغيّر القناة على الريسيفر — هجرب أشغّلها برضو');
      return gen == _gen && mounted;
    }
    final sw = Stopwatch()..start();
    var ok = false;
    while (sw.elapsedMilliseconds < 5000) {
      await Future.delayed(const Duration(milliseconds: 500));
      if (gen != _gen || !mounted) return false;
      if (await widget.gm.playingId() == target.id) {
        ok = true;
        break;
      }
    }
    if (gen != _gen || !mounted) return false;
    if (ok) {
      AppLog.add('PLAYER', 'الريسيفر اتغيّر لـ ${target.name} ✓ بعد ${sw.elapsedMilliseconds}ms — مستني ثانية يظبط');
      RelayPolicy.noteSwitch();
      kStbPlaying.value = target.id;
      await Future.delayed(const Duration(milliseconds: 1200));
    } else {
      AppLog.add('PLAYER', 'الريسيفر ماأكدش إنه اتغيّر لـ ${target.name} خلال 5 ثواني — بجرب أشغّل برضو');
      RelayPolicy.noteSwitch();
      if (mounted) toast(context, 'الريسيفر ماأكدش تغيير القناة — بجرب أشغّلها');
    }
    return gen == _gen && mounted;
  }

  /// v18: تشخيص قراية بس بعد المهلة: بنفتح الرابط لمدة 6 ثواني ونسجّل الرد (الحالة، النوع، أول بايتات، حجم اللي وصل). مفيش تغيير على الريسيفر.
  Future<void> _diagStream(String u) async {
    final cl = HttpClient();
    try {
      final req = await cl.getUrl(Uri.parse(u)).timeout(const Duration(seconds: 6));
      req.headers.set('User-Agent', kGmStreamUA);
      final sw = Stopwatch()..start();
      final resp = await req.close().timeout(const Duration(seconds: 6));
      final h = <String, String>{
        'content-type': resp.headers.contentType?.toString() ?? '',
        'content-length': '${resp.contentLength}',
        'transfer-encoding': resp.headers.value('transfer-encoding') ?? '-',
        'accept-ranges': resp.headers.value('accept-ranges') ?? '-',
      };
      AppLog.add('PLAYER', 'DIAG ${u.split('?').first} → ${resp.statusCode} type=${h['content-type'] ?? '-'} len=${h['content-length'] ?? '-'} te=${h['transfer-encoding'] ?? '-'} ranges=${h['accept-ranges'] ?? '-'} بعد ${sw.elapsedMilliseconds}ms');
      // hd1: لحد 2 MB أو 8 ثواني، وبعدين تحليل TS (sync في أي مكان، PAT/PMT، تشفير)
      final got = BytesBuilder(copy: false);
      var total = 0;
      try {
        await for (final chunk in resp.timeout(const Duration(seconds: 6))) {
          total += chunk.length;
          if (got.length < 2 * 1024 * 1024) got.add(chunk);
          if (total >= 2 * 1024 * 1024 || sw.elapsedMilliseconds > 8000) break;
        }
      } on TimeoutException {
        AppLog.add('PLAYER', 'DIAG مفيش بيانات جديدة لمدة 6 ثواني');
      }
      final data = got.takeBytes();
      final head = data.take(16).map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
      final r = tsAnalyze(data, videoHint: TsFixSpec.fromRaw(ch.raw).videoPid);
      AppLog.add('PLAYER', 'DIAG وصل $total بايت في ${sw.elapsedMilliseconds}ms (${(total * 8 / max(1, sw.elapsedMilliseconds) / 1000).toStringAsFixed(1)} Mbps) • أول بايتات: ${head.isEmpty ? '-' : head} • شكل MPEG-TS: ${r.synced ? 'أيوه (من بايت ${r.offset}، باكت ${r.pktSize})' : 'لأ'}');
      AppLog.add('PLAYER', 'DIAG ${tsSummary(r, data.length)}');
    } catch (e) {
      AppLog.add('PLAYER', 'DIAG ✗ $e');
    } finally {
      cl.close();
    }
  }

  void _retryLater(String why) {
    final c = vc;
    c?.removeListener(_onTick);
    if (retries < 3) {
      retries++;
      setState(() => err = '$why — بعيد الاتصال ($retries/3)...');
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) _open(retry: true);
      });
    } else {
      setState(() => err = stbPlayerError(why));
    }
  }

  void _onTick() {
    final c = vc;
    if (c == null || !mounted) return;
    if (noPicture && c.size.width > 0) setState(() => noPicture = false); // الصورة وصلت متأخر
    if (c.hasError) {
      final d = c.errorDescription ?? '';
      AppLog.add('PLAYER', 'وقف: $d');
      detail = [if (url != null) 'الرابط: ${url!.split('?').first}', 'الخطأ: $d'].join('\n');
      _retryLater('البث وقف');
      return;
    }
    setState(() {});
  }

  /// كل 2 ثانية: لو البث واقف (الوقت مش بيتحرك 10 ثواني) نعيد الاتصال
  void _watchdog() {
    final c = vc;
    if (c == null || !mounted || loading || err != null) return;
    final pos = c.position, prev = _lastPos;
    if (pos == prev) {
      _sameMs += 2000;
    } else {
      _sameMs = 0;
      _goodMs += 2000;
      if (_goodMs >= 30000) retries = 0; // اشتغل كويس 30 ثانية → نرجّع العداد
    }
    _lastPos = pos;
    if (playerStalled(playing: c.isPlaying, pos: pos, lastPos: prev, sameForMs: _sameMs)) {
      AppLog.add('PLAYER', 'البث علّق ${_sameMs ~/ 1000} ثانية — بعيد');
      _sameMs = 0;
      _retryLater('البث علّق');
    }
  }

  void _step(int d) {
    if (widget.list.length < 2) return;
    HapticFeedback.selectionClick();
    idx = (idx + d) % widget.list.length;
    if (idx < 0) idx += widget.list.length;
    _showHud('${ch.index + 1}  ${ch.name}');
    _open();
  }

  void _goTo(int i) {
    idx = i;
    _showHud('${ch.index + 1}  ${ch.name}');
    _open();
  }

  Future<void> _setFull(bool on) async {
    full = on;
    if (on) {
      await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations(rotLock ? [DeviceOrientation.portraitUp] : const []);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggleRotLock() async {
    rotLock = !rotLock;
    if (rotLock) {
      final land = MediaQuery.of(context).orientation == Orientation.landscape;
      await SystemChrome.setPreferredOrientations(land ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight] : [DeviceOrientation.portraitUp]);
      _showHud(land ? 'الشاشة اتقفلت بالعرض' : 'الشاشة اتقفلت بالطول');
    } else {
      await SystemChrome.setPreferredOrientations(full ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight] : const []);
      _showHud('اللف رجع عادي');
    }
    if (mounted) setState(() {});
  }

  Future<void> _external() async {
    final u = url;
    if (u == null) return;
    final ok = await Native.openVideo(u);
    if (!ok && mounted) {
      await Clipboard.setData(ClipboardData(text: u));
      if (mounted) toast(context, 'مفيش مشغل خارجي — الرابط اتنسخ');
    }
  }

  Future<void> _pip() async {
    final s = vc?.size ?? Size.zero;
    final ok = await PlayerNative.pip(s.width > 0 ? s.width.round() : 16, s.height > 0 ? s.height.round() : 9);
    if (!ok && mounted) toast(context, 'الموبايل ده مش بيدعم صورة جوه صورة (محتاج أندرويد 8+)');
  }

  Future<void> _numberEntry() async {
    final t = await askText(context, 'رقم القناة', type: TextInputType.number, hint: 'مثلاً 25');
    final n = int.tryParse(t?.trim() ?? '');
    if (n == null || !mounted) return;
    final i = playerIndexOfNumber(widget.list, n);
    if (i == null) {
      toast(context, 'مفيش قناة رقم $n في القايمة دي');
      return;
    }
    _goTo(i);
  }

  Future<void> _audioTracks() async {
    final c = vc;
    if (c == null) return;
    final tracks = c.audioTracksSupported ? await c.audioTracks() : <ChAudio>[];
    if (!mounted) return;
    final ext = ExtAudioStore.load();
    _extCount = ext.length;
    if (tracks.length < 2 && ext.isEmpty && _ext == null) {
      final why = !c.audioTracksSupported
          ? 'المشغل مش بيدعم اختيار الصوت على الموبايل ده'
          : tracks.isEmpty
              ? 'القناة مش باعتة معلومات الصوت'
              : 'القناة دي فيها صوت واحد بس';
      toast(context, '$why — تقدر تضيف أصوات من النت من ⋮ ← أصوات خارجية');
      return;
    }
    final fav = ChAudioPref.favLang;
    final id = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kSurface,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (s) => StatefulBuilder(
        builder: (s, ss) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(s).size.height * 0.85),
            child: ListView(shrinkWrap: true, children: [
              const ListTile(
                title: Text('الصوت / اللغة', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('اختيارك بيتحفظ للقناة دي ويتختار لوحده المرة الجاية (على الموبايل بس — صوت التلفزيون زي ما هو)', style: TextStyle(fontSize: 11.5, color: kMuted)),
              ),
              for (var i = 0; i < tracks.length; i++)
                ListTile(
                  leading: Icon(tracks[i].selected && _ext == null ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: kGold),
                  title: Text(chAudioName(tracks[i], i)),
                  subtitle: tracks[i].channels == null ? null : Text('${tracks[i].channels} قنوات صوت${tracks[i].codec == null ? '' : ' • ${tracks[i].codec}'}'),
                  trailing: (tracks[i].language ?? '').trim().isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'خليها لغة الصوت المفضلة لكل القنوات',
                          icon: Icon(chLangSame(tracks[i].language, fav) ? Icons.star_rounded : Icons.star_outline_rounded, color: kGold),
                          onPressed: () {
                            final on = chLangSame(tracks[i].language, fav);
                            ChAudioPref.setFavLang(on ? '' : tracks[i].language!.trim());
                            Navigator.pop(s, tracks[i].id);
                            toast(context, on ? 'اتشالت اللغة المفضلة' : 'لغة الصوت المفضلة: ${tracks[i].language} (لأي قناة مش مختار لها صوت)');
                          },
                        ),
                  onTap: () => Navigator.pop(s, tracks[i].id),
                ),
              if (ext.isNotEmpty || _ext != null) ...[
                const Divider(height: 1),
                ListTile(
                  dense: true,
                  title: Text('أصوات خارجية', style: TextStyle(fontWeight: FontWeight.w700, color: kGold)),
                  subtitle: Text('من النت فوق صورة الريسيفر — صوت القناة بيتكتم', style: TextStyle(fontSize: 11.5, color: kMuted)),
                ),
                if (_ext != null) ...[
                  ListTile(
                    leading: Icon(Icons.undo_rounded, color: kGold),
                    title: const Text('صوت القناة الأصلي'),
                    onTap: () => Navigator.pop(s, 'orig'),
                  ),
                  ListTile(
                    leading: Icon(Icons.timer_outlined, color: kGold),
                    title: Text('التأخير: ${extDelayLabel(_extDelay)}'),
                    subtitle: const Text('التعليق سابق الصورة → زوّد (+) • متأخر عنها → قلّل (−)', style: TextStyle(fontSize: 11, color: kMuted)),
                    trailing: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'قلّل نص ثانية',
                          icon: const Icon(Icons.remove_circle_outline_rounded),
                          onPressed: () async {
                            await _extNudge(-kExtDelayStep);
                            ss(() {});
                          },
                        ),
                        IconButton(
                          tooltip: 'زوّد نص ثانية',
                          icon: const Icon(Icons.add_circle_outline_rounded),
                          onPressed: () async {
                            await _extNudge(kExtDelayStep);
                            ss(() {});
                          },
                        ),
                      ]),
                    ),
                  ),
                ],
                for (var i = 0; i < ext.length; i++)
                  ListTile(
                    leading: Icon(_ext?.a.url == ext[i].url ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: kGold),
                    title: Text(ext[i].name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () => Navigator.pop(s, 'ext:$i'),
                  ),
              ],
              ListTile(
                leading: const Icon(Icons.library_music_outlined),
                title: Text(ext.isEmpty ? 'ضيف أصوات خارجية (من النت)' : 'إدارة الأصوات الخارجية'),
                onTap: () => Navigator.pop(s, 'mgr'),
              ),
            ]),
          ),
        ),
      ),
    );
    if (id == null || !mounted) return;
    if (id == 'mgr') {
      await _extManage();
      return;
    }
    if (id == 'orig') {
      await _extStop(why: 'رجعت لصوت القناة');
      await ExtAudioStore.chSet(ch.id, '', _extDelay);
      return;
    }
    if (id.startsWith('ext:')) {
      final a = ext[int.parse(id.substring(4))];
      if (_ext?.a.url == a.url) return;
      final d = _ext != null ? _extDelay : (ExtAudioStore.chOf(ch.id)?.delay ?? 0);
      await ExtAudioStore.chSet(ch.id, a.url, d);
      await _extStart(a, delay: d);
      return;
    }
    if (_ext != null) {
      await _extStop(why: 'اخترت صوت من القناة');
      await ExtAudioStore.chSet(ch.id, '', _extDelay);
    }
    if (!c.audioTracksSupported || !identical(vc, c)) return;
    await c.selectAudio(id);
    final k = tracks.indexWhere((x) => x.id == id);
    if (k >= 0) {
      await ChAudioPref.set(ch.id, tracks[k], k);
      AppLog.add('PLAYER', 'الصوت: اخترت ${chAudioName(tracks[k], k)} — اتحفظ للقناة ${ch.name}');
    }
  }

  Future<void> _setBright(double v) async {
    bright = v.clamp(0.02, 1.0);
    final ok = await PlayerNative.brightness(bright);
    if (mounted) setState(() => _dimOnly = !ok);
  }

  // ---------- السحب: يمين = الصوت • شمال = الإضاءة • النص = القناة ----------
  void _vStart(DragStartDetails d) {
    _dragStartX = d.localPosition.dx;
    _dragAcc = 0;
  }

  void _vUpdate(DragUpdateDetails d, double w, double h) {
    final x = _dragStartX ?? w / 2;
    final dv = -d.delta.dy / (h * 0.7);
    if (x > w * 0.62) {
      vol = (vol + dv).clamp(0.0, 1.0);
      _setVol(vol);
      _showHud('الصوت ${(vol * 100).round()}%');
    } else if (x < w * 0.38) {
      final b = ((bright < 0 ? 0.5 : bright) + dv).clamp(0.02, 1.0);
      _setBright(b);
      _showHud('الإضاءة ${(b * 100).round()}%');
    } else {
      _dragAcc += d.delta.dy;
    }
  }

  void _vEnd(DragEndDetails d, double w) {
    final x = _dragStartX ?? w / 2;
    if (x > w * 0.62) Store.p.setDouble('player_vol', vol);
    if (x >= w * 0.38 && x <= w * 0.62 && (_dragAcc.abs() > 60 || (d.primaryVelocity ?? 0).abs() > 500)) {
      _step(_dragAcc < 0 ? 1 : -1); // لفوق = القناة اللي بعدها
    }
    _dragStartX = null;
  }

  Widget _video(ChEngine c, Size box) {
    final ar = c.aspectRatio == 0 ? 16 / 9 : c.aspectRatio;
    Widget v = c.view();
    switch (aspect) {
      case 1:
        v = SizedBox.expand(child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: c.size.width > 0 ? c.size.width : 1600, height: c.size.height > 0 ? c.size.height : 900, child: v)));
      case 2:
        v = AspectRatio(aspectRatio: 16 / 9, child: v);
      case 3:
        v = AspectRatio(aspectRatio: 4 / 3, child: v);
      default:
        v = AspectRatio(aspectRatio: ar, child: v);
    }
    final z = kZoomSteps[zoom];
    return ClipRect(child: Transform.scale(scale: z, child: Center(child: v)));
  }

  // ---------- قايمة القنوات جوه المشغل ----------
  Widget _listPanel(double w) {
    final favs = (_spGetH(() => Store.p.getStringList('stb_favs')) ?? []).toSet();
    final recent = [for (final r in _spGetH(() => StbPrefs.recent) ?? const <({String id, String name, bool radio})>[]) '${r.radio ? 1 : 0}:${r.id}'];
    final shown = playerFilter(widget.list, listTab, listQ, favs: favs, recentKeys: recent);
    final tabs = <(String, String)>[('all', 'الكل'), ('fav', 'المفضلة'), ('recent', 'آخر قنوات'), for (final g in _spGetH(() => StbPrefs.groups) ?? const <StbGroup>[]) ('group:${g.name}', g.name)];
    return Positioned(
      top: 0,
      bottom: 0,
      right: 0,
      width: min(w * 0.86, 380),
      child: Material(
        color: const Color(0xEE101317),
        child: SafeArea(
          left: false,
          child: Column(children: [
            Row(children: [
              const SizedBox(width: 12),
              Expanded(child: Text('القنوات (${widget.list.length})', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
              IconButton(icon: const Icon(Icons.close_rounded, color: Colors.white), onPressed: () => setState(() => listOpen = false)),
            ]),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: TextField(
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'دوّر بالاسم أو الرقم', isDense: true),
                onChanged: (v) => setState(() => listQ = v.trim()),
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), children: [
                for (final t in tabs)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(label: Text(t.$2, style: const TextStyle(fontSize: 12)), selected: listTab == t.$1, showCheckmark: false, onSelected: (_) => setState(() => listTab = t.$1)),
                  ),
              ]),
            ),
            Expanded(
              child: shown.isEmpty
                  ? const Center(child: Text('مفيش قنوات هنا', style: TextStyle(color: kMuted)))
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (_, j) {
                        final i = shown[j];
                        final c = widget.list[i];
                        return ListTile(
                          dense: true,
                          selected: i == idx,
                          selectedColor: kGold,
                          textColor: Colors.white,
                          leading: SizedBox(width: 40, child: Text('${c.index + 1}', style: const TextStyle(color: kMuted))),
                          title: Text(c.name, overflow: TextOverflow.ellipsis),
                          trailing: (favs.contains(c.id) || c.fav) ? Icon(Icons.star_rounded, size: 16, color: kGold) : null,
                          onTap: () {
                            setState(() => listOpen = false);
                            _goTo(i);
                          },
                        );
                      },
                    ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _btn(IconData i, String tip, VoidCallback on, {double size = 30}) => IconButton(
      icon: Icon(i, size: size, color: Colors.white),
      tooltip: tip,
      onPressed: () {
        on();
        _poke();
      });

  @override
  Widget build(BuildContext context) {
    final c = vc;
    final playing = c?.isPlaying == true;
    final buffering = c != null && c.isBuffering && !loading && err == null;
    final pip = kPip.value;
    return PopScope(
      canPop: !full && !listOpen,
      onPopInvokedWithResult: (did, _) {
        if (did) return;
        if (listOpen) {
          setState(() => listOpen = false);
        } else if (full) {
          _setFull(false);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          top: !full && !pip,
          bottom: !full && !pip,
          child: LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth, h = box.maxHeight;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => overlay ? setState(() => overlay = false) : _poke(),
              onHorizontalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (v.abs() > 400) _step(v < 0 ? 1 : -1);
              },
              onVerticalDragStart: _vStart,
              onVerticalDragUpdate: (d) => _vUpdate(d, w, h),
              onVerticalDragEnd: (d) => _vEnd(d, w),
              child: Stack(children: [
                Positioned.fill(
                  child: Center(
                    child: c != null && c.isInitialized && !noPicture
                        ? _video(c, Size(w, h))
                        : (noPicture
                            ? Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                    engine == 'exo'
                                        ? 'الصوت شغال بس الموبايل مش بيعرف يعرض صورة القناة دي — جرّب «المشغّل الجديد» من ⋮'
                                        : 'الصوت شغال بس القناة مش باعتة صورة — جرّب «مشغل خارجي» من ⋮',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: kMuted)),
                              )
                            : widget.demo
                                ? Container(
                                    decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF1B2735), Color(0xFF090A0F)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
                                    alignment: Alignment.center,
                                    child: const Icon(Icons.live_tv_rounded, size: 80, color: Colors.white12),
                                  )
                                : null),
                  ),
                ),
                if (_dimOnly && bright >= 0) Positioned.fill(child: IgnorePointer(child: Container(color: Colors.black.withValues(alpha: (1 - bright) * 0.7)))),
                if (loading || buffering)
                  Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      CircularProgressIndicator(color: kGold),
                      const SizedBox(height: 10),
                      Text(loading ? 'بيفتح ${ch.name}… (الريسيفر بيجهّز القناة، ممكن ياخد لحد 40 ثانية)' : 'بيحمّل…', style: const TextStyle(color: Colors.white70)),
                    ]),
                  ),
                if (hud.isNotEmpty)
                  Align(
                    alignment: const Alignment(0, -0.35),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(14)),
                      child: Text(hud, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                    ),
                  ),
                if (err != null && !loading)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.error_outline_rounded, color: kBad, size: 40),
                        const SizedBox(height: 8),
                        Text(err!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
                        if (detail.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: SelectableText(detail, textAlign: TextAlign.left, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: detail));
                              toast(context, 'اتنسخت التفاصيل');
                            },
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text('نسخ التفاصيل'),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Wrap(spacing: 8, children: [
                          FilledButton.icon(onPressed: () => _open(), icon: const Icon(Icons.refresh_rounded), label: const Text('جرّب تاني')),
                          if (url != null) OutlinedButton.icon(onPressed: _external, icon: const Icon(Icons.open_in_new_rounded), label: const Text('مشغل خارجي')),
                        ]),
                      ]),
                    ),
                  ),
                if (_recPath != null && (!overlay || pip)) Positioned(top: 6, left: 6, child: IgnorePointer(ignoring: pip, child: _recPill())),
                if (overlay && !pip) ...[
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      decoration: const BoxDecoration(gradient: LinearGradient(colors: [Colors.black87, Colors.transparent], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Row(children: [
                        _btn(Icons.arrow_back_rounded, 'رجوع', () => full ? _setFull(false) : Navigator.pop(context), size: 26),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: kGold, borderRadius: BorderRadius.circular(8)),
                          child: Text('${ch.index + 1}', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(ch.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16))),
                        if (ch.hd) const Badge2('HD'),
                        if (_recPath != null) _recPill() else if (!widget.demo) _btn(Icons.fiber_manual_record_rounded, 'سجّل القناة دي (على الموبايل)', _recToggle, size: 24),
                        if (_audN >= 2 || _extCount > 0 || _ext != null) _btn(_ext != null ? Icons.headphones_rounded : Icons.audiotrack_rounded, 'الصوت / اللغة', _audioTracks, size: 24), // chedit9 + extaudio
                        _btn(Icons.picture_in_picture_alt_rounded, 'صورة جوه صورة', _pip, size: 24),
                        PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                          onSelected: (v) async {
                            if (v == 'ext') await _external();
                            if (v == 'engine') {
                              engine = engine == 'mpv' ? 'exo' : 'mpv';
                              await Store.p.setString('stb_engine', engine);
                              _showHud(engine == 'mpv' ? 'المشغّل الجديد' : 'المشغّل القديم');
                              _open();
                            }
                            if (v == 'audio') await _audioTracks();
                            if (v == 'extmgr') await _extManage();
                            if (v == 'num') await _numberEntry();
                            if (v == 'zoom') {
                              setState(() => zoom = (zoom + 1) % kZoomSteps.length);
                              _showHud('تكبير ×${kZoomSteps[zoom]}');
                            }
                            if (v == 'tv') {
                              await widget.gm.zap(ch).catchError((_) {});
                              if (context.mounted) toast(context, 'اتشغلت على التلفزيون');
                            }
                            if (v == 'copy' && url != null) {
                              await Clipboard.setData(ClipboardData(text: url!));
                              if (context.mounted) toast(context, 'الرابط اتنسخ');
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(value: 'zoom', child: Text('تكبير الصورة (دلوقتي ×${kZoomSteps[zoom]})')),
                            const PopupMenuItem(value: 'audio', child: Text('الصوت / اللغة')),
                            const PopupMenuItem(value: 'extmgr', child: Text('أصوات خارجية (من النت)')),
                            const PopupMenuItem(value: 'num', child: Text('اكتب رقم القناة')),
                            const PopupMenuItem(value: 'tv', child: Text('شغّلها على التلفزيون كمان')),
                            PopupMenuItem(value: 'engine', child: Text(engine == 'mpv' ? 'المشغّل: الجديد ✓ (دوس للقديم)' : 'المشغّل: القديم ✓ (دوس للجديد)')),
                            const PopupMenuItem(value: 'ext', child: Text('مشغل خارجي (VLC...)')),
                            const PopupMenuItem(value: 'copy', child: Text('انسخ رابط البث')),
                          ],
                        ),
                      ]),
                    ),
                  ),
                  // أزرار القناة اللي قبل/بعد على الجنب (زي ريموت)
                  Positioned(
                    right: 6,
                    top: h * 0.3,
                    child: Column(children: [
                      _round(Icons.keyboard_arrow_up_rounded, 'القناة اللي بعدها', () => _step(1)),
                      const SizedBox(height: 10),
                      _round(Icons.keyboard_arrow_down_rounded, 'القناة اللي قبلها', () => _step(-1)),
                    ]),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      decoration: const BoxDecoration(gradient: LinearGradient(colors: [Colors.transparent, Colors.black87], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
                      padding: const EdgeInsets.fromLTRB(4, 18, 4, 2),
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(children: [
                          _btn(Icons.skip_previous_rounded, 'القناة اللي قبلها', () => _step(-1)),
                          _btn(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, playing ? 'وقف' : 'شغّل', () {
                            if (c == null) return;
                            playing ? c.pause() : c.play();
                          }, size: 36),
                          _btn(Icons.skip_next_rounded, 'القناة اللي بعدها', () => _step(1)),
                          Icon(vol == 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: Colors.white, size: 20),
                          Expanded(
                            child: Slider(
                              value: vol,
                              activeColor: kGold,
                              onChanged: (v) {
                                setState(() => vol = v);
                                _setVol(v);
                                _poke();
                              },
                              onChangeEnd: (v) => Store.p.setDouble('player_vol', v),
                            ),
                          ),
                          _btn(Icons.aspect_ratio_rounded, 'شكل الصورة', () {
                            setState(() => aspect = (aspect + 1) % kAspectModes.length);
                            Store.p.setInt('player_aspect', aspect);
                            _showHud(kAspectModes[aspect]);
                          }, size: 24),
                          _btn(rotLock ? Icons.screen_lock_rotation_rounded : Icons.screen_rotation_rounded, rotLock ? 'فك قفل اللف' : 'اقفل اللف', _toggleRotLock, size: 24),
                          _btn(Icons.format_list_numbered_rounded, 'القنوات', () => setState(() => listOpen = true), size: 26),
                          _btn(full ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded, 'ملء الشاشة', () => _setFull(!full), size: 28),
                        ]),
                      ),
                    ),
                  ),
                ],
                if (listOpen) _listPanel(w),
              ]),
            );
          }),
        ),
      ),
    );
  }

  Widget _round(IconData i, String tip, VoidCallback on) => Material(
        color: Colors.black54,
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tip,
          icon: Icon(i, color: Colors.white, size: 30),
          onPressed: () {
            on();
            _poke();
          },
        ),
      );
}

extension _StrEmpty on String {
  String ifEmpty(String d) => isEmpty ? d : this;
}


// ======== link_usage.dart ========
// ===================== استهلاك الأجهزة (A2R Link على الموبايلات + A2R-PC على الكمبيوتر) =====================
// كل جهاز فيه A2R Link بيشغّل سيرفر صغير على 47810 (والبحث UDP 47811). بنربطه مرة بكود من 6 أرقام
// وبعدين بنسحب منه JSON على واي فاي البيت بس. الكمبيوتر بيتسحب من A2R-PC.exe (v1.4) على /usage بنفس توكن تبويب الكمبيوتر.
const int kLinkHttpPort = 47810, kLinkUdpPort = 47811;
const int kLinkKeepDays = 62;

// ===== من A2R-Home: مجموعات ومفضلات المشغّل =====
class StbGroup {
  String name;
  List<String> keys;
  StbGroup(this.name, this.keys);
  Map<String, dynamic> toJson() => {'n': name, 'k': keys};
}

String stbKey(StbChannel c) => '${c.radio ? 1 : 0}:${c.id}';

/// رد طلب 1009 → رابط البث. زي G-MScreen: {success:1, url:...} أو {success:≠1, errormsg:...}،
/// ولو الرابط فيه IP غير الريسيفر (0.0.0.0 أو عنوان داخلي) بنحط IP الريسيفر مكانه


/// القناة اللي هنرجعلها في Recall: أول قناة في سجل التطبيق غير اللي شغالة دلوقتي
({String id, String name, bool radio})? recallTarget(List<({String id, String name, bool radio})> recent, String? current) {
  for (final e in recent) {
    if (e.id != current) return e;
  }
  return null;
}

/// بيقرا ملف المجموعات (تصدير A2R Home أو قايمة بسيطة) — بيرجع null لو الملف مش مفهوم
List<StbGroup>? parseStbGroups(String text) {
  try {
    final d = jsonDecode(text);
    final list = d is Map ? d['groups'] : d;
    if (list is! List) return null;
    return [
      for (final g in list)
        if (g is Map && '${g['n'] ?? ''}'.trim().isNotEmpty) StbGroup('${g['n']}'.trim(), [for (final k in (g['k'] as List? ?? const [])) '$k'])
    ];
  } catch (_) {
    return null;
  }
}

List<StbGroup> mergeStbGroups(List<StbGroup> mine, List<StbGroup> incoming) {
  final out = [for (final g in mine) StbGroup(g.name, [...g.keys])];
  for (final g in incoming) {
    final ex = out.where((x) => x.name == g.name).firstOrNull;
    if (ex == null) {
      out.add(StbGroup(g.name, [...g.keys]));
    } else {
      for (final k in g.keys) {
        if (!ex.keys.contains(k)) ex.keys.add(k);
      }
    }
  }
  return out;
}

class StbPrefs {
  static bool get autoReconnect => Store.p.getBool('stb_autoreconnect') ?? true;
  static set autoReconnect(bool v) => Store.p.setBool('stb_autoreconnect', v);

  static List<({String id, String name, bool radio})> get recent => [
        for (final e in _jsonList('stb_recent'))
          if (e is Map) (id: '${e['id']}', name: '${e['n']}', radio: e['r'] == true)
      ];

  static void addRecent(StbChannel c) {
    final l = recent.where((e) => !(e.id == c.id && e.radio == c.radio)).toList();
    l.insert(0, (id: c.id, name: c.name, radio: c.radio));
    Store.p.setString('stb_recent', jsonEncode([for (final e in l.take(15)) {'id': e.id, 'n': e.name, 'r': e.radio}]));
  }

  static List<StbGroup> get groups => parseStbGroups(Store.p.getString('stb_groups') ?? '[]') ?? [];
  static Future<void> saveGroups(List<StbGroup> g) => Store.p.setString('stb_groups', jsonEncode([for (final x in g) x.toJson()]));
  static bool groupHas(String name, StbChannel c) => groups.where((g) => g.name == name).firstOrNull?.keys.contains(stbKey(c)) ?? false;
  static List<String> groupsOf(StbChannel c) => [for (final g in groups) if (g.keys.contains(stbKey(c))) g.name];
}

List<dynamic> _jsonList(String key) {
  try {
    final v = jsonDecode(Store.p.getString(key) ?? '[]');
    return v is List ? v : [];
  } catch (_) {
    return [];
  }
}

