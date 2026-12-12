import 'package:flutter/material.dart';

/// Titulo de pagina: texto normal, sem animacao (efeito placar
/// removido a pedido do Marcus em 2026-12-12). Mantem o mesmo
/// tamanho/espacamento e o comportamento de uma linha so com
/// reserva do canto da marca MT.
class TextoPlacar extends StatelessWidget {
  final String texto;
  final TextStyle style;
  final bool repetir;
  final Duration pausa;
  final TextAlign textAlign;
  final bool umaLinha;
  final bool reservaMarca;

  const TextoPlacar(
    this.texto, {
    super.key,
    required this.style,
    this.repetir = false,
    this.pausa = const Duration(milliseconds: 3500),
    this.textAlign = TextAlign.left,
    this.umaLinha = false,
    this.reservaMarca = true,
  });

  @override
  Widget build(BuildContext context) {
    final t = Text(
      texto,
      style: style,
      textAlign: textAlign,
      maxLines: umaLinha ? 1 : null,
      softWrap: !umaLinha,
    );
    if (!umaLinha) return t;
    final ajustado = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: t,
    );
    if (!reservaMarca) return ajustado;
    return Padding(
      padding: const EdgeInsets.only(right: 60),
      child: ajustado,
    );
  }
}
