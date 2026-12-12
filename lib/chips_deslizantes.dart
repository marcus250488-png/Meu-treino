import 'package:flutter/material.dart';
import 'telas.dart';

/// Chips retangulares (raio 12, padrão dos cards) com a pílula azul
/// DESLIZANDO até a opção clicada — mesmo efeito do Movix.
class ChipsDeslizantes<T> extends StatefulWidget {
  final List<(T, String)> opcoes;
  final T? selecionado;
  final ValueChanged<T?> aoMudar;
  final bool permitirDesmarcar;
  final double espacamento;
  const ChipsDeslizantes({super.key, required this.opcoes, required this.selecionado, required this.aoMudar, this.permitirDesmarcar = false, this.espacamento = 8});
  @override State<ChipsDeslizantes<T>> createState() => _ChipsDeslizantesState<T>();
}
class _ChipsDeslizantesState<T> extends State<ChipsDeslizantes<T>> {
  final _pilha = GlobalKey();
  final _chaves = <GlobalKey>[];
  Rect? _pilula;
  @override void initState() { super.initState(); _sync(); WidgetsBinding.instance.addPostFrameCallback((_) => _medir()); }
  @override void didUpdateWidget(ChipsDeslizantes<T> old) { super.didUpdateWidget(old); _sync(); WidgetsBinding.instance.addPostFrameCallback((_) => _medir()); }
  void _sync() { while (_chaves.length < widget.opcoes.length) _chaves.add(GlobalKey()); if (_chaves.length > widget.opcoes.length) _chaves.removeRange(widget.opcoes.length, _chaves.length); }
  void _medir() {
    if (!mounted) return;
    final i = widget.opcoes.indexWhere((o) => o.$1 == widget.selecionado);
    if (i < 0) { if (_pilula != null) setState(() => _pilula = null); return; }
    final pilha = _pilha.currentContext?.findRenderObject() as RenderBox?;
    final chip = _chaves[i].currentContext?.findRenderObject() as RenderBox?;
    if (pilha == null || chip == null || !chip.hasSize) return;
    final novo = chip.localToGlobal(Offset.zero, ancestor: pilha) & chip.size;
    if (novo != _pilula) setState(() => _pilula = novo);
  }
  @override Widget build(BuildContext context) => NotificationListener<SizeChangedLayoutNotification>(
    onNotification: (_) { WidgetsBinding.instance.addPostFrameCallback((_) => _medir()); return false; },
    child: SizeChangedLayoutNotifier(child: Stack(key: _pilha, children: [
      if (_pilula != null) AnimatedPositioned(duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic, left: _pilula!.left, top: _pilula!.top, width: _pilula!.width, height: _pilula!.height, child: DecoratedBox(decoration: BoxDecoration(color: kAzul.withOpacity(.32), borderRadius: BorderRadius.circular(12), border: Border.all(color: kAzul.withOpacity(.65))))),
      Wrap(spacing: widget.espacamento, runSpacing: widget.espacamento, children: [for (var i = 0; i < widget.opcoes.length; i++) _chip(i)]),
    ])),
  );
  Widget _chip(int i) {
    final (valor, rotulo) = widget.opcoes[i];
    final sel = valor == widget.selecionado;
    return Material(key: _chaves[i], color: sel ? Colors.transparent : branco(.07), borderRadius: BorderRadius.circular(12), child: InkWell(borderRadius: BorderRadius.circular(12), onTap: () => widget.aoMudar(sel && widget.permitirDesmarcar ? null : valor), child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: sel ? Colors.transparent : branco(.14))), child: Row(mainAxisSize: MainAxisSize.min, children: [if (sel) ...[const Icon(Icons.check, size: 16, color: Colors.white), const SizedBox(width: 6)], Text(rotulo, style: const TextStyle(fontSize: 13, color: Colors.white))]))));
  }
}
