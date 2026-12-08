// Renders the Play Store phone screenshots. Not part of the app's test suite:
// play-store/tools/make-screenshots.sh copies this file into a scratch copy of
// the app that behaves like an Android phone (see patch_for_android.py) and
// runs it there.
//
// Every screen is the app's real widget, driven by the real session server.
// A guest (the other device) is played by a plain HTTP client, so what the
// screens show - the guest's name, download progress, the approval sheet,
// received files - comes from real traffic, not from mock-up widgets.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geniustransfer/l10n/app_localizations.dart';
import 'package:geniustransfer/platform/host_platform.dart';
import 'package:geniustransfer/settings.dart';
import 'package:geniustransfer/ui/home_screen.dart';
import 'package:geniustransfer/ui/send_screen.dart';
import 'package:geniustransfer/ui/session_screen.dart';
import 'package:geniustransfer/ui/settings_screen.dart';
import 'package:geniustransfer/ui/theme.dart';
import 'package:transfer_server/transfer_server.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:wakelock_plus_platform_interface/wakelock_plus_platform_interface.dart';

/// 1080 x 1920 px (the 9:16 size Play recommends) at 2.628x: 411 x 731 dp, the
/// size of a common phone (Pixel 2, Nexus 5X).
const _ratio = 1080 / 411;
const _physical = Size(1080, 1920);
const _statusBar = 24.0;
const _navBar = 18.0;

const _iPhoneSafari =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_6 like Mac OS X) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) Version/18.6 Mobile/15E148 Safari/604.1';
const _macChrome =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

final _boundary = GlobalKey();
late final Directory _scratch;
late final String _out;
final _platform = HostPlatform();

// Run one scene per `flutter test --plain-name <scene>` (make-screenshots.sh
// does): a session's clean-up outlives its test, and the next session waits
// for it, which a finished test can no longer pump.
void main() {
  setUpAll(() async {
    _out = Platform.environment['GT_SHOTS_OUT'] ?? '/tmp/gt_shots';
    Directory(_out).createSync(recursive: true);
    _scratch = Directory.systemTemp.createTempSync('gt_shots');
    await _loadFonts();
    HttpOverrides.global = null; // flutter_test blocks real HTTP by default
    wakelockPlusPlatformInstance = _NoWakelock();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('geniustransfer/host'),
            _hostChannel);
  });

  tearDownAll(() => _scratch.deleteSync(recursive: true));

  testWidgets('01-home', (t) async {
    await _show(t, null);
    await _push(t, HomeScreen(platform: _platform, settings: AppSettings.forTest()),
        asRoot: true);
    await _pump(t, 300);
    await _shot(t, '01-home');
    await _end(t);
  });

  testWidgets('02-choose-files', (t) async {
    await _show(t, null);
    final files = [
      _picked('IMG_4821.HEIC', 3200000),
      _picked('Summer trip.mp4', 148000000),
      _picked('Contract signed.pdf', 1100000),
      _picked('Project backup.zip', 86400000),
      _picked('Voice memo.m4a', 2400000),
    ];
    await _push(t, SendScreen(platform: _platform, shared: files));
    await _pump(t, 300);
    await _shot(t, '02-choose-files');
    await _end(t);
  });

  testWidgets('03-scan-code', (t) async {
    await _show(t, null);
    await _push(t, SessionScreen(files: await _shared(t, _sendSet), platform: _platform));
    await _waitForCode(t);
    await _shot(t, '03-scan-code');
    await _end(t);
  });

  testWidgets('04-sending', (t) async {
    await _show(t, null);
    final files = await _shared(t, _sendSet);
    await _push(t, SessionScreen(files: files, platform: _platform));
    await _waitForCode(t);
    final base = _guestBase(t);

    final client = HttpClient();
    StreamSubscription<List<int>>? hold;
    await _guest(t, () async {
      await _get(client, base, ua: _iPhoneSafari).then((r) => r.drain<void>());
      // The first file is downloaded completely...
      await _get(client, base.resolve('f/0'), ua: _iPhoneSafari)
          .then((r) => r.drain<void>());
      // ...and the video is more than half way: the first part, then the rest
      // requested and left waiting, as a player or a slow link would.
      final length = _sendSet[1].size;
      final cut = (length * 0.55).floor();
      await _get(client, base.resolve('f/1'),
              ua: _iPhoneSafari, range: 'bytes=0-${cut - 1}')
          .then((r) => r.drain<void>());
      final rest = await _get(client, base.resolve('f/1'),
          ua: _iPhoneSafari, range: 'bytes=$cut-');
      hold = rest.listen((_) {})..pause();
    });
    await _waitFor(t, () => find.textContaining('Sending Summer trip').evaluate().isNotEmpty,
        'the sending status');
    await _pump(t, 700); // let the progress events settle
    await t.drag(find.byType(ListView).first, const Offset(0, -330));
    await _pump(t, 300);
    await _shot(t, '04-sending');
    await _guest(t, () async => hold?.cancel());
    client.close(force: true);
    await _end(t);
  });

  testWidgets('05-receive-approval', (t) async {
    await _show(t, null);
    await _push(t, _receive());
    await _waitForCode(t);
    final base = _guestBase(t);
    final client = HttpClient();
    await _guest(t, () async {
      await _get(client, base, ua: _macChrome).then((r) => r.drain<void>());
      await _offer(client, base, _incoming, ua: _macChrome);
    });
    await _waitFor(t, () => find.text('Accept').evaluate().isNotEmpty, 'the approval sheet');
    await _pump(t, 600);
    await _shot(t, '05-receive-approval');
    // Close the sheet before the screen goes away (it would otherwise look up
    // its Navigator while the tree is being torn down).
    await t.tap(find.text('Decline'));
    await _pump(t, 600);
    client.close(force: true);
    await _end(t);
  });

  testWidgets('06-files-received', (t) async {
    await _show(t, null);
    await _push(t, _receive());
    await _waitForCode(t);
    final base = _guestBase(t);
    final client = HttpClient();
    late String batch;
    await _guest(t, () async {
      await _get(client, base, ua: _macChrome).then((r) => r.drain<void>());
      batch = await _offer(client, base, _incoming, ua: _macChrome);
    });
    await _waitFor(t, () => find.text('Accept').evaluate().isNotEmpty, 'the approval sheet');
    await _pump(t, 400);
    await t.tap(find.text('Accept'));
    await _pump(t, 400);
    await _guest(t, () async {
      for (var i = 0; i < _incoming.length; i++) {
        final f = _incoming[i];
        final req = await client.postUrl(base.resolve('u/$batch/$i'));
        req.headers
          ..set(HttpHeaders.userAgentHeader, _macChrome)
          ..set(HttpHeaders.contentTypeHeader, 'application/octet-stream')
          ..set(HttpHeaders.contentLengthHeader, '${f.size}');
        req.add(Uint8List(f.size));
        await (await req.close()).drain<void>();
      }
    });
    await _waitFor(t, () => find.text('Open').evaluate().length == _incoming.length,
        'the received files');
    await _pump(t, 500);
    await t.drag(find.byType(ListView).first, const Offset(0, -470));
    await _pump(t, 5000); // let the "files received" snackbar go
    await _shot(t, '06-files-received');
    client.close(force: true);
    await _end(t);
  });

  testWidgets('07-hotspot', (t) async {
    await _show(t, null);
    await _push(
        t,
        SessionScreen(
            files: await _shared(t, _sendSet), platform: _platform, startHotspot: true));
    await _waitFor(t, () => find.textContaining('Step 1 of 2').evaluate().isNotEmpty,
        'the hotspot code');
    await _pump(t, 300);
    await _shot(t, '07-hotspot');
    await _end(t);
  });

  testWidgets('08-privacy-settings', (t) async {
    await _show(t, null, dark: true);
    await _push(
        t,
        SettingsScreen(
            settings: AppSettings.forTest(requirePin: true), platform: _platform));
    await _pump(t, 400);
    await _shot(t, '08-privacy-settings');
    await _end(t);
  });
}

// ---------------------------------------------------------------------------
// What the guest does

class _Fixture {
  const _Fixture(this.name, this.size, this.type);
  final String name;
  final int size;
  final String type;
}

const _sendSet = [
  _Fixture('IMG_4821.HEIC', 3200000, 'image/heic'),
  _Fixture('Summer trip.mp4', 24000000, 'video/mp4'),
  _Fixture('Contract signed.pdf', 1100000, 'application/pdf'),
  _Fixture('Project backup.zip', 12400000, 'application/zip'),
];

const _incoming = [
  _Fixture('IMG_2318.HEIC', 2600000, 'image/heic'),
  _Fixture('Birthday.mp4', 8200000, 'video/mp4'),
  _Fixture('Boarding pass.pdf', 900000, 'application/pdf'),
];

Future<HttpClientResponse> _get(HttpClient client, Uri url,
    {required String ua, String? range}) async {
  final req = await client.getUrl(url);
  req.headers.set(HttpHeaders.userAgentHeader, ua);
  if (range != null) req.headers.set(HttpHeaders.rangeHeader, range);
  return req.close();
}

/// A guest's offer to send [files]; returns the batch id.
Future<String> _offer(HttpClient client, Uri base, List<_Fixture> files,
    {required String ua}) async {
  final req = await client.postUrl(base.resolve('offer'));
  req.headers
    ..set(HttpHeaders.userAgentHeader, ua)
    ..set(HttpHeaders.contentTypeHeader, 'application/json');
  req.add(utf8.encode(jsonEncode({
    'files': [
      for (final f in files) {'name': f.name, 'size': f.size, 'type': f.type},
    ],
  })));
  final res = await req.close();
  final body = await utf8.decodeStream(res);
  return (jsonDecode(body) as Map<String, dynamic>)['id'] as String;
}

/// Runs [body] as the other device. It runs in the real zone, next to the app
/// being pumped: the session server lives in the test's fake zone and only
/// answers while the test pumps.
Future<void> _guest(WidgetTester t, Future<void> Function() body) async {
  var done = false;
  Object? error;
  StackTrace? trace;
  Zone.root.run(() => body().then((_) => done = true, onError: (Object e, StackTrace st) {
        error = e;
        trace = st;
        done = true;
      }));
  await _waitFor(t, () => done, 'the other device', maxMs: 120000);
  if (error != null) Error.throwWithStackTrace(error!, trace!);
}

/// The session's address as the guest would reach it (the screens show
/// 192.168.1.23; the harness reaches the same server on loopback).
Uri _guestBase(WidgetTester t) {
  final shown = t
      .widgetList<SelectableText>(find.byType(SelectableText))
      .map((w) => w.data)
      .whereType<String>()
      .firstWhere((s) => s.startsWith('http'));
  final u = Uri.parse(shown);
  return Uri(scheme: u.scheme, host: '127.0.0.1', port: u.port, path: u.path);
}

// ---------------------------------------------------------------------------
// Files

/// Sparse files: they have the right name and size and cost no disk.
File _fixture(_Fixture f) {
  final file = File('${_scratch.createTempSync('f').path}/${f.name}');
  final raf = file.openSync(mode: FileMode.write)
    ..setPositionSync(f.size - 1)
    ..writeByteSync(0)
    ..closeSync();
  assert(raf.hashCode != 0);
  return file;
}

AndroidPickedFile _picked(String name, int size) => AndroidPickedFile.fromMap(
    {'name': name, 'size': size, 'path': _fixture(_Fixture(name, size, '')).path});

Future<List<SharedFile>> _shared(WidgetTester t, List<_Fixture> set) async =>
    (await t.runAsync(() async => [
          for (final f in set)
            await LocalSharedFile.fromPath(_fixture(f).path, name: f.name),
        ]))!;

SessionScreen _receive() => SessionScreen.receive(
      platform: _platform,
      settings: AppSettings.forTest(),
      stagingDir: Directory('${_scratch.path}/staging')..createSync(),
    );

// ---------------------------------------------------------------------------
// The phone around the app

Future<void> _show(WidgetTester t, Widget? home, {bool dark = false}) async {
  t.view
    ..physicalSize = _physical
    ..devicePixelRatio = _ratio;
  addTearDown(t.view.reset);
  t.platformDispatcher.platformBrightnessTestValue =
      dark ? Brightness.dark : Brightness.light;
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  await t.pumpWidget(RepaintBoundary(
    key: _boundary,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        const pad = EdgeInsets.only(top: _statusBar, bottom: _navBar);
        final ink = Theme.of(context).colorScheme.onSurface;
        return Stack(children: [
          MediaQuery(
              data: mq.copyWith(padding: pad, viewPadding: pad), child: child!),
          Positioned(top: 0, left: 0, right: 0, child: _StatusBar(color: ink)),
          Positioned(
            bottom: 5,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 104,
                height: 4,
                decoration: BoxDecoration(
                    color: ink.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
          ),
        ]);
      },
      home: home ?? const Scaffold(),
    ),
  ));
  await t.pump();
}

/// Opens [screen] as the app does: on top of the Home screen.
Future<void> _push(WidgetTester t, Widget screen, {bool asRoot = false}) async {
  final navigator = t.state<NavigatorState>(find.byType(Navigator).first);
  if (asRoot) {
    unawaited(navigator.pushReplacement(MaterialPageRoute<void>(builder: (_) => screen)));
  } else {
    unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => screen)));
  }
  await _pump(t, 500);
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle(
      style: TextStyle(
          fontFamily: 'Roboto',
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          decoration: TextDecoration.none),
      child: SizedBox(
      height: _statusBar,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(children: [
          const Text('10:24'),
          const Spacer(),
          Icon(Icons.wifi_rounded, size: 14, color: color),
          const SizedBox(width: 5),
          Icon(Icons.signal_cellular_alt_rounded, size: 14, color: color),
          const SizedBox(width: 5),
          Icon(Icons.battery_5_bar_rounded, size: 14, color: color),
        ]),
      ),
    ));
  }
}

// ---------------------------------------------------------------------------
// Plumbing

Future<void> _pump(WidgetTester t, int ms) async {
  for (var spent = 0; spent < ms; spent += 25) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await t.pump(const Duration(milliseconds: 25));
  }
}

Future<void> _waitFor(WidgetTester t, bool Function() done, String what,
    {int maxMs = 30000}) async {
  var spent = 0;
  while (!done()) {
    if (spent >= maxMs) throw TestFailure('Timed out waiting for $what.');
    await _pump(t, 50);
    spent += 50;
  }
}

Future<void> _waitForCode(WidgetTester t) async {
  await _waitFor(
      t,
      () =>
          find.text('Scan this with the other phone').evaluate().isNotEmpty &&
          find.byType(CircularProgressIndicator).evaluate().isEmpty,
      'the QR code');
  await _pump(t, 300);
}

Future<void> _shot(WidgetTester t, String name) async {
  await t.pump();
  final boundary =
      t.renderObject<RenderRepaintBoundary>(find.byKey(_boundary));
  final bytes = await t.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: _ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  File('$_out/$name.png').writeAsBytesSync(bytes!);
}

/// Closes the screen and lets the session stop (server, service, files).
Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  // Stopping a session waits for its server; the next test's session waits for
  // this one, so do not leave before it is done.
  await _pump(t, 3000);
}

class _NoWakelock extends WakelockPlusPlatformInterface {
  bool _on = false;

  @override
  Future<void> toggle({required bool enable}) async => _on = enable;

  @override
  Future<bool> get enabled async => _on;
}

/// The native (Kotlin) side, answering as a phone would.
Future<Object?> _hostChannel(MethodCall call) async {
  final args = call.arguments is Map ? call.arguments as Map : const {};
  switch (call.method) {
    case 'takeSharedFiles':
      return <Object?>[];
    case 'freeBytes':
      return 40 * 1000 * 1000 * 1000;
    case 'startHotspot':
      return {'ssid': 'DIRECT-GT-7K2Q', 'password': 'f3Kq9Zt2LmV8'};
    case 'deliverFile':
      final name = args['name'] as String;
      final mime = (args['mime'] as String?) ?? '';
      final folder = mime.startsWith('image/')
          ? 'Pictures'
          : mime.startsWith('video/')
              ? 'Movies'
              : 'Download';
      return {
        'name': name,
        'location': '$folder/GeniusTransfer',
        'uri': 'content://media/external/file/${name.hashCode & 0xffff}',
      };
  }
  return null;
}

Future<void> _loadFonts() async {
  final sdk = Platform.environment['FLUTTER_ROOT'] ?? '/opt/fl/flutter';
  final dir = '$sdk/bin/cache/artifacts/material_fonts';
  Future<void> family(String name, Iterable<String> paths) async {
    final loader = FontLoader(name);
    for (final p in paths) {
      final f = File(p);
      if (f.existsSync()) {
        loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await loader.load();
  }

  await family('Roboto', [
    for (final w in ['Light', 'Regular', 'Medium', 'Bold']) '$dir/Roboto-$w.ttf',
  ]);
  await family('MaterialIcons', ['$dir/MaterialIcons-Regular.otf']);
  // The address is set in "monospace"; use a monospace face if there is one.
  await family('monospace', [
    '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf',
    '/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf',
  ]);
}
