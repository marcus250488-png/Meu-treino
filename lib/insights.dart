import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData, HapticFeedback;
import 'package:share_plus/share_plus.dart';

import 'desempenho.dart' show Periodo, calcular, dataSessao;
import 'extras.dart' show fmtNum, fmtTempo;
import 'state.dart';
import 'telas.dart';
import 'texto_placar.dart';

DateTime _soDia(DateTime d) => DateTime(d.year, d.month, d.day);

List<double> _cargasMap(Map<String, dynamic> m) => ((m['cargas'] as List?) ?? const [])
    .whereType<num>()
    .map((e) => e.toDouble())
    .toList();

// ============================================================
// 5) Descanso inteligente
// ============================================================

/// Descanso sugerido para o exercício: pesado/poucas repetições descansa mais,
/// leve/muitas repetições descansa menos. Parte do descanso base das configurações.
int descansoInteligente(Item it) {
  final base = app.descanso;
  final nums = RegExp(r'\d+')
      .allMatches(it.reps)
      .map((m) => int.parse(m.group(0)!))
      .toList();
  final topo = nums.isEmpty ? 10 : nums.reduce(math.max);
  var s = base;
  if (topo <= 6) {
    s += 45;
  } else if (topo <= 10) {
    s += 15;
  } else if (topo >= 15) {
    s -= 15;
  }
  final g = it.grupo.toLowerCase();
  if (g.contains('perna') ||
      g.contains('costas') ||
      g.contains('quadr') ||
      g.contains('glút') ||
      g.contains('glut')) {
    s += 15;
  }
  if (g.contains('abd') || g.contains('pant') || g.contains('antebra')) {
    s -= 15;
  }
  return s.clamp(30, 240).toInt();
}

// ============================================================
// 2) Recuperação do dia
// ============================================================

class Recuperacao {
  final int nota;
  final String nivel;
  final String dica;
  final Color cor;
  final List<String> motivos;
  const Recuperacao(this.nota, this.nivel, this.dica, this.cor, this.motivos);
}

Recuperacao calcularRecuperacao() {
  final hoje = _soDia(DateTime.now());
  var nota = 70;
  final mot = <String>[];

  // Sono mais recente (hoje ou ontem).
  Map<String, dynamic>? sono;
  DateTime? sonoDia;
  for (final r in app.sono) {
    final d = dataDaChave('${r['data']}');
    if (d == null) continue;
    final diff = hoje.difference(_soDia(d)).inDays;
    if (diff < 0 || diff > 1) continue;
    if (sonoDia == null || d.isAfter(sonoDia)) {
      sono = r;
      sonoDia = d;
    }
  }
  if (sono == null) {
    mot.add('Sem registro de sono recente (registre para um indicador melhor).');
  } else {
    final liquido = (sono['sonoLiquido'] as num?)?.toDouble() ?? 0;
    final h = liquido / 60;
    final txt = h.toStringAsFixed(1).replaceAll('.', ',');
    if (h >= 7.5) {
      nota += 15;
      mot.add('Sono de ${txt}h: ótimo.');
    } else if (h >= 6.5) {
      nota += 5;
      mot.add('Sono de ${txt}h: bom.');
    } else if (h >= 5.5) {
      nota -= 10;
      mot.add('Sono de ${txt}h: abaixo do ideal.');
    } else {
      nota -= 25;
      mot.add('Sono de ${txt}h: curto.');
    }
    final q = (sono['qualidade'] as num?)?.toInt() ?? 3;
    if (q >= 4) {
      nota += 5;
    } else if (q <= 2) {
      nota -= 10;
      mot.add('Qualidade do sono baixa.');
    }
  }

  // Carga de treino das últimas 48 h e sequência de dias treinados.
  var series48 = 0;
  final diasTreino = <DateTime>{};
  for (final s in app.sessoes) {
    if (s.cardio) continue;
    final dt = dataSessao(s);
    if (dt == null) continue;
    final d = _soDia(dt);
    final diff = hoje.difference(d).inDays;
    if (diff >= 0 && diff <= 1) series48 += s.series;
    if (diff >= 0) diasTreino.add(d);
  }
  if (series48 >= 30) {
    nota -= 15;
    mot.add('Muito volume nas últimas 48 h ($series48 séries).');
  } else if (series48 >= 18) {
    nota -= 8;
    mot.add('Volume alto nas últimas 48 h ($series48 séries).');
  } else if (series48 == 0) {
    nota += 5;
    mot.add('Sem treino de força nas últimas 48 h.');
  }

  var seq = 0;
  var d = hoje.subtract(const Duration(days: 1));
  while (diasTreino.contains(d)) {
    seq++;
    d = d.subtract(const Duration(days: 1));
  }
  if (seq >= 4) {
    nota -= 15;
    mot.add('$seq dias seguidos treinando.');
  } else if (seq == 3) {
    nota -= 8;
    mot.add('3 dias seguidos treinando.');
  }

  nota = nota.clamp(5, 100).toInt();
  if (nota >= 75) {
    return Recuperacao(nota, 'Ótima',
        'Bom dia para um treino pesado.', const Color(0xFF30D158), mot);
  }
  if (nota >= 55) {
    return Recuperacao(nota, 'Boa', 'Treino normal, siga o plano.',
        const Color(0xFF64D2FF), mot);
  }
  if (nota >= 35) {
    return Recuperacao(
        nota,
        'Moderada',
        'Prefira um treino mais leve ou técnico; reduza a carga em cerca de 10%.',
        const Color(0xFFFFD60A),
        mot);
  }
  return Recuperacao(
      nota,
      'Baixa',
      'Priorize descanso, sono e mobilidade hoje.',
      const Color(0xFFFF453A),
      mot);
}

class RecuperacaoCard extends StatelessWidget {
  const RecuperacaoCard({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) {
        final r = calcularRecuperacao();
        return Vidro(
          onTap: () => showModalBottomSheet<void>(
            context: context,
            backgroundColor: const Color(0xFF141416),
            shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
            builder: (c) => SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Recuperação ${r.nivel.toLowerCase()} • ${r.nota}/100',
                        style: titulo(26)),
                    const SizedBox(height: 10),
                    for (final m in r.motivos)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text('• $m',
                            style: const TextStyle(color: kMudo)),
                      ),
                    const SizedBox(height: 8),
                    const Text(
                        'Indicador simples com base em sono e treinos recentes. Não é avaliação médica.',
                        style: TextStyle(color: kMudo, fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 58,
                height: 58,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: r.nota / 100,
                        strokeWidth: 6,
                        color: r.cor,
                        backgroundColor: branco(.1),
                      ),
                    ),
                    Text('${r.nota}', style: titulo(22)),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Recuperação ${r.nivel.toLowerCase()}',
                        style: titulo(24)),
                    const SizedBox(height: 2),
                    Text(r.dica,
                        style: const TextStyle(color: kMudo, fontSize: 13)),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded,
                  size: 15, color: branco(.48)),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================
// 3) Detector de platô
// ============================================================

class Plato {
  final String nome;
  final double carga;
  final int sessoes;
  final int dias;
  final String dica;
  const Plato(this.nome, this.carga, this.sessoes, this.dias, this.dica);
}

class _Reg {
  final DateTime data;
  final double carga;
  final String rpe;
  const _Reg(this.data, this.carga, this.rpe);
}

List<Plato> detectarPlatos() {
  final por = <String, List<_Reg>>{};
  for (final s in app.sessoes) {
    if (s.cardio) continue;
    final dt = dataSessao(s);
    if (dt == null) continue;
    for (final m in s.detalhes ?? const <Map<String, dynamic>>[]) {
      final nome = '${m['nome'] ?? ''}';
      if (nome.isEmpty) continue;
      final cs = _cargasMap(m).where((c) => c > 0).toList();
      if (cs.isEmpty) continue;
      por.putIfAbsent(nome, () => []).add(
          _Reg(dt, cs.reduce(math.max), '${m['rpe'] ?? ''}'));
    }
  }
  final hoje = DateTime.now();
  final out = <Plato>[];
  por.forEach((nome, regs) {
    if (regs.length < 4) return;
    regs.sort((a, b) => a.data.compareTo(b.data));
    final n = regs.length;
    final antes = regs.sublist(0, n - 3);
    final recentes = regs.sublist(n - 3);
    if (hoje.difference(recentes.last.data).inDays > 21) return;
    final span = recentes.last.data.difference(recentes.first.data).inDays;
    if (span < 14) return;
    final melhorAntes = antes.map((r) => r.carga).reduce(math.max);
    final melhorRecente = recentes.map((r) => r.carga).reduce(math.max);
    if (melhorRecente > melhorAntes) return;
    final pesados = recentes.where((r) => r.rpe == 'Pesado').length;
    final faceis = recentes.where((r) => r.rpe == 'Fácil').length;
    String dica;
    if (pesados >= 2) {
      dica =
          'Está pesado: faça uma semana de recuo (-10% de carga) e volte subindo.';
    } else if (faceis >= 2) {
      dica = 'Está fácil: suba a carga em um passo na próxima vez.';
    } else {
      const opcoes = [
        'Troque a variação do exercício por 3 a 4 semanas.',
        'Mude as repetições: 6-8 mais pesado ou 12-15 com pausa menor.',
        'Aumente o descanso em 30 s entre as séries.',
      ];
      dica = opcoes[nome.length % opcoes.length];
    }
    out.add(Plato(nome, melhorRecente, 3, span, dica));
  });
  out.sort((a, b) => b.dias.compareTo(a.dias));
  return out;
}

class PlatoCard extends StatelessWidget {
  const PlatoCard({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) {
        final lista = detectarPlatos();
        if (lista.isEmpty) return const SizedBox.shrink();
        final p = lista.first;
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Vidro(
            onTap: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: const Color(0xFF141416),
              shape: const RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(26))),
              builder: (c) => SafeArea(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(c).size.height * .75),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                    shrinkWrap: true,
                    children: [
                      Text('Exercícios sem evoluir', style: titulo(26)),
                      const SizedBox(height: 10),
                      for (final x in lista)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(x.nome, style: titulo(22)),
                              Text(
                                  'Melhor carga recente: ${fmtNum(x.carga)} kg • sem recorde há ${x.dias} dias',
                                  style: const TextStyle(
                                      color: kMudo, fontSize: 12)),
                              const SizedBox(height: 4),
                              Text(x.dica,
                                  style: const TextStyle(
                                      color: kAzul, fontSize: 13)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFD60A).withOpacity(.16),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(Icons.trending_flat_rounded,
                      color: Color(0xFFFFD60A), size: 26),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          lista.length == 1
                              ? 'Platô: ${p.nome}'
                              : 'Platô em ${lista.length} exercícios',
                          style: titulo(22)),
                      const SizedBox(height: 2),
                      Text(p.dica,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: kMudo, fontSize: 12)),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_ios_rounded,
                    size: 15, color: branco(.48)),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ============================================================
// 6) Resumo semanal
// ============================================================

class ResumoSemana {
  final String rotulo;
  final int treinos, treinosAnt, series, recordes, sequencia, cardios, cardioMin;
  final double volume, volumeAnt;
  final int seg;
  const ResumoSemana({
    required this.rotulo,
    required this.treinos,
    required this.treinosAnt,
    required this.series,
    required this.recordes,
    required this.sequencia,
    required this.cardios,
    required this.cardioMin,
    required this.volume,
    required this.volumeAnt,
    required this.seg,
  });

  double? get deltaVolume =>
      volumeAnt > 0 ? (volume - volumeAnt) / volumeAnt * 100 : null;

  String get texto {
    final dv = deltaVolume;
    final cmp = dv == null
        ? ''
        : ' (${dv >= 0 ? '+' : ''}${dv.round()}% vs semana anterior)';
    return 'Resumo da semana ($rotulo)\n'
        'Treinos: $treinos (semana anterior: $treinosAnt)\n'
        'Séries: $series\n'
        'Volume: ${volume.round()} kg$cmp\n'
        'Tempo: ${fmtTempo(seg)}\n'
        'Recordes: $recordes\n'
        'Cardio: $cardios sessões, $cardioMin min\n'
        'Sequência: $sequencia dias seguidos';
  }
}

ResumoSemana calcularResumoSemana() {
  // O resumo é da SEMANA PASSADA (a última semana completa): ele aparece
  // no domingo, e a semana atual mal começou — resumir a semana atual
  // daria zero treinos. A comparação é com a semana anterior a ela.
  const p = Periodo('semana', -1);
  final st = calcular(p);
  final ant = calcular(p.anterior);
  var recs = 0;
  var cardios = 0;
  var cardioMin = 0;
  final ini = p.ini;
  final fim = p.fim;
  final dias = <DateTime>{};
  for (final s in app.sessoes) {
    final dt = dataSessao(s);
    if (dt == null) continue;
    dias.add(_soDia(dt));
    if (dt.isBefore(ini) || !dt.isBefore(fim)) continue;
    if (s.cardio) {
      cardios++;
      cardioMin += (s.seg / 60).round();
      continue;
    }
    for (final m in s.detalhes ?? const <Map<String, dynamic>>[]) {
      if (m['pr'] == true) recs++;
    }
  }
  var seq = 0;
  var d = _soDia(DateTime.now());
  if (!dias.contains(d)) d = d.subtract(const Duration(days: 1));
  while (dias.contains(d)) {
    seq++;
    d = d.subtract(const Duration(days: 1));
  }
  return ResumoSemana(
    rotulo: p.rotulo,
    treinos: st.treinos,
    treinosAnt: ant.treinos,
    series: st.series,
    recordes: recs,
    sequencia: seq,
    cardios: cardios,
    cardioMin: cardioMin,
    volume: st.volume,
    volumeAnt: ant.volume,
    seg: st.seg,
  );
}

/// Aparece na tela inicial aos domingos.
class ResumoSemanaCard extends StatelessWidget {
  const ResumoSemanaCard({super.key});

  @override
  Widget build(BuildContext context) {
    if (DateTime.now().weekday != DateTime.sunday) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Vidro(
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const ResumoSemanaTela())),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: kAzul.withOpacity(.16),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(Icons.insights_rounded, color: kAzul, size: 24),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Seu resumo da semana está pronto', style: titulo(22)),
                  const SizedBox(height: 2),
                  const Text('Veja treinos, volume, recordes e sequência.',
                      style: TextStyle(color: kMudo, fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded,
                size: 15, color: branco(.48)),
          ],
        ),
      ),
    );
  }
}

class ResumoSemanaTela extends StatelessWidget {
  const ResumoSemanaTela({super.key});

  Widget _kpi(String valor, String rot, {String? extra}) {
    return Expanded(
      child: Vidro(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(valor, style: titulo(30)),
            Text(rot, style: const TextStyle(color: kMudo, fontSize: 12)),
            if (extra != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(extra,
                    style: const TextStyle(color: kAzul, fontSize: 12)),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = calcularResumoSemana();
    final dv = r.deltaVolume;
    final dif = r.treinos - r.treinosAnt;
    return Scaffold(
      appBar: AppBar(title: Text('Resumo da semana', style: titulo(28))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(r.rotulo, style: const TextStyle(color: kMudo)),
          const SizedBox(height: 12),
          Row(children: [
            _kpi('${r.treinos}', 'treinos',
                extra: dif == 0
                    ? 'igual à semana anterior'
                    : '${dif > 0 ? '+' : ''}$dif vs semana anterior'),
            const SizedBox(width: 10),
            _kpi('${r.series}', 'séries'),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            _kpi('${fmtNum(r.volume)} kg', 'volume total',
                extra: dv == null
                    ? null
                    : '${dv >= 0 ? '+' : ''}${dv.round()}% vs semana anterior'),
            const SizedBox(width: 10),
            _kpi(fmtTempo(r.seg), 'tempo treinando'),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            _kpi('${r.recordes}', 'recordes pessoais'),
            const SizedBox(width: 10),
            _kpi('${r.sequencia}', 'dias seguidos'),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            _kpi('${r.cardios}', 'sessões de cardio',
                extra: r.cardioMin > 0 ? '${r.cardioMin} min' : null),
            const SizedBox(width: 10),
            const Expanded(child: SizedBox.shrink()),
          ]),
          const SizedBox(height: 18),
          ItemAcao(
            icone: Icons.ios_share,
            tit: 'Compartilhar resumo',
            subtitulo: 'Envie o resumo da semana para alguém',
            onTap: () => Share.share(r.texto),
          ),
          ItemAcao(
            icone: Icons.copy,
            tit: 'Copiar resumo',
            subtitulo: 'Copie o texto para colar onde quiser',
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: r.texto));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Resumo copiado.')));
              }
            },
          ),
        ],
      ),
    );
  }
}

// ============================================================
// 7) Recorde pessoal com celebração
// ============================================================

void celebrarRecorde(BuildContext context, String nome, double carga) {
  HapticFeedback.heavyImpact();
  Future.delayed(const Duration(milliseconds: 220), HapticFeedback.mediumImpact);
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  late OverlayEntry entrada;
  entrada = OverlayEntry(
    builder: (_) => _CelebracaoRecorde(
      nome: nome,
      carga: carga,
      aoFim: () => entrada.remove(),
    ),
  );
  overlay.insert(entrada);
}

class _CelebracaoRecorde extends StatefulWidget {
  final String nome;
  final double carga;
  final VoidCallback aoFim;
  const _CelebracaoRecorde(
      {required this.nome, required this.carga, required this.aoFim});

  @override
  State<_CelebracaoRecorde> createState() => _CelebracaoRecordeEstado();
}

class _Particula {
  final double angulo, forca, tamanho;
  final Color cor;
  const _Particula(this.angulo, this.forca, this.tamanho, this.cor);
}

class _CelebracaoRecordeEstado extends State<_CelebracaoRecorde>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2600));
  late final List<_Particula> _p;

  @override
  void initState() {
    super.initState();
    final rnd = math.Random();
    const cores = [
      Color(0xFFFFD60A),
      Color(0xFFFF9F0A),
      Color(0xFF64D2FF),
      Color(0xFF30D158),
      Colors.white,
    ];
    _p = List.generate(
      34,
      (_) => _Particula(
        rnd.nextDouble() * math.pi * 2,
        140 + rnd.nextDouble() * 200,
        4 + rnd.nextDouble() * 5,
        cores[rnd.nextInt(cores.length)],
      ),
    );
    _c.forward().whenComplete(() {
      if (mounted) widget.aoFim();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final entra = Curves.elasticOut.transform((t / .35).clamp(0.0, 1.0));
            final sai = t > .78 ? 1 - ((t - .78) / .22) : 1.0;
            return Opacity(
              opacity: sai.clamp(0.0, 1.0),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _ConfetePintor(_p, t)),
                  ),
                  Center(
                    child: Transform.scale(
                      scale: entra,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 26, vertical: 20),
                        decoration: BoxDecoration(
                          color: const Color(0xEE141416),
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(color: const Color(0xFFFFD60A)),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.emoji_events_rounded,
                                color: Color(0xFFFFD60A), size: 64),
                            const SizedBox(height: 6),
                            TextoPlacar('NOVO RECORDE!', style: titulo(32), textAlign: TextAlign.center),
                            const SizedBox(height: 2),
                            TextoPlacar(
                                '${widget.nome} • ${fmtNum(widget.carga)} kg',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 14)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ConfetePintor extends CustomPainter {
  final List<_Particula> p;
  final double t;
  const _ConfetePintor(this.p, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final centro = Offset(size.width / 2, size.height / 2);
    final k = Curves.easeOut.transform((t / .8).clamp(0.0, 1.0));
    for (final x in p) {
      final dx = math.cos(x.angulo) * x.forca * k;
      final dy = math.sin(x.angulo) * x.forca * k + 90 * k * k;
      final paint = Paint()..color = x.cor.withOpacity((1 - t).clamp(0.0, 1.0));
      canvas.drawCircle(centro + Offset(dx, dy), x.tamanho, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ConfetePintor old) => old.t != t;
}
