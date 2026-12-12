import 'dart:convert';
import 'dart:io' show gzip;

/// Funções puras de sincronização (compressão e impressão digital dos
/// dados), separadas do state.dart para poderem ser testadas sem
/// importar os plugins do app inteiro.

/// Compacta o mapa de dados (JSON + gzip + base64) para caber no limite de
/// 1 MB por documento do Firestore (o texto repetitivo encolhe ~8x).
String comprimirJson(Map<String, dynamic> m) =>
    base64Encode(gzip.encode(utf8.encode(jsonEncode(m))));

Map<String, dynamic> descomprimirJson(String z) => Map<String, dynamic>.from(
    jsonDecode(utf8.decode(gzip.decode(base64Decode(z)))) as Map);

/// "Impressão digital" dos dados: muda quando o usuário altera algo.
/// Ignora o carimbo de hora e campos que mudam sozinhos (passos e XP).
String impressaoDados(Map<String, dynamic> m) {
  final c = Map<String, dynamic>.from(m)
    ..remove('atualizado_em')
    ..remove('passos')
    ..remove('xp');
  var h = 0x811c9dc5;
  for (final b in utf8.encode(jsonEncode(c))) {
    h ^= b;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  return h.toRadixString(16);
}

