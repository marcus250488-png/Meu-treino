/// Modelo tipado do detalhe de um exercício dentro de uma sessão e
/// cálculos puros de carga/1RM. Separado do state.dart para poder
/// ser testado sem importar os plugins do app inteiro.
///
/// A serialização é IDÊNTICA ao mapa solto usado antes
/// ({nome, grupo, reps, cargas, rpe, cresc?, pr?}): formato da
/// nuvem e do banco não muda.
class DetalheSessao {
  final String nome;
  final String grupo;
  final String reps;
  final List<double> cargas;
  final String rpe;
  final bool cresc;
  final bool pr;

  const DetalheSessao({
    required this.nome,
    this.grupo = '',
    this.reps = '',
    this.cargas = const [],
    this.rpe = '',
    this.cresc = false,
    this.pr = false,
  });

  factory DetalheSessao.fromJson(Map<String, dynamic> j) => DetalheSessao(
        nome: '${j['nome'] ?? ''}',
        grupo: '${j['grupo'] ?? ''}',
        reps: '${j['reps'] ?? ''}',
        cargas: ((j['cargas'] as List?) ?? const [])
            .map((e) => (e as num).toDouble())
            .toList(),
        rpe: '${j['rpe'] ?? ''}',
        cresc: j['cresc'] == true,
        pr: j['pr'] == true,
      );

  Map<String, dynamic> toJson() => {
        'nome': nome,
        'grupo': grupo,
        'reps': reps,
        'cargas': cargas,
        'rpe': rpe,
        if (cresc) 'cresc': true,
        if (pr) 'pr': true,
      };
}

/// Média de repetições de textos como "12" ou "8-12".
double repsMedioCalc(String r) {
  final n = RegExp(r'\d+')
      .allMatches(r)
      .map((m) => int.parse(m.group(0)!))
      .toList();
  if (n.isEmpty) return 0;
  return n.reduce((a, b) => a + b) / n.length;
}

/// 1RM estimado (Epley: carga × (1 + reps/30)) da melhor série dos
/// detalhes dados. Séries do método crescente não entram (carga
/// leve). null = sem carga registrada.
double? umRMDeDetalhes(Iterable<DetalheSessao> detalhes) {
  double? melhor;
  for (final d in detalhes) {
    if (d.cresc) continue;
    if (d.cargas.isEmpty) continue;
    final repsSerie = d.reps
        .split('/')
        .map((t) => int.tryParse(t.trim()) ?? 0)
        .toList();
    for (var i = 0; i < d.cargas.length; i++) {
      final c = d.cargas[i];
      if (c <= 0) continue;
      final reps = i < repsSerie.length && repsSerie[i] > 0
          ? repsSerie[i].toDouble()
          : repsMedioCalc(d.reps);
      if (reps <= 0) continue;
      final v = c * (1 + reps / 30);
      if (melhor == null || v > melhor) melhor = v;
    }
  }
  return melhor;
}

/// Carga sugerida a partir do 1RM: 75%, arredondada para o passo
/// disponível (2,5 kg a partir de 20 kg de 1RM, 1 kg abaixo).
double? cargaSugeridaDe1RM(double? rm) {
  if (rm == null || rm <= 0) return null;
  final passo = rm >= 20 ? 2.5 : 1.0;
  return ((rm * 0.75) / passo).round() * passo;
}
