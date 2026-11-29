import 'package:flutter/material.dart';
import 'state.dart';
import 'telas.dart';
import 'fotos.dart';
import 'cardio.dart';
import 'dialogos.dart';

final _estiloContornoPlano = OutlinedButton.styleFrom(
  foregroundColor: Colors.white,
  minimumSize: const Size.fromHeight(56),
  shape: const StadiumBorder(),
  side: const BorderSide(color: Color(0xFF0050E6), width: 0.8),
  textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
);

const _nomesDiaSemana = {
  1: 'Segunda-feira',
  2: 'Terça-feira',
  3: 'Quarta-feira',
  4: 'Quinta-feira',
  5: 'Sexta-feira',
  6: 'Sábado',
  7: 'Domingo',
};

/// Abre a biblioteca para escolher um exercício. Devolve null se cancelar.
Future<Exercicio?> escolherExercicio(BuildContext context) {
  return Navigator.push<Exercicio>(
    context,
    MaterialPageRoute(builder: (_) => const BibliotecaTela(selecionar: true)),
  );
}

/// Troca o exercício de um item mantendo séries/repetições. true = mudou.
Future<bool> trocarExercicio(BuildContext context, Item it) async {
  final e = await escolherExercicio(context);
  if (e == null) return false;
  it.exId = e.id;
  it.nome = e.nome;
  it.grupo = e.grupo;
  return true;
}

Future<bool> editarSeriesReps(BuildContext context, Item it) async {
  final r = await mostrarPainelApp<bool>(
    context,
    builder: (_) => _DialogoSeries(it: it),
  );
  return r == true;
}

class _DialogoSeries extends StatefulWidget {
  final Item it;
  const _DialogoSeries({required this.it});
  @override
  State<_DialogoSeries> createState() => _DialogoSeriesEstado();
}

class _DialogoSeriesEstado extends State<_DialogoSeries> {
  late final TextEditingController _s, _r;
  @override
  void initState() {
    super.initState();
    _s = TextEditingController(text: '${widget.it.series}');
    _r = TextEditingController(text: widget.it.reps);
  }

  @override
  void dispose() {
    _s.dispose();
    _r.dispose();
    super.dispose();
  }

  void _passo(int d) {
    final n = (int.tryParse(_s.text.trim()) ?? widget.it.series) + d;
    setState(() => _s.text = '${n.clamp(1, 20)}');
  }

  Widget _botaoRedondo(IconData ic, VoidCallback f) => InkWell(
        customBorder: const CircleBorder(),
        onTap: f,
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: kAzul.withOpacity(.18),
            border: Border.all(color: kAzul.withOpacity(.6)),
          ),
          child: Icon(ic, color: Colors.white),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return PainelApp(
      nome: 'Séries e repetições',
      subtitulo: widget.it.nome,
      icone: Icons.tune_rounded,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _botaoRedondo(Icons.remove_rounded, () => _passo(-1)),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _s,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  style: titulo(30),
                  decoration: campoApp('Séries'),
                ),
              ),
              const SizedBox(width: 12),
              _botaoRedondo(Icons.add_rounded, () => _passo(1)),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _r,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            decoration: campoApp('Repetições', dica: 'ex.: 10-12'),
          ),
          const SizedBox(height: 22),
          BotoesPainel(
            onCancelar: () => Navigator.pop(context, false),
            onOk: () {
              final s = int.tryParse(_s.text.trim());
              final r = _r.text.replaceAll(RegExp(r'\s'), '');
              if (s != null && s > 0) widget.it.series = s;
              if (r.isNotEmpty) widget.it.reps = r;
              Navigator.pop(context, true);
            },
          ),
        ],
      ),
    );
  }
}

/// Lista de exercícios com arrastar para reordenar, trocar e excluir.
class ListaItensEditavel extends StatelessWidget {
  final List<Item> itens;
  final VoidCallback onChanged;
  const ListaItensEditavel(
      {super.key, required this.itens, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return ReorderableListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      onReorder: (a, b) {
        if (b > a) b--;
        final it = itens.removeAt(a);
        itens.insert(b, it);
        onChanged();
      },
      children: [
        for (var i = 0; i < itens.length; i++)
          Padding(
            key: ObjectKey(itens[i]),
            padding: const EdgeInsets.only(bottom: 8),
            child: _linha(context, i),
          ),
      ],
    );
  }

  Widget _linha(BuildContext context, int i) {
    final it = itens[i];
    final nome = app.ex(it.exId)?.nome ?? it.nome;
    return Material(
      color: branco(.07),
      borderRadius: BorderRadius.circular(18),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: i,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 18),
              child: Icon(Icons.drag_handle, color: kMudo),
            ),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                if (await trocarExercicio(context, it)) onChanged();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(nome,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 15)),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(it.grupo,
                            style:
                                const TextStyle(color: kMudo, fontSize: 12)),
                        const SizedBox(width: 6),
                        const Icon(Icons.swap_horiz, size: 14, color: kAzul),
                        const Text(' trocar',
                            style: TextStyle(color: kAzul, fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              if (await editarSeriesReps(context, it)) onChanged();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: Text('${it.series}×${it.reps}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
          IconButton(
            tooltip: 'Excluir exercício',
            onPressed: () {
              itens.removeAt(i);
              onChanged();
            },
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
          ),
        ],
      ),
    );
  }
}

Future<void> adicionarExercicioA(
    BuildContext context, List<Item> itens, VoidCallback onChanged) async {
  final e = await escolherExercicio(context);
  if (e == null) return;
  itens.add(Item(
      exId: e.id, nome: e.nome, grupo: e.grupo, series: 3, reps: '10-12'));
  onChanged();
}

// ---------- Editar um dia do plano ----------
class EditarDiaTela extends StatefulWidget {
  final Dia dia;
  const EditarDiaTela({super.key, required this.dia});
  @override
  State<EditarDiaTela> createState() => _EditarDiaEstado();
}

class _EditarDiaEstado extends State<EditarDiaTela> {
  late final TextEditingController _foco;

  @override
  void initState() {
    super.initState();
    _foco = TextEditingController(text: widget.dia.foco);
  }

  @override
  void dispose() {
    _foco.dispose();
    super.dispose();
  }

  void _mudou() {
    setState(() {});
    app.atualizarPlano();
  }

  @override
  Widget build(BuildContext context) {
    final dia = widget.dia;
    return Scaffold(
      appBar: AppBar(title: Text('Editar ${dia.nome}', style: titulo(26))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          TextField(
            controller: _foco,
            onChanged: (v) {
              dia.foco = v;
              app.atualizarPlano();
            },
            decoration: InputDecoration(
              labelText: 'Foco do dia',
              filled: true,
              fillColor: branco(.08),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text('Imagem de fundo do dia',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Automática'),
                selected: dia.imagem == null,
                onSelected: (_) {
                  dia.imagem = null;
                  _mudou();
                },
              ),
              for (final f in fotosDisponiveis)
                ChoiceChip(
                  label: Text(f.rotulo),
                  selected: dia.imagem == f.chave,
                  onSelected: (_) {
                    dia.imagem = f.chave;
                    _mudou();
                  },
                ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Segure e arraste ≡ para reordenar. Toque no nome para trocar o exercício.',
            style: TextStyle(color: kMudo, fontSize: 12),
          ),
          const SizedBox(height: 10),
          ListaItensEditavel(itens: dia.itens, onChanged: _mudou),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: _estiloContornoPlano,
            onPressed: () => adicionarExercicioA(context, dia.itens, _mudou),
            icon: const Icon(Icons.add),
            label: const Text('Adicionar exercício'),
          ),
        ],
      ),
    );
  }
}

// ---------- Editar o plano inteiro ----------
class EditarPlanoTela extends StatefulWidget {
  const EditarPlanoTela({super.key});

  @override
  State<EditarPlanoTela> createState() => _EditarPlanoEstado();
}

class _EditarPlanoEstado extends State<EditarPlanoTela> {
  Future<void> _novoDia(BuildContext context) async {
    final usados = app.plano.map((d) => d.weekday).toSet();
    final livres = [for (var i = 1; i <= 7; i++) if (!usados.contains(i)) i];
    if (livres.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Todos os dias já têm treino.')));
      return;
    }
    final wd = await mostrarMenuApp<int>(
      context,
      nome: 'Qual dia da semana?',
      subtitulo: 'Escolha o dia do novo treino',
      opcoes: [
        for (final w in livres)
          OpcaoMenu<int>(w, Icons.calendar_today_rounded, _nomesDiaSemana[w]!),
      ],
    );
    if (wd == null) return;
    final d = Dia(nome: _nomesDiaSemana[wd]!, weekday: wd, itens: []);
    await app.adicionarDia(d);
    if (!context.mounted) return;
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => EditarDiaTela(dia: d)));
  }

  Future<void> _excluir(BuildContext context, Dia d) async {
    final ok = await mostrarPainelApp<bool>(
      context,
      builder: (c) => PainelApp(
        nome: 'Excluir ${d.nome}?',
        icone: Icons.delete_outline_rounded,
        cor: Colors.redAccent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('O treino desse dia será removido do plano.',
                style: TextStyle(color: kMudo, fontSize: 15)),
            const SizedBox(height: 22),
            BotoesPainel(
              rotuloOk: 'Excluir',
              onCancelar: () => Navigator.pop(c, false),
              onOk: () => Navigator.pop(c, true),
            ),
          ],
        ),
      ),
    );
    if (ok == true) await app.removerDia(d);
  }

  void _reordenar(List<Dia> dias, int antigo, int novo) {
    if (novo > antigo) novo--;
    final movido = dias.removeAt(antigo);
    dias.insert(novo, movido);
    // Mantém os dias da semana que já estavam ocupados, mas troca os treinos
    // entre essas posições. Assim, arrastar segunda para o fim vira sexta.
    final posicoes = [...app.plano.map((d) => d.weekday)]..sort();
    for (var i = 0; i < dias.length; i++) {
      dias[i].weekday = posicoes[i];
      dias[i].nome = _nomesDiaSemana[posicoes[i]]!;
    }
    app.atualizarPlano();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Editar plano', style: titulo(28))),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final dias = [...app.plano]
            ..sort((a, b) => a.weekday.compareTo(b.weekday));
          return ReorderableListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            buildDefaultDragHandles: false,
            onReorder: (a, b) => _reordenar(dias, a, b),
            header: const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Toque em um dia para editar. Segure no ícone de arrastar e mova para mudar a ordem dos dias.',
                style: TextStyle(color: kMudo),
              ),
            ),
            footer: Column(
              children: [
                const SizedBox(height: 14),
                _BotaoVidro(
                  texto: 'Adicionar dia',
                  cores: const [
                    Color(0xFF1456FF),
                    Color(0xFF1E8CFF),
                    Color(0xFF22E6F5),
                  ],
                  brilho: const Color(0xFF1E9BFF),
                  leading: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _CirculoVidro(
                          child: const Icon(Icons.add_rounded,
                              color: Colors.white, size: 30)),
                      const SizedBox(width: 12),
                      const Icon(Icons.calendar_month_outlined,
                          color: Colors.white, size: 30),
                    ],
                  ),
                  onTap: () => _novoDia(context),
                ),
                const SizedBox(height: 14),
                _BotaoVidro(
                  texto: 'Importar novo PDF',
                  cores: const [
                    Color(0xFF5B2BFF),
                    Color(0xFF8E1BD0),
                    Color(0xFFFF2DB4),
                  ],
                  brilho: const Color(0xFFB030FF),
                  leading: const _IconePdf(),
                  onTap: () => abrirImportar(context,
                      (_) => Navigator.of(context).popUntil((r) => r.isFirst)),
                ),
              ],
            ),
            children: [
              for (var i = 0; i < dias.length; i++)
                Padding(
                  key: ObjectKey(dias[i]),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _CartaoDiaPlano(
                    dia: dias[i],
                    indice: i,
                    onAbrir: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => EditarDiaTela(dia: dias[i])),
                    ),
                    onExcluir: () => _excluir(context, dias[i]),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ---------- Cartão do dia (Editar plano) ----------
/// Cor do dia conforme o grupo principal (mesmas cores dos ícones dos exercícios).
EstiloGrupo _estiloDoDia(Dia d) {
  final foto = fotoDoDia(d);
  if (foto == null) return estiloGrupo('');
  return estiloGrupo(foto.chave);
}

class _CartaoDiaPlano extends StatelessWidget {
  final Dia dia;
  final int indice;
  final VoidCallback onAbrir;
  final VoidCallback onExcluir;
  const _CartaoDiaPlano({
    required this.dia,
    required this.indice,
    required this.onAbrir,
    required this.onExcluir,
  });

  @override
  Widget build(BuildContext context) {
    final foto = fotoDoDia(dia);
    final est = _estiloDoDia(dia);
    final cor = est.cor;
    final cartao = Container(
      height: 100,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cor.withOpacity(.32), width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Material(
          color: const Color(0xFF0B0B0D),
          child: InkWell(
            onTap: onAbrir,
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        cor.withOpacity(.42),
                        const Color(0xFF0B0B0D),
                        const Color(0xFF0B0B0D),
                      ],
                      stops: const [0, .6, 1],
                    ),
                  ),
                ),
                if (foto != null)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: 170,
                    child: ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (r) => const LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [Colors.transparent, Colors.white, Colors.white],
                        stops: [0, .5, 1],
                      ).createShader(r),
                      child: Image.asset(
                        fotoAsset(foto),
                        fit: BoxFit.cover,
                        alignment: Alignment(foto.ax, -0.7),
                        gaplessPlayback: true,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 6, 2, 6),
                  child: Row(
                    children: [
                      ReorderableDragStartListener(
                        index: indice,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 14),
                          child: Icon(Icons.drag_handle_rounded,
                              color: branco(.75), size: 25),
                        ),
                      ),
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: cor.withOpacity(.18),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: cor.withOpacity(.45)),
                        ),
                        child: Icon(est.icone, color: cor, size: 23),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(dia.nome, style: titulo(26)),
                            if (dia.foco.isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(top: 1),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 2),
                                decoration: BoxDecoration(
                                  color: cor.withOpacity(.28),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: cor.withOpacity(.4)),
                                ),
                                child: Text(
                                  dia.foco,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white),
                                ),
                              ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Icon(Icons.fitness_center,
                                    size: 14, color: branco(.8)),
                                const SizedBox(width: 6),
                                Text('${dia.itens.length} exercícios',
                                    style: TextStyle(
                                        fontSize: 12, color: branco(.85))),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Excluir dia',
                        onPressed: onExcluir,
                        icon: Icon(Icons.delete_outline, color: branco(.62)),
                      ),
                      const Icon(Icons.chevron_right, color: Colors.white),
                      const SizedBox(width: 2),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // Entrada suave: sobe e aparece, um card depois do outro.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + indice * 90),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 22 * (1 - v)), child: child),
      ),
      child: cartao,
    );
  }
}

// ---------- Botões de vidro (Adicionar dia / Importar PDF) ----------
class _CirculoVidro extends StatelessWidget {
  final Widget child;
  const _CirculoVidro({required this.child});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withOpacity(.20),
        border: Border.all(color: Colors.white.withOpacity(.45), width: 1.2),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(.18), blurRadius: 8),
        ],
      ),
      child: Center(child: child),
    );
  }
}

class _IconePdf extends StatelessWidget {
  const _IconePdf();
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 48,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: 0,
            top: 0,
            child: Icon(Icons.description_outlined,
                color: Colors.white, size: 42),
          ),
          Positioned(
            right: -4,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text('PDF',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF3A1AA8))),
            ),
          ),
        ],
      ),
    );
  }
}

/// Botão "vidro": gradiente colorido, borda clara, brilho no topo e luz em volta.
class _BotaoVidro extends StatelessWidget {
  final String texto;
  final List<Color> cores;
  final Color brilho;
  final Widget leading;
  final VoidCallback onTap;
  const _BotaoVidro({
    required this.texto,
    required this.cores,
    required this.brilho,
    required this.leading,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 68,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: cores,
        ),
        border: Border.all(color: Colors.white.withOpacity(.38), width: 1.2),
        boxShadow: [
          BoxShadow(color: brilho.withOpacity(.50), blurRadius: 24, spreadRadius: -3),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // reflexo de vidro no topo
              IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withOpacity(.22),
                        Colors.white.withOpacity(0),
                      ],
                      stops: const [0, .55],
                    ),
                  ),
                ),
              ),
              // contorno interno
              IgnorePointer(
                child: Container(
                  margin: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withOpacity(.16)),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    leading,
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        texto,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: titulo(29).copyWith(
                          shadows: [
                            Shadow(
                                color: Colors.black.withOpacity(.25),
                                blurRadius: 6,
                                offset: const Offset(0, 2)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- Treino livre ----------
class TreinoLivreTela extends StatefulWidget {
  const TreinoLivreTela({super.key});
  @override
  State<TreinoLivreTela> createState() => _TreinoLivreEstado();
}

class _TreinoLivreEstado extends State<TreinoLivreTela> {
  final Dia livre =
      Dia(nome: 'Treino livre', weekday: DateTime.now().weekday, itens: []);

  void _mudou() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Treino livre', style: titulo(28))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CardioTela()),
            ),
            child: Container(
              height: 130,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: branco(.14)),
                color: Colors.black,
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      'assets/fotos/cardio.jpg',
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.75),
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [Color(0xEE000000), Color(0x22000000)],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Cardio', style: titulo(36)),
                              const Text(
                                  'Esteira, bike, corrida, escada e mais',
                                  style:
                                      TextStyle(color: kMudo, fontSize: 13)),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: Colors.white),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text('Musculação', style: titulo(26)),
          const SizedBox(height: 4),
          const Text(
            'Monte um treino na hora, fora do seu plano. Ele entra no histórico e marca o dia na semana, mas não conta como treino do plano.',
            style: TextStyle(color: kMudo),
          ),
          const SizedBox(height: 14),
          ListaItensEditavel(itens: livre.itens, onChanged: _mudou),
          OutlinedButton.icon(
            style: estiloContorno,
            onPressed: () => adicionarExercicioA(context, livre.itens, _mudou),
            icon: const Icon(Icons.add),
            label: const Text('Adicionar exercício'),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            style: estiloPrimario,
            onPressed: livre.itens.isEmpty
                ? null
                : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => RunTela(dia: livre, livre: true)),
                    ),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Começar'),
          ),
        ),
      ),
    );
  }
}
