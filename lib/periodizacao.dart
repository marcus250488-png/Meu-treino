import 'state.dart';

/// Fase atual do bloco de treino.
class FaseTreino {
  /// 'Progressão' ou 'Deload'.
  final String nome;
  final int semanaNoBloco; // 1 a 4
  final bool deload;
  final String descricao;
  const FaseTreino({
    required this.nome,
    required this.semanaNoBloco,
    required this.deload,
    required this.descricao,
  });
}

/// Periodização em blocos de 4 semanas: 3 de progressão + 1 de deload.
///
/// O bloco começa na primeira sessão de musculação registrada e se repete
/// a cada 4 semanas. Além da semana de deload do calendário, o app sugere
/// antecipar a semana leve quando detecta queda de carga ou de volume.
class Periodizacao {
  static const int semanasPorBloco = 4;
  static const int semanasProgressao = 3;

  /// Primeira sessão de musculação registrada (início dos blocos).
  static DateTime? _inicioBlocos(AppState app) {
    DateTime? primeira;
    for (final s in app.sessoes) {
      if (s.cardio) continue;
      final dt = DateTime.tryParse(s.data);
      if (dt == null) continue;
      if (primeira == null || dt.isBefore(primeira)) primeira = dt;
    }
    return primeira;
  }

  /// Fase atual do bloco (progressão ou deload) e a semana dentro dele.
  static FaseTreino faseAtual(AppState app, [DateTime? agora]) {
    agora ??= DateTime.now();
    final inicio = _inicioBlocos(app);
    if (inicio == null) {
      return const FaseTreino(
        nome: 'Progressão',
        semanaNoBloco: 1,
        deload: false,
        descricao:
            'Semana 1 de 3 de progressão. O bloco começa no seu primeiro treino registrado.',
      );
    }
    final base = DateTime(inicio.year, inicio.month, inicio.day);
    final dias = agora.difference(base).inDays;
    final semana = (dias ~/ 7) % semanasPorBloco + 1;
    if (semana <= semanasProgressao) {
      return FaseTreino(
        nome: 'Progressão',
        semanaNoBloco: semana,
        deload: false,
        descricao:
            'Semana $semana de $semanasProgressao de progressão: tente subir carga ou repetições.',
      );
    }
    return const FaseTreino(
      nome: 'Deload',
      semanaNoBloco: 4,
      deload: true,
      descricao:
          'Semana leve do bloco: treine com cerca de 60% das cargas habituais e foque na técnica.',
    );
  }

  /// Carga sugerida para a semana leve (60% da carga habitual),
  /// arredondada para o passo disponível (2,5 kg a partir de 20 kg).
  static double cargaDeload(double carga) {
    if (carga <= 0) return 0;
    final passo = carga >= 20 ? 2.5 : 1.0;
    final v = (carga * 0.6 / passo).round() * passo;
    return v > 0 ? v : carga * 0.6;
  }

  static List<double> _cargasDe(Map<String, dynamic> m) =>
      ((m['cargas'] as List?) ?? const [])
          .map((e) => (e as num).toDouble())
          .where((c) => c > 0)
          .toList();

  /// Sugere antecipar o deload quando há sinais de queda:
  /// - a maior carga (top set) caiu 5% ou mais em 2 ou mais exercícios
  ///   nos últimos 14 dias, em relação aos 14 dias anteriores; ou
  /// - o volume total da última semana caiu 15% ou mais em relação à
  ///   semana anterior.
  /// É só uma sugestão: o treino continua igual se o usuário ignorar.
  static bool precisaDeload(AppState app) {
    final agora = DateTime.now();
    final recentes = <String, double>{};
    final anteriores = <String, double>{};
    for (final s in app.sessoes) {
      if (s.cardio) continue;
      final dt = DateTime.tryParse(s.data);
      if (dt == null) continue;
      final dias = agora.difference(dt).inDays;
      if (dias < 0) continue;
      for (final m in s.detalhes ?? const <Map<String, dynamic>>[]) {
        final nome = '${m['nome'] ?? ''}';
        if (nome.isEmpty) continue;
        final cargas = _cargasDe(m);
        if (cargas.isEmpty) continue;
        final top = cargas.reduce((a, b) => a > b ? a : b);
        if (dias <= 14) {
          if (top > (recentes[nome] ?? 0)) recentes[nome] = top;
        } else if (dias <= 28) {
          if (top > (anteriores[nome] ?? 0)) anteriores[nome] = top;
        }
      }
    }
    var quedas = 0;
    for (final e in recentes.entries) {
      final ant = anteriores[e.key];
      if (ant != null && ant > 0 && e.value < ant * 0.95) quedas++;
    }
    if (quedas >= 2) return true;

    double volRecente = 0, volAnterior = 0;
    for (final s in app.sessoes) {
      if (s.cardio) continue;
      final dt = DateTime.tryParse(s.data);
      if (dt == null) continue;
      final dias = agora.difference(dt).inDays;
      if (dias < 0) continue;
      if (dias <= 7) {
        volRecente += s.volume;
      } else if (dias <= 14) {
        volAnterior += s.volume;
      }
    }
    return volAnterior > 0 && volRecente > 0 && volRecente < volAnterior * 0.85;
  }
}
