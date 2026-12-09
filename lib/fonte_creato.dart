import 'dart:convert';
import 'package:flutter/services.dart';

/// Creato Display (Thin/Light/Regular/Medium/Bold) carregada em runtime.
///
/// As fontes sao versionadas como .b64 (o snapshot-push so leva UTF-8) em
/// assets/videos/CreatoDisplay-<peso>.otf.mp4.b64 — mesmo padrao dos videos
/// locais. Declarar no pubspec em `fonts:` nao funciona: o `flutter pub get`
/// valida os arquivos antes do passo de decode do workflow e o build falha.
/// Aqui lemos o .b64 do bundle, decodificamos e registramos a familia
/// 'CreatoDisplay'; o motor escolhe o peso pelos metadados de cada arquivo
/// (w600/w800 usam o peso mais proximo: Medium/Bold).
Future<void> carregarFonteCreato() async {
  try {
    final loader = FontLoader('CreatoDisplay');
    for (final peso in ['Thin', 'Light', 'Regular', 'Medium', 'Bold']) {
      final b64 = await rootBundle
          .loadString('assets/videos/CreatoDisplay-$peso.otf.mp4.b64');
      final bytes = base64Decode(b64.trim());
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  } catch (_) {
    // Sem a fonte o app cai para a fonte padrao; nunca trava a abertura.
  }
}
