import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Efeito de texto padrao do app: um brilho percorre as letras da
/// esquerda para a direita deixando um rastro luminoso que apaga
/// atras da cabeca do brilho (com uma copia desfocada atras, o
/// "fantasma" do rastro). Usado no "Descanso" da execucao e nos
/// macronutrientes do cardapio.
class TextoRastro extends StatefulWidget {
  final String texto;
  final TextStyle style;

  /// Cor base das letras fora do brilho.
  final Color corBase;

  /// Cor da cabeca do brilho (ponto mais claro).
  final Color corBrilho;

  /// Cor do rastro que fica atras do brilho.
  final Color corRastro;

  const TextoRastro(
    this.texto, {
    super.key,
    required this.style,
    required this.corBase,
    this.corBrilho = Colors.white,
    required this.corRastro,
  });

  @override
  State<TextoRastro> createState() => _TextoRastroEstado();
}

class _TextoRastroEstado extends State<TextoRastro>
    with SingleTickerProviderStateMixin {
  // Ciclo: varredura em ~55% do tempo, pausa no resto.
  late final AnimationController _ctrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2800))
    ..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// Posicao da cabeca do brilho: -0.35 (antes do texto) ate 1.35
  /// (depois do texto), com easing; na pausa fica fora, a direita.
  double _cabeca(double t) {
    const varredura = 0.55;
    if (t >= varredura) return 1.35;
    final u = Curves.easeInOut.transform(t / varredura);
    return -0.35 + 1.7 * u;
  }

  LinearGradient _gradiente(double cabeca, {required bool fantasma}) {
    // Cabeca clara na frente, rastro longo apagando atras dela.
    // O gradiente e desenhado numa faixa larga (begin/end fora do
    // retangulo) para a posicao ser proporcional a largura do texto.
    final c = cabeca;
    if (fantasma) {
      return LinearGradient(
        begin: Alignment(-1 + 2 * (c - 0.55), 0),
        end: Alignment(-1 + 2 * (c + 0.05), 0),
        colors: [
          widget.corRastro.withOpacity(0),
          widget.corRastro.withOpacity(0.55),
          widget.corRastro.withOpacity(0),
        ],
        stops: const [0.0, 0.8, 1.0],
      );
    }
    return LinearGradient(
      begin: Alignment(-1 + 2 * (c - 0.6), 0),
      end: Alignment(-1 + 2 * (c + 0.18), 0),
      colors: [
        widget.corBase,
        widget.corRastro.withOpacity(0.85),
        widget.corBrilho,
        widget.corBase,
      ],
      stops: const [0.0, 0.62, 0.85, 1.0],
    );
  }

  @override
  Widget build(BuildContext context) {
    final estilo = widget.style.copyWith(color: Colors.white);
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final cabeca = _cabeca(_ctrl.value);
        return Stack(
          children: [
            // Fantasma desfocado: o rastro luminoso atras das letras.
            Positioned.fill(
              child: ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (r) =>
                    _gradiente(cabeca - 0.06, fantasma: true).createShader(r),
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 3),
                  child: Text(widget.texto, style: estilo),
                ),
              ),
            ),
            ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (r) =>
                  _gradiente(cabeca, fantasma: false).createShader(r),
              child: Text(widget.texto, style: estilo),
            ),
          ],
        );
      },
    );
  }
}
