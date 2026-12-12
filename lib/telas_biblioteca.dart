part of 'telas.dart';

class BibliotecaTela extends StatefulWidget {
  final bool selecionar;
  const BibliotecaTela({super.key, this.selecionar = false});
  @override
  State<BibliotecaTela> createState() => _BibEstado();
}

class _BibEstado extends State<BibliotecaTela> {
  String q = '';

  List<Exercicio> _filtrar() {
    final n = norm(q);
    final l = app.lib
        .where((e) =>
            n.isEmpty ||
            norm(e.nome).contains(n) ||
            norm(e.grupo).contains(n) ||
            e.apelidos.any((a) => norm(a).contains(n)))
        .toList();
    // Ordena por grupo e depois por nome, para cada grupo ficar junto.
    l.sort((a, b) {
      final g = norm(a.grupo).compareTo(norm(b.grupo));
      return g != 0 ? g : norm(a.nome).compareTo(norm(b.nome));
    });
    return l;
  }

  void _novo() {
    final nome = TextEditingController();
    final grupo = TextEditingController();
    mostrarPainelApp<void>(
      context,
      builder: (c) => PainelApp(
        nome: 'Novo exercício',
        icone: Icons.fitness_center_rounded,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
                controller: nome, decoration: campoApp('Nome')),
            const SizedBox(height: 12),
            TextField(
                controller: grupo,
                decoration: campoApp('Grupo muscular')),
            const SizedBox(height: 22),
            BotoesPainel(
              rotuloOk: 'Salvar',
              onCancelar: () => Navigator.pop(c),
              onOk: () {
                if (nome.text.trim().isNotEmpty) {
                  app.addCustom(nome.text.trim(), grupo.text.trim());
                }
                Navigator.pop(c);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _detalhe(Exercicio e) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: kSuperf,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            VideoExercicio(exId: e.id, nome: e.nome, altura: 300, abaixo: 16),
            Text(e.nome, style: titulo(30)),
            const SizedBox(height: 8),
            Text('Grupo: ${e.grupo}', style: const TextStyle(color: kMudo)),
            if (e.equip.isNotEmpty)
              Text('Equipamento: ${e.equip}',
                  style: const TextStyle(color: kMudo)),
            if (e.apelidos.isNotEmpty)
              Text('Também: ${e.apelidos.join(', ')}',
                  style: const TextStyle(color: kMudo)),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: estiloPrimario,
              onPressed: () {
                Navigator.pop(c);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => AnatomiaTela(ex: e)));
              },
              icon: const Icon(Icons.accessibility_new),
              label: const Text('Ver anatomia'),
            ),
          ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.selecionar
          ? AppBar(title: TextoPlacar('Escolher exercício', style: tituloPagina, umaLinha: true))
          : null,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: app,
          builder: (context, _) {
            final lista = _filtrar();
            // Agrupa por grupo muscular: cabeçalho antes de cada grupo.
            final itens = <Object>[];
            String? grupoAtual;
            for (final e in lista) {
              final chave = norm(e.grupo);
              if (chave != grupoAtual) {
                grupoAtual = chave;
                itens.add(e.grupo);
              }
              itens.add(e);
            }
            return Column(
              children: [
                if (!widget.selecionar)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextoPlacar('Biblioteca', style: tituloPagina),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          onChanged: (v) => setState(() => q = v),
                          decoration: InputDecoration(
                            hintText: 'Buscar exercício ou grupo',
                            prefixIcon: const Icon(Icons.search),
                            filled: true,
                            fillColor: branco(.08),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                          onPressed: _novo,
                          icon: const Icon(Icons.add_circle_outline)),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.only(bottom: 120),
                    itemCount: itens.length,
                    itemBuilder: (context, i) {
                      final o = itens[i];
                      if (o is String) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: AnelBrilho(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                child: Text(o, style: titulo(22)),
                              ),
                            ),
                          ),
                        );
                      }
                      final e = o as Exercicio;
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 5),
                        child: Material(
                          color: branco(.055),
                          borderRadius: BorderRadius.circular(20),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => widget.selecionar
                                ? Navigator.pop(context, e)
                                : _detalhe(e),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 13),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: branco(.10)),
                              ),
                              child: Row(children: [
                                Container(
                                  width: 46,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    color: kAzul.withOpacity(.16),
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                  child: const Icon(
                                      Icons.fitness_center_rounded,
                                      color: kAzul, size: 23),
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(e.nome, style: titulo(21)),
                                      const SizedBox(height: 3),
                                      Text(
                                        e.equip.isEmpty
                                            ? e.grupo
                                            : '${e.grupo} • ${e.equip}',
                                        style: const TextStyle(
                                            color: kMudo, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Editar exercício',
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => ExercicioEditTela(
                                            exercicio: e)),
                                  ),
                                  icon: Icon(
                                    Icons.edit_note,
                                    color: (e.custom ||
                                            app.exOver.containsKey(e.id))
                                        ? kAzul
                                        : kMudo,
                                  ),
                                ),
                              ]),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ---------- Importar PDF ----------
class ImportarTela extends StatefulWidget {
  final void Function(int) irPara;
  const ImportarTela({super.key, required this.irPara});
  @override
  State<ImportarTela> createState() => _ImpEstado();
}

class _ImpEstado extends State<ImportarTela> {
  List<Dia> dias = [];
  String? arq;
  String? erro;

  Future<void> _escolher() async {
    setState(() => erro = null);
    try {
      final r = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        withData: true,
      );
      if (r == null || r.files.single.bytes == null) return;
      final doc = PdfDocument(inputBytes: r.files.single.bytes!);
      final ext = PdfTextExtractor(doc);
      // Tenta várias formas de extrair o texto até achar o treino.
      var lido = <Dia>[];
      final tentativas = <String Function()>[
        () => ext.extractText(layoutText: true),
        () => ext.extractText(),
        () {
          final b = StringBuffer();
          for (var i = 0; i < doc.pages.count; i++) {
            b.writeln(ext.extractText(
                startPageIndex: i, endPageIndex: i, layoutText: true));
          }
          return b.toString();
        },
        () {
          final b = StringBuffer();
          for (final l in ext.extractTextLines()) {
            b.writeln(l.text);
          }
          return b.toString();
        },
      ];
      for (final t in tentativas) {
        try {
          lido = lerPlano(t(), app.lib);
        } catch (_) {
          lido = [];
        }
        if (lido.isNotEmpty) break;
      }
      doc.dispose();
      setState(() {
        arq = r.files.single.name;
        dias = lido;
        if (lido.isEmpty) {
          erro =
              'Não encontrei exercícios nesse PDF. Ele precisa ter texto (não pode ser foto/imagem escaneada) com os dias e exercícios, como "Supino 4x10" ou "4 séries de 10".';
        }
      });
    } catch (e) {
      setState(() => erro = 'Erro ao ler o PDF: $e');
    }
  }

  Future<void> _salvar() async {
    await app.salvarPlano(dias.where((d) => d.itens.isNotEmpty).toList());
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Treino salvo!')));
    setState(() => dias = []);
    widget.irPara(0);
  }


  Future<void> _exportarPlano() async {
    if (app.plano.isEmpty || app.plano.every((d) => d.itens.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seu plano ainda não tem exercícios para exportar.')),
      );
      return;
    }
    final doc = PdfDocument();
    final titleFont = PdfStandardFont(PdfFontFamily.helvetica, 20, style: PdfFontStyle.bold);
    final dayFont = PdfStandardFont(PdfFontFamily.helvetica, 14, style: PdfFontStyle.bold);
    final bodyFont = PdfStandardFont(PdfFontFamily.helvetica, 10);
    final mutedFont = PdfStandardFont(PdfFontFamily.helvetica, 9);
    var page = doc.pages.add();
    var y = 34.0;
    void header() {
      page.graphics.drawString('MEU TREINO', titleFont,
          bounds: Rect.fromLTWH(28, y, 500, 30));
      y += 30;
      page.graphics.drawString('Plano semanal • Exportado em ${DateTime.now().day.toString().padLeft(2, '0')}/${DateTime.now().month.toString().padLeft(2, '0')}/${DateTime.now().year}',
          mutedFont, bounds: Rect.fromLTWH(28, y, 520, 18));
      y += 28;
    }
    header();
    for (final dia in app.plano) {
      if (dia.itens.isEmpty) continue;
      if (y > 730) {
        page = doc.pages.add();
        y = 30;
        header();
      }
      page.graphics.drawString(dia.nome, dayFont,
          bounds: Rect.fromLTWH(28, y, 520, 22));
      y += 20;
      if (dia.foco.trim().isNotEmpty) {
        page.graphics.drawString('Foco: ${dia.foco}', mutedFont,
            bounds: Rect.fromLTWH(28, y, 520, 16));
        y += 17;
      }
      for (var i = 0; i < dia.itens.length; i++) {
        if (y > 760) {
          page = doc.pages.add();
          y = 30;
          header();
        }
        final ex = dia.itens[i];
        final line = '${i + 1}. ${ex.nome}';
        page.graphics.drawString(line, bodyFont,
            bounds: Rect.fromLTWH(36, y, 500, 16));
        y += 15;
        page.graphics.drawString('${ex.grupo}  •  ${ex.series} séries  •  ${ex.reps} repetições',
            mutedFont, bounds: Rect.fromLTWH(48, y, 490, 15));
        y += 21;
      }
      y += 12;
    }
    final bytes = await doc.save();
    doc.dispose();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/Meu_Treino_Plano_Semanal.pdf');
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles([XFile(file.path, mimeType: 'application/pdf')],
        text: 'Meu plano de treino atualizado');
  }

  @override
  Widget build(BuildContext context) {
    final semMatch =
        dias.fold<int>(0, (s, d) => s + d.itens.where((i) => i.exId.isEmpty).length);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
        children: [
          TextoPlacar('Plano de treino', style: tituloPagina),
          const SizedBox(height: 12),
          ItemAcao(
            icone: Icons.picture_as_pdf_outlined,
            tit: 'Exportar plano atual em PDF',
            subtitulo: 'Gere um arquivo com a sua ficha',
            onTap: _exportarPlano,
          ),
          ItemAcao(
            icone: Icons.upload_file,
            tit: arq == null ? 'Importar treino em PDF' : 'Escolher outro PDF',
            subtitulo: 'Atualize sua ficha a partir de um arquivo',
            onTap: _escolher,
          ),
          if (erro != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(erro!, style: const TextStyle(color: Colors.redAccent)),
            ),
          if (dias.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Toque no nome para trocar o exercício, arraste ≡ para reordenar.',
              style: TextStyle(color: kMudo, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(
              semMatch == 0
                  ? 'Tudo encontrado na biblioteca.'
                  : '$semMatch sem correspondência: toque no nome para escolher na biblioteca ou salve para criar como novo.',
              style: const TextStyle(color: kMudo),
            ),
            for (final d in dias) ...[
              const SizedBox(height: 16),
              Text(d.nome, style: titulo(28)),
              if (d.foco.isNotEmpty)
                Text(d.foco, style: const TextStyle(color: kMudo)),
              const SizedBox(height: 6),
              ListaItensEditavel(
                itens: d.itens,
                onChanged: () => setState(() {}),
              ),
              ItemAcao(
                icone: Icons.add_circle_outline,
                tit: 'Adicionar exercício',
                subtitulo: 'Inclua mais um exercício neste dia',
                onTap: () => adicionarExercicioA(
                    context, d.itens, () => setState(() {})),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              style: estiloPrimario,
              onPressed: _salvar,
              child: const Text('Salvar treino'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Cartão do check-in de prontidão na tela inicial: pergunta como o
/// usuário acordou e, depois de salvo, mostra o resumo da prontidão do dia.
class ProntidaoCard extends StatefulWidget {
  const ProntidaoCard({super.key});

  @override
  State<ProntidaoCard> createState() => _ProntidaoCardState();
}

class _ProntidaoCardState extends State<ProntidaoCard> {
  bool _editando = false;
  int _humor = 4, _energia = 4, _sono = 4;
  String _dor = 'nenhuma';

  void _abrirEdicao(ProntidaoCheckin? atual) {
    setState(() {
      _humor = atual?.humor ?? 4;
      _energia = atual?.energia ?? 4;
      _sono = atual?.sono ?? 4;
      _dor = atual?.dor ?? 'nenhuma';
      _editando = true;
    });
  }

  Future<void> _salvar() async {
    await app.salvarProntidao(ProntidaoCheckin(
      data: chaveData(DateTime.now()),
      humor: _humor,
      energia: _energia,
      sono: _sono,
      dor: _dor,
    ));
    if (!mounted) return;
    setState(() => _editando = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Check-in salvo! Cargas de hoje ajustadas.')));
  }

  Widget _escala(String titulo, int valor, ValueChanged<int> onTap) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 1; i <= 5; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => onTap(i),
                  child: Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i <= valor
                          ? kAzul.withOpacity(.85)
                          : branco(.08),
                      border: Border.all(
                          color: i == valor
                              ? branco(.35)
                              : branco(.15),
                          width: .8),
                    ),
                    child: Text('$i',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _dorChip(String valor, String rotulo) {
    final sel = _dor == valor;
    return GestureDetector(
      onTap: () => setState(() => _dor = valor),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: sel ? kAzul.withOpacity(.85) : branco(.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: branco(.16)),
        ),
        child: Text(rotulo,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final hoje = app.prontidaoHoje();
        return Vidro(
          child: hoje != null && !_editando ? _resumo(hoje) : _formulario(),
        );
      },
    );
  }

  Widget _resumo(ProntidaoCheckin hoje) {
    final f = fatorProntidao(hoje);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: kAzul.withOpacity(.20),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.battery_charging_full_rounded,
                  color: Color(0xFF8BC0FF), size: 21),
            ),
            const SizedBox(width: 11),
            const Expanded(
              child: Text('Prontidão de hoje',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16)),
            ),
            TextButton(
              onPressed: () => _abrirEdicao(hoje),
              child: const Text('Editar'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${rotuloProntidao(f)} • ${(f * 100).round()}%',
          style: titulo(20),
        ),
        const SizedBox(height: 4),
        Text(
          'Humor ${hoje.humor}/5 • Energia ${hoje.energia}/5 • '
          '${rotuloDor(hoje.dor)}',
          style: const TextStyle(color: kMudo, fontSize: 13),
        ),
        if (f < 1)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'As cargas sugeridas de hoje já estão ajustadas para o seu dia.',
              style: TextStyle(color: Color(0xFF8CBFFF), fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _formulario() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Como você acordou hoje?', style: titulo(20)),
        const SizedBox(height: 4),
        const Text(
          'Seu check-in ajusta as cargas sugeridas de hoje e alimenta o Coach IA.',
          style: TextStyle(color: kMudo, fontSize: 12, height: 1.35),
        ),
        const SizedBox(height: 14),
        _escala('Humor', _humor, (v) => setState(() => _humor = v)),
        const SizedBox(height: 12),
        _escala('Energia', _energia, (v) => setState(() => _energia = v)),
        const SizedBox(height: 12),
        const Text('Dor muscular',
            style: TextStyle(
                color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _dorChip('nenhuma', 'Sem dor'),
            _dorChip('leve', 'Leve'),
            _dorChip('moderada', 'Moderada'),
            _dorChip('forte', 'Forte'),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _salvar,
            style: FilledButton.styleFrom(foregroundColor: Colors.white),
            child: const Text('Salvar check-in'),
          ),
        ),
      ],
    );
  }
}
