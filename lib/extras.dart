import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'notificacoes.dart';
import 'state.dart';
import 'nivel.dart';
import 'telas.dart';
import 'dialogos.dart';
import 'edicao.dart';
import 'passos.dart';
import 'sessao_detalhe.dart';
import 'texto_placar.dart';

// ---------- Utilidades ----------
String _d2(int n) => n.toString().padLeft(2, '0');

String fmtTempo(int s) {
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final x = s % 60;
  return h > 0 ? '$h:${_d2(m)}:${_d2(x)}' : '${_d2(m)}:${_d2(x)}';
}

String fmtDataIso(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return '${_d2(d.day)}/${_d2(d.month)}/${d.year} ${_d2(d.hour)}:${_d2(d.minute)}';
}

String fmtNum(double v) => v == v.roundToDouble()
    ? v.toStringAsFixed(0)
    : v.toStringAsFixed(1).replaceAll('.', ',');

double? lerNum(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

InputDecoration campo(String rotulo, {String? sufixo}) => InputDecoration(
      labelText: rotulo,
      suffixText: sufixo,
      filled: true,
      fillColor: branco(.08),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    );

Widget _resumo(String valor, String rotulo) => Column(
      children: [
        Text(valor, style: titulo(30)),
        Text(rotulo, style: const TextStyle(color: kMudo, fontSize: 12)),
      ],
    );

Future<double?> pedirNumero(BuildContext context, String rotulo,
    {String sufixo = '', String inicial = ''}) {
  return mostrarPainelApp<double?>(
    context,
    builder: (c) =>
        _DialogoNumero(rotulo: rotulo, sufixo: sufixo, inicial: inicial),
  );
}

class _DialogoNumero extends StatefulWidget {
  final String rotulo, sufixo, inicial;
  const _DialogoNumero(
      {required this.rotulo, required this.sufixo, required this.inicial});
  @override
  State<_DialogoNumero> createState() => _DialogoNumeroEstado();
}

class _DialogoNumeroEstado extends State<_DialogoNumero> {
  late final TextEditingController _c;
  @override
  void initState() {
    super.initState();
    _c = TextEditingController(text: widget.inicial);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PainelApp(
      nome: widget.rotulo,
      icone: Icons.numbers_rounded,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _c,
            autofocus: true,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration: campoApp(widget.rotulo, sufixo: widget.sufixo),
          ),
          const SizedBox(height: 22),
          BotoesPainel(
            onCancelar: () => Navigator.pop(context),
            onOk: () => Navigator.pop(context, lerNum(_c.text)),
          ),
        ],
      ),
    );
  }
}

// ---------- Histórico de treinos ----------
class HistoricoTela extends StatelessWidget {
  const HistoricoTela({super.key});

  Future<void> _excluir(BuildContext context, Sessao s) async {
    final ok = await confirmarApp(
      context,
      nome: s.cardio ? 'Excluir este cardio?' : 'Excluir este treino?',
      texto:
          '${s.dia} • ${fmtDataIso(s.data)}\n\nEste registro será removido do histórico e das estatísticas.',
      icone: Icons.delete_outline_rounded,
      rotuloOk: 'Excluir',
      perigo: true,
    );
    if (ok == true) await app.excluirSessao(s);
  }

  Widget _tituloSecao(String nome, int quantidade) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
    child: Row(children: [
      AnelBrilho(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
          child: Text(nome, style: titulo(23)),
        ),
      ),
      const Spacer(),
      Text('$quantidade registros', style: const TextStyle(color: kMudo, fontSize: 12)),
    ]),
  );

  Widget _cartao(BuildContext context, Sessao s) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Vidro(
        padding: const EdgeInsets.all(14),
        raio: 22,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SessaoDetalheTela(sessao: s))),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.rotulo, style: titulo(23)),
            Text(s.treinoDeOutroDia == null
              ? fmtDataIso(s.data)
              : '${fmtDataIso(s.data)} • treino de ${s.dia.split('-').first.toLowerCase()}',
              style: const TextStyle(color: kMudo)),
            const SizedBox(height: 4),
            Text(s.cardio
              ? s.resumoCardio
              : '${s.series} de ${s.seriesTotal} séries • ${fmtTempo(s.seg)} • ${s.volume.round()} kg',
              style: const TextStyle(color: kMudo)),
          ])),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: s.completo ? kAzul : const Color.fromRGBO(255, 193, 7, .25),
              borderRadius: BorderRadius.circular(14)),
            child: Text(s.completo ? 'Completo' : 'Parcial', style: const TextStyle(fontSize: 12)),
          ),
          IconButton(tooltip: s.cardio ? 'Excluir cardio' : 'Excluir treino',
            onPressed: () => _excluir(context, s),
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: TextoPlacar('Histórico', style: tituloPagina, umaLinha: true)),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final todos = app.sessoes.reversed.toList();
          final treinos = todos.where((s) => !s.cardio).toList();
          final cardios = todos.where((s) => s.cardio).toList();
          if (todos.isEmpty) {
            return const Center(child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Nenhum treino ou cardio registrado ainda.', textAlign: TextAlign.center, style: TextStyle(color: kMudo)),
            ));
          }
          final tempoTreino = treinos.fold<int>(0, (s, e) => s + e.seg);
          final volume = treinos.fold<double>(0, (s, e) => s + e.volume);
          final tempoCardio = cardios.fold<int>(0, (s, e) => s + e.seg);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Vidro(child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                _resumo('${treinos.length}', 'treinos'),
                _resumo(fmtTempo(tempoTreino), 'tempo de treino'),
                _resumo('${volume.round()}', 'kg de volume'),
              ])),
              if (cardios.isNotEmpty) ...[
                const SizedBox(height: 10),
                Vidro(child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                  _resumo('${cardios.length}', 'cardios'),
                  _resumo(fmtTempo(tempoCardio), 'tempo de cardio'),
                  _resumo('${cardios.fold<double>(0, (v, e) => v + (e.km ?? 0)).toStringAsFixed(2).replaceAll('.', ',')}', 'km percorridos'),
                ])),
              ],
              if (treinos.isNotEmpty) ...[
                _tituloSecao('Treinos', treinos.length),
                for (final s in treinos) _cartao(context, s),
              ],
              if (cardios.isNotEmpty) ...[
                _tituloSecao('Cardio', cardios.length),
                for (final s in cardios) _cartao(context, s),
              ],
            ],
          );
        },
      ),
    );
  }
}

// ---------- Evolução (avaliação física + gráfico) ----------
// ---------- Hábitos (água) ----------
class HabitosTela extends StatelessWidget {
  const HabitosTela({super.key});

  Future<void> _outro(BuildContext context) async {
    final v = await pedirNumero(context, 'Quantidade de água', sufixo: 'ml');
    if (v != null && v > 0) await app.addAgua(DateTime.now(), v.round());
  }

  Future<void> _meta(BuildContext context) async {
    final v = await pedirNumero(context, 'Meta diária de água',
        sufixo: 'ml', inicial: '${app.metaAgua}');
    if (v != null && v >= 500) await app.setMetaAgua(v.round());
  }

  @override
  Widget build(BuildContext context) {
    const letras = ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'];
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final hoje = DateTime.now();
        final ml = app.agua[chaveData(hoje)] ?? 0;
        final p = (ml / app.metaAgua).clamp(0.0, 1.0).toDouble();
        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
            children: [
              TextoPlacar('Hábitos', style: tituloPagina),
              const SizedBox(height: 12),
              Vidro(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Text('Água de hoje', style: titulo(26)),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => _meta(context),
                          icon: const Icon(Icons.edit, size: 16),
                          label: Text('meta ${app.metaAgua} ml'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: 170,
                      height: 170,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 170,
                            height: 170,
                            child: CircularProgressIndicator(
                              value: p,
                              strokeWidth: 12,
                              color: kAzul,
                              backgroundColor: branco(.1),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('$ml ml', style: titulo(40)),
                              Text('${(p * 100).round()}% da meta',
                                  style: const TextStyle(color: kMudo)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        for (final v in [150, 250, 500]) ...[
                          Expanded(
                            child: OutlinedButton(
                              style: estiloContorno,
                              onPressed: () => app.addAgua(hoje, v),
                              child: Text('+$v'),
                            ),
                          ),
                          if (v != 500) const SizedBox(width: 8),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: estiloContorno,
                            onPressed: () => _outro(context),
                            child: const Text('Outro valor'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            style: estiloContorno,
                            onPressed: () => app.addAgua(hoje, -250),
                            child: const Text('−250 (corrigir)'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Vidro(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Últimos 7 dias', style: titulo(26)),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 120,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          for (var i = 6; i >= 0; i--)
                            _barra(hoje.subtract(Duration(days: i)), letras),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _barra(DateTime d, List<String> letras) {
    final ml = app.agua[chaveData(d)] ?? 0;
    final f = (ml / app.metaAgua).clamp(0.0, 1.0).toDouble();
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Container(
          width: 20,
          height: 4 + 80 * f,
          decoration: BoxDecoration(
            color: ml >= app.metaAgua ? kAzul : branco(.3),
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        const SizedBox(height: 6),
        Text(letras[d.weekday % 7],
            style: const TextStyle(color: kMudo, fontSize: 12)),
      ],
    );
  }
}

// ---------- Mais ----------
class MaisTela extends StatelessWidget {
  final void Function(int) irPara;
  const MaisTela({super.key, required this.irPara});

  Widget _secao(String titulo) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 9),
        child: Text(titulo.toUpperCase(),
            style: const TextStyle(
                color: kMudo, fontSize: 11, letterSpacing: 1.4,
                fontWeight: FontWeight.w800)),
      );

  Widget _item(IconData icone, String tit, String subtitulo,
      VoidCallback onTap, {Color? cor}) {
    final destaque = cor ?? kAzul;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: branco(.055),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: branco(.10)),
            ),
            child: Row(children: [
              Container(
                width: 46, height: 46,
                decoration: BoxDecoration(
                  color: destaque.withOpacity(.16),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icone, color: destaque, size: 23),
              ),
              const SizedBox(width: 13),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tit, style: titulo(21)),
                  const SizedBox(height: 3),
                  Text(subtitulo, style: const TextStyle(
                      color: kMudo, fontSize: 12, height: 1.25)),
                ],
              )),
              const SizedBox(width: 6),
              Icon(Icons.arrow_forward_ios_rounded,
                  size: 15, color: branco(.48)),
            ]),
          ),
        ),
      ),
    );
  }

  void _abrir(BuildContext context, Widget w) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  Future<void> _sair(BuildContext context) async {
    final ok = await confirmarApp(
      context,
      nome: 'Sair da conta Google?',
      texto: 'Seus treinos e registros continuam no celular.',
      icone: Icons.logout_rounded,
      rotuloOk: 'Sair',
      perigo: true,
    );
    if (ok == true) await app.sair();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 125),
          children: [
            Row(children: [
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextoPlacar('Mais', style: tituloPagina),
                  const SizedBox(height: 2),
                  const Text('Atalhos e configurações do aplicativo',
                      style: TextStyle(color: kMudo, fontSize: 13)),
                ],
              )),
            ]),
            const SizedBox(height: 8),
            _secao('Treinos'),
            _item(Icons.add_circle_outline, 'Treino livre',
                'Monte e faça um treino fora do plano',
                () => _abrir(context, const TreinoLivreTela())),
            _item(Icons.edit_note_rounded, 'Editar plano de treino',
                'Troque, reordene ou exclua exercícios',
                () => _abrir(context, const EditarPlanoTela())),
            _item(Icons.history_rounded, 'Histórico de treinos',
                '${app.sessoes.length} registro(s) salvo(s)',
                () => _abrir(context, const HistoricoTela())),
            _item(Icons.picture_as_pdf_outlined, 'Importar treino (PDF)',
                'Atualize sua ficha a partir de um arquivo',
                () => abrirImportar(context, irPara)),
            _secao('Aplicativo'),
            _item(Icons.tune_rounded, 'Configurações',
                'Descanso e comportamento do aplicativo',
                () => _abrir(context, const ConfigTela())),
            _item(Icons.notifications_active_outlined, 'Notificações',
                'Treino, água e resumo da semana',
                () => _abrir(context, const NotificacoesTela())),
            _item(Icons.privacy_tip_outlined, 'Privacidade e dados',
                'Veja o que fica salvo e exporte seus dados',
                () => _abrir(context, const PrivacidadeTela())),
            _secao('Conta'),
            if (app.logado)
              _item(Icons.logout_rounded, 'Sair da conta Google',
                  app.email ?? 'Conta conectada', () => _sair(context),
                  cor: Colors.orangeAccent)
            else
              _item(Icons.login_rounded, 'Entrar com Google',
                  'Ative a sincronização dos seus dados',
                  () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final erro = await app.entrar();
                    if (erro != null && context.mounted) {
                      messenger.showSnackBar(SnackBar(content: Text(erro)));
                    }
                  }),
          ],
        ),
      ),
    );
  }
}

class ConfigTela extends StatelessWidget {
  const ConfigTela({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: TextoPlacar('Configurações', style: tituloPagina, umaLinha: true)),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Vidro(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Descanso entre séries', style: titulo(26)),
                  const SizedBox(height: 4),
                  Text('${app.descanso} segundos (base)',
                      style: const TextStyle(color: kMudo)),
                  const Text(
                      'O app ajusta por exercício: pesado descansa mais, leve descansa menos.',
                      style: TextStyle(color: kMudo, fontSize: 12)),
                  Slider(
                    min: 30,
                    max: 180,
                    divisions: 10,
                    value: app.descanso.toDouble().clamp(30.0, 180.0),
                    onChanged: (v) => app.setDescanso(v.round()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Vidro(
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Manter a tela ligada', style: titulo(22)),
                subtitle: const Text(
                    'Não desliga a tela enquanto o app está aberto',
                    style: TextStyle(color: kMudo)),
                value: app.manterTela,
                onChanged: (v) => app.setManterTela(v),
              ),
            ),
            const SizedBox(height: 12),
            Vidro(
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Aviso do banco', style: titulo(22)),
                subtitle: const Text(
                    'Em exercícios com "Banco" no equipamento, mostra o atalho do nível para ajustar o ângulo',
                    style: TextStyle(color: kMudo)),
                value: app.avisoBanco,
                onChanged: (v) => app.setAvisoBanco(v),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _backups(BuildContext context) async {
  final msg = ScaffoldMessenger.of(context);
  List<Map<String, dynamic>> lista;
  try {
    lista = await app.listarBackups();
  } catch (e) {
    msg.showSnackBar(SnackBar(content: Text('Não consegui ler os backups: $e')));
    return;
  }
  if (!context.mounted) return;
  String? id;
  if (lista.isEmpty) {
    await avisoApp(
      context,
      nome: 'Backups automáticos',
      texto:
          'Ainda não há backups. Eles são criados sozinhos quando você finaliza um treino.',
      icone: Icons.backup_rounded,
    );
  } else {
    id = await mostrarMenuApp(
      context,
      nome: 'Backups automáticos',
      opcoes: [
        for (final b in lista)
          OpcaoMenu(
            rotulo: fmtDataIso('${b['criado_em']}'),
            subtitulo: '${b['sessoes']} treinos no histórico',
            icone: Icons.backup_rounded,
            valor: '${b['id']}',
          ),
      ],
    ) as String?;
  }
  if (id == null || !context.mounted) return;
  final ok = await confirmarApp(
    context,
    nome: 'Restaurar este backup?',
    texto:
        'Seus dados atuais serão trocados pelos desse backup. Isso não pode ser desfeito.',
    icone: Icons.restore_rounded,
    rotuloOk: 'Restaurar',
    perigo: true,
  );
  if (ok != true) return;
  final erro = await app.restaurarBackup(id);
  msg.showSnackBar(SnackBar(content: Text(erro ?? 'Backup restaurado.')));
}

Future<void> _restaurar(BuildContext context) async {
  final c = TextEditingController();
  final dados = await Clipboard.getData('text/plain');
  c.text = dados?.text ?? '';
  if (!context.mounted) return;
  final ok = await mostrarPainelApp<bool>(
    context,
    builder: (d) => PainelApp(
      nome: 'Restaurar dados',
      icone: Icons.restore_rounded,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: c,
            maxLines: 6,
            decoration: campoApp('Dados', dica: 'Cole aqui o JSON exportado'),
          ),
          const SizedBox(height: 22),
          BotoesPainel(
            rotuloOk: 'Restaurar',
            onCancelar: () => Navigator.pop(d),
            onOk: () => Navigator.pop(d, true),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return;
  final erro = await app.importar(c.text);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(erro ?? 'Dados restaurados!')));
}


/// Exclusao de conta com confirmacao forte: primeiro o aviso, depois
/// digitar EXCLUIR. So entao apaga nuvem, conta e dados locais.
Future<void> _excluirConta(BuildContext context) async {
  final ok = await confirmarApp(
    context,
    nome: 'Excluir conta?',
    texto:
        'Isso apaga sua conta e TODOS os seus dados: treino, historico, avaliacoes, nutricao e backups na nuvem. Nao da para desfazer.',
    icone: Icons.delete_forever_outlined,
    rotuloOk: 'Continuar',
    perigo: true,
  );
  if (!ok || !context.mounted) return;
  final ctl = TextEditingController();
  final digitou = await mostrarPainelApp<bool>(
    context,
    builder: (c) => PainelApp(
      nome: 'Confirme a exclusao',
      icone: Icons.warning_amber_rounded,
      cor: Colors.redAccent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Digite EXCLUIR para apagar tudo de vez.',
              style: TextStyle(color: kMudo, fontSize: 15)),
          const SizedBox(height: 14),
          TextField(
            controller: ctl,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(hintText: 'EXCLUIR'),
          ),
          const SizedBox(height: 22),
          BotoesPainel(
            rotuloOk: 'Excluir tudo',
            perigo: true,
            onCancelar: () => Navigator.pop(c),
            onOk: () => Navigator.pop(
                c, ctl.text.trim().toUpperCase() == 'EXCLUIR'),
          ),
        ],
      ),
    ),
  );
  if (digitou != true || !context.mounted) return;
  final msg = ScaffoldMessenger.of(context);
  final erro = await app.excluirConta();
  if (!context.mounted) return;
  if (erro != null) {
    msg.showSnackBar(SnackBar(content: Text(erro)));
  } else {
    Navigator.of(context).popUntil((r) => r.isFirst);
    msg.showSnackBar(const SnackBar(
        content: Text('Conta e dados excluidos. Ate mais!')));
  }
}

class PrivacidadeTela extends StatelessWidget {
  const PrivacidadeTela({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: TextoPlacar('Privacidade e dados', style: tituloPagina, umaLinha: true)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Vidro(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('O que fica salvo', style: titulo(20)),
                SizedBox(height: 6),
                Text(
                  'Seu treino, histórico, avaliações, água, cargas e anotações ficam no celular e, se você entrou com o Google, também na sua conta na nuvem (Firebase). Cada conta só enxerga os próprios dados.',
                  style: TextStyle(color: kMudo),
                ),
                SizedBox(height: 14),
                Text('Conta Google', style: titulo(20)),
                SizedBox(height: 6),
                Text(
                  'Usada para mostrar seu nome e foto e para separar e salvar seus dados na nuvem. O login é opcional: sem ele, tudo fica só neste celular.',
                  style: TextStyle(color: kMudo),
                ),
                SizedBox(height: 14),
                Text('Dados de saúde', style: titulo(20)),
                SizedBox(height: 6),
                Text(
                  'Peso e medidas são opcionais e servem só para acompanhar sua evolução. O app não faz diagnóstico médico.',
                  style: TextStyle(color: kMudo),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ListenableBuilder(
            listenable: app,
            builder: (context, _) => Vidro(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Nuvem', style: titulo(26)),
                  const SizedBox(height: 6),
                  Text(
                    app.uid == null
                        ? 'Entre com o Google para salvar na nuvem.'
                        : app.erroNuvem != null
                            ? 'Sem conexão com a nuvem agora. Tentando de novo...\n${app.erroNuvem!.length > 160 ? app.erroNuvem!.substring(0, 160) : app.erroNuvem}'
                            : app.ultimaSync == null
                                ? 'Sincronizando...'
                                : 'Salvo na nuvem (${app.email ?? ''}) às ${fmtDataIso(app.ultimaSync!.toIso8601String()).split(' ').last}',
                    style: const TextStyle(color: kMudo),
                  ),
                  if (app.uid != null && app.temPendenteNuvem)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        'Há alterações ainda não enviadas para a nuvem.',
                        style: TextStyle(color: Colors.orangeAccent),
                      ),
                    ),
                  const SizedBox(height: 12),
                  ItemAcao(
                    icone: Icons.cloud_sync_outlined,
                    tit: 'Sincronizar agora',
                    subtitulo: 'Envie seus dados para a nuvem agora',
                    espacoAbaixo: 0,
                    onTap: app.uid == null ? null : () => app.sincronizar(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (app.uid != null)
            ItemAcao(
              icone: Icons.cloud_download_outlined,
              tit: 'Backups automáticos',
              subtitulo: 'Cópia guardada na conta a cada treino finalizado',
              onTap: () => _backups(context),
            ),
          ItemAcao(
            icone: Icons.restore,
            tit: 'Restaurar dados (colar JSON)',
            subtitulo: 'Recupere seus dados de um backup',
            onTap: () => _restaurar(context),
          ),
          ItemAcao(
            icone: Icons.copy,
            tit: 'Exportar meus dados',
            subtitulo: 'Copie seus dados em JSON para guardar',
            onTap: () async {
              final msg = ScaffoldMessenger.of(context);
              await Clipboard.setData(ClipboardData(text: app.exportar()));
              msg.showSnackBar(const SnackBar(
                  content: Text(
                      'Dados copiados (JSON). Cole em um app de notas para guardar.')));
            },
          ),
          const SizedBox(height: 16),
          ItemAcao(
            icone: Icons.delete_forever_outlined,
            tit: 'Excluir minha conta e meus dados',
            subtitulo: 'Apaga a conta, a nuvem e os dados deste celular. Sem volta.',
            perigo: true,
            onTap: () => _excluirConta(context),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Meu Plano de Treino (detalhes)
// ============================================================
class MeuPlanoTela extends StatelessWidget {
  const MeuPlanoTela({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final totalTreinos = app.sessoes.where((s) => s.completo).length;
        final nSem = app.semanasPlano;
        final totalPlano = (app.plano.isEmpty ? 5 : app.plano.length) * nSem;
        final pct = totalPlano == 0 ? 0.0 : (totalTreinos / totalPlano).clamp(0.0, 1.0);
        final diasAtivos = app.feitos.length;
        final frequencia = app.plano.length;

        // A jornada começa na segunda-feira da primeira semana registrada.
        final datasRegistradas = app.feitos
            .map(dataDaChave)
            .whereType<DateTime>()
            .toList()
          ..sort();
        final referencia = app.inicioPlano ??
            (datasRegistradas.isEmpty ? DateTime.now() : datasRegistradas.first);
        final inicioJornada = DateTime(
          referencia.year,
          referencia.month,
          referencia.day,
        ).subtract(Duration(days: referencia.weekday - 1));
        final semanaAtual = (DateTime.now().difference(inicioJornada).inDays ~/ 7 + 1)
            .clamp(1, nSem).toInt();
        final semanas = List.generate(nSem, (i) {
          final ini = inicioJornada.add(Duration(days: i * 7));
          final fim = ini.add(const Duration(days: 7));
          return app.feitos.where((k) {
            final d = dataDaChave(k);
            return d != null && !d.isBefore(ini) && d.isBefore(fim);
          }).length;
        });

        return Scaffold(
          appBar: AppBar(
            title: TextoPlacar('Meu plano', style: tituloPagina, umaLinha: true),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, size: 20),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              // Boas-vindas
              Vidro(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      app.primeiroNome.isEmpty
                          ? 'Bem-vindo ao seu plano de treino!'
                          : 'Bem-vindo ao seu plano de treino, ${app.primeiroNome}!',
                      style: titulo(26),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Você irá visualizar todas as informações sobre seu programa. Ele terá duração total de ${nSem * 7} dias e foi criado para ajudar você a alcançar seu objetivo principal.',
                      style: TextStyle(color: kMudo, height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: _infoChip(Icons.fitness_center, '$frequencia Treinos', 'Por semana')),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ListenableBuilder(
                            listenable: app,
                            builder: (context, _) {
                              final nome = app.academia?['nome'] as String?;
                              final curto = nome == null
                                  ? 'Academia'
                                  : (nome.length > 14
                                      ? '${nome.substring(0, 13)}…'
                                      : nome);
                              return GestureDetector(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => const AcademiaTela()),
                                ),
                                child: _infoChip(Icons.location_on_outlined,
                                    curto,
                                    nome == null ? 'Toque para escolher' : 'Minha academia'),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _escolherSemanas(context),
                            child: _infoChip(Icons.timer_outlined,
                                '$nSem Semanas', 'Duração (toque p/ mudar)'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                            child: _infoChip(Icons.trending_up,
                                app.nivelTreino.nome, 'Nível')),
                      ],
                    ),
                    if (app.progressoNivel.proximo != null) ...[
                      const SizedBox(height: 12),
                      Text(
                          'Próximo nível: ${app.progressoNivel.proximo!.nome}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13)),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: app.progressoNivel.progresso,
                          minHeight: 6,
                          color: kAzul,
                          backgroundColor: branco(.12),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(app.progressoNivel.falta,
                          style: const TextStyle(color: kMudo, fontSize: 11.5)),
                      const SizedBox(height: 2),
                      const Text(
                          'O nível sobe sozinho conforme suas cargas evoluem.',
                          style: TextStyle(color: kMudo, fontSize: 11.5)),
                    ],
                    const SizedBox(height: 16),
                    ItemAcao(
                      icone: Icons.settings_outlined,
                      tit: 'Editar meu plano de treino',
                      subtitulo: 'Dias, exercícios e ordem da ficha',
                      espacoAbaixo: 0,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const EditarPlanoTela()),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Jornada
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0050E6), Color(0xFF1A6CFF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Sua jornada de $nSem semanas',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                  color: Colors.white)),
                          const SizedBox(height: 6),
                          const Text(
                            'É aqui onde tudo começa! Você visualizará quais dias têm treinos, dias de descanso e quantos treinos já foram realizados.',
                            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.35),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text('🚀', style: TextStyle(fontSize: 42)),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Progresso geral
              Vidro(
                child: Column(
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 90,
                          height: 90,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 90,
                                height: 90,
                                child: CircularProgressIndicator(
                                  value: pct,
                                  strokeWidth: 9,
                                  color: kAzul,
                                  backgroundColor: branco(.12),
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('${(pct * 100).round()}%', style: titulo(22)),
                                  const Text('Concluído',
                                      style: TextStyle(color: kMudo, fontSize: 11)),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Treinos realizados', style: titulo(20)),
                              Text('$totalTreinos de $totalPlano',
                                  style: const TextStyle(color: kMudo)),
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: pct,
                                  minHeight: 8,
                                  color: kAzul,
                                  backgroundColor: branco(.12),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  _miniStat('Frequência', '${frequencia}x sem'),
                                  _miniStat('Dias ativos', '$diasAtivos'),
                                  _miniStat('Recorde', '${diasAtivos > 0 ? diasAtivos : 0} dias'),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Semanas
              Text('Sua jornada', style: titulo(26)),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Início: ${inicioJornada.day.toString().padLeft(2, '0')}/${inicioJornada.month.toString().padLeft(2, '0')} (segunda-feira)',
                      style: const TextStyle(color: kMudo),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: inicioJornada,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2100),
                        helpText: 'Escolha a data de início',
                      );
                      if (d != null) await app.definirInicioPlano(d);
                    },
                    child: const Text('Alterar início'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (var s = 1; s <= nSem; s++) ...[
                _semanaCard(context, s, s == semanaAtual, semanas[s - 1].clamp(0, 7)),
                const SizedBox(height: 10),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _escolherSemanas(BuildContext context) async {
    final n = await mostrarMenuApp(
      context,
      nome: 'Duração do plano',
      opcoes: [
        for (final v in const [4, 5, 6, 8, 10, 12])
          OpcaoMenu(
            rotulo: '$v semanas',
            icone: Icons.calendar_view_week_rounded,
            valor: v,
          ),
      ],
    );
    if (n != null) await app.setSemanasPlano(n as int);
  }

  Widget _infoChip(IconData icon, String title, String sub) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: branco(.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: kAzul, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text(sub, style: const TextStyle(color: kMudo, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          Text(label, style: const TextStyle(color: kMudo, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _semanaCard(BuildContext context, int num, bool atual, int feitos) {
    final total = app.plano.isEmpty ? 5 : app.plano.length;
    final registradas = app.feitos.map(dataDaChave).whereType<DateTime>().toList()..sort();
    final referencia = app.inicioPlano ??
        (registradas.isEmpty ? DateTime.now() : registradas.first);
    final inicio = DateTime(referencia.year, referencia.month, referencia.day)
        .subtract(Duration(days: referencia.weekday - 1))
        .add(Duration(days: (num - 1) * 7));
    final dias = List.generate(7, (i) => inicio.add(Duration(days: i)));
    const nomes = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

    return Container(
      decoration: BoxDecoration(
        color: branco(.065),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: atual ? kAzul : branco(.13), width: atual ? 1.6 : 1),
        boxShadow: atual
            ? [BoxShadow(color: kAzul.withOpacity(.12), blurRadius: 18, spreadRadius: 1)]
            : const [],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: PageStorageKey('jornada-semana-$num'),
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          maintainState: true,
          leading: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: feitos >= total && total > 0 ? kAzul : branco(.10),
              border: Border.all(color: kAzul, width: 1.8),
            ),
            child: Text('$num', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          title: Row(
            children: [
              Text('Semana $num', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              if (atual) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(color: kAzul, borderRadius: BorderRadius.circular(20)),
                  child: const Text('Em andamento', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                ),
              ],
            ],
          ),
          subtitle: Text('$feitos/$total treinos realizados', style: const TextStyle(color: kMudo, fontSize: 12)),
          trailing: Icon(feitos >= total && total > 0 ? Icons.check_circle : Icons.keyboard_arrow_down_rounded,
              color: feitos >= total && total > 0 ? kAzul : kMudo),
          children: [
            const Divider(color: Colors.white12, height: 12),
            for (var i = 0; i < dias.length; i++)
              _linhaDiaJornada(context, dias[i], nomes[i]),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: Text('${_dataCurta(inicio)} – ${_dataCurta(inicio.add(const Duration(days: 6)))}',
                  style: const TextStyle(color: kMudo, fontSize: 11)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _linhaDiaJornada(BuildContext context, DateTime data, String nome) {
    final treino = app.treinoNo(data);
    final concluido = app.feitos.contains(chaveData(data));
    final hoje = DateUtils.isSameDay(data, DateTime.now());
    final tituloDia = treino?.nome ?? 'Dia de descanso';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 42,
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(color: hoje ? kAzul.withOpacity(.22) : branco(.06), borderRadius: BorderRadius.circular(10)),
            child: Column(children: [
              Text(nome, style: const TextStyle(color: kMudo, fontSize: 10)),
              Text('${data.day}', style: TextStyle(fontWeight: FontWeight.w800, color: hoje ? Colors.white : kMudo)),
            ]),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tituloDia, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              Text(treino == null ? 'Recuperação e descanso' : (treino.foco.isEmpty ? '${treino.itens.length} exercícios' : treino.foco),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kMudo, fontSize: 11)),
            ]),
          ),
          if (concluido)
            const Icon(Icons.check_circle_rounded, color: Color(0xFF28C76F), size: 21)
          else if (treino != null)
            IconButton(
              tooltip: 'Abrir treino',
              visualDensity: VisualDensity.compact,
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TreinoTela(dia: treino, data: data))),
              icon: const Icon(Icons.play_circle_fill_rounded, color: kAzul, size: 25),
            )
          else
            const Icon(Icons.bedtime_outlined, color: kMudo, size: 19),
        ],
      ),
    );
  }

  String _dataCurta(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}
