import 'state.dart';

/// Planos prontos por objetivo: o app monta o plano semanal inteiro
/// (dias, grupos musculares e exercícios da biblioteca existente).
///
/// Os exercícios são escolhidos da biblioteca do app ([AppState.lib]) pelo
/// grupo muscular, sem repetir o mesmo exercício no mesmo dia. Se um grupo
/// não tiver exercícios suficientes, o dia fica com os que existem.

class ExModelo {
  final String grupo;
  final int series;
  final String reps;
  const ExModelo(this.grupo, this.series, this.reps);
}

class DiaModelo {
  final int weekday; // 1 = segunda ... 7 = domingo
  final String foco;
  final List<ExModelo> exs;
  const DiaModelo(this.weekday, this.foco, this.exs);
}

class PlanoPronto {
  final String id, nome, descricao;
  final List<DiaModelo> dias;
  const PlanoPronto({
    required this.id,
    required this.nome,
    required this.descricao,
    required this.dias,
  });
}

const _hiper = '8-12';
const _emag = '12-15';
const _forca = '4-6';

const kPlanosProntos = <PlanoPronto>[
  PlanoPronto(
    id: 'hipertrofia',
    nome: 'Hipertrofia',
    descricao: '5 treinos por semana, foco em volume e progressão de carga.',
    dias: [
      DiaModelo(1, 'Peito + Tríceps', [
        ExModelo('Peito', 4, _hiper),
        ExModelo('Peito', 3, _hiper),
        ExModelo('Peito', 3, _hiper),
        ExModelo('Tríceps', 3, _hiper),
        ExModelo('Tríceps', 3, _hiper),
        ExModelo('Abdômen', 3, _emag),
      ]),
      DiaModelo(2, 'Costas + Bíceps', [
        ExModelo('Costas', 4, _hiper),
        ExModelo('Costas', 3, _hiper),
        ExModelo('Costas', 3, _hiper),
        ExModelo('Bíceps', 3, _hiper),
        ExModelo('Bíceps', 3, _hiper),
        ExModelo('Abdômen', 3, _emag),
      ]),
      DiaModelo(3, 'Quadríceps + Posterior', [
        ExModelo('Quadríceps', 4, _hiper),
        ExModelo('Quadríceps', 3, _hiper),
        ExModelo('Quadríceps', 3, _hiper),
        ExModelo('Posterior de coxa', 3, _hiper),
        ExModelo('Posterior de coxa', 3, _hiper),
        ExModelo('Panturrilha', 4, _emag),
      ]),
      DiaModelo(4, 'Ombros + Abdômen', [
        ExModelo('Ombros', 4, _hiper),
        ExModelo('Ombros', 3, _hiper),
        ExModelo('Ombros', 3, _hiper),
        ExModelo('Abdômen', 3, _emag),
        ExModelo('Abdômen', 3, _emag),
        ExModelo('Antebraço', 3, _emag),
      ]),
      DiaModelo(5, 'Pernas completo', [
        ExModelo('Quadríceps', 3, _hiper),
        ExModelo('Quadríceps', 3, _hiper),
        ExModelo('Glúteos', 3, _hiper),
        ExModelo('Glúteos', 3, _hiper),
        ExModelo('Posterior de coxa', 3, _hiper),
        ExModelo('Panturrilha', 4, _emag),
      ]),
    ],
  ),
  PlanoPronto(
    id: 'emagrecimento',
    nome: 'Emagrecimento',
    descricao: '4 treinos de corpo inteiro, séries mais longas e pouco descanso.',
    dias: [
      DiaModelo(1, 'Corpo inteiro A', [
        ExModelo('Peito', 3, _emag),
        ExModelo('Costas', 3, _emag),
        ExModelo('Quadríceps', 3, _emag),
        ExModelo('Ombros', 3, _emag),
        ExModelo('Abdômen', 3, _emag),
        ExModelo('Panturrilha', 3, _emag),
      ]),
      DiaModelo(2, 'Corpo inteiro B', [
        ExModelo('Costas', 3, _emag),
        ExModelo('Peito', 3, _emag),
        ExModelo('Posterior de coxa', 3, _emag),
        ExModelo('Bíceps', 3, _emag),
        ExModelo('Tríceps', 3, _emag),
        ExModelo('Abdômen', 3, _emag),
      ]),
      DiaModelo(4, 'Corpo inteiro A', [
        ExModelo('Peito', 3, _emag),
        ExModelo('Costas', 3, _emag),
        ExModelo('Quadríceps', 3, _emag),
        ExModelo('Ombros', 3, _emag),
        ExModelo('Abdômen', 3, _emag),
        ExModelo('Panturrilha', 3, _emag),
      ]),
      DiaModelo(5, 'Corpo inteiro B', [
        ExModelo('Costas', 3, _emag),
        ExModelo('Peito', 3, _emag),
        ExModelo('Posterior de coxa', 3, _emag),
        ExModelo('Bíceps', 3, _emag),
        ExModelo('Tríceps', 3, _emag),
        ExModelo('Abdômen', 3, _emag),
      ]),
    ],
  ),
  PlanoPronto(
    id: 'forca',
    nome: 'Força',
    descricao: '4 treinos por semana, poucas repetições e cargas altas.',
    dias: [
      DiaModelo(1, 'Quadríceps + Força', [
        ExModelo('Quadríceps', 5, _forca),
        ExModelo('Quadríceps', 4, _forca),
        ExModelo('Quadríceps', 4, _forca),
        ExModelo('Posterior de coxa', 4, _forca),
        ExModelo('Panturrilha', 4, _emag),
        ExModelo('Abdômen', 3, _emag),
      ]),
      DiaModelo(2, 'Peito + Força', [
        ExModelo('Peito', 5, _forca),
        ExModelo('Peito', 4, _forca),
        ExModelo('Peito', 4, _forca),
        ExModelo('Peito', 4, _forca),
        ExModelo('Tríceps', 4, _forca),
        ExModelo('Ombros', 4, _forca),
      ]),
      DiaModelo(4, 'Costas + Força', [
        ExModelo('Costas', 5, _forca),
        ExModelo('Costas', 4, _forca),
        ExModelo('Costas', 4, _forca),
        ExModelo('Lombar', 4, _forca),
        ExModelo('Bíceps', 4, _forca),
        ExModelo('Abdômen', 3, _emag),
      ]),
      DiaModelo(5, 'Ombros + Força', [
        ExModelo('Ombros', 5, _forca),
        ExModelo('Ombros', 4, _forca),
        ExModelo('Ombros', 4, _forca),
        ExModelo('Peito', 4, _forca),
        ExModelo('Tríceps', 4, _forca),
        ExModelo('Abdômen', 3, _emag),
      ]),
    ],
  ),
];

const _nomesSemana = <int, String>{
  1: 'Segunda-feira',
  2: 'Terça-feira',
  3: 'Quarta-feira',
  4: 'Quinta-feira',
  5: 'Sexta-feira',
  6: 'Sábado',
  7: 'Domingo',
};

class PlanosProntos {
  /// Monta os dias do plano pronto [objetivoId] com exercícios da
  /// biblioteca do app. Devolve os dias prontos para [AppState.salvarPlano].
  static List<Dia> montar(AppState app, String objetivoId) {
    final plano = kPlanosProntos.firstWhere(
      (p) => p.id == objetivoId,
      orElse: () => kPlanosProntos.first,
    );
    final usados = <String>{};
    final dias = <Dia>[];
    for (final dm in plano.dias) {
      final itens = <Item>[];
      final usadosDia = <String>{};
      for (final em in dm.exs) {
        final ex = _escolher(app, em.grupo, usadosDia, usados);
        if (ex == null) continue;
        usadosDia.add(ex.id);
        usados.add(ex.id);
        itens.add(Item(
          exId: ex.id,
          nome: ex.nome,
          grupo: ex.grupo,
          series: em.series,
          reps: em.reps,
        ));
      }
      if (itens.isEmpty) continue;
      dias.add(Dia(
        nome: _nomesSemana[dm.weekday] ?? 'Treino',
        weekday: dm.weekday,
        foco: dm.foco,
        itens: itens,
      ));
    }
    dias.sort((a, b) => a.weekday.compareTo(b.weekday));
    return dias;
  }

  static Exercicio? _escolher(
      AppState app, String grupo, Set<String> usadosDia, Set<String> usados) {
    final alvo = norm(grupo);
    // Primeiro tenta um exercício ainda não usado neste plano.
    for (final e in app.lib) {
      if (norm(e.grupo) == alvo &&
          !usadosDia.contains(e.id) &&
          !usados.contains(e.id)) {
        return e;
      }
    }
    // Se acabou a variedade, reutiliza um do grupo que não esteja no dia.
    for (final e in app.lib) {
      if (norm(e.grupo) == alvo && !usadosDia.contains(e.id)) return e;
    }
    return null;
  }
}
