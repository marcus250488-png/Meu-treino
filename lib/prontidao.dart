/// Check-in diário de prontidão: como o corpo acordou hoje.
///
/// O fator de prontidão (0,80 a 1,00) escala a carga sugerida do dia
/// (sugestão do 1RM) e alimenta o Coach IA. É só uma orientação: o treino
/// continua igual se o usuário ignorar.
class ProntidaoCheckin {
  final String data; // chaveData do dia
  final int humor; // 1..5
  final int energia; // 1..5
  final int sono; // 1..5
  final String dor; // 'nenhuma' | 'leve' | 'moderada' | 'forte'
  const ProntidaoCheckin({
    required this.data,
    required this.humor,
    required this.energia,
    required this.sono,
    required this.dor,
  });

  Map<String, dynamic> toJson() => {
        'data': data,
        'humor': humor,
        'energia': energia,
        'sono': sono,
        'dor': dor,
      };

  factory ProntidaoCheckin.fromJson(Map<String, dynamic> j) =>
      ProntidaoCheckin(
        data: '${j['data'] ?? ''}',
        humor: (j['humor'] as num?)?.toInt() ?? 3,
        energia: (j['energia'] as num?)?.toInt() ?? 3,
        sono: (j['sono'] as num?)?.toInt() ?? 3,
        dor: '${j['dor'] ?? 'nenhuma'}',
      );
}

/// Fator de prontidão: 1,00 = dia cheio; cai conforme energia, sono,
/// dor e humor. Limitado a 0,80 para nunca sugerir uma carga irreal.
double fatorProntidao(ProntidaoCheckin c) {
  var f = 1.0;
  if (c.energia <= 2) {
    f -= 0.10;
  } else if (c.energia == 3) {
    f -= 0.03;
  }
  if (c.sono <= 2) f -= 0.05;
  switch (c.dor) {
    case 'leve':
      f -= 0.03;
      break;
    case 'moderada':
      f -= 0.06;
      break;
    case 'forte':
      f -= 0.12;
      break;
  }
  if (c.humor <= 2) f -= 0.02;
  return f.clamp(0.80, 1.0);
}

String rotuloProntidao(double f) {
  if (f >= 0.98) return 'Ótima';
  if (f >= 0.92) return 'Boa';
  if (f >= 0.85) return 'Regular';
  return 'Baixa';
}

String rotuloDor(String dor) {
  switch (dor) {
    case 'leve':
      return 'Dor leve';
    case 'moderada':
      return 'Dor moderada';
    case 'forte':
      return 'Dor forte';
    default:
      return 'Sem dor';
  }
}
