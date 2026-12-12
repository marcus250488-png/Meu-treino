part of 'telas.dart';

class TreinoTela extends StatefulWidget {
  final Dia dia;
  /// Data em que este treino cai (com os ajustes de "não fui treinar").
  final DateTime? data;
  const TreinoTela({super.key, required this.dia, this.data});
  @override
  State<TreinoTela> createState() => _TreinoTelaEstado();
}

class _TreinoTelaEstado extends State<TreinoTela> {
  Dia get dia => widget.dia;
  DateTime? get data => widget.data;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => _corpo(context),
    );
  }

  /// Última sessão completa de hoje deste dia do plano (para o resumo).
  Sessao? _sessaoDeHoje() {
    Sessao? r;
    final k = chaveData(DateTime.now());
    for (final s in app.sessoes) {
      final dt = DateTime.tryParse(s.data);
      if (dt == null || s.cardio || s.dia != dia.nome || chaveData(dt) != k) {
        continue;
      }
      if (r == null || s.data.compareTo(r!.data) > 0) r = s;
    }
    return r;
  }

  Widget _corpo(BuildContext context) {
    final hoje = DateTime.now();
    final eHoje = data != null
        ? DateUtils.isSameDay(data, hoje)
        : app.eTreinoDeHoje(dia);
    final feitoHoje = app.feitos.contains(chaveData(hoje));
    final series = dia.itens.fold<int>(0, (s, e) => s + e.series);
    final ultima = app.ultimaSessaoDoDia(dia);
    final min = ultima != null
        ? (ultima.seg / 60).round().clamp(1, 600).toInt()
        : (series * (40 + app.descanso) / 60).round();
    final kcal = ultima == null
        ? (min * 6.5).round()
        : (ultima.kcal ?? (ultima.seg / 60 * 6.5).round());
    final resumo = ultima != null
        ? 'Último treino: ${fmtTempo(ultima.seg)} • ${ultima.series} séries • $kcal kcal'
        : 'Estimado: ~$min min • $series séries • ~$kcal kcal';
    final sessaoHoje = _sessaoDeHoje();
    // Quantos exercícios ainda faltam hoje (treino parcial salvo).
    final faltam = dia.itens.where((i) {
      final n = _nomeItem(i);
      return !exercicioFeitoHoje(dia, n) && !exercicioForaHoje(dia, n);
    }).length;
    final retomando =
        eHoje && !feitoHoje && faltam > 0 && faltam < dia.itens.length;

    return Scaffold(
      appBar: AppBar(
        title: TextoPlacar(data != null ? _nomeDia(data!) : dia.nome, style: tituloPagina, umaLinha: true),
      ),
      body: ReorderableListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        buildDefaultDragHandles: false,
        onReorder: _reordenar,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cabecalho(resumo),
            const SizedBox(height: 12),
            _blocoAquecimento(),
            if (Periodizacao.precisaDeload(app) ||
                Periodizacao.faseAtual(app).deload)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: DeloadSugestaoCard(),
              ),
            if (faltam > 1)
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text('Segure e arraste um exercício para reordenar',
                    style: TextStyle(color: kMudo, fontSize: 12)),
              ),
          ],
        ),
        footer: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: ItemAcao(
            icone: Icons.add_circle_outline,
            tit: 'Adicionar exercício',
            subtitulo: 'Inclua mais um exercício neste dia',
            onTap: () => adicionarExercicioA(context, dia.itens, () {
              setState(() {});
              app.atualizarPlano();
            }),
          ),
        ),
        children: [
          for (var i = 0; i < dia.itens.length; i++)
            _cartaoExercicio(context, i, eHoje),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: feitoHoje
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.icon(
                      style: estiloPrimario,
                      onPressed: sessaoHoje == null
                          ? null
                          : () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      SessaoDetalheTela(sessao: sessaoHoje),
                                ),
                              ),
                      icon: const Icon(Icons.assessment_outlined),
                      label: const Text('Ver resumo de hoje'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: estiloContornoFino,
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => CardioTela(dia: hoje)),
                            ),
                            icon: const Icon(Icons.directions_run, size: 18),
                            label: const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Fazer cardio')),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: estiloContornoFino,
                            onPressed: () => registrarCardioManual(context, hoje),
                            icon: const Icon(Icons.add, size: 18),
                            label: const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Já fiz cardio')),
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (eHoje && app.eTreinoDeHoje(dia)) ...[
                      OutlinedButton.icon(
                        style: estiloContornoMini,
                        onPressed: () => _naoFui(context),
                        icon: const Icon(Icons.bedtime_outlined, size: 16),
                        label: const Text('Não fui treinar hoje'),
                      ),
                      const SizedBox(height: 10),
                    ],
                    FilledButton.icon(
                  // So hoje comeca: passado/futuro cinza e travado.
                  style: eHoje
                      ? estiloPrimario
                      : FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF3A3A3C),
                          foregroundColor: Colors.white70,
                          disabledBackgroundColor: const Color(0xFF3A3A3C),
                          disabledForegroundColor: Colors.white70,
                          minimumSize: const Size.fromHeight(54),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30)),
                        ),
                  onPressed: (!eHoje || dia.itens.isEmpty)
                      ? null
                      : () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => RunTela(dia: dia)),
                          );
                          if (mounted) setState(() {});
                        },
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(retomando
                      ? 'Continuar • faltam $faltam'
                      : eHoje
                          ? 'Começar'
                          : (data != null &&
                                  DateUtils.dateOnly(data!)
                                      .isBefore(DateUtils.dateOnly(hoje)))
                              ? 'Esse treino já foi feito'
                              : 'Calma que esse treino vai chegar'),
                ),
                  ],
                ),
        ),
      ),
    );
  }

  void _reordenar(int antigo, int novo) {
    if (novo > antigo) novo--;
    final it = dia.itens.removeAt(antigo);
    dia.itens.insert(novo, it);
    setState(() {});
    app.atualizarPlano();
  }

  Future<void> _excluirDaFicha(Item it) async {
    final ok = await confirmarApp(
      context,
      nome: 'Excluir ${_nomeItem(it)}?',
      texto: 'Ele sai da ficha de ${dia.nome}.',
      icone: Icons.delete_outline_rounded,
      rotuloOk: 'Excluir',
      perigo: true,
    );
    if (ok != true) return;
    dia.itens.remove(it);
    setState(() {});
    app.atualizarPlano();
  }

  Widget _menuExercicio(BuildContext context, Item it) {
    return Transform.translate(
      offset: const Offset(4, -10),
      child: SizedBox(
        width: 36,
        height: 32,
        child: IconButton(
          padding: EdgeInsets.zero,
          iconSize: 24,
          tooltip: 'Opções',
          icon: const Icon(Icons.more_horiz, color: kMudo),
          onPressed: () async {
            final v = await mostrarMenuApp<String>(
              context,
              nome: 'Opções',
              subtitulo: it.nome,
              opcoes: const [
                OpcaoMenu(
                    valor: 'trocar',
                    icone: Icons.swap_horiz_rounded,
                    rotulo: 'Trocar exercício'),
                OpcaoMenu(
                    valor: 'series',
                    icone: Icons.tune_rounded,
                    rotulo: 'Editar séries e reps'),
                OpcaoMenu(
                    valor: 'excluir',
                    icone: Icons.delete_outline_rounded,
                    rotulo: 'Excluir da ficha',
                    cor: Colors.redAccent),
              ],
            );
            if (v == null || !context.mounted) return;
            if (v == 'trocar') {
              if (await trocarExercicio(context, it)) {
                setState(() {});
                app.atualizarPlano();
              }
            } else if (v == 'series') {
              if (await editarSeriesReps(context, it)) {
                setState(() {});
                app.atualizarPlano();
              }
            } else if (v == 'excluir') {
              await _excluirDaFicha(it);
            }
          },
        ),
      ),
    );
  }

  /// Confirma, empurra o treino (e os próximos) um dia para frente e avisa.
  Future<void> _naoFui(BuildContext context) async {
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final hoje = DateTime.now();
    final amanha = DateTime(hoje.year, hoje.month, hoje.day + 1);
    final ok = await confirmarApp(
      context,
      nome: 'Não foi treinar hoje?',
      texto:
          'Hoje vira dia de descanso e o treino de hoje vai para ${_nomeDia(amanha).toLowerCase()}. Os treinos seguintes também avançam um dia, até cair num dia livre.',
      icone: Icons.event_busy_rounded,
      rotuloOk: 'Confirmar',
    );
    if (ok != true) return;
    final antes = await app.naoFuiTreinar(hoje);
    nav.pop();
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text('Hoje é descanso. Treino movido para ${_nomeDia(amanha).toLowerCase()}.'),
      action: SnackBarAction(
        label: 'Desfazer',
        onPressed: () => app.restaurarAjustes(antes),
      ),
    ));
  }

  /// Topo com a foto do dia (mesma do card da tela inicial) e o resumo.
  Widget _cabecalho(String resumo) {
    final foto = fotoDoDia(dia);
    return Container(
      height: 190,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF0B0B0D),
        borderRadius: BorderRadius.circular(28),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: branco(.14)),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (foto != null)
            Image.asset(
              fotoAsset(foto),
              fit: BoxFit.cover,
              alignment: Alignment(foto.ax, -0.7), // desce a foto: cabeça visível
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.4, 1.0],
                colors: [
                  Color(0x33000000),
                  Color(0x99000000),
                  Color(0xF5000000),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(dia.foco.isEmpty ? dia.nome : dia.foco,
                    style: titulo(30)),
                const SizedBox(height: 4),
                Text(resumo,
                    style: const TextStyle(color: kMudo, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Bloco de aquecimento opcional: liga ou desliga no topo da lista.
  Widget _blocoAquecimento() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Vidro(
        raio: 22,
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.whatshot, color: kAzul),
                const SizedBox(width: 10),
                Expanded(child: Text('Aquecimento', style: titulo(22))),
                Switch(
                  value: app.aquecimento,
                  onChanged: (v) => app.setAquecimento(v),
                ),
              ],
            ),
            if (app.aquecimento) ...[
              const SizedBox(height: 4),
              const Text('• 5 min de esteira ou bicicleta leve',
                  style: TextStyle(color: kMudo)),
              const Text('• Mobilidade de ombros e quadril, 1 min',
                  style: TextStyle(color: kMudo)),
              const Text('• 1 série leve do primeiro exercício, sem contar',
                  style: TextStyle(color: kMudo)),
            ],
          ],
        ),
      ),
    );
  }

  String _textoUltima(List<double> u) {
    final n = u.length;
    final s = n == 1 ? 'série' : 'séries';
    if (u.every((c) => c <= 0)) return 'Última vez: $n $s';
    if (u.every((c) => c == u.first)) {
      return 'Última vez: ${fmtNum(u.first)} kg • $n $s';
    }
    return 'Última vez: ${u.map(fmtNum).join(' / ')} kg';
  }

  Widget _cartaoExercicio(BuildContext context, int i, bool eHoje) {
    final it = dia.itens[i];
    final ex = app.ex(it.exId);
    final nome = ex?.nome ?? it.nome;
    final equip = ex?.equip ?? '';
    final feito = eHoje && exercicioFeitoHoje(dia, nome);
    final fora = eHoje && !feito && exercicioForaHoje(dia, nome);
    final estilo = estiloGrupo(it.grupo);
    final ultimas = app.ultimasCargas(nome);
    final ultimasReps = app.ultimasReps(nome);
    final sugerida = app.sugestaoCarga(nome, it.series);
    final rm = app.umRM(nome);
    return ReorderableDelayedDragStartListener(
      key: ObjectKey(it),
      index: i,
      enabled: !feito,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Opacity(
          opacity: (feito || fora) ? .45 : 1,
          child: Vidro(
            padding: const EdgeInsets.all(14),
            raio: 22,
            onTap: () => detalheExercicio(context, it, dia: dia),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: estilo.cor.withOpacity(.22),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: estilo.cor, width: 1.5),
                  ),
                  child: Icon(feito ? Icons.check : estilo.icone,
                      color: feito ? Colors.white : estilo.cor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(nome, style: titulo(22)),
                      Text(equip.isEmpty ? it.grupo : '${it.grupo} • $equip',
                          style: TextStyle(color: estilo.cor, fontSize: 13)),
                      if (fora)
                        const Text('Excluído de hoje',
                            style: TextStyle(color: kMudo, fontSize: 12))
                      else if (feito)
                        const Text('Concluído hoje',
                            style: TextStyle(color: kMudo, fontSize: 12))
                      else ...[
                        if (ultimas != null && ultimas.isNotEmpty)
                          Text(_textoUltima(ultimas),
                              style:
                                  const TextStyle(color: kMudo, fontSize: 12)),
                        if (ultimasReps != null)
                          Text('Repetições: $ultimasReps',
                              style:
                                  const TextStyle(color: kMudo, fontSize: 12)),
                        if (sugerida != null)
                          Text(
                              sugerida.reduzir
                                  ? 'Recue para ${fmtNum(sugerida.carga)} kg hoje'
                                  : sugerida.subir
                                      ? 'Tente ${fmtNum(sugerida.carga)} kg hoje'
                                      : 'Mantenha ${fmtNum(sugerida.carga)} kg hoje',
                              style:
                                  const TextStyle(color: kAzul, fontSize: 13)),
                        if (rm != null)
                          Text('1RM est.: ${fmtNum(rm)} kg',
                              style: const TextStyle(
                                  color: kMudo, fontSize: 12)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (!feito) _menuExercicio(context, it),
                    Text('${it.series} × ${it.reps}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void abrirImportar(BuildContext context, void Function(int) irPara) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (c) => Scaffold(
        appBar: AppBar(),
        body: ImportarTela(
          irPara: (n) {
            Navigator.pop(c);
            irPara(n);
          },
        ),
      ),
    ),
  );
}

/// Volume (kg) de um exercício: carga de cada série x repetições feitas.
double _volumeDe(List<double> cargas, String reps) {
  final rs = reps.split('/').map((e) => int.tryParse(e.trim())).toList();
  var v = 0.0;
  for (var j = 0; j < cargas.length; j++) {
    final r = (j < rs.length ? rs[j] : null) ?? repsMedio(reps).round();
    v += cargas[j] * r;
  }
  return v;
}

/// O que foi feito no treino em andamento e ainda NÃO está no histórico:
/// exercícios concluídos + os deixados pela metade. `ja` = nomes já contados
/// (não repete) e `excluir` = exercício que sai do treino.
List<Map<String, dynamic>> _detalhesDaCorrida(
    Dia dia, _RunSalvo run, Set<String> ja,
    {String? excluir}) {
  final det = <Map<String, dynamic>>[];
  void add(String nome, String grupo, String reps, List<double> cargas,
      bool cresc) {
    if (cargas.isEmpty || nome == excluir || ja.contains(nome)) return;
    ja.add(nome);
    det.add({
      'nome': nome,
      'grupo': grupo,
      'reps': reps,
      'cargas': List<double>.of(cargas),
      'rpe': run.rpe[nome] ?? '',
      if (cresc) 'cresc': true,
    });
  }

  Item? itemDe(int k) {
    if (run.plano.isNotEmpty) {
      if (k < 0 || k >= run.plano.length) return null;
      for (final i in dia.itens) {
        if (i.exId == run.plano[k]) return i;
      }
      return null;
    }
    return (k >= 0 && k < dia.itens.length) ? dia.itens[k] : null;
  }

  for (final r in run.resumo) {
    add(r.nome, r.grupo, r.reps, r.cargas, r.cresc);
  }
  for (final e in run.prog.entries) {
    final item = itemDe(e.key);
    if (item == null) continue;
    add(_nomeItem(item), item.grupo,
        e.value.reps.isEmpty ? item.reps : e.value.reps.join(' / '),
        e.value.cargas, false);
  }
  if (run.cargasEx.isNotEmpty && run.fila.isNotEmpty) {
    final item = itemDe(run.fila.first);
    if (item != null) {
      add(_nomeItem(item), item.grupo,
          run.repsEx.isEmpty ? item.reps : run.repsEx.join(' / '),
          run.cargasEx, false);
    }
  }
  return det;
}

/// Treino em andamento que ficou para trás (app fechado por horas ou virou o
/// dia): salva o que foi feito no histórico, na data em que foi treinado, para
/// nada se perder.
Future<void> _salvarCorridaAbandonada(_RunSalvo sv, Dia dia) async {
  try {
    final ja = <String>{};
    for (final x in app.sessoes) {
      final dt = DateTime.tryParse(x.data);
      if (dt == null || x.dia != dia.nome || chaveData(dt) != sv.data) continue;
      for (final m in x.detalhes ?? const <Map<String, dynamic>>[]) {
        ja.add((m['nome'] ?? '').toString());
      }
    }
    final det = _detalhesDaCorrida(dia, sv, ja);
    if (det.isEmpty) return;
    var series = 0;
    var volume = 0.0;
    final nomes = <String>{};
    for (final m in det) {
      final c = [for (final x in (m['cargas'] as List)) (x as num).toDouble()];
      series += c.length;
      volume += _volumeDe(c, (m['reps'] ?? '') as String);
      nomes.add((m['nome'] ?? '').toString());
    }
    if (series == 0) return;
    var total = 0;
    for (final i in dia.itens) {
      if (nomes.contains(_nomeItem(i))) total += i.series;
    }
    await app.addSessao(Sessao(
      data: sv.saiuEm.toIso8601String(),
      dia: dia.nome,
      seg: sv.seg,
      series: series,
      seriesTotal: total,
      volume: volume,
      completo: false,
      livre: false,
      detalhes: det,
    ));
  } catch (_) {}
}

/// Tira um exercício só da sessão de hoje e salva o treino de hoje como completo,
/// com os exercícios feitos (do histórico de hoje e do treino em andamento).
/// A rotina do dia não muda.
Future<bool> finalizarTreinoSemExercicio(Dia dia, String nome) async {
  final k = chaveData(DateTime.now());
  final doDia = app.sessoes
      .where((s) =>
          !s.cardio &&
          s.dia == dia.nome &&
          chaveData(DateTime.tryParse(s.data) ?? DateTime(1970)) == k)
      .toList();

  // Reúne somente os exercícios que realmente foram registrados nas sessões.
  // Não cria uma sessão vazia quando o exercício removido era o único item.
  var seg = 0;
  var series = 0;
  var volume = 0.0;
  final det = <Map<String, dynamic>>[];
  for (final s in doDia) {
    seg += s.seg;
    for (final m in s.detalhes ?? const <Map<String, dynamic>>[]) {
      if ((m['nome'] ?? '').toString() == nome) continue;
      final item = Map<String, dynamic>.from(m);
      det.add(item);
      final cargas = ((item['cargas'] as List?) ?? const [])
          .whereType<num>()
          .map((e) => e.toDouble())
          .toList();
      series += cargas.length;
      volume += cargas.fold<double>(0, (a, c) => a + c) *
          repsMedio((item['reps'] ?? '') as String);
    }
  }

  // Também conta o que foi feito no treino em andamento (ainda fora do histórico).
  final run = _corridaDeHoje(dia);
  if (run != null) {
    seg += run.seg;
    final ja = {for (final m in det) (m['nome'] ?? '').toString()};
    for (final m in _detalhesDaCorrida(dia, run, ja, excluir: nome)) {
      det.add(m);
      final c = [for (final x in (m['cargas'] as List)) (x as num).toDouble()];
      series += c.length;
      volume += _volumeDe(c, (m['reps'] ?? '') as String);
    }
  }

  // Sem exercícios concluídos, não há treino para salvar nem dia para concluir.
  if (det.isEmpty || series == 0) return false;

  final feitosNomes = {for (final m in det) (m['nome'] ?? '').toString()};
  var total = 0;
  for (final i in dia.itens) {
    if (feitosNomes.contains(_nomeItem(i))) total += i.series;
  }

  final sessao = Sessao(
    data: DateTime.now().toIso8601String(),
    dia: dia.nome,
    seg: seg,
    series: series,
    seriesTotal: total,
    volume: volume,
    completo: true,
    livre: false,
    detalhes: det,
  );
  for (final s in doDia) {
    await app.excluirSessao(s);
  }
  await app.addSessao(sessao);
  await app.concluirDia(DateTime.now());
  _RunSalvo.atual = null;
  await app.gravarRunSalvo(null);
  return true;
}

void detalheExercicio(BuildContext context, Item it, {Dia? dia}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: kSuperf,
    builder: (c) => _DetalheEx(it: it, dia: dia),
  );
}

class _DetalheEx extends StatefulWidget {
  final Item it;
  final Dia? dia;
  const _DetalheEx({required this.it, this.dia});
  @override
  State<_DetalheEx> createState() => _DetalheExEstado();
}

class _DetalheExEstado extends State<_DetalheEx> {
  late final TextEditingController _obs;
  @override
  void initState() {
    super.initState();
    _obs = TextEditingController(text: app.obs[widget.it.exId] ?? '');
  }

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  Widget _info(String valor, String rotulo) => Expanded(
        child: Column(
          children: [
            Text(valor, style: titulo(32)),
            Text(rotulo, style: const TextStyle(color: kMudo)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final it = widget.it;
    final ex = app.ex(it.exId);
    final equip = ex?.equip ?? '';
    final carga = app.cargas[it.exId] ?? '';
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            VideoExercicio(
                exId: it.exId,
                nome: ex?.nome ?? it.nome,
                abaixo: 16),
            Text(ex?.nome ?? it.nome, style: titulo(30)),
            const SizedBox(height: 6),
            Text(equip.isEmpty ? it.grupo : '${it.grupo} • $equip',
                style: const TextStyle(color: kMudo)),
            const SizedBox(height: 16),
            Row(
              children: [
                _info('${it.series}', 'séries'),
                _info(it.reps, 'repetições'),
                _info('${descansoInteligente(it)}s', 'descanso'),
              ],
            ),
            if (carga.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text('Última carga: $carga kg',
                    style: const TextStyle(color: kMudo)),
              ),
            const SizedBox(height: 16),
            TextField(
              controller: _obs,
              maxLines: 3,
              onChanged: (v) => app.setObs(it.exId, v),
              decoration: InputDecoration(
                labelText: 'Minhas observações',
                filled: true,
                fillColor: branco(.08),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            if (app.ex(widget.it.exId) != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: estiloContornoFino,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          AnatomiaTela(ex: app.ex(widget.it.exId)!)),
                ),
                icon: const Icon(Icons.accessibility_new, size: 18),
                label: const Text('Ver anatomia'),
              ),
            ],
            if (widget.dia != null) ...[
              if (app.eTreinoDeHoje(widget.dia!)) ...[
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    side: const BorderSide(color: Colors.redAccent),
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(26)),
                  ),
                  onPressed: () async {
                    final nav = Navigator.of(context);
                    final messenger = ScaffoldMessenger.of(context);
                    final ok = await confirmarApp(
                      context,
                      nome: 'Excluir e finalizar treino?',
                      texto:
                          'Remover este exercício só de hoje e finalizar o treino?\n\nA rotina dos outros dias continua igual.',
                      icone: Icons.delete_outline_rounded,
                      rotuloOk: 'Confirmar',
                      perigo: true,
                    );
                    if (ok != true) return;
                    final nome = app.ex(widget.it.exId)?.nome ?? widget.it.nome;
                    final finalizado =
                        await finalizarTreinoSemExercicio(widget.dia!, nome);
                    if (!mounted) return;
                    nav.pop();
                    messenger.showSnackBar(SnackBar(
                        content: Text(finalizado
                            ? 'Treino de hoje finalizado'
                            : 'Nenhuma série dos outros exercícios foi registrada. O treino não foi salvo como concluído.')));
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Excluir e finalizar treino'),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

// ---------- Execução do treino ----------
class _ResumoEx {
  final String nome, grupo, reps;
  final List<double> cargas;
  final bool cresc; // última série foi "crescente" (3-4-5-6-7 = 25 reps)
  _ResumoEx(this.nome, this.grupo, this.reps, this.cargas, {this.cresc = false});

  Map<String, dynamic> toJson() =>
      {'nome': nome, 'grupo': grupo, 'reps': reps, 'cargas': cargas, 'cresc': cresc};
  factory _ResumoEx.fromJson(Map<String, dynamic> j) => _ResumoEx(
        j['nome'] as String,
        j['grupo'] as String,
        j['reps'] as String,
        [for (final c in (j['cargas'] as List)) (c as num).toDouble()],
        cresc: (j['cresc'] ?? false) as bool,
      );

  String get texto =>
      cresc ? '$_base • última crescente (25 reps)' : _base;

  String get _base {
    final n = cargas.length;
    final s = n == 1 ? 'série' : 'séries';
    final usadas = cargas.where((c) => c > 0).toList();
    if (usadas.isEmpty) return '$n $s • $reps reps';
    if (usadas.every((c) => c == usadas.first) && usadas.length == n) {
      return '$n × $reps • ${fmtNum(usadas.first)} kg';
    }
    return '$n $s • ${cargas.map(fmtNum).join(' / ')} kg';
  }
}

class _ProgEx {
  final int si;
  final List<double> cargas;
  final List<int> reps;
  _ProgEx(this.si, this.cargas, [this.reps = const <int>[]]);
  Map<String, dynamic> toJson() => {'si': si, 'cargas': cargas, 'reps': reps};
  factory _ProgEx.fromJson(Map<String, dynamic> j) => _ProgEx(
        j['si'] as int,
        [for (final c in (j['cargas'] as List)) (c as num).toDouble()],
        [for (final r in (j['reps'] as List? ?? const [])) (r as num).toInt()],
      );
}

/// Treino em andamento que sobrevive a sair da tela de execução.
class _RunSalvo {
  static _RunSalvo? atual;
  final String dia, data;
  final bool livre, pausado;
  final List<int> fila;
  final int si, seg, descanso, feitasSeries;
  final Map<String, String> rpe;
  final Map<int, int> extra;
  final Map<int, bool> crescTodas;
  final bool cresc;
  final int crescEtapa, crescPausa;
  final double volume;
  final List<_ResumoEx> resumo;
  final List<double> cargasEx;
  final List<int> repsEx;
  final Set<String> recordes;
  final Map<int, _ProgEx> prog;
  final DateTime saiuEm;
  /// exId de cada posição da ficha quando foi salvo (para casar ao retomar).
  final List<String> plano;
  /// Exercícios excluídos só de hoje (por nome).
  final List<String> dispensados;
  _RunSalvo({
    required this.dia,
    required this.data,
    required this.livre,
    required this.pausado,
    required this.fila,
    required this.si,
    required this.seg,
    required this.descanso,
    required this.feitasSeries,
    required this.rpe,
    required this.extra,
    required this.crescTodas,
    required this.cresc,
    required this.crescEtapa,
    required this.crescPausa,
    required this.volume,
    required this.resumo,
    required this.cargasEx,
    required this.repsEx,
    required this.recordes,
    required this.prog,
    required this.saiuEm,
    this.plano = const [],
    this.dispensados = const [],
  });

  Map<String, dynamic> toJson() => {
        'dia': dia,
        'data': data,
        'livre': livre,
        'pausado': pausado,
        'fila': fila,
        'si': si,
        'seg': seg,
        'descanso': descanso,
        'feitasSeries': feitasSeries,
        'rpe': rpe,
        'extra': extra.map((k, v) => MapEntry('$k', v)),
        'crescTodas': crescTodas.map((k, v) => MapEntry('$k', v)),
        'cresc': cresc,
        'crescEtapa': crescEtapa,
        'crescPausa': crescPausa,
        'volume': volume,
        'resumo': [for (final r in resumo) r.toJson()],
        'cargasEx': cargasEx,
        'repsEx': repsEx,
        'recordes': recordes.toList(),
        'prog': prog.map((k, v) => MapEntry('$k', v.toJson())),
        'saiuEm': saiuEm.toIso8601String(),
        'plano': plano,
        'dispensados': dispensados,
      };

  factory _RunSalvo.fromJson(Map<String, dynamic> j) => _RunSalvo(
        dia: j['dia'] as String,
        data: j['data'] as String,
        livre: (j['livre'] ?? false) as bool,
        pausado: (j['pausado'] ?? false) as bool,
        fila: [for (final x in (j['fila'] as List)) x as int],
        si: j['si'] as int,
        seg: j['seg'] as int,
        descanso: j['descanso'] as int,
        feitasSeries: j['feitasSeries'] as int,
        rpe: Map<String, String>.from(j['rpe'] as Map),
        extra: {
          for (final e in (j['extra'] as Map).entries)
            int.parse(e.key as String): e.value as int
        },
        crescTodas: {
          for (final e in ((j['crescTodas'] as Map?) ?? const {}).entries)
            int.parse(e.key as String): e.value as bool
        },
        cresc: (j['cresc'] ?? false) as bool,
        crescEtapa: (j['crescEtapa'] ?? 0) as int,
        crescPausa: (j['crescPausa'] ?? 0) as int,
        volume: (j['volume'] as num).toDouble(),
        resumo: [
          for (final r in (j['resumo'] as List))
            _ResumoEx.fromJson(Map<String, dynamic>.from(r as Map))
        ],
        cargasEx: [for (final c in (j['cargasEx'] as List)) (c as num).toDouble()],
        repsEx: [for (final r in (j['repsEx'] as List? ?? const [])) (r as num).toInt()],
        recordes: {for (final r in (j['recordes'] as List)) r as String},
        prog: {
          for (final e in (j['prog'] as Map).entries)
            int.parse(e.key as String):
                _ProgEx.fromJson(Map<String, dynamic>.from(e.value as Map))
        },
        saiuEm: DateTime.parse(j['saiuEm'] as String),
        plano: [for (final x in (j['plano'] as List? ?? const [])) x as String],
        dispensados: [
          for (final x in (j['dispensados'] as List? ?? const [])) x as String
        ],
      );
}

String _nomeItem(Item i) => app.ex(i.exId)?.nome ?? i.nome;

/// Treino em andamento de hoje para este dia da ficha (ou null).
_RunSalvo? _corridaDeHoje(Dia dia) {
  final s = _RunSalvo.atual;
  if (s == null ||
      s.livre ||
      s.dia != dia.nome ||
      s.data != chaveData(DateTime.now())) {
    return null;
  }
  return s;
}

/// Exercício já feito hoje: salvo no histórico OU concluído no treino em andamento.
bool exercicioFeitoHoje(Dia dia, String nome) {
  if (app.feitoHojeEx(nome, dia.nome)) return true;
  final s = _corridaDeHoje(dia);
  return s != null && s.resumo.any((r) => r.nome == nome);
}

/// Exercício que o Marcus excluiu só de hoje durante o treino.
bool exercicioForaHoje(Dia dia, String nome) {
  final s = _corridaDeHoje(dia);
  return s != null && s.dispensados.contains(nome);
}

/// Ao abrir o app: se havia um treino em andamento (o Android pode ter fechado o
/// app com a tela apagada), volta direto para ele, de onde parou.
Future<bool> retomarTreinoSalvo(BuildContext context) async {
  final raw = app.lerRunSalvo();
  if (raw == null) return false;
  try {
    final sv = _RunSalvo.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    Dia? dia;
    for (final d in app.plano) {
      if (d.nome == sv.dia) dia = d;
    }
    final velho = DateTime.now().difference(sv.saiuEm).inHours >= 8;
    final eHoje = sv.data == chaveData(DateTime.now());
    if (!sv.livre && dia != null && (velho || !eHoje)) {
      // Antes de descartar, guarda no histórico o que já tinha sido feito.
      await _salvarCorridaAbandonada(sv, dia);
    }
    if (sv.livre || velho || dia == null || !eHoje) {
      await app.gravarRunSalvo(null);
      return false;
    }
    _RunSalvo.atual = sv;
    if (!context.mounted) return false;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => RunTela(dia: dia!)));
    return true;
  } catch (_) {
    await app.gravarRunSalvo(null);
    return false;
  }
}

