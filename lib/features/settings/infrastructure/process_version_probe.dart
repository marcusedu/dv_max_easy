import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dv_max_easy/features/settings/domain/settings_ports.dart';

/// yt-dlp responde a `--version`. O ffmpeg recusa esse argumento e só
/// imprime a versão com `-version`, às vezes só no stderr.
///
/// Os dois canais são lidos enquanto o processo roda. No Windows o
/// pipe é curto: sem leitor, o processo trava e a sonda devolve vazio.
/// O yt-dlp.exe ainda se extrai a cada abertura e, com o antivírus,
/// passa dos 5s — a sonda antiga matava o processo antes da resposta.
final class ProcessVersionProbe implements VersionProbe {
  static const _timeout = Duration(seconds: 30);

  @override
  Future<String?> readVersion(String executable) async {
    final gnu = await _once(executable, '--version');
    if (gnu != null) {
      return gnu;
    }
    return _once(executable, '-version');
  }

  Future<String?> _once(String executable, String flag) async {
    Process? process;
    try {
      process = await Process.start(executable, [flag]);
      final stdout = _collect(process.stdout);
      final stderr = _collect(process.stderr);
      unawaited(_closeStdin(process.stdin));
      final code = await process.exitCode.timeout(
        _timeout,
        onTimeout: () {
          process?.kill();
          return -1;
        },
      );
      final out = await stdout.timeout(_timeout, onTimeout: () => '');
      final err = await stderr.timeout(_timeout, onTimeout: () => '');
      if (code != 0) {
        return null;
      }
      return _firstLine(out) ?? _firstLine(err);
    } on Object {
      process?.kill();
      return null;
    }
  }

  Future<String> _collect(Stream<List<int>> stream) async {
    final bytes = <int>[];
    await for (final chunk in stream) {
      bytes.addAll(chunk);
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  Future<void> _closeStdin(IOSink stdin) async {
    try {
      await stdin.close();
    } on Object {
      // O processo pode ter fechado o canal antes da sonda.
    }
  }

  String? _firstLine(String text) {
    for (final line in const LineSplitter().convert(text)) {
      final trimmed = line.trim();
      if (trimmed.isNotEmpty) {
        return trimmed;
      }
    }
    return null;
  }
}
