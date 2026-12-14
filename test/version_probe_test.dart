import 'dart:io';

import 'package:dv_max_easy/features/settings/infrastructure/process_version_probe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ffmpeg-style -version is used when --version exits with an error', () async {
    final directory = await Directory.systemTemp.createTemp('dv-max-version');
    addTearDown(() => directory.delete(recursive: true));
    final script = File('${directory.path}/ffmpeg');
    await script.writeAsString('''
#!/bin/sh
if [ "\$1" = "--version" ]; then
  echo "Unrecognized option '--version'." >&2
  exit 8
fi
if [ "\$1" = "-version" ]; then
  echo "ffmpeg version 9.0.2"
  exit 0
fi
exit 1
''');
    await Process.run('chmod', ['+x', script.path]);

    final version = await ProcessVersionProbe().readVersion(script.path);

    expect(version, 'ffmpeg version 9.0.2');
  });

  test('yt-dlp-style --version is enough', () async {
    final directory = await Directory.systemTemp.createTemp('dv-max-version');
    addTearDown(() => directory.delete(recursive: true));
    final script = File('${directory.path}/yt-dlp');
    await script.writeAsString('''
#!/bin/sh
if [ "\$1" = "--version" ]; then
  echo "2026.08.19"
  exit 0
fi
echo "should-not-run"
exit 1
''');
    await Process.run('chmod', ['+x', script.path]);

    final version = await ProcessVersionProbe().readVersion(script.path);

    expect(version, '2026.08.19');
  });

  test('ffmpeg-style version on stderr is accepted', () async {
    final directory = await Directory.systemTemp.createTemp('dv-max-version');
    addTearDown(() => directory.delete(recursive: true));
    final script = File('${directory.path}/ffmpeg');
    await script.writeAsString('''
#!/bin/sh
if [ "\$1" = "--version" ]; then
  echo "Unrecognized option '--version'." >&2
  exit 8
fi
if [ "\$1" = "-version" ]; then
  echo "ffmpeg version 7.1-full_build" >&2
  exit 0
fi
exit 1
''');
    await Process.run('chmod', ['+x', script.path]);

    final version = await ProcessVersionProbe().readVersion(script.path);

    expect(version, 'ffmpeg version 7.1-full_build');
  });

  test('stderr larger than a pipe still yields the stdout version', () async {
    final directory = await Directory.systemTemp.createTemp('dv-max-version');
    addTearDown(() => directory.delete(recursive: true));
    final script = File('${directory.path}/yt-dlp');
    await script.writeAsString('''
#!/bin/sh
if [ "\$1" = "--version" ]; then
  dd if=/dev/zero bs=1024 count=80 2>/dev/null | tr '\\0' 'x' >&2
  echo "2026.08.19"
  exit 0
fi
exit 1
''');
    await Process.run('chmod', ['+x', script.path]);

    final version = await ProcessVersionProbe().readVersion(script.path);

    expect(version, '2026.08.19');
  });

  test('a non-utf8 byte later in the output keeps the version line', () async {
    final directory = await Directory.systemTemp.createTemp('dv-max-version');
    addTearDown(() => directory.delete(recursive: true));
    final script = File('${directory.path}/yt-dlp');
    await script.writeAsString(r'''
#!/bin/sh
if [ "$1" = "--version" ]; then
  printf '2026.08.19\n\377\n'
  exit 0
fi
exit 1
''');
    await Process.run('chmod', ['+x', script.path]);

    final version = await ProcessVersionProbe().readVersion(script.path);

    expect(version, '2026.08.19');
  });
}
