// A2R-SAT — تطبيق الريسيفر لوحده
// ملف واحد (الـ workflow بينقله لـ lib/main.dart). المكتبة أوفلاين جوه الموبايل،
// والاتصال بالريسيفر على شبكة البيت بس — مفيش سيرفر، مفيش حساب، مفيش نت.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive_io.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:xml/xml.dart';

const String appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0');

// ================= الألوان (نفس A2R Home) =================

const Color kGold = Color(0xFFE6B24A);

const Color kBg = Color(0xFF0E1015);

const Color kSurface = Color(0xFF181B22);

const Color kSurface2 = Color(0xFF20242D);

const Color kLine = Color(0x1FFFFFFF);

const Color kMuted = Color(0xFFBFC5D0);

const Color kOk = Color(0xFF4CD08A);

const Color kBad = Color(0xFFFF6B6B);

const Color kInfo = Color(0xFF7FB3FF);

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
    listTileTheme: const ListTileThemeData(iconColor: kGold, contentPadding: EdgeInsets.symmetric(horizontal: 14)),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: round, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: round, foregroundColor: const Color(0xFFF2D28C), side: BorderSide(color: kGold.withValues(alpha: 0.55), width: 1))),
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
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kGold)),
    ),
    dialogTheme: DialogThemeData(backgroundColor: kSurface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: kSurface2,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dividerTheme: const DividerThemeData(color: kLine, space: 1),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: kGold),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? const Color(0xFF1A1405) : const Color(0xFF7D8595)),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? kGold.withValues(alpha: 0.85) : kSurface2),
    ),
  );
}

// ================= أدوات صغيرة =================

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
  runApp(const A2RSat());
}

class A2RSat extends StatelessWidget {
  const A2RSat({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'A2R-SAT',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      theme: a2rTheme(),
      home: const Shell(),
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
              gradient: const LinearGradient(colors: [Color(0xFFF2C766), Color(0xFFB8862A)], begin: Alignment.topLeft, end: Alignment.bottomRight),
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
  const Card2({super.key, required this.child, this.pad = const EdgeInsets.symmetric(horizontal: 12, vertical: 11), this.color, this.onTap});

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
    if (onTap == null) return body;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(borderRadius: BorderRadius.circular(17), onTap: onTap, child: body),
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
  Future<void> refresh() async {
    final cl = _c;
    if (cl == null || loadingList) return;
    loadingList = true;
    error = null;
    notifyListeners();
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
                    const Icon(Icons.info_outline_rounded, size: 15, color: kGold),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'أول تعديل في الجلسة دي — التغيير بيتكتب على الريسيفر نفسه (${Rx.i.info?.model ?? Rx.i.ip})، مش على الموبايل.',
                        style: const TextStyle(fontSize: 10.5, color: Color(0xFFF2D28C), height: 1.45),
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
              const Icon(Icons.chevron_left_rounded, size: 14, color: kGold),
            ],
          ),
        ),
      ),
    ),
  );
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
                    onPressed: () => snack(c, 'المحرر بيتفتح في المرحلة 3'),
                    child: const Text('افتح في المحرر', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 1,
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
                    child: const Text('حفظ الملف', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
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
                if (_frac != null) Text('${(_frac! * 100).round()}%', style: const TextStyle(fontSize: 11, color: kGold, fontWeight: FontWeight.w700)),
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
                        Text('آخر استيراد: ${dateAr(lib.importedAt)}', style: const TextStyle(fontSize: 9.5, color: kGold)),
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
                  const Icon(Icons.live_tv_rounded, size: 15, color: kGold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      cur == null ? 'مفيش قناة شغالة' : 'شغالة دلوقتي: ${cur.name}',
                      style: const TextStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (cur != null) Text('${rx.numOf(cur)}', style: const TextStyle(fontSize: 12, color: kGold, fontWeight: FontWeight.w800)),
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
            child: const Icon(Icons.video_library_rounded, size: 17, color: kGold),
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
          const Icon(Icons.chevron_left_rounded, size: 18, color: kGold),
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
                            const Icon(Icons.chevron_left_rounded, size: 16, color: kGold),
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
                    Text(last.isEmpty ? '' : '↑ $last', style: const TextStyle(fontSize: 9.5, color: kGold)),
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

  static const _filters = ['الكل', 'تلفزيون', 'راديو', 'HD', 'مقفول', 'مفضلة'];

  List<StbChannel> _list(Rx rx) {
    var l = rx.chans;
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
                        : const Icon(Icons.refresh_rounded, size: 16, color: kGold),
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
          onTap: () async {
            try {
              await rx.zap(ch);
              Recent.add(ch);
              if (context.mounted) snack(context, 'فتحت: ${ch.name}');
            } catch (e) {
              if (context.mounted) snack(context, errText(e));
            }
          },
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
                if (on) const Icon(Icons.volume_up_rounded, size: 14, color: kGold),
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
                leading: const Icon(Icons.arrow_upward_rounded, size: 18, color: kGold),
                title: Text('فوق «${up.name}»', style: const TextStyle(fontSize: 12.5)),
                onTap: () => Navigator.of(c).pop(up),
              ),
            if (down != null)
              ListTile(
                dense: true,
                leading: const Icon(Icons.arrow_downward_rounded, size: 18, color: kGold),
                title: Text('تحت «${down.name}»', style: const TextStyle(fontSize: 12.5)),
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
                    const Icon(Icons.satellite_alt_rounded, size: 15, color: kGold),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(s.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    Text(s.pos, style: const TextStyle(fontSize: 10.5, color: kMuted)),
                    const SizedBox(width: 8),
                    Text('${rx.satChannels(s.index)} قناة', style: const TextStyle(fontSize: 9.5, color: kGold)),
                    const Icon(Icons.expand_more_rounded, size: 16, color: kMuted),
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
                      trailing: k == v ? const Icon(Icons.check_rounded, size: 18, color: kGold) : null,
                      title: Text(items[k], style: const TextStyle(fontSize: 12.5, color: Colors.white)),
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
class BinDraft {
  Uint8List buf;
  final String fileName;
  final List<String> log = <String>[];

  BinDraft(this.buf, this.fileName);

  BinFile get view => BinFile.open(buf).file!;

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
    buf = result;
    log.add(desc);
    return true;
  }

  bool renameChannel(int i, String name, {bool radio = false}) {
    final old = view.chName(i, radio: radio);
    final clean = name.trim();
    if (clean.isEmpty || clean == old) return false;
    return _apply(
      'اسم قناة: «$old» ← «$clean»',
      (next, v) {
        final o = v.chRec(i, radio: radio) + 2;
        final enc = encodeBinName(clean, 42);
        next.setRange(o, o + 42, enc);
      },
    );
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
String decodeBinName(List<int> field) {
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
  String _err = '';
  String _fam = '';
  String _srcName = '';
  int _tab = 0;
  bool _busy = false;

  // ---------- فتح الملفات ----------
  Future<void> _openBytes(String name, Uint8List bytes) async {
    final r = BinFile.open(bytes);
    if (!r.ok) {
      setState(() {
        _d = null;
        _srcName = name;
        _fam = r.family;
        _err = r.error ?? '';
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
      final picked = await FilePicker.pickFile(
        dialogTitle: 'اختار ملف قنوات من الموبايل',
        type: FileType.custom,
        allowedExtensions: const ['bin', 'db', 'chl', 'sdx', 'tll'],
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
                            const Icon(Icons.insert_drive_file_rounded, size: 16, color: kGold),
                            const SizedBox(width: 8),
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
                            const Icon(Icons.edit_rounded, size: 13, color: kGold),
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
    final ctl = TextEditingController(text: ch.name);
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('اسم القناة', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: ctl,
          autofocus: true,
          maxLength: 21,
          decoration: const InputDecoration(counterText: '21 حرف على الأكثر'),
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(c).pop(ctl.text), child: const Text('تم')),
        ],
      ),
    );
    if (name == null) return;
    if (d.renameChannel(ch.index, name, radio: ch.radio)) {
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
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
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('تم')),
        ],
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
    if (did) setState(() {});
  }

  // ---------- البناء ----------
  @override
  Widget build(BuildContext context) {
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
                    Pill('تلفزيون ${v.tvN}', on: _tab == 0, onTap: () => setState(() => _tab = 0)),
                    const SizedBox(width: 6),
                    Pill('راديو ${v.radN}', on: _tab == 1, onTap: () => setState(() => _tab = 1)),
                    const SizedBox(width: 6),
                    Pill('ترددات ${v.tps}', on: _tab == 2, onTap: () => setState(() => _tab = 2)),
                    const SizedBox(width: 6),
                    Pill('أقمار ${v.satN}', on: _tab == 3, onTap: () => setState(() => _tab = 3)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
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
                child: const Icon(Icons.insert_drive_file_rounded, size: 17, color: kGold),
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
            Text(v, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: kGold)),
            Text(k, style: const TextStyle(fontSize: 9, color: kMuted)),
          ],
        ),
      );

  Widget _chanRow(BinFile v, BinChannel ch) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Card2(
        onTap: () => _chanSheet(v, ch),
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
            if (ch.fav != 0) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.star_rounded, size: 14, color: kGold)),
            const Icon(Icons.chevron_left_rounded, size: 17, color: kMuted),
          ],
        ),
      ),
    );
  }

  Widget _tpRow(BinFile v, BinTp tp) {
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
                  Text('ترميز ${tp.sym} · ${tp.sat < v.satN ? v.satName(tp.sat) : 'قمر ${tp.sat}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9.5, color: kMuted)),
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
          const SizedBox(width: 8),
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
                    child: const Icon(Icons.edit_document, size: 17, color: kGold),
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
              const Icon(Icons.video_library_rounded, size: 18, color: kGold),
              const SizedBox(width: 9),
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
        const SizedBox(height: 10),
        Card2(
          onTap: _busy ? null : _openPhone,
          child: Row(
            children: [
              const Icon(Icons.folder_open_rounded, size: 18, color: kGold),
              const SizedBox(width: 9),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('افتح من الموبايل', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
                    Text('bin · db · chl · sdx · tll', style: TextStyle(fontSize: 9.5, color: kMuted)),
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
                      Text('${picked.length}', style: const TextStyle(fontSize: 12, color: kGold)),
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
                          label: const Text('شغّل على الموبايل', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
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
                            child: const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.copy_rounded, size: 15, color: kGold)),
                          ),
                          InkWell(
                            onTap: () => _openExternal(url!),
                            child: const Icon(Icons.open_in_new_rounded, size: 15, color: kGold),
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
      if (u != null) _openExternal(u);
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

// ================= الهيكل =================
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  String sec = 'home';

  static const Map<String, (String, String)> _head = {
    'home': ('A2R-SAT', 'الريسيفر كله من الموبايل'),
    'remote': ('الريموت', 'كل زراير الريسيفر في شاشة واحدة'),
    'channels': ('القنوات', 'قايمة الريسيفر · بحث · تعديل'),
    'cleanup': ('تنضيف القنوات', 'مكرر · تسمية · ترتيب'),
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
    WidgetsBinding.instance.addPostFrameCallback((_) => Rx.i.loadSaved());
  }

  void _onSec() {
    if (kSection.value != sec && mounted) setState(() => sec = kSection.value);
  }

  @override
  void dispose() {
    kSection.removeListener(_onSec);
    super.dispose();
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
