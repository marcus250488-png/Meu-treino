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
    final est = estiloGrupo(it.grupo);
    final cor = est.cor;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cor.withOpacity(.32)),
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [cor.withOpacity(.20), const Color(0xFF111216)],
        ),
      ),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: i,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 20),
              child: Icon(Icons.drag_handle, color: branco(.7)),
            ),
          ),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: cor.withOpacity(.18),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: cor.withOpacity(.5)),
            ),
            child: Icon(est.icone, color: cor, size: 22),
          ),
          const SizedBox(width: 10),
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
                    Text(nome, style: titulo(21)),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: Text(it.grupo,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(color: kMudo, fontSize: 12)),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.swap_horiz, size: 14, color: cor),
                        Text(' trocar',
                            style: TextStyle(color: cor, fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () async {
              if (await editarSeriesReps(context, it)) onChanged();
            },
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: cor.withOpacity(.7)),
                color: cor.withOpacity(.12),
              ),
              child: Text('${it.series}×${it.reps}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          IconButton(
            tooltip: 'Excluir exercício',
            onPressed: () {
              itens.removeAt(i);
              onChanged();
            },
            icon: Icon(Icons.delete_outline, color: branco(.62)),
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
    final tema = _temaDoDia(dia);
    final cor = tema.cor;
    final foto = fotoDoDia(dia);
    return Scaffold(
      appBar: AppBar(title: Text('Editar ${dia.nome}', style: titulo(26))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          // Faixa do topo: foto do dia + foco
          Container(
            height: 150,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: cor.withOpacity(.35)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(25),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          cor.withOpacity(.45),
                          const Color(0xFF0B0B0D),
                          const Color(0xFF0B0B0D),
                        ],
                        stops: const [0, .62, 1],
                      ),
                    ),
                  ),
                  if (foto != null)
                    Positioned(
                      right: 0,
                      top: 0,
                      bottom: 0,
                      width: 190,
                      child: _FotoFade(
                          asset: fotoAsset(foto), ax: foto.ax, ay: foto.ay),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.event_note_rounded, color: cor, size: 20),
                            const SizedBox(width: 8),
                            Text('Foco do dia', style: titulo(20)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        FractionallySizedBox(
                          widthFactor: .66,
                          child: TextField(
                            controller: _foco,
                            onChanged: (v) {
                              dia.foco = v;
                              _mudou();
                            },
                            style: titulo(24),
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: 'Ex.: Peito + tríceps',
                              filled: true,
                              fillColor: cor.withOpacity(.22),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(30),
                                borderSide:
                                    BorderSide(color: cor.withOpacity(.6)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(30),
                                borderSide: BorderSide(color: cor, width: 1.6),
                              ),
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
          const SizedBox(height: 18),
          Row(
            children: [
              Icon(Icons.image_outlined, color: cor, size: 22),
              const SizedBox(width: 8),
              Text('Imagem de fundo do dia', style: titulo(22)),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ChipImagem(
                rotulo: 'Automática',
                cor: cor,
                selecionado: dia.imagem == null,
                icone: Icons.check_rounded,
                onTap: () {
                  dia.imagem = null;
                  _mudou();
                },
              ),
              for (final f in fotosDisponiveis)
                _ChipImagem(
                  rotulo: f.rotulo,
                  cor: _corDaChave(f.chave),
                  selecionado: dia.imagem == f.chave,
                  musculo: _musculoDaChave(f.chave),
                  icone: Icons.favorite_rounded,
                  onTap: () {
                    dia.imagem = f.chave;
                    _mudou();
                  },
                ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Icon(Icons.swap_vert_rounded, color: cor, size: 22),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Segure e arraste ≡ para reordenar. Toque no nome para trocar o exercício.',
                  style: TextStyle(color: kMudo, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ListaItensEditavel(itens: dia.itens, onChanged: _mudou),
          const SizedBox(height: 8),
          _BotaoNeon(
            texto: 'Adicionar exercício',
            centralizado: true,
            cor: cor,
            cor2: cor.withOpacity(.35),
            leading: Icon(Icons.add_rounded, color: Colors.white, size: 30),
            onTap: () => adicionarExercicioA(context, dia.itens, _mudou),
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
    final wd = await showDialog<int>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Qual dia da semana?'),
        children: [
          for (final w in livres)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, w),
              child: Text(_nomesDiaSemana[w]!),
            ),
        ],
      ),
    );
    if (wd == null) return;
    final d = Dia(nome: _nomesDiaSemana[wd]!, weekday: wd, itens: []);
    await app.adicionarDia(d);
    if (!context.mounted) return;
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => EditarDiaTela(dia: d)));
  }

  Future<void> _excluir(BuildContext context, Dia d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Excluir ${d.nome}?'),
        content: const Text('O treino desse dia será removido do plano.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Excluir')),
        ],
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
                _BotaoNeon(
                  texto: 'Adicionar dia',
                  cor: const Color(0xFF2979FF),
                  cor2: const Color(0xFF9B51FF),
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1FA3FF),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Icons.add_rounded,
                        color: Colors.white, size: 28),
                  ),
                  trailing: const Icon(Icons.edit_calendar_outlined,
                      color: Color(0xFFB9B2FF), size: 30),
                  onTap: () => _novoDia(context),
                ),
                const SizedBox(height: 12),
                _BotaoNeon(
                  texto: 'Importar novo PDF',
                  cor: const Color(0xFF1E88FF),
                  cor2: const Color(0xFF0A1020),
                  leading: const Icon(Icons.picture_as_pdf_rounded,
                      color: Color(0xFFFF5252), size: 34),
                  trailing: const Icon(Icons.cloud_upload_outlined,
                      color: Color(0xFF38BDF8), size: 32),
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
class _TemaDia {
  final Color cor;
  final String? musculo; // arquivo em assets/musculos
  final IconData icone;
  const _TemaDia(this.cor, this.musculo, this.icone);
}

/// Cor e imagem do dia, conforme o foco (cada grupo muscular com sua cor).
_TemaDia _temaDoDia(Dia d) {
  final f = d.foco.toLowerCase();
  bool tem(List<String> ks) => ks.any(f.contains);
  if (tem(['quadr', 'posterior'])) {
    return const _TemaDia(Color(0xFF3DDC3D), 'quadriceps', Icons.directions_walk);
  }
  if (tem(['perna', 'glúte', 'glute'])) {
    return const _TemaDia(Color(0xFFA855F7), 'pernas', Icons.directions_walk);
  }
  if (tem(['peito'])) {
    return const _TemaDia(Color(0xFFFF3B30), 'peito', Icons.fitness_center);
  }
  if (tem(['ombro'])) {
    return const _TemaDia(Color(0xFFFF9500), 'ombros', Icons.fitness_center);
  }
  if (tem(['costa', 'bíceps', 'biceps'])) {
    return const _TemaDia(Color(0xFF2D9CFF), 'costas', Icons.accessibility_new);
  }
  if (tem(['cardio'])) {
    return const _TemaDia(Color(0xFF22D3EE), null, Icons.favorite_rounded);
  }
  final foto = fotoDoDia(d);
  final est = estiloGrupo(foto?.chave ?? '');
  return _TemaDia(est.cor, null, est.icone);
}

Color _corDaChave(String chave) {
  switch (chave) {
    case 'peito':
      return const Color(0xFFFF3B30);
    case 'pernas':
      return const Color(0xFFA855F7);
    case 'ombros':
      return const Color(0xFFFF9500);
    case 'costas':
      return const Color(0xFF2D9CFF);
    default:
      return const Color(0xFF22D3EE);
  }
}

String? _musculoDaChave(String chave) =>
    const {'peito': 'peito', 'pernas': 'pernas', 'ombros': 'ombros', 'costas': 'costas'}[chave];

/// Foto que some suavemente do lado esquerdo.
class _FotoFade extends StatelessWidget {
  final String asset;
  final double ax;
  final double ay;
  const _FotoFade({required this.asset, required this.ax, this.ay = -0.7});
  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [Colors.transparent, Colors.white, Colors.white],
        stops: [0, .5, 1],
      ).createShader(r),
      child: Image.asset(
        asset,
        fit: BoxFit.cover,
        alignment: Alignment(ax, ay),
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      ),
    );
  }
}

/// Quadradinho com a imagem do músculo (ou um ícone, se não houver imagem).
class _IconeMusculo extends StatelessWidget {
  final _TemaDia tema;
  final double tamanho;
  const _IconeMusculo({required this.tema, this.tamanho = 50});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: tamanho,
      height: tamanho,
      decoration: BoxDecoration(
        color: tema.cor.withOpacity(.14),
        borderRadius: BorderRadius.circular(tamanho * .3),
        border: Border.all(color: tema.cor.withOpacity(.55)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(tamanho * .28),
        child: tema.musculo != null
            ? Image.asset('assets/musculos/${tema.musculo}.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    Icon(tema.icone, color: tema.cor, size: tamanho * .5))
            : Icon(tema.icone, color: tema.cor, size: tamanho * .5),
      ),
    );
  }
}

/// Opção de imagem de fundo (chip colorido).
class _ChipImagem extends StatelessWidget {
  final String rotulo;
  final Color cor;
  final bool selecionado;
  final String? musculo;
  final IconData icone;
  final VoidCallback onTap;
  const _ChipImagem({
    required this.rotulo,
    required this.cor,
    required this.selecionado,
    required this.icone,
    required this.onTap,
    this.musculo,
  });
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.fromLTRB(10, 7, 14, 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          color: selecionado ? cor.withOpacity(.22) : branco(.05),
          border: Border.all(
              color: selecionado ? cor : branco(.16), width: selecionado ? 1.5 : 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selecionado && musculo == null)
              Icon(Icons.check_rounded, color: cor, size: 20)
            else if (musculo != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset('assets/musculos/$musculo.png',
                    width: 26, height: 26, fit: BoxFit.cover),
              )
            else
              Icon(icone, color: selecionado ? cor : kMudo, size: 20),
            const SizedBox(width: 8),
            Text(rotulo,
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: selecionado ? Colors.white : branco(.75))),
          ],
        ),
      ),
    );
  }
}

/// Botão grande com gradiente, brilho e divisória (Adicionar dia, Importar PDF...).
class _BotaoNeon extends StatelessWidget {
  final String texto;
  final Widget leading;
  final Widget? trailing;
  final Color cor;
  final Color cor2;
  final bool centralizado;
  final VoidCallback onTap;
  const _BotaoNeon({
    required this.texto,
    required this.leading,
    required this.cor,
    required this.cor2,
    required this.onTap,
    this.trailing,
    this.centralizado = false,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: cor.withOpacity(.75), width: 1.3),
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [cor.withOpacity(.55), cor2.withOpacity(.50)],
        ),
        boxShadow: [
          BoxShadow(color: cor.withOpacity(.30), blurRadius: 20, spreadRadius: -5),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(32),
          onTap: onTap,
          child: Row(
            children: [
              const SizedBox(width: 18),
              leading,
              const SizedBox(width: 14),
              Container(width: 1, height: 34, color: branco(.20)),
              const SizedBox(width: 16),
              Expanded(
                child: Text(texto,
                    textAlign: centralizado ? TextAlign.center : TextAlign.start,
                    style: titulo(27)),
              ),
              if (trailing != null) ...[trailing!, const SizedBox(width: 20)],
              if (trailing == null && centralizado) const SizedBox(width: 50),
            ],
          ),
        ),
      ),
    );
  }
}

/// Listras diagonais discretas para dar textura ao card.
class _ListrasPainter extends CustomPainter {
  final Color cor;
  _ListrasPainter(this.cor);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withOpacity(.05)
      ..strokeWidth = 13
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final x = size.width * (.08 + i * .16);
      canvas.drawLine(Offset(x + 60, 0), Offset(x - 40, size.height), p);
    }
  }

  @override
  bool shouldRepaint(covariant _ListrasPainter old) => old.cor != cor;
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
    final tema = _temaDoDia(dia);
    final cor = tema.cor;
    final cartao = Container(
      height: 100,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cor.withOpacity(.34), width: 1),
        boxShadow: [
          BoxShadow(color: cor.withOpacity(.10), blurRadius: 14, spreadRadius: -4),
        ],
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
                IgnorePointer(
                  child: CustomPaint(painter: _ListrasPainter(cor)),
                ),
                if (foto != null)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: 170,
                    child: _FotoFade(asset: fotoAsset(foto), ax: foto.ax),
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
                      _IconeMusculo(tema: tema, tamanho: 54),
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
                                  color: cor.withOpacity(.30),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: cor.withOpacity(.45)),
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
