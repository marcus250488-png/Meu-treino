import 'package:flutter/material.dart';
import 'state.dart';
import 'telas.dart';

/// Tela para editar tudo de um exercício da biblioteca.
class ExercicioEditTela extends StatefulWidget {
  final Exercicio exercicio;
  const ExercicioEditTela({super.key, required this.exercicio});
  @override
  State<ExercicioEditTela> createState() => _ExEditEstado();
}

class _ExEditEstado extends State<ExercicioEditTela> {
  late final TextEditingController _nome, _grupo, _equip, _apelidos;

  @override
  void initState() {
    super.initState();
    final e = widget.exercicio;
    _nome = TextEditingController(text: e.nome);
    _grupo = TextEditingController(text: e.grupo);
    _equip = TextEditingController(text: e.equip);
    _apelidos = TextEditingController(text: e.apelidos.join(', '));
  }

  @override
  void dispose() {
    _nome.dispose();
    _grupo.dispose();
    _equip.dispose();
    _apelidos.dispose();
    super.dispose();
  }

  List<String> get _grupos {
    final s = <String>{};
    for (final e in app.lib) {
      if (e.grupo.trim().isNotEmpty) s.add(e.grupo);
    }
    final l = s.toList()..sort();
    return l;
  }

  Widget _campo(TextEditingController c, String rotulo, {String? dica}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(rotulo,
              style: const TextStyle(color: kMudo, fontSize: 13)),
        ),
        TextField(
          controller: c,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: dica,
            hintStyle: TextStyle(color: branco(.3)),
            filled: true,
            fillColor: branco(.08),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }

  Widget _secao(String tit, IconData icone, List<Widget> filhos) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Vidro(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icone, color: kAzul, size: 20),
              const SizedBox(width: 8),
              Text(tit, style: titulo(22)),
            ]),
            const SizedBox(height: 12),
            ...filhos,
          ],
        ),
      ),
    );
  }

  // Equipamentos comuns: tocar liga/desliga na lista do campo.
  static const _equipsRapidos = [
    'Barra',
    'Halter',
    'Máquina',
    'Polia',
    'Smith',
    'Banco',
    'Peso do corpo',
    'Elástico',
    'Kettlebell',
  ];

  List<String> get _equipLista => _equip.text
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  bool _temEquip(String e) =>
      _equipLista.any((x) => norm(x) == norm(e) || (norm(e) == 'banco' && norm(x).contains('banco')));

  void _alternarEquip(String e) {
    final l = _equipLista;
    if (_temEquip(e)) {
      l.removeWhere(
          (x) => norm(x) == norm(e) || (norm(e) == 'banco' && norm(x).contains('banco')));
    } else {
      l.add(e);
    }
    setState(() => _equip.text = l.join(', '));
  }

  Future<void> _salvar() async {
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Informe o nome.')));
      return;
    }
    final apelidos = _apelidos.text
        .split(',')
        .map((a) => a.trim())
        .where((a) => a.isNotEmpty)
        .toList();
    await app.editarExercicio(
      widget.exercicio,
      nome: nome,
      grupo: _grupo.text.trim().isEmpty ? 'Outros' : _grupo.text.trim(),
      equip: _equip.text.trim(),
      apelidos: apelidos,
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _excluir() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Excluir exercício?'),
        content: const Text(
            'Ele sai da biblioteca. Treinos que já usam esse exercício continuam com o nome salvo.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Excluir')),
        ],
      ),
    );
    if (ok == true) {
      await app.excluirExercicio(widget.exercicio.id);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.exercicio;
    final grupoAtual = norm(_grupo.text);
    return Scaffold(
      appBar: AppBar(title: Text('Editar exercício', style: titulo(26))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          _secao('Exercício', Icons.fitness_center_rounded, [
            _campo(_nome, 'Nome'),
            const SizedBox(height: 14),
            _campo(_grupo, 'Grupo muscular'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 0,
              children: [
                for (final g in _grupos)
                  ChoiceChip(
                    label: Text(g, style: const TextStyle(fontSize: 12)),
                    selected: norm(g) == grupoAtual,
                    onSelected: (_) => setState(() => _grupo.text = g),
                  ),
              ],
            ),
          ]),
          _secao('Equipamento', Icons.hardware_rounded, [
            _campo(_equip, 'Equipamentos (separe por vírgula)',
                dica: 'ex.: Halter, Banco'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 0,
              children: [
                for (final q in _equipsRapidos)
                  FilterChip(
                    label: Text(q, style: const TextStyle(fontSize: 12)),
                    selected: _temEquip(q),
                    onSelected: (_) => _alternarEquip(q),
                  ),
              ],
            ),
            if (_temEquip('Banco')) ...[
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.straighten_rounded, color: kAzul, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Com banco, o treino mostra o atalho do nível para conferir o ângulo.',
                      style: const TextStyle(color: kMudo, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ]),
          _secao('Outros nomes', Icons.label_outline_rounded, [
            _campo(_apelidos, 'Separe por vírgula',
                dica: 'ex.: supino, bench press'),
          ]),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 14),
            child: Text(
              'Ao salvar, os treinos que usam este exercício também são atualizados.',
              style: TextStyle(color: kMudo, fontSize: 12),
            ),
          ),
          ItemAcao(
            icone: Icons.save_outlined,
            tit: 'Salvar',
            subtitulo: 'Guardar as alterações deste exercício',
            destaque: true,
            onTap: _salvar,
          ),
          if (!e.custom && app.exOver.containsKey(e.id))
            ItemAcao(
              icone: Icons.restore,
              tit: 'Restaurar original',
              subtitulo: 'Voltar ao nome e dados originais',
              onTap: () async {
                await app.restaurarExercicio(e.id);
                if (mounted) Navigator.pop(context);
              },
            ),
          ItemAcao(
            icone: Icons.delete_outline_rounded,
            tit: 'Excluir exercício',
            subtitulo: 'Remove da biblioteca (os treinos mantêm o nome)',
            perigo: true,
            onTap: _excluir,
          ),
        ],
      ),
    );
  }
}
