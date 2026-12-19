import 'dart:convert';
import 'dart:io';

/// One-command release APK builder for SpendSmart.
///
/// Bakes the git-ignored `supabase.env` (SUPABASE_URL + SUPABASE_ANON_KEY)
/// into the app via --dart-define-from-file. Without those values an APK
/// only runs in local demo mode and "Continue with Google" answers
/// "Google sign-in is unavailable because this build has no Supabase
/// settings" — which is what a bare `flutter build apk` or Android Studio's
/// Run button produces, because neither passes the values.
///
/// Usage (from the project root):
///
///     dart run tool/build_apk.dart            # arm64 + armv7 + x86_64 APKs
///     dart run tool/build_apk.dart arm64      # only the modern-phone APK
///     dart run tool/build_apk.dart install    # build arm64, then adb install
///
/// Always release + one APK per CPU architecture: a debug or "fat" APK
/// bundles the engine for every architecture (the debug one alone is
/// ~127 MB) and runs far slower than release.
///
/// Output: build/app/outputs/flutter-apk/app-<abi>-release.apk (or the
/// apk/release folder for a multi-architecture build) — install
/// app-arm64-v8a-release.apk on a real phone.
const _envFile = 'supabase.env';
const _apkDir = 'build/app/outputs/apk/release';
const _requiredKeys = ['SUPABASE_URL', 'SUPABASE_ANON_KEY'];

Future<void> main(List<String> args) async {
  const usage = 'usage: dart run tool/build_apk.dart [arm64|install]';
  final known = {'arm64', 'install'};
  if (args.any((a) => !known.contains(a))) {
    stderr.writeln(usage);
    exit(64);
  }
  final install = args.contains('install');
  final arm64Only = args.contains('arm64') || install;

  final root = _projectRoot();
  final env = File('${root.path}/$_envFile');
  if (!env.existsSync()) {
    _fail(
      '$_envFile is missing. Copy supabase.env.example to $_envFile and fill '
      'in the project URL and publishable key (Supabase Dashboard -> '
      'Project Settings -> API).',
    );
  }
  final values = _parse(env.readAsStringSync());
  for (final key in _requiredKeys) {
    final value = values[key];
    if (value == null || value.isEmpty || value.startsWith('YOUR_')) {
      _fail('$_envFile has no real $key — it still holds the placeholder '
          'from supabase.env.example.');
    }
  }
  stdout.writeln('Supabase: ${values['SUPABASE_URL']} (publishable key set)');

  final buildArgs = [
    'build',
    'apk',
    '--release',
    '--split-per-abi',
    '--dart-define-from-file=$_envFile',
    if (arm64Only) '--target-platform=android-arm64',
  ];
  // Windows has no flutter binary, only flutter.bat, which must be run
  // through the command interpreter.
  final command = Platform.isWindows ? 'cmd.exe' : 'flutter';
  final commandArgs = Platform.isWindows ? ['/c', 'flutter', ...buildArgs] : buildArgs;

  // Flutter drops the APKs in one of two folders (flutter-apk for a single
  // architecture, apk/release for several), so both are inspected.
  final before = _releaseApks(root);
  final started = DateTime.now();

  stdout.writeln('\n> flutter ${buildArgs.join(' ')}\n');
  final build = await Process.start(
    command,
    commandArgs,
    workingDirectory: root.path,
    mode: ProcessStartMode.inheritStdio,
  );
  final buildExit = await build.exitCode;
  if (buildExit != 0) exit(buildExit);

  // A release APK this run did not produce is from an older build with
  // different settings (typically without the Supabase values) — installing
  // it would bring the old problem back, so it is removed. Debug APKs are
  // left alone.
  for (final old in before) {
    if (!old.existsSync() || !old.lastModifiedSync().isBefore(started)) continue;
    old.deleteSync();
    stdout.writeln('Removed stale release APK from a previous build: '
        '${_relative(old, root)}');
  }

  final produced = _releaseApks(root)
      .where((f) => !f.lastModifiedSync().isBefore(started))
      // The same APK can exist in both folders; name one path per file.
      .fold(<String, File>{}, (unique, file) {
        final name = _relative(file, root).split('/').last;
        final current = unique[name];
        if (current == null ||
            current.path.contains('${Platform.pathSeparator}apk${Platform.pathSeparator}')) {
          unique[name] = file;
        }
        return unique;
      })
      .values.toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  if (produced.isEmpty) {
    _fail('the build reported success but no release APK was found.');
  }
  stdout.writeln('\nDone. Release APKs:');
  for (final apk in produced) {
    final mb = (apk.lengthSync() / 1e6).toStringAsFixed(1);
    stdout.writeln('  ${_relative(apk, root)}  ($mb MB)');
  }
  final phone = produced
      .where((f) => _relative(f, root).contains('arm64-v8a'))
      .firstOrNull;
  if (phone == null) return;
  if (!install) {
    stdout.writeln(
        '\nInstall on a phone:\n  adb install -r ${_relative(phone, root)}');
    return;
  }

  final adb = await _adb(root);
  if (adb == null) {
    _fail('adb was not found — install Android platform-tools or open the '
        'project once in Android Studio, then run with a phone connected.');
  }
  final adbRun = await Process.start(
    adb,
    ['install', '-r', phone.path],
    workingDirectory: root.path,
    mode: ProcessStartMode.inheritStdio,
  );
  exit(await adbRun.exitCode);
}

/// Every release APK in Flutter's two output folders.
List<File> _releaseApks(Directory root) => [
      for (final dir in ['build/app/outputs/flutter-apk', _apkDir])
        if (Directory('${root.path}/$dir').existsSync())
          ...Directory('${root.path}/$dir')
              .listSync()
              .whereType<File>()
              .where((f) => f.path.endsWith('-release.apk')),
    ];

/// The project root: the parent of this script's `tool/` folder.
Directory _projectRoot() {
  final script = Platform.script;
  if (script.scheme == 'file') {
    return File.fromUri(script).parent.parent;
  }
  return Directory.current;
}

/// Reads the build-time values from a KEY=VALUE file (`#` starts a comment).
Map<String, String> _parse(String source) {
  final values = <String, String>{};
  for (final line in const LineSplitter().convert(source)) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    final eq = trimmed.indexOf('=');
    if (eq <= 0) continue;
    values[trimmed.substring(0, eq).trim()] =
        trimmed.substring(eq + 1).trim();
  }
  return values;
}

/// The adb executable: on PATH, or in the Android SDK that Android Studio
/// recorded in android/local.properties.
Future<String?> _adb(Directory root) async {
  try {
    final probe = await Process.run(
      Platform.isWindows ? 'where' : 'which',
      ['adb'],
      workingDirectory: root.path,
    );
    if (probe.exitCode == 0 && (probe.stdout as String).trim().isNotEmpty) {
      return 'adb';
    }
  } on ProcessException {
    // Not on PATH — try the SDK below.
  }
  final props = File('${root.path}/android/local.properties');
  if (!props.existsSync()) return null;
  for (final line in const LineSplitter().convert(props.readAsStringSync())) {
    if (!line.startsWith('sdk.dir=')) continue;
    final sdk = _unescapeJavaProperty(line.substring('sdk.dir='.length).trim());
    if (sdk.isEmpty) return null;
    final exe = Platform.isWindows ? 'adb.exe' : 'adb';
    final candidate = '$sdk${Platform.pathSeparator}platform-tools'
        '${Platform.pathSeparator}$exe';
    return File(candidate).existsSync() ? candidate : null;
  }
  return null;
}

/// `sdk.dir` is stored in Java Properties form (`\\` for a backslash, `\:`
/// for a colon).
String _unescapeJavaProperty(String raw) => raw
    .replaceAll(r'\:', ':')
    .replaceAll(r'\\', r'\');

String _relative(File file, Directory root) =>
    file.path.substring(root.path.length + 1).replaceAll('\\', '/');

Never _fail(String message) {
  stderr.writeln('build_apk: $message');
  exit(1);
}
