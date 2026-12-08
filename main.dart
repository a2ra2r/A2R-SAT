// A2R-SAT — تطبيق الريسيفر لوحده (المرحلة 1: الهيكل + المكتبة + الإعدادات)
// ملف واحد (الـ workflow بينقله لـ lib/main.dart). كل حاجة أوفلاين: مفيش سيرفر، مفيش حساب، مفيش نت.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
class PhaseCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final String tag;
  final List<String> lines;
  const PhaseCard({super.key, required this.icon, required this.title, required this.body, this.tag = 'المرحلة الجاية', this.lines = const []});

  @override
  Widget build(BuildContext context) {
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
                child: Icon(icon, size: 17, color: kGold),
              ),
              const SizedBox(width: 9),
              Expanded(child: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white))),
              Pill(tag, on: true),
            ],
          ),
          const SizedBox(height: 8),
          Text(body, style: const TextStyle(fontSize: 11.5, color: kMuted, height: 1.5)),
          if (lines.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 5, left: 6),
                      child: SizedBox(width: 5, height: 5, child: DecoratedBox(decoration: BoxDecoration(color: kGold, shape: BoxShape.circle))),
                    ),
                    Expanded(child: Text(l, style: const TextStyle(fontSize: 11, color: kMuted, height: 1.4))),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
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
    'channels': ('القنوات', 'لستة من الريسيفر · بحث · مفضلة'),
    'cleanup': ('تنضيف القنوات', 'مكرر · تسمية · ترتيب · ترقيم'),
    'files': ('ملفات القنوات', 'افتح bin وعدّل وصدّر'),
    'library': ('مكتبة الملفات', 'كل الملفات جوه التطبيق · دوّر وافتح'),
    'software': ('السوفتوير', 'ملفات السوفت بالمعالج'),
    'logos': ('اللوجوهات', 'لوجو جنب كل قناة'),
    'sats': ('الأقمار', 'ترددات · زوايا · LNB'),
    'security': ('الأمان والرقابة', 'قفل وكلمة سر'),
    'playback': ('المشاهدة', 'مشغّل جوه التطبيق'),
    'settings': ('الإعدادات', 'المكتبة والتطبيق'),
  };

  @override
  void initState() {
    super.initState();
    sec = kSection.value;
    kSection.addListener(_onSec);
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
      case 'files':
        return const FilesPage();
      case 'library':
        return const LibraryPage();
      case 'software':
        return const SoftwarePage();
      case 'logos':
        return const LogosPage();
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
      ('software', Icons.memory_rounded, 'السوفتوير', 'ملفات المعالجات'),
      ('cleanup', Icons.cleaning_services_rounded, 'تنضيف', 'مكرر وتسمية'),
      ('logos', Icons.image_rounded, 'اللوجوهات', 'لوجو لكل قناة'),
      ('sats', Icons.satellite_alt_rounded, 'الأقمار', 'ترددات وزوايا'),
      ('security', Icons.lock_rounded, 'الأمان', 'قفل وكلمة سر'),
      ('playback', Icons.play_circle_fill_rounded, 'المشاهدة', 'المشغل'),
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
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.92,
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

  static const _moreSections = {'cleanup', 'library', 'software', 'logos', 'sats', 'security', 'playback', 'settings'};

  @override
  Widget build(BuildContext context) {
    final items = <(String, IconData, String)>[
      ('home', Icons.home_rounded, 'الرئيسية'),
      ('channels', Icons.tv_rounded, 'القنوات'),
      ('remote', Icons.settings_remote_rounded, 'الريموت'),
      ('files', Icons.insert_drive_file_rounded, 'الملفات'),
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

// ================= الرئيسية =================
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Widget _libCard(BuildContext context, bool channels) {
    final lib = Library.i;
    final count = channels ? lib.channelCount : lib.firmwareCount;
    final title = channels ? 'ملفات القنوات الجاهزة' : 'السوفتوير';
    final sub = lib.isEmpty
        ? 'المكتبة فاضية · استوردها الأول'
        : channels
            ? '$count ملف · بالموديل والقمر'
            : '$count ملف · ${_groups(lib).length} مجموعات معالج';
    return Card2(
      pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      onTap: () => kSection.value = channels ? 'library' : 'software',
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
            child: Icon(channels ? Icons.video_library_rounded : Icons.memory_rounded, size: 17, color: kGold),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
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

  static Set<String> _groups(Library lib) => {
        for (final f in lib.files)
          if (!f.isChannels && f.chipsetGroup.isNotEmpty) f.chipsetGroup,
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Library.i,
      builder: (context, _) {
        final w = (MediaQuery.of(context).size.width - 28 - 9) / 2;
        final tiles = <(IconData, String, String, String)>[
          (Icons.settings_remote_rounded, 'الريموت', 'كل زراير الريسيفر', 'remote'),
          (Icons.tv_rounded, 'القنوات', 'لستة · بحث · مفضلة', 'channels'),
          (Icons.cleaning_services_rounded, 'تنضيف', 'مكرر وتسمية وترتيب', 'cleanup'),
          (Icons.insert_drive_file_rounded, 'ملفات القنوات', 'افتح bin وعدّل وصدّر', 'files'),
          (Icons.image_rounded, 'اللوجوهات', 'لوجو جنب كل قناة', 'logos'),
          (Icons.satellite_alt_rounded, 'الأقمار', 'ترددات · زوايا · LNB', 'sats'),
          (Icons.lock_rounded, 'الأمان والرقابة', 'قفل وكلمة سر', 'security'),
          (Icons.play_circle_fill_rounded, 'المشاهدة', 'مشغّل جوه التطبيق', 'playback'),
        ];
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
          children: [
            Card2(
              child: Row(
                children: [
                  Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFF7D8595), shape: BoxShape.circle)),
                  const SizedBox(width: 9),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('مش متصل بالريسيفر', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
                        SizedBox(height: 2),
                        Text('الاتصال بالشبكة بيتفتح في المرحلة 2', style: TextStyle(fontSize: 10, color: kMuted)),
                      ],
                    ),
                  ),
                  const Pill('المرحلة 2', on: true),
                ],
              ),
            ),
            const Hdr('المكتبتين'),
            _libCard(context, true),
            const SizedBox(height: 9),
            _libCard(context, false),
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
                    child: Text('كل اللي في التطبيق بيشتغل من غير نت: المكتبة جوه الموبايل، مفيش سيرفر ولا حساب.',
                        style: TextStyle(fontSize: 10.5, color: kMuted, height: 1.4)),
                  ),
                  if (Library.i.isEmpty)
                    TextButton(
                      onPressed: () => kSection.value = 'library',
                      child: const Text('استيراد', style: TextStyle(fontSize: 11.5)),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// ================= الريموت =================
/// أكواد زراير الريسيفر (نفس جدول G-MScreen اللي A2R Home بيستخدمه)
class K {
  static const up = 1, down = 2, left = 3, right = 4, ok = 5, menu = 6, exit = 7;
  static const red = 8, green = 9, yellow = 10, blue = 11;
  static int digit(int n) => 12 + n;
  static const tvRadio = 22, mute = 23, resolution = 24, timer = 26, recall = 29, sat = 30,
      subtitle = 31, epg = 32, fav = 33, teletext = 34, volUp = 35, volDown = 36,
      pageUp = 37, pageDown = 38, find = 39, sleep = 41, power = 42, usb = 43, f1 = 44, f2 = 45,
      audio = 54, pauseLive = 55, info = 57, record = 58, rew = 59, ff = 60, play = 61,
      stop = 62, pause = 63, prev = 64, next = 65, chUp = 69, chDown = 70, home = 82;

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
}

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

class RemotePage extends StatelessWidget {
  const RemotePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: Card2(
            pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFF7D8595), shape: BoxShape.circle)),
                const SizedBox(width: 9),
                const Expanded(
                  child: Text('مفيش ريسيفر متوصل', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
                ),
                const Pill('المرحلة 2', on: true),
              ],
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
            child: RemoteControl(
              onKey: (k) => snack(context, '${K.name(k)}: الريموت بيبعت للريسيفر في المرحلة 2'),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: Text(
            'الأرقام ورا 123 · الباقي (فوليم وتشغيل ومؤقتات والألوان) ورا MORE',
            style: TextStyle(fontSize: 9.5, color: kMuted),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

// ================= صفوف المكتبة (مشتركة بين المكتبة والسوفتوير) =================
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
class SoftwarePage extends StatelessWidget {
  const SoftwarePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Library.i,
      builder: (context, _) {
        final lib = Library.i;
        final fw = lib.files.where((f) => !f.isChannels).toList();
        final groups = <String, List<LibFile>>{};
        for (final f in fw) {
          final g = f.chipsetGroup.isEmpty ? 'من غير مجموعة' : f.chipsetGroup;
          groups.putIfAbsent(g, () => <LibFile>[]).add(f);
        }
        final names = groups.keys.toList()..sort();
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
          children: [
            const PhaseCard(
              icon: Icons.memory_rounded,
              title: 'السوفتوير هنا للتحميل بس',
              body: 'بتشوف ملفات السوفت اللي في مكتبتك، وتفتح أي ملف وتحفظه على الموبايل. الفلاش على الريسيفر مش في المرحلة 1، وهيتفتح في مرحلة لوحده مع نسخة احتياطية قبل أي حاجة.',
              tag: 'تحميل بس',
            ),
            if (fw.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: EmptyCard(
                  icon: Icons.memory_rounded,
                  title: 'مفيش ملفات سوفت',
                  body: 'استورد a2r-sat-firmware.zip من صفحة المكتبة، وهتلاقي الملفات هنا متقسمة بالمعالج.',
                ),
              )
            else ...[
              Hdr('${fw.length} ملف · ${groups.length} مجموعة معالج'),
              for (final g in names)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: Card2(
                      pad: EdgeInsets.zero,
                      child: ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                        childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                        shape: const Border(),
                        collapsedShape: const Border(),
                        iconColor: kGold,
                        collapsedIconColor: kMuted,
                        leading: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(color: kInfo.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)),
                          child: const Icon(Icons.memory_rounded, size: 15, color: kInfo),
                        ),
                        title: Text(g, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
                        subtitle: Text('${groups[g]!.length} ملف', style: const TextStyle(fontSize: 9.5, color: kMuted)),
                        children: [for (final f in groups[g]!) libRow(context, f)],
                      ),
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

// ================= القنوات =================
class ChannelsPage extends StatelessWidget {
  const ChannelsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
      children: [
        const PhaseCard(
          icon: Icons.tv_rounded,
          title: 'لستة القنوات بتيجي من الريسيفر',
          body: 'الشاشة دي هتقرا لستة القنوات من الريسيفر على نفس الشبكة: قمر قمر، فلاتر (تلفزيون / مفضلة / HD / مفتوحة)، بحث بالاسم أو الرقم، وبحث بالصوت. كله متوقف على الاتصال بالشبكة.',
          tag: 'المرحلة 2',
          lines: [
            'بحث تلقائي في الشبكة، وريسيفرات محفوظة بأسماء',
            'تغيير القناة من التطبيق',
            'سجل آخر القنوات',
          ],
        ),
        const SizedBox(height: 10),
        Opacity(
          opacity: 0.5,
          child: IgnorePointer(
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(hintText: 'دوّر باسم القناة أو رقمها', prefixIcon: Icon(Icons.search_rounded, size: 18)),
                ),
                const SizedBox(height: 8),
                const Row(
                  children: [
                    Pill('الكل', on: true),
                    SizedBox(width: 6),
                    Pill('مفضلة'),
                    SizedBox(width: 6),
                    Pill('HD'),
                    SizedBox(width: 6),
                    Pill('مفتوحة'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const EmptyCard(
          icon: Icons.wifi_off_rounded,
          title: 'مفيش قنوات لسه',
          body: 'مفيش اتصال بالريسيفر، فاللستة فاضية. الاتصال والشبكة بيتفتحوا في المرحلة 2.',
        ),
      ],
    );
  }
}

// ================= تنضيف =================
class CleanupPage extends StatelessWidget {
  const CleanupPage({super.key});

  static const _ops = <(IconData, String, String)>[
    (Icons.content_copy_rounded, 'مسح المكرر', 'بيعرف إن «X HD» هو «X» نفسه'),
    (Icons.verified_rounded, 'اختبار القنوات', 'شوف القناة شغالة ولا لأ قبل ما تسيبها'),
    (Icons.family_restroom_rounded, 'قنوات الكبار', 'تجميع القنوات اللي مش عايزها في مكان واحد'),
    (Icons.text_fields_rounded, 'تسمية', 'شيل كلمة · بدّل كلمة · كابيتال · توحيد الطول'),
    (Icons.sort_rounded, 'ترتيب', 'من رقم لرقم، أو أبجدي'),
    (Icons.pin_rounded, 'ترقيم', 'إعادة ترقيم القنوات من غير فراغات'),
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
      children: [
        const PhaseCard(
          icon: Icons.cleaning_services_rounded,
          title: 'التنضيف بيشتغل على لستة الريسيفر',
          body: 'كل عملية بتطلع معاينة للفرق قبل التطبيق، ومفيش أي كتابة على الريسيفر من غير تأكيد ونسخة احتياطية.',
          tag: 'المرحلة 3',
        ),
        const SizedBox(height: 10),
        for (final op in _ops)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Opacity(
              opacity: 0.55,
              child: Card2(
                pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    Icon(op.$1, size: 17, color: kGold),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(op.$2, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
                          const SizedBox(height: 1),
                          Text(op.$3, style: const TextStyle(fontSize: 9.5, color: kMuted)),
                        ],
                      ),
                    ),
                    const Pill('المرحلة 3'),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ================= ملفات القنوات =================
class FilesPage extends StatelessWidget {
  const FilesPage({super.key});

  static const _items = <(IconData, String, String)>[
    (Icons.folder_open_rounded, 'فتح ملف', 'bin · sdx · chl · db · xml · tll · zip'),
    (Icons.edit_rounded, 'تعديل', 'اسم · نقل · ترتيب · مسح · قفل'),
    (Icons.compare_arrows_rounded, 'مقارنة', 'أسامي وترددات ناقصة بين ملفين'),
    (Icons.merge_rounded, 'دمج وتحويل', 'دمج ملفين أو تحويل بين الصيغ'),
    (Icons.save_alt_rounded, 'تصدير', 'ملف جديد باسم جديد، والأصلي ما بيتغيرش'),
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
      children: [
        const PhaseCard(
          icon: Icons.insert_drive_file_rounded,
          title: 'محرر ملفات القنوات',
          body: 'ده الجزء اللي بيقرا ويكتب ملفات القنوات نفسها. الملف مش نص: له بداية db15 وعدّادات وسجلات ثابتة، والأسماء العربية متخزنة بجدول حروف المعالج. عشان كده المحرر بيتبني على اختبار «اقرا واكتب» بايت ببايت قبل أي تعديل.',
          tag: 'المرحلة 4',
          lines: [
            'الملف الأصلي ما بيتغيرش أبداً، كل حفظ بيطلع ملف جديد',
            'معاينة الفرق قبل التصدير',
            'التطبيق على الريسيفر مع خطوات و«كمّل» لو الاتصال اتقطع',
          ],
        ),
        const SizedBox(height: 10),
        for (final it in _items)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Opacity(
              opacity: 0.55,
              child: Card2(
                pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    Icon(it.$1, size: 17, color: kGold),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(it.$2, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
                          const SizedBox(height: 1),
                          Text(it.$3, style: const TextStyle(fontSize: 9.5, color: kMuted)),
                        ],
                      ),
                    ),
                    const Pill('المرحلة 4'),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ================= اللوجوهات =================
class LogosPage extends StatelessWidget {
  const LogosPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
      children: const [
        PhaseCard(
          icon: Icons.image_rounded,
          title: 'لوجو جنب كل قناة',
          body: 'جدول اللوجوهات فيه أكتر من 10 آلاف لوجو. اللوجو بيظهر جنب اسم القناة في لستة القنوات والملفات، مع نسبة تشابه الاسم عشان تعرف اللوجو الصح.',
          tag: 'المرحلة 5',
          lines: ['تنزيل اللوجو مرة واحدة وتخزينه جوه التطبيق', 'نسبة المطابقة للاسم', 'إعداد عرض اللوجو'],
        ),
      ],
    );
  }
}

// ================= الأقمار =================
class SatsPage extends StatelessWidget {
  const SatsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
      children: const [
        PhaseCard(
          icon: Icons.satellite_alt_rounded,
          title: 'أقمار وترددات وضبط الطبق',
          body: 'قايمة الأقمار وتردداتها وإعدادات الـ LNB، وترتيب الأقمار على الريسيفر، وضبط الطبق إما بشريط الإشارة على التلفزيون أو بحساب البوصلة والزاوية والميل من مكانك.',
          tag: 'المرحلة 5',
          lines: ['قايمة الأقمار وتفاصيل كل قمر', 'الترددات وضبط LNB', 'ضبط الطبق بالبوصلة أو بشريط الإشارة'],
        ),
      ],
    );
  }
}

// ================= الأمان =================
class SecurityPage extends StatelessWidget {
  const SecurityPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
      children: const [
        PhaseCard(
          icon: Icons.lock_rounded,
          title: 'قفل القنوات والقايمة',
          body: 'قفل قنوات معينة بكلمة سر، قفل القايمة كلها، تغيير باسورد الريسيفر، ومسح قنوات بتأكيدين. كله بيتنفذ على الريسيفر نفسه.',
          tag: 'المرحلة 5',
          lines: ['قفل قنوات وقفل قايمة', 'تغيير باسورد الريسيفر', 'مسح بتأكيدين'],
        ),
      ],
    );
  }
}

// ================= المشاهدة =================
class PlaybackPage extends StatelessWidget {
  const PlaybackPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
      children: const [
        PhaseCard(
          icon: Icons.play_circle_fill_rounded,
          title: 'المشاهدة جوه التطبيق',
          body: 'مشغل جوه التطبيق بيشغّل القناة اللي على الريسيفر، مع خيار مشغل خارجي، وصوت خارجي من النت فوق صورة الريسيفر، ومؤقت نوم ومؤقتات تسجيل.',
          tag: 'المرحلة 5',
          lines: ['مشغل جوه التطبيق', 'مشغل خارجي', 'مؤقت نوم ومؤقتات تسجيل'],
        ),
      ],
    );
  }
}

// ================= الإعدادات =================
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
