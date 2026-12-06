import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'nutri_modelo.dart';
import 'state.dart';

/// Estimativa de calorias do prato por foto.
///
/// Não há um serviço de visão por IA no app (o Coach IA é local, baseado
/// nas regras do treino), então a estimativa usa uma tabela local de pratos
/// típicos brasileiros: o usuário fotografa, diz o que tem no prato e o app
/// sugere os valores de um prato típico daquele tipo. Tudo é editável antes
/// de adicionar, e o diálogo deixa claro que são valores aproximados.
/// Nada de chave de API: funciona offline.
class PratoFoto {
  final List<String> chaves;
  final String nome;
  final double porcao; // gramas da porção típica
  final double kcal, p, c, g; // valores da porção típica
  const PratoFoto({
    required this.chaves,
    required this.nome,
    required this.porcao,
    required this.kcal,
    required this.p,
    required this.c,
    required this.g,
  });
}

const kPratosFoto = <PratoFoto>[
  PratoFoto(
      chaves: ['prato feito', 'pf', 'arroz feijao bife', 'arroz feijao carne'],
      nome: 'Prato feito (arroz, feijão, bife e salada)',
      porcao: 500, kcal: 720, p: 38, c: 75, g: 26),
  PratoFoto(
      chaves: ['frango grelhado', 'arroz feijao frango', 'frango arroz'],
      nome: 'Arroz, feijão e frango grelhado',
      porcao: 400, kcal: 520, p: 42, c: 55, g: 12),
  PratoFoto(
      chaves: ['frango batata doce', 'batata doce frango'],
      nome: 'Frango grelhado com batata doce',
      porcao: 350, kcal: 420, p: 40, c: 38, g: 10),
  PratoFoto(
      chaves: ['salada frango', 'salada com frango'],
      nome: 'Salada com frango',
      porcao: 300, kcal: 280, p: 32, c: 10, g: 12),
  PratoFoto(
      chaves: ['macarrao bolonhesa', 'macarrão bolonhesa', 'espaguete'],
      nome: 'Macarrão à bolonhesa',
      porcao: 400, kcal: 560, p: 24, c: 70, g: 22),
  PratoFoto(
      chaves: ['sanduiche natural', 'sanduíche natural', 'lanche natural'],
      nome: 'Sanduíche natural de frango',
      porcao: 200, kcal: 320, p: 22, c: 34, g: 10),
  PratoFoto(
      chaves: ['tapioca queijo', 'tapioca'],
      nome: 'Tapioca com queijo',
      porcao: 150, kcal: 300, p: 10, c: 42, g: 10),
  PratoFoto(
      chaves: ['omelete', 'ovos mexidos'],
      nome: 'Omelete (2 ovos) com queijo',
      porcao: 180, kcal: 320, p: 20, c: 3, g: 24),
  PratoFoto(
      chaves: ['pao frances ovo', 'pão francês ovo', 'pao com ovo'],
      nome: 'Pão francês com ovo',
      porcao: 120, kcal: 280, p: 11, c: 32, g: 11),
  PratoFoto(
      chaves: ['acai', 'açaí'],
      nome: 'Açaí com banana e granola',
      porcao: 300, kcal: 380, p: 6, c: 55, g: 16),
  PratoFoto(
      chaves: ['marmita fitness', 'marmita', 'arroz integral frango'],
      nome: 'Marmita fitness (arroz integral, frango e legumes)',
      porcao: 400, kcal: 480, p: 42, c: 45, g: 12),
  PratoFoto(
      chaves: ['feijoada'],
      nome: 'Feijoada (prato)',
      porcao: 500, kcal: 780, p: 32, c: 55, g: 45),
  PratoFoto(
      chaves: ['pizza'],
      nome: 'Pizza (2 fatias)',
      porcao: 240, kcal: 560, p: 20, c: 62, g: 24),
  PratoFoto(
      chaves: ['hamburguer', 'hambúrguer', 'lanche'],
      nome: 'Hambúrguer artesanal com fritas',
      porcao: 450, kcal: 850, p: 35, c: 70, g: 45),
  PratoFoto(
      chaves: ['sopa legumes', 'sopa frango'],
      nome: 'Sopa de legumes com frango',
      porcao: 400, kcal: 260, p: 20, c: 28, g: 8),
  PratoFoto(
      chaves: ['iogurte grego', 'iogurte frutas'],
      nome: 'Iogurte grego com frutas e mel',
      porcao: 200, kcal: 220, p: 12, c: 28, g: 6),
  PratoFoto(
      chaves: ['panqueca banana', 'panqueca aveia'],
      nome: 'Panqueca de banana com aveia',
      porcao: 150, kcal: 280, p: 9, c: 40, g: 9),
  PratoFoto(
      chaves: ['peixe grelhado', 'peixe arroz'],
      nome: 'Peixe grelhado com arroz e legumes',
      porcao: 400, kcal: 450, p: 38, c: 45, g: 12),
  PratoFoto(
      chaves: ['strogonoff frango', 'strogonoff'],
      nome: 'Strogonoff de frango com arroz',
      porcao: 400, kcal: 620, p: 32, c: 55, g: 28),
  PratoFoto(
      chaves: ['cuscuz ovo', 'cuscuz'],
      nome: 'Cuscuz com ovo',
      porcao: 200, kcal: 320, p: 12, c: 45, g: 10),
];

/// Procura o prato na tabela local pelo nome digitado.
PratoFoto? estimarPrato(String nome) {
  final n = norm(nome);
  if (n.isEmpty) return null;
  for (final p in kPratosFoto) {
    if (p.chaves.any((c) => n.contains(norm(c)) || norm(c).contains(n))) {
      return p;
    }
  }
  return null;
}

/// Abre o fluxo "Foto do prato" para a refeição [refId] do dia [diaKey].
Future<void> abrirFotoPrato(
    BuildContext context, String diaKey, String refId, String refNome) {
  return showDialog<void>(
    context: context,
    builder: (context) => _FotoPratoDialog(
      diaKey: diaKey,
      refId: refId,
      refNome: refNome,
    ),
  );
}

class _FotoPratoDialog extends StatefulWidget {
  final String diaKey, refId, refNome;
  const _FotoPratoDialog({
    required this.diaKey,
    required this.refId,
    required this.refNome,
  });

  @override
  State<_FotoPratoDialog> createState() => _FotoPratoDialogState();
}

class _FotoPratoDialogState extends State<_FotoPratoDialog> {
  final _picker = ImagePicker();
  XFile? _foto;
  final _prato = TextEditingController();
  final _gramas = TextEditingController();
  final _kcal = TextEditingController();
  final _p = TextEditingController();
  final _c = TextEditingController();
  final _g = TextEditingController();
  String? _aviso;
  bool _estimado = false;
  bool _ocupado = false;

  @override
  void dispose() {
    _prato.dispose();
    _gramas.dispose();
    _kcal.dispose();
    _p.dispose();
    _c.dispose();
    _g.dispose();
    super.dispose();
  }

  double? _num(String t) => double.tryParse(t.trim().replaceAll(',', '.'));

  Future<void> _tirarFoto(ImageSource origem) async {
    try {
      final f = await _picker.pickImage(
        source: origem,
        maxWidth: 1200,
        imageQuality: 85,
      );
      if (f == null) return;
      setState(() => _foto = f);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Não consegui abrir a câmera ou a galeria. '
              'Você pode digitar o prato mesmo assim.')));
    }
  }

  void _estimar() {
    final prato = estimarPrato(_prato.text);
    if (prato == null) {
      setState(() {
        _aviso =
            'Não reconheci esse prato na tabela. Preencha os valores manualmente.';
        _estimado = false;
      });
      return;
    }
    setState(() {
      _gramas.text = fmtD(prato.porcao);
      _kcal.text = fmtD(prato.kcal, 1);
      _p.text = fmtD(prato.p, 1);
      _c.text = fmtD(prato.c, 1);
      _g.text = fmtD(prato.g, 1);
      _aviso = 'Valores aproximados de um prato típico de ${prato.nome}. '
          'Ajuste se a sua porção for diferente.';
      _estimado = true;
    });
  }

  Future<void> _adicionar() async {
    final nome = _prato.text.trim();
    final gramas = _num(_gramas.text);
    final kcal = _num(_kcal.text);
    final p = _num(_p.text);
    final c = _num(_c.text);
    final g = _num(_g.text);
    if (nome.isEmpty || gramas == null || gramas <= 0 || kcal == null) {
      setState(() => _aviso =
          'Preencha o nome do prato, a quantidade em gramas e as calorias.');
      return;
    }
    setState(() => _ocupado = true);
    // Valores por 100 g (o app guarda alimentos por 100 g).
    final f = 100 / gramas;
    final alimento = Alimento(
      id: 'foto_${DateTime.now().millisecondsSinceEpoch}',
      nome: '$nome (foto)',
      kcal: kcal * f,
      p: (p ?? 0) * f,
      c: (c ?? 0) * f,
      g: (g ?? 0) * f,
      custom: true,
    );
    await app.salvarAlimento(alimento);
    await app.addEntrada(
        widget.diaKey, widget.refId, {'t': 'a', 'id': alimento.id, 'q': gramas});
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Adicionado em ${widget.refNome}!')));
  }

  Widget _campo(TextEditingController c, String rotulo,
      {bool numero = true, String? sufixo}) {
    return TextField(
      controller: c,
      keyboardType: numero
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: rotulo,
        suffixText: sufixo,
        filled: true,
        fillColor: Colors.white.withOpacity(.08),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF17191F),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Foto do prato',
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
            const SizedBox(height: 4),
            const Text(
              'Fotografe a refeição e estime as calorias. Os valores são uma aproximação de um prato típico — confira e ajuste antes de adicionar.',
              style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.35),
            ),
            const SizedBox(height: 14),
            if (_foto != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.file(File(_foto!.path),
                    height: 190, fit: BoxFit.cover),
              )
            else
              Container(
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.06),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.photo_camera_outlined,
                        color: Colors.white54, size: 34),
                    SizedBox(height: 6),
                    Text('Nenhuma foto ainda',
                        style: TextStyle(color: Colors.white54)),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _tirarFoto(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined, size: 18),
                    label: const Text('Tirar foto'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _tirarFoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: const Text('Galeria'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _campo(_prato, 'O que tem no prato? (ex.: prato feito)',
                numero: false),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _estimar,
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: const Text('Estimar calorias'),
            ),
            if (_aviso != null) ...[
              const SizedBox(height: 10),
              Text(_aviso!,
                  style: TextStyle(
                      color: _estimado ? Colors.white70 : Colors.amberAccent,
                      fontSize: 12,
                      height: 1.35)),
            ],
            const SizedBox(height: 12),
            _campo(_gramas, 'Quantidade', sufixo: 'g'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _campo(_kcal, 'Calorias', sufixo: 'kcal')),
                const SizedBox(width: 10),
                Expanded(child: _campo(_p, 'Proteína', sufixo: 'g')),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _campo(_c, 'Carbo', sufixo: 'g')),
                const SizedBox(width: 10),
                Expanded(child: _campo(_g, 'Gordura', sufixo: 'g')),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _ocupado ? null : () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _ocupado ? null : _adicionar,
                    child: const Text('Adicionar à refeição'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
