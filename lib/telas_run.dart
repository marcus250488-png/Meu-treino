part of 'telas.dart';

class RunTela extends StatefulWidget {
  final Dia dia;
  final bool livre;
  const RunTela({
    super.key,
    required this.dia,
    this.livre = false,
  });
  @override
  State<RunTela> createState() => _RunEstado();
}

class _RunEstado extends State<RunTela> with WidgetsBindingObserver {
  late List<int> _fila; // ordem dos exercícios; "Pular" manda o atual para o fim
  int get ei => _fila.first;
  int si = 0, seg = 0, descanso = 0, feitasSeries = 0;
  final Map<String, String> _rpeNome = {}; // nome do exercício -> Fácil/Ok/Pesado
  final Map<int, int> _extra = {}; // séries a mais por exercício (só nesta execução)
  final Map<int, bool> _crescTodas = {}; // 3/7 em todas as séries deste exercício
  int get seriesAtual => it.series + (_extra[ei] ?? 0);
  bool pausado = false;
  bool _terminou = false;
  bool _semPendentes = false;
  final List<String> _dispensados = []; // excluídos só de hoje (por nome)
  late DateTime _ultimoTick;
  int _acumPersist = 0;
  final Map<int, _ProgEx> _prog = {}; // progresso de exercícios deixados pela metade
  double volume = 0;
  // Série crescente: 3-4-5-6-7 reps com 15 s de pausa (total 25), só na última série.
  static const _crescReps = [3, 4, 5, 6, 7];
  bool _cresc = false;
  int _crescEtapa = 0, _crescPausa = 0;
  bool get _elegivelCresc {
    final g = norm(app.ex(it.exId)?.grupo ?? it.grupo);
    final n = norm(app.ex(it.exId)?.nome ?? it.nome);
    return g.contains('biceps') ||
        g.contains('triceps') ||
        g.contains('ombro') ||
        g.contains('antebraco') ||
        n.contains('antebraco');
  }

  late Timer _t;
  final _carga = TextEditingController();
  final _repeticoes = TextEditingController();
  final List<int> _repsEx = [];
  final List<_ResumoEx> resumo = [];
  final List<double> _cargasEx = [];
  final Set<String> _recordes = {}; // exercícios que bateram o recorde nesta sessão
  Item get it => widget.dia.itens[ei];

  @override
  void initState() {
    super.initState();
    // Bateria sem restrição: pedido uma vez, ao iniciar o treino
    // (momento do uso), para o Android não fechar o app na tela apagada.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) pedirBateriaUmaVez(context);
    });
    final salvo = _RunSalvo.atual;
    final continua = salvo != null &&
        salvo.dia == widget.dia.nome &&
        salvo.data == chaveData(DateTime.now()) &&
        salvo.livre == widget.livre;
    if (continua) {
      _restaurar(salvo!);
    } else {
      // Fila: só os exercícios que ainda faltam hoje (se já houve treino parcial).
      final n = widget.dia.itens.length;
      final todos = [for (var k = 0; k < n; k++) k];
      final pend = [
        for (final k in todos)
          if (!exercicioFeitoHoje(widget.dia, _nomeItem(widget.dia.itens[k])))
            k
      ];
      // Em treino normal, nunca recoloca exercícios já concluídos na fila.
      // Se todos foram feitos, a tela informa que o treino do dia já terminou.
      final base = widget.livre ? todos : pend;
      _semPendentes = !widget.livre && base.isEmpty;
      _fila = _semPendentes ? [0] : List<int>.of(base);
    }
    // Tudo feito/excluído, mas o treino não tinha sido gravado: grava agora.
    if (_semPendentes &&
        !widget.livre &&
        resumo.any((r) => !app.feitoHojeEx(r.nome, widget.dia.nome))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_terminou) _fim();
      });
    }
    _carregar();
    WidgetsBinding.instance.addObserver(this);
    _ultimoTick = DateTime.now();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      // Relógio real: se o app ficou em segundo plano, recupera o tempo perdido.
      final agora = DateTime.now();
      final dt = agora.difference(_ultimoTick).inSeconds;
      if (dt <= 0) return;
      _ultimoTick = _ultimoTick.add(Duration(seconds: dt));
      if (pausado) return;
      final descansoAntes = descanso;
      setState(() {
        seg += dt;
        descanso = descanso > dt ? descanso - dt : 0;
        if (_crescPausa > 0) {
          _crescPausa = _crescPausa > dt ? _crescPausa - dt : 0;
          if (_crescPausa == 0) HapticFeedback.heavyImpact();
        }
      });
      if (descansoAntes > 0 && descanso == 0) {
        // Fim do descanso: vibra duas vezes para avisar.
        HapticFeedback.heavyImpact();
        Future.delayed(const Duration(milliseconds: 280), HapticFeedback.heavyImpact);
      }
      _acumPersist += dt;
      if (_acumPersist >= 5) {
        _acumPersist = 0;
        _persistir();
      }
    });
  }

  /// Retoma o treino salvo. Tudo é casado pelo exercício (e não pela posição),
  /// então reordenar, trocar ou excluir na ficha não bagunça o treino, e
  /// exercício já concluído nunca volta para a fila.
  void _restaurar(_RunSalvo s) {
    final itens = widget.dia.itens;
    final n = itens.length;
    final antigo = s.plano.isEmpty
        ? [for (final i in itens) i.exId] // salvo por versão antiga: assume igual
        : s.plano;
    final mapa = <int, int>{}; // posição antiga -> posição atual
    final usados = <int>{};
    for (var k = 0; k < antigo.length; k++) {
      for (var j = 0; j < n; j++) {
        if (!usados.contains(j) && itens[j].exId == antigo[k]) {
          usados.add(j);
          mapa[k] = j;
          break;
        }
      }
    }
    bool igual = antigo.length == n;
    if (igual) {
      for (var k = 0; k < n; k++) {
        if (antigo[k] != itens[k].exId) igual = false;
      }
    }

    pausado = s.pausado;
    feitasSeries = s.feitasSeries;
    volume = s.volume;
    _rpeNome.addAll(s.rpe);
    resumo.addAll(s.resumo);
    _recordes.addAll(s.recordes);
    _dispensados.addAll(s.dispensados);
    for (final e in s.extra.entries) {
      final j = mapa[e.key];
      if (j != null) _extra[j] = e.value;
    }
    for (final e in s.crescTodas.entries) {
      final j = mapa[e.key];
      if (j != null) _crescTodas[j] = e.value;
    }
    for (final e in s.prog.entries) {
      final j = mapa[e.key];
      if (j != null) _prog[j] = e.value;
    }

    final feitos = {for (final r in resumo) r.nome};
    bool livreDeHoje(int j) {
      final nome = _nomeItem(itens[j]);
      return !feitos.contains(nome) &&
          !_dispensados.contains(nome) &&
          !app.feitoHojeEx(nome, widget.dia.nome);
    }

    // O exercício que estava no meio vira "progresso guardado" e volta sozinho
    // quando for a vez dele.
    final velhoPrimeiro = s.fila.isNotEmpty ? mapa[s.fila.first] : null;
    if (velhoPrimeiro != null &&
        livreDeHoje(velhoPrimeiro) &&
        (s.si > 0 || s.cargasEx.isNotEmpty)) {
      _prog[velhoPrimeiro] =
          _ProgEx(s.si, List<double>.of(s.cargasEx), List<int>.of(s.repsEx));
    }

    List<int> fila;
    if (igual) {
      fila = [
        for (final k in s.fila)
          if (mapa[k] != null && livreDeHoje(mapa[k]!)) mapa[k]!
      ];
      // Exercício novo na ficha entra no fim da fila.
      for (var j = 0; j < n; j++) {
        if (!fila.contains(j) && livreDeHoje(j)) fila.add(j);
      }
    } else {
      // A ficha mudou (reordenou/trocou/excluiu): vale a ordem atual da lista.
      fila = [for (var j = 0; j < n; j++) if (livreDeHoje(j)) j];
    }
    _semPendentes = fila.isEmpty;
    _fila = _semPendentes ? [0] : fila;

    final mesmoPrimeiro = velhoPrimeiro != null && _fila.first == velhoPrimeiro;
    _cresc = mesmoPrimeiro && s.cresc;
    _crescEtapa = mesmoPrimeiro ? s.crescEtapa : 0;
    // O cronômetro segue contando enquanto a tela esteve fechada.
    final dec = DateTime.now().difference(s.saiuEm).inSeconds;
    // Se não sobrou nada a fazer, o tempo vale o que estava marcado ao sair.
    seg = s.seg + ((s.pausado || _semPendentes) ? 0 : dec);
    if (mesmoPrimeiro) {
      descanso = s.pausado ? s.descanso : (s.descanso > dec ? s.descanso - dec : 0);
      _crescPausa =
          s.pausado ? s.crescPausa : (s.crescPausa > dec ? s.crescPausa - dec : 0);
    }
    if (!_semPendentes) _restaurarProgresso();
  }

  void _salvarProgresso() {
    if (si > 0 || _cargasEx.isNotEmpty) {
      _prog[ei] = _ProgEx(si, List<double>.of(_cargasEx), List<int>.of(_repsEx));
    }
    _cargasEx.clear();
    _repsEx.clear();
  }

  void _restaurarProgresso() {
    final p = _prog.remove(ei);
    si = p?.si ?? 0;
    _cargasEx
      ..clear()
      ..addAll(p?.cargas ?? const <double>[]);
    _repsEx
      ..clear()
      ..addAll(p?.reps ?? const <int>[]);
  }

  _RunSalvo _instantaneo() => _RunSalvo(
        dia: widget.dia.nome,
        data: chaveData(DateTime.now()),
        livre: widget.livre,
        pausado: pausado,
        fila: List<int>.of(_fila),
        si: si,
        seg: seg,
        descanso: descanso,
        feitasSeries: feitasSeries,
        rpe: Map<String, String>.of(_rpeNome),
        extra: Map<int, int>.of(_extra),
        crescTodas: Map<int, bool>.of(_crescTodas),
        cresc: _cresc,
        crescEtapa: _crescEtapa,
        crescPausa: _crescPausa,
        volume: volume,
        resumo: List<_ResumoEx>.of(resumo),
        cargasEx: List<double>.of(_cargasEx),
        repsEx: List<int>.of(_repsEx),
        recordes: Set<String>.of(_recordes),
        prog: Map<int, _ProgEx>.of(_prog),
        saiuEm: DateTime.now(),
        plano: [for (final i in widget.dia.itens) i.exId],
        dispensados: List<String>.of(_dispensados),
      );

  /// Guarda o treino em andamento no celular (sobrevive ao app ser fechado).
  void _persistir() {
    if (_terminou || widget.livre) return;
    try {
      app.gravarRunSalvo(jsonEncode(_instantaneo().toJson()));
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado != AppLifecycleState.resumed) _persistir();
    // Em descanso e o app foi para segundo plano: avisa quando o descanso acabar.
    if (estado == AppLifecycleState.paused && descanso > 0 && !pausado) {
      Notificacoes.agendarDescanso(descanso);
    } else if (estado == AppLifecycleState.resumed) {
      Notificacoes.cancelarDescanso();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!_terminou) {
      _RunSalvo.atual = _instantaneo();
      _persistir();
    }
    _t.cancel();
    _carga.dispose();
    _repeticoes.dispose();
    super.dispose();
  }

  void _carregar() {
    _carga.text = app.cargas[it.exId] ?? '';
    final padrao = int.tryParse(it.reps.replaceAll(RegExp(r'[^0-9]'), '')) ?? 10;
    _repeticoes.text = '$padrao';
  }

  /// Este exercício bateu o recorde de carga nesta sessão?
  bool _ehRecorde(String nome) => widget.dia.itens.any((i) =>
      _recordes.contains(i.exId) && (app.ex(i.exId)?.nome ?? i.nome) == nome);

  Future<void> _concluir() async {
    app.setCarga(it.exId, _carga.text.trim());
    final cg = double.tryParse(_carga.text.trim().replaceAll(',', '.')) ?? 0;
    final recAtual = app.recorde(app.ex(it.exId)?.nome ?? it.nome);
    if (cg > 0 && recAtual != null && cg > recAtual && _recordes.add(it.exId)) {
      celebrarRecorde(context, app.ex(it.exId)?.nome ?? it.nome, cg);
    }
    final usouCresc = _cresc;
    final repsFeitas = usouCresc
        ? 25
        : (int.tryParse(_repeticoes.text.trim()) ?? repsMedio(it.reps).round());
    volume += cg * repsFeitas;
    _repsEx.add(repsFeitas);
    feitasSeries++;
    _cargasEx.add(cg);
    _cresc = false;
    _crescEtapa = 0;
    _crescPausa = 0;
    if (si + 1 >= seriesAtual) {
      resumo.add(_ResumoEx(app.ex(it.exId)?.nome ?? it.nome, it.grupo,
          _repsEx.join(' / '), List<double>.from(_cargasEx),
          cresc: usouCresc));
      _cargasEx.clear();
      _repsEx.clear();
      await _perguntarRpe();
      if (!mounted) return;
    }
    if (si + 1 < seriesAtual) {
      setState(() {
        si++;
        descanso = descansoInteligente(it);
      });
    } else if (_fila.length > 1) {
      setState(() {
        _fila.removeAt(0);
        si = 0;
        descanso = descansoInteligente(it);
        _restaurarProgresso();
        _carregar();
      });
    } else {
      _fim();
    }
    _persistir();
  }

  /// Pula para o próximo; este volta ao fim da fila (só se ainda não há série feita).
  void _pular() {
    setState(() {
      _fila.add(_fila.removeAt(0));
      si = 0;
      descanso = 0;
      _restaurarProgresso();
      _carregar();
    });
  }

  /// RPE: como foi o exercício que acabou de terminar. Ajusta a sugestão da próxima vez.
  Future<void> _perguntarRpe() async {
    final nome = app.ex(it.exId)?.nome ?? it.nome;
    final escolha = await mostrarMenuApp(
      context,
      nome: 'Como foi $nome?',
      subtitulo: 'Isso ajusta a sugestão de carga da próxima vez.',
      opcoes: const [
        OpcaoMenu(
            rotulo: 'Fácil',
            icone: Icons.sentiment_very_satisfied_rounded,
            valor: 'Fácil'),
        OpcaoMenu(
            rotulo: 'Ok',
            icone: Icons.sentiment_satisfied_rounded,
            valor: 'Ok'),
        OpcaoMenu(
            rotulo: 'Pesado',
            icone: Icons.sentiment_very_dissatisfied_rounded,
            valor: 'Pesado'),
      ],
    );
    if (escolha != null) _rpeNome[nome] = escolha;
  }

  Future<void> _fim({bool parcial = false}) async {
    _terminou = true;
    _RunSalvo.atual = null;
    await app.gravarRunSalvo(null);
    _t.cancel();
    // Exercício que ficou pela metade entra no resumo como parcial.
    if (_cargasEx.isNotEmpty) {
      resumo.add(_ResumoEx(app.ex(it.exId)?.nome ?? it.nome, it.grupo,
          _repsEx.isEmpty ? it.reps : _repsEx.join(' / '), List<double>.from(_cargasEx)));
      _cargasEx.clear();
      _repsEx.clear();
    }
    // Exercícios deixados pela metade (ao trocar de exercício) entram como parciais.
    for (final e in _prog.entries) {
      if (e.value.cargas.isEmpty) continue;
      final item = widget.dia.itens[e.key];
      resumo.add(_ResumoEx(app.ex(item.exId)?.nome ?? item.nome, item.grupo,
          e.value.reps.isEmpty ? item.reps : e.value.reps.join(' / '), List<double>.of(e.value.cargas)));
    }
    _prog.clear();
    // Treino finalizado: conta só os exercícios que foram feitos (os não feitos
    // ficam de fora). Treino parcial mantém o total da ficha inteira.
    final feitosNomes = {for (final r in resumo) r.nome};
    var total = 0;
    for (var k = 0; k < widget.dia.itens.length; k++) {
      if (parcial || feitosNomes.contains(_nomeItem(widget.dia.itens[k]))) {
        total += widget.dia.itens[k].series + (_extra[k] ?? 0);
      }
    }
    if (parcial && feitasSeries == 0) {
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      return;
    }
    final sessao = Sessao(
      data: DateTime.now().toIso8601String(),
      dia: widget.dia.nome,
      seg: seg,
      series: feitasSeries,
      seriesTotal: total,
      volume: volume,
      completo: !parcial,
      livre: widget.livre,
      detalhes: [
        for (final r in resumo)
          {
            'nome': r.nome,
            'grupo': r.grupo,
            'reps': r.reps,
            'cargas': r.cargas,
            'rpe': _rpeNome[r.nome] ?? '',
            if (r.cresc) 'cresc': true,
            if (_ehRecorde(r.nome)) 'pr': true,
          },
      ],
    );
    await app.addSessao(sessao);
    if (!parcial && !widget.livre) await app.concluirDia(DateTime.now());
    if (!mounted) return;
    final nav = Navigator.of(context);
    final acao = await mostrarPainelApp<String>(
      context,
      fechavel: false,
      builder: (c) => PainelApp(
        nome: parcial ? 'Treino parcial salvo' : 'Treino concluído',
        icone: parcial
            ? Icons.check_circle_outline_rounded
            : Icons.emoji_events_rounded,
        cor: parcial ? kAzul : kOuro,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                'Duração: ${_fmt(seg)}\nSéries: $feitasSeries de $total\nVolume: ${volume.round()} kg',
                style: const TextStyle(color: kMudo, fontSize: 15)),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final r in resumo)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text('• ${r.nome}\n   ${r.texto}',
                            style: const TextStyle(
                                color: kMudo, fontSize: 13)),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  style: estiloContornoFino.copyWith(
                    minimumSize:
                        const WidgetStatePropertyAll(Size.fromHeight(50)),
                  ),
                  onPressed: () => Navigator.pop(c, 'cardio'),
                  child: const Text('Fazer cardio'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  style: estiloContornoFino.copyWith(
                    minimumSize:
                        const WidgetStatePropertyAll(Size.fromHeight(50)),
                  ),
                  onPressed: () => Navigator.pop(c, 'share'),
                  child: const Text('Compartilhar'),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: estiloPrimario.copyWith(
                  minimumSize:
                      const WidgetStatePropertyAll(Size.fromHeight(50)),
                  textStyle: const WidgetStatePropertyAll(
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
                onPressed: () => Navigator.pop(c, 'ok'),
                child: const Text('OK'),
              ),
            ),
          ],
        ),
      ),
    );
    nav.popUntil((r) => r.isFirst);
    if (acao == 'share') {
      nav.push(MaterialPageRoute(
          builder: (_) => CompartilharTela(sessao: sessao)));
    }
    if (acao == 'cardio') {
      nav.push(MaterialPageRoute(builder: (_) => const CardioTela()));
    }
  }

  /// Finaliza o treino agora: salva o que foi feito e manda embora.
  /// Exercícios que não foram feitos ficam de fora de hoje.
  Future<void> _encerrar() async {
    final restantes = _fila.length - (_cargasEx.isNotEmpty ? 1 : 0);
    final ok = await confirmarApp(
      context,
      nome: 'Finalizar treino?',
      texto: feitasSeries == 0
          ? 'Nenhuma série foi concluída, então nada será salvo.'
          : 'Vamos salvar o treino com $feitasSeries séries feitas.' +
              (restantes > 0
                  ? '\n\n$restantes exercício(s) não feito(s) ficam de fora de hoje.'
                  : ''),
      icone: Icons.flag_rounded,
      rotuloCancelar: 'Continuar treinando',
      rotuloOk: feitasSeries == 0 ? 'Sair' : 'Finalizar',
    );
    if (ok == true) await _fim(parcial: feitasSeries == 0);
  }

  /// Tira o exercício atual só do treino de hoje (a ficha não muda).
  Future<void> _excluirDeHoje() async {
    final nome = _nomeItem(it);
    final ok = await confirmarApp(
      context,
      nome: 'Excluir $nome de hoje?',
      texto: _cargasEx.isNotEmpty
          ? 'Ele sai do treino de hoje e as ${_cargasEx.length} séries já feitas ficam salvas. A ficha continua igual.'
          : 'Ele sai do treino de hoje. A ficha continua igual.',
      icone: Icons.delete_outline_rounded,
      rotuloOk: 'Excluir',
      perigo: true,
    );
    if (ok != true || !mounted) return;
    if (_cargasEx.isNotEmpty) {
      // Séries já feitas ficam no resumo (e o exercício fica travado).
      resumo.add(_ResumoEx(nome, it.grupo, _repsEx.join(' / '),
          List<double>.from(_cargasEx)));
      _cargasEx.clear();
      _repsEx.clear();
    } else {
      _dispensados.add(nome);
    }
    if (_fila.length <= 1) {
      // Era o último: não sobra nada para fazer.
      await _fim(parcial: feitasSeries == 0);
      return;
    }
    setState(() {
      _fila.removeAt(0);
      si = 0;
      descanso = 0;
      _cresc = false;
      _crescEtapa = 0;
      _crescPausa = 0;
      _restaurarProgresso();
      _carregar();
    });
    _persistir();
  }

  @override
  Widget build(BuildContext context) {
    if (_semPendentes) {
      return Scaffold(
        appBar: AppBar(title: TextoPlacar(widget.dia.nome, style: tituloPagina, umaLinha: true)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle_outline, color: kAzul, size: 52),
                const SizedBox(height: 14),
                Text('Treino de hoje concluído', style: titulo(24)),
                const SizedBox(height: 8),
                const Text('Todos os exercícios deste treino já foram registrados hoje.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: kMudo)),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Voltar'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final nome = app.ex(it.exId)?.nome ?? it.nome;
    final rm = app.umRM(nome);
    final rmSugerida = app.cargaSugeridaAjustada(nome);
    final ajustePront = app.fatorProntidaoHoje();
    final prox = _fila.length > 1 ? widget.dia.itens[_fila[1]] : null;
    return Scaffold(
      bottomNavigationBar: const SpotifyMiniPlayer(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.keyboard_arrow_down, size: 32),
                ),
                IconButton(
                  tooltip: 'Finalizar treino',
                  onPressed: _encerrar,
                  icon: const Icon(Icons.stop_circle_outlined, size: 30),
                ),
                const Spacer(),
                Vidro(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
                  raio: 30,
                  onTap: () => setState(() => pausado = !pausado),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_fmt(seg), style: titulo(26)),
                      const SizedBox(width: 10),
                      Icon(pausado
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded),
                    ],
                  ),
                ),
                const Spacer(),
                const SizedBox(width: 60),
              ],
            ),
            const SizedBox(height: 16),
            cartaoBanco(context, it, prox, descanso),
            Vidro(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(nome, style: titulo(30)),
                  Text(
                      '${it.grupo} • exercício ${ei + 1} de ${widget.dia.itens.length}',
                      style: const TextStyle(color: kMudo)),
                  if (rm != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                          '1RM est.: ${fmtNum(rm)} kg'
                          '${rmSugerida != null ? ' • sugerido: ${fmtNum(rmSugerida)} kg' : ''}'
                          '${ajustePront != null && ajustePront < 1 ? ' • ajustado pela prontidão' : ''}',
                          style: const TextStyle(
                              color: kAzul,
                              fontSize: 13,
                              fontWeight: FontWeight.w600)),
                    ),
                  const SizedBox(height: 10),
                  BarraFantasma(nome: nome, cargaController: _carga),
                  if (_recordes.contains(it.exId))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.amber,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Text('Recorde! Maior carga',
                            style: TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                  if ((app.obs[it.exId] ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('Obs: ${app.obs[it.exId]}',
                          style: const TextStyle(color: Colors.amberAccent)),
                    ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: branco(.045),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: branco(.10)),
                    ),
                    child: SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      activeColor: kAzul,
                      title: const Text('Método 3/7 em todas as séries',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      subtitle: const Text('3, 4, 5, 6 e 7 repetições com 15 s de pausa',
                          style: TextStyle(color: kMudo, fontSize: 11)),
                      value: _crescTodas[ei] ?? false,
                      onChanged: (v) => setState(() {
                        _crescTodas[ei] = v;
                        _persistir();
                      }),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: List.generate(
                      seriesAtual,
                      (i) => Expanded(
                        child: Container(
                          height: 8,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: i < si ? kAzul : branco(.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _cresc
                      ? _crescW()
                      : (descanso > 0 ? _descansoW() : _serieW()),
                ],
              ),
            ),
            if (prox != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text('Próximo: ${prox.nome}',
                    style: const TextStyle(color: kMudo)),
              ),
            if (si == 0 && _fila.length > 1 && !_cresc)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: OutlinedButton.icon(
                  style: estiloContornoFino,
                  onPressed: _pular,
                  icon: const Icon(Icons.skip_next, size: 18),
                  label: const Text('Pular para o próximo'),
                ),
              ),
            if (!_cresc)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: OutlinedButton.icon(
                style: estiloContornoFino,
                onPressed: () => setState(() => _extra[ei] = (_extra[ei] ?? 0) + 1),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Adicionar 1 série'),
              ),
            ),
            if (!_cresc)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: estiloContornoFino.merge(OutlinedButton.styleFrom(
                            foregroundColor: Colors.redAccent,
                            side: const BorderSide(color: Colors.redAccent))),
                        onPressed: _excluirDeHoje,
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Excluir exercício')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: estiloPrimario,
                        onPressed: _encerrar,
                        icon: const Icon(Icons.flag_outlined, size: 18),
                        label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Finalizar treino')),
                      ),
                    ),
                  ],
                ),
              ),
            if (resumo.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('Resumo do treino', style: titulo(26)),
              const SizedBox(height: 8),
              for (final r in resumo)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Vidro(
                    padding: const EdgeInsets.all(14),
                    raio: 20,
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle, color: kAzul),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.nome,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 2),
                              Text('${r.grupo} • ${r.texto}',
                                  style: const TextStyle(
                                      color: kMudo, fontSize: 13)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _serieW() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Série ${si + 1} de $seriesAtual', style: titulo(26)),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 150,
                    child: TextField(
                      controller: _repeticoes,
                      keyboardType: TextInputType.number,
                      style: titulo(54),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        hintText: '15',
                      ),
                    ),
                  ),
                  const Text('Repetições • toque para editar',
                      style: TextStyle(color: kMudo, fontSize: 12)),
                ],
              ),
            ),
            SizedBox(
              width: 140,
              child: TextField(
                controller: _carga,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                decoration: InputDecoration(
                  labelText: 'Carga (kg)',
                  filled: true,
                  fillColor: branco(.08),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: BotaoVerExecucao(
              exId: it.exId, nome: app.ex(it.exId)?.nome ?? it.nome),
        ),
        const SizedBox(height: 14),
        if ((_crescTodas[ei] ?? false) || (si + 1 >= seriesAtual && _elegivelCresc)) ...[
          OutlinedButton.icon(
            style: estiloContornoFino.merge(
                OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48))),
            onPressed: () => setState(() {
              _cresc = true;
              _crescEtapa = 0;
              _crescPausa = 0;
            }),
            icon: const Icon(Icons.stacked_line_chart),
            label: Text((_crescTodas[ei] ?? false)
                ? 'Iniciar método 3/7 nesta série'
                : 'Série crescente (3-4-5-6-7)'),
          ),
          const SizedBox(height: 10),
        ],
        FilledButton.icon(
          style: estiloPrimario,
          onPressed: _concluir,
          icon: const Icon(Icons.check),
          label: const Text('Concluir série'),
        ),
      ],
    );
  }

  void _crescAvanca() {
    if (_crescEtapa < _crescReps.length - 1) {
      setState(() {
        _crescEtapa++;
        _crescPausa = 15;
      });
    } else {
      _concluir();
    }
  }

  Widget _crescW() {
    final ultima = _crescEtapa == _crescReps.length - 1;
    if (_crescPausa > 0) {
      return Column(
        children: [
          const Center(
              child: Text('Pausa curta', style: TextStyle(color: kMudo))),
          Center(child: Text('$_crescPausa', style: titulo(96))),
          Center(
              child: Text('Próxima: ${_crescReps[_crescEtapa]} repetições',
                  style: const TextStyle(color: kMudo))),
          const SizedBox(height: 14),
          FilledButton(
            style: estiloPrimario,
            onPressed: () => setState(() => _crescPausa = 0),
            child: const Text('Pular pausa'),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Série crescente • etapa ${_crescEtapa + 1} de ${_crescReps.length}',
            style: titulo(26)),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${_crescReps[_crescEtapa]}', style: titulo(54)),
                  const Text('Repetições (total 25)',
                      style: TextStyle(color: kMudo)),
                ],
              ),
            ),
            SizedBox(
              width: 140,
              child: TextField(
                controller: _carga,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                decoration: InputDecoration(
                  labelText: 'Carga (kg)',
                  filled: true,
                  fillColor: branco(.08),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: estiloPrimario,
          onPressed: _crescAvanca,
          icon: const Icon(Icons.check),
          label: Text(ultima
              ? 'Concluir série crescente'
              : 'Fiz as ${_crescReps[_crescEtapa]} reps'),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: () => setState(() {
              _cresc = false;
              _crescEtapa = 0;
              _crescPausa = 0;
            }),
            child: const Text('Cancelar e voltar à série normal'),
          ),
        ),
      ],
    );
  }

  Widget _descansoW() {
    return Column(
      children: [
        const Center(
          child: Text(
            'Descanso',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: 3,
                color: Color(0xFF9AA0A8)),
          ),
        ),
        Center(child: Text(_fmt(descanso), style: titulo(96))),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: estiloContorno,
                onPressed: () => setState(() => descanso += 15),
                child: const Text('+15 s'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                style: estiloPrimario,
                onPressed: () => setState(() => descanso = 0),
                child: const Text('Pular'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ---------- Biblioteca ----------
