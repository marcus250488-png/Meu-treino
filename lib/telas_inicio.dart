part of 'telas.dart';

class InicioTela extends StatefulWidget {
  final void Function(int) irPara;
  const InicioTela({super.key, required this.irPara});
  @override
  State<InicioTela> createState() => _InicioEstado();
}

class _InicioEstado extends State<InicioTela> {
  late final PageController _pc;
  late int _sel; // 0 = Dom ... 6 = Sáb
  int _semOff = 0; // semanas à frente (+) ou atrás (-)

  @override
  void initState() {
    super.initState();
    _sel = 3; // hoje fica no meio da barra (índice 3 de 0..6)
    _pc = PageController(initialPage: _sel, viewportFraction: 0.94);
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _escolherDia(int i) {
    setState(() => _sel = i);
    _pc.animateToPage(i,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  Widget _avatar() {
    final f = app.foto;
    return GestureDetector(
      onTap: _conta,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: kAzul, width: 3),
        ),
        child: ClipOval(
          child: f == null
              ? const Icon(Icons.person)
              : Image.network(
                  f,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(Icons.person),
                ),
        ),
      ),
    );
  }

  void _conta() {
    final msg = ScaffoldMessenger.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: kSuperf,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (app.logado) ...[
                Text(app.nome ?? 'Conta Google', style: titulo(30)),
                const SizedBox(height: 4),
                Text(app.email ?? '', style: const TextStyle(color: kMudo)),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  style: estiloContorno,
                  onPressed: () async {
                    Navigator.pop(c);
                    await app.sair();
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('Sair da conta'),
                ),
              ] else ...[
                Text('Conta Google', style: titulo(30)),
                const SizedBox(height: 4),
                const Text('Entre para mostrar sua foto e seu nome.',
                    style: TextStyle(color: kMudo)),
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: estiloPrimario,
                  onPressed: () async {
                    Navigator.pop(c);
                    final e = await app.entrar();
                    if (e != null) {
                      msg.showSnackBar(SnackBar(content: Text(e)));
                    }
                  },
                  icon: const Icon(Icons.login),
                  label: const Text('Entrar com Google'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final hoje = DateTime.now();
        final hojeZero = DateTime(hoje.year, hoje.month, hoje.day);
        // Barra centrada em hoje: 3 dias antes, hoje, 3 dias depois.
        final semana = List.generate(
            7, (i) => hojeZero.add(Duration(days: i - 3 + 7 * _semOff)));
        // Progresso continua sendo da semana do calendário (domingo a sábado).
        final domingo = hojeZero
            .subtract(Duration(days: hoje.weekday % 7))
            .add(Duration(days: 7 * _semOff));
        final semanaCal =
            List.generate(7, (i) => domingo.add(Duration(days: i)));
        final nFeitos =
            semanaCal.where((d) => app.feitos.contains(chaveData(d))).length;
        final total = app.plano.length;
        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
            children: [
              Row(
                children: [
                  _avatar(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextoPlacar(
                            app.primeiroNome.isEmpty
                                ? 'Olá!'
                                : 'Olá, ${app.primeiroNome}!',
                            style: tituloPagina),
                        const Text('Seu progresso na semana',
                            style: TextStyle(color: kMudo)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _semOff--),
                    icon: const Icon(Icons.chevron_left, color: kMudo),
                  ),
                  GestureDetector(
                    onTap: _semOff == 0 ? null : () => setState(() => _semOff = 0),
                    child: Text(
                      _semOff == 0
                          ? 'Hoje'
                          : '${semana.first.day}/${semana.first.month} a ${semana.last.day}/${semana.last.month}  •  voltar para hoje',
                      style: const TextStyle(color: kMudo, fontSize: 13),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _semOff++),
                    icon: const Icon(Icons.chevron_right, color: kMudo),
                  ),
                ],
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v < -200) {
                    setState(() => _semOff++);
                  } else if (v > 200) {
                    setState(() => _semOff--);
                  }
                },
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (c, a) =>
                      FadeTransition(opacity: a, child: c),
                  child: Row(
                    key: ValueKey(_semOff),
                    children: [
                      for (var i = 0; i < 7; i++) _diaBtn(i, semana[i], hoje),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              if (app.plano.isEmpty)
                _vazio()
              else ...[
                SizedBox(
                  height: 420,
                  child: PageView.builder(
                    controller: _pc,
                    itemCount: 7,
                    onPageChanged: (i) => setState(() => _sel = i),
                    itemBuilder: (context, i) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _hero(context, semana[i], hoje),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 7; i++)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == _sel ? kAzul : branco(.25),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              const ProntidaoCard(),
              const SizedBox(height: 18),
              Vidro(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Progresso da semana', style: titulo(26)),
                    const SizedBox(height: 10),
                    Text('$nFeitos de $total treinos',
                        style: const TextStyle(color: kMudo)),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: total == 0
                            ? 0.0
                            : (nFeitos / total).clamp(0.0, 1.0).toDouble(),
                        minHeight: 10,
                        color: kAzul,
                        backgroundColor: branco(.1),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const RecuperacaoCard(),
              const PlatoCard(),
              const PeriodizacaoCard(),
              const ResumoSemanaCard(),
              const SizedBox(height: 14),
              const PassosCard(),
              const SizedBox(height: 14),
              const XpCard(),
              const SizedBox(height: 14),
              Material(
                color: branco(.07),
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const TreinoLivreTela()),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: branco(.14)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: kAzul.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.add_circle_outline,
                              color: kAzul),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Treino livre',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16)),
                              SizedBox(height: 3),
                              Text(
                                'Musculação ou cardio, fora do plano',
                                style: TextStyle(color: kMudo, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: kMudo),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Card Detalhes do plano de treino
              Material(
                color: branco(.07),
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const MeuPlanoTela()),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: branco(.14)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: kAzul.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.description_outlined, color: kAzul),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Detalhes do plano de treino',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700, fontSize: 16)),
                              SizedBox(height: 3),
                              Text(
                                'Veja seus dias treinados, objetivos e toda sua jornada de progresso',
                                style: TextStyle(color: kMudo, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: kMudo),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Card Seu desempenho
              Material(
                color: branco(.07),
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const DesempenhoTela()),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: branco(.14)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: kAzul.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.bar_chart_rounded, color: kAzul),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Seu desempenho',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700, fontSize: 16)),
                              SizedBox(height: 3),
                              Text(
                                'Veja quais grupos musculares você mais trabalhou',
                                style: TextStyle(color: kMudo, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: kMudo),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _diaBtn(int i, DateTime d, DateTime hoje) {
    final feito = app.feitos.contains(chaveData(d)) || app.fezAtividade(d);
    final sel = i == _sel;
    final temTreino = app.treinoNo(d) != null;
    // Quanto mais longe de hoje (posição 3), menor o retângulo.
    final dist = (i - 3).abs();
    return Expanded(
      flex: 15 - dist * 2,
      child: GestureDetector(
        onTap: () => _escolherDia(i),
        child: _envolveSel(sel, AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: EdgeInsets.symmetric(vertical: 10 - dist * 1.0),
          decoration: BoxDecoration(
            color: sel ? const Color(0xFF0A1F4D) : branco(.07),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: sel ? kAzul : branco(.12), width: 1),
          ),
          child: Column(
            children: [
              Text('${d.day}',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16 - dist * 1.0,
                      color: chaveData(d) == chaveData(hoje)
                          ? kAzul
                          : Colors.white)),
              Text(_sem[d.weekday % 7],
                  style: TextStyle(color: kMudo, fontSize: 13 - dist * 0.5)),
              const SizedBox(height: 8),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: feito ? kAzul : Colors.transparent,
                  border: Border.all(
                      color: feito || temTreino ? kAzul : branco(.25),
                      width: 2),
                ),
                child: feito
                    ? const Icon(Icons.check, size: 15)
                    : temTreino
                        ? Icon(Icons.check, size: 15, color: branco(.55))
                        : null,
              ),
            ],
          ),
        )),
      ),
    );
  }

  Widget _vazio() {
    return Vidro(
      child: Column(
        children: [
          const Icon(Icons.picture_as_pdf_outlined, size: 48, color: kMudo),
          const SizedBox(height: 10),
          Text('Nenhum treino ainda', style: titulo(28)),
          const SizedBox(height: 6),
          const Text('Importe o PDF do seu treino para começar.',
              textAlign: TextAlign.center, style: TextStyle(color: kMudo)),
          const SizedBox(height: 16),
          FilledButton(
            style: estiloPrimario,
            onPressed: () => abrirImportar(context, widget.irPara),
            child: const Text('Importar PDF'),
          ),
        ],
      ),
    );
  }

  Widget _chip(String g) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: branco(.1),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(g, style: const TextStyle(fontSize: 13)),
      );

  /// Borda desenhada POR CIMA da foto, para fechar os cantos arredondados.
  BoxDecoration get _bordaCard => BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: branco(.14)),
      );

  BoxDecoration get _decCard => BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF16233F), Color(0xFF0B0B0D), Colors.black],
        ),
      );

  Widget _linhaCardio(BuildContext context, DateTime data) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            style: estiloContornoFino,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => CardioTela(dia: data)),
            ),
            icon: const Icon(Icons.directions_run, size: 18),
            label: const FittedBox(
                fit: BoxFit.scaleDown, child: Text('Fazer cardio')),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            style: estiloContornoFino,
            onPressed: () => registrarCardioManual(context, data),
            icon: const Icon(Icons.add, size: 18),
            label: const FittedBox(
                fit: BoxFit.scaleDown, child: Text('Já fiz cardio')),
          ),
        ),
      ],
    );
  }

  Widget _conteudoDescanso(BuildContext context, DateTime data) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text('Descanso', style: titulo(46)),
        const SizedBox(height: 6),
        Text('Sem treino na ${_nomeDia(data)}.',
            style: const TextStyle(color: kMudo)),
        for (final f in app.sessoesDoDia(data))
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              f.cardio
                  ? '${f.rotulo} • ${f.resumoCardio}'
                  : '${f.rotulo} • ${(f.seg / 60).round()} min',
              textAlign: TextAlign.center,
              style: const TextStyle(color: kAzul),
            ),
          ),
        if (app.ajustes[chaveData(data)] == 'R' &&
            !DateUtils.dateOnly(data).isBefore(DateUtils.dateOnly(DateTime.now())))
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: OutlinedButton.icon(
              style: estiloContornoMini,
              onPressed: () => app.desfazerAjustesDesde(data),
              icon: const Icon(Icons.undo, size: 16),
              label: const Text('Voltar o treino para este dia'),
            ),
          ),
        const SizedBox(height: 18),
        _linhaCardio(context, data),
      ],
    );
  }

  Widget _hero(BuildContext context, DateTime data, DateTime hoje) {
    final eHoje = chaveData(data) == chaveData(hoje);
    final feito = app.feitos.contains(chaveData(data));
    final dia = app.treinoNo(data);

    if (dia == null) {
      return Container(
        clipBehavior: Clip.antiAlias,
        decoration: _decCard,
        foregroundDecoration: _bordaCard,
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                app.fotosFemininas
                    ? 'assets/fotos/f_descanso.jpg'
                    : 'assets/fotos/descanso.jpg',
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.35),
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => Image.asset(
                  'assets/fotos/descanso.jpg',
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.35),
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.0, 0.35, 0.65, 1.0],
                    colors: [
                      Color(0x33000000),
                      Color(0x00000000),
                      Color(0xCC000000),
                      Color(0xF5000000),
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: _conteudoDescanso(context, data),
              ),
            ),
          ],
        ),
      );
    }

    final grupos = dia.itens.map((e) => e.grupo).toSet().toList();
    final series = dia.itens.fold<int>(0, (s, e) => s + e.series);
    final ultima = app.ultimaSessaoDoDia(dia);
    final min = ultima != null
        ? (ultima.seg / 60).round().clamp(1, 600).toInt()
        : (series * (40 + app.descanso) / 60).round();
    final kcal = (min * 6.5).round();
    final dUlt = ultima == null ? null : DateTime.tryParse(ultima.data);
    final rotulo = feito ? 'Concluído' : (eHoje ? 'Treino do dia' : 'Programado');
    final foto = fotoDoDia(dia);
    final conteudo = Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(_nomeDia(data), style: titulo(46), textAlign: TextAlign.center),
        if (dia.foco.isNotEmpty)
          Text(dia.foco,
              textAlign: TextAlign.center,
              style: const TextStyle(color: kMudo)),
        const SizedBox(height: 14),
        Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: grupos.take(4).map(_chip).toList(),
          ),
        const SizedBox(height: 14),
        Text(
            '${dia.itens.length} exercícios • $series séries • ${ultima != null ? '$min min' : '~$min min'} • ~$kcal kcal',
            textAlign: TextAlign.center,
            style: const TextStyle(color: kMudo)),
        if (ultima != null && dUlt != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Último treino: ${dUlt.day.toString().padLeft(2, '0')}/${dUlt.month.toString().padLeft(2, '0')} • ${fmtTempo(ultima.seg)} • ${ultima.volume.round()} kg',
              textAlign: TextAlign.center,
              style: const TextStyle(color: kAzul, fontSize: 13),
            ),
          ),
        const SizedBox(height: 14),
        FilledButton(
          // Fora de hoje: cinza com a frase do Marcus (abre para ver a
          // lista, mas o inicio fica travado na tela do treino).
          style: eHoje
              ? estiloPrimario
              : FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF3A3A3C),
                  foregroundColor: Colors.white70,
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30)),
                ),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => TreinoTela(dia: dia, data: data)),
          ),
          // Dia de hoje ja concluido: frase do Marcus no botao
          // (continua clicavel, pode treinar de novo).
          child: Text((eHoje && feito)
              ? 'Já era por hoje 😎'
              : eHoje
                  ? 'Iniciar treino'
                  : DateUtils.dateOnly(data)
                          .isBefore(DateUtils.dateOnly(hoje))
                      ? 'Esse treino já foi feito'
                      : 'Calma que esse treino vai chegar'),
        ),
        const SizedBox(height: 10),
        _linhaCardio(context, data),
      ],
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _decCard,
      foregroundDecoration: _bordaCard,
      child: Stack(
        children: [
          if (foto != null) ...[
            Positioned.fill(
              child: Image.asset(
                fotoAsset(foto),
                fit: BoxFit.cover,
                alignment: Alignment(foto.ax, foto.ay),
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.0, 0.30, 0.58, 1.0],
                    colors: [
                      Color(0x33000000),
                      Color(0x00000000),
                      Color(0xCC000000),
                      Color(0xF5000000),
                    ],
                  ),
                ),
              ),
            ),
          ] else
            const Positioned(
              top: 30,
              left: 0,
              right: 0,
              child: Icon(Icons.fitness_center,
                  size: 150, color: Color.fromRGBO(0, 80, 230, .25)),
            ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: LayoutBuilder(
                builder: (context, cons) => FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomCenter,
                  child: SizedBox(width: cons.maxWidth, child: conteudo),
                ),
              ),
            ),
          ),
          // Selo (Treino do dia / Programado / Concluído): pequeno, no topo.
          Positioned(
            top: 8,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
                decoration: BoxDecoration(
                  color: kAzul,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(rotulo,
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const _diasLongos = [
  'Domingo',
  'Segunda-feira',
  'Terça-feira',
  'Quarta-feira',
  'Quinta-feira',
  'Sexta-feira',
  'Sábado'
];
String _nomeDia(DateTime d) => _diasLongos[d.weekday % 7];

// ---------- Detalhe do treino ----------
/// Indicador da fase atual do bloco de treino (progressão ou deload),
/// com aviso quando o app detecta queda de carga ou volume.
class PeriodizacaoCard extends StatelessWidget {
  const PeriodizacaoCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final fase = Periodizacao.faseAtual(app);
        final precisa = Periodizacao.precisaDeload(app);
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Vidro(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: (fase.deload ? Colors.amber : kAzul)
                            .withOpacity(.2),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                          fase.deload
                              ? Icons.battery_charging_full
                              : Icons.calendar_month,
                          color: fase.deload ? Colors.amber : kAzul),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Bloco de treino • ${fase.nome}',
                              style: titulo(20)),
                          const SizedBox(height: 2),
                          Text(
                              'Semana ${fase.semanaNoBloco} de 4 • ${fase.descricao}',
                              style: const TextStyle(
                                  color: kMudo, fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),
                if (precisa && !fase.deload) ...[
                  const SizedBox(height: 10),
                  const Text(
                      'Sinais de queda de carga ou volume: considere antecipar a semana leve, com cargas perto de 60% do normal.',
                      style: TextStyle(
                          color: Colors.amberAccent, fontSize: 13)),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Cartão de sugestão de semana leve no topo da tela do treino do dia.
class DeloadSugestaoCard extends StatelessWidget {
  const DeloadSugestaoCard({super.key});

  @override
  Widget build(BuildContext context) {
    final fase = Periodizacao.faseAtual(app);
    return Vidro(
      raio: 20,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.battery_charging_full,
                color: Colors.amber),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Semana leve sugerida', style: titulo(20)),
                const SizedBox(height: 2),
                Text(
                  fase.deload
                      ? 'Você está na semana de deload do bloco: treine com cerca de 60% das cargas habituais.'
                      : 'Queda de carga ou volume nas últimas 2 semanas. Vale antecipar o deload: cerca de 60% das cargas habituais hoje.',
                  style: const TextStyle(color: kMudo, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

