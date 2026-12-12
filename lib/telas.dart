import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'state.dart';
import 'extras.dart' show MeuPlanoTela, fmtNum, fmtTempo;
import 'edicao.dart';
import 'fantasma.dart';
import 'prontidao.dart';
import 'fotos.dart';
import 'cardio.dart';
import 'ex_edit.dart';
import 'passos.dart';
import 'xp.dart';
import 'video_ex.dart';
import 'desempenho.dart' show DesempenhoTela;
import 'sessao_detalhe.dart';
import 'compartilhar.dart';
import 'anatomia.dart';
import 'dialogos.dart';
import 'texto_placar.dart';
import 'banco.dart';
import 'insights.dart';
import 'notificacoes.dart';
import 'periodizacao.dart';
import 'spotify_player.dart';

part 'telas_inicio.dart';
part 'telas_treino.dart';
part 'telas_run.dart';
part 'telas_biblioteca.dart';

const kAzul = Color(0xFF0050E6);
const kOuro = Color(0xFFFFB020);
const kSuperf = Color(0xFF1C1C1E);
const kMudo = Color(0xFFA1A1A6);
Color branco(double o) => Color.fromRGBO(255, 255, 255, o);

TextStyle titulo(double s) => TextStyle(
    fontFamily: 'CreatoDisplay',
    fontSize: s,
    fontWeight: FontWeight.w700,
    color: Colors.white,
  );

/// Titulo de pagina padrao (placar de aeroporto): mesmo tamanho e
/// espacamento em todas as telas.
TextStyle get tituloPagina => titulo(32).copyWith(letterSpacing: -1);

final estiloPrimario = FilledButton.styleFrom(
  backgroundColor: kAzul,
  foregroundColor: Colors.white,
  minimumSize: const Size.fromHeight(56),
  shape: const StadiumBorder(),
  textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
);
/// Contorno bem fino e branco, igual à borda dos cartões.
final estiloContornoFino = OutlinedButton.styleFrom(
  foregroundColor: Colors.white,
  side: BorderSide(color: Colors.white.withOpacity(0.35), width: 1),
  shape: const StadiumBorder(),
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
  textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
);

/// Contorno leve, menor e com fonte pequena (botões secundários discretos).
final estiloContornoMini = OutlinedButton.styleFrom(
  foregroundColor: Colors.white.withOpacity(0.9),
  side: BorderSide(color: Colors.white.withOpacity(0.28), width: 1),
  shape: const StadiumBorder(),
  minimumSize: const Size(0, 34),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
  textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
);

final estiloContorno = OutlinedButton.styleFrom(
  foregroundColor: Colors.white,
  minimumSize: const Size.fromHeight(56),
  shape: const StadiumBorder(),
  side: const BorderSide(color: kAzul, width: 0.9),
  textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
);

/// Cartão de ação (ícone em quadrado azul, título, subtítulo e seta).
/// Mesmo visual dos cartões "Adicionar dia" e "Importar novo PDF".
class ItemAcao extends StatelessWidget {
  final IconData icone;
  final String tit;
  final String? subtitulo;
  final VoidCallback? onTap;
  final double espacoAbaixo;
  final bool destaque; // ação principal: fundo azulado
  final bool perigo; // ação destrutiva: vermelho
  const ItemAcao({
    super.key,
    required this.icone,
    required this.tit,
    this.subtitulo,
    required this.onTap,
    this.espacoAbaixo = 10,
    this.destaque = false,
    this.perigo = false,
  });

  @override
  Widget build(BuildContext context) {
    final ativo = onTap != null;
    final cor = perigo ? const Color(0xFFFF453A) : kAzul;
    return Padding(
      padding: EdgeInsets.only(bottom: espacoAbaixo),
      child: Opacity(
        opacity: ativo ? 1 : .45,
        child: Material(
          color: destaque ? kAzul.withOpacity(.16) : branco(.055),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: destaque ? kAzul.withOpacity(.55) : branco(.10)),
              ),
              child: Row(children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: cor.withOpacity(.16),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(icone, color: cor, size: 23),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tit,
                          style: perigo
                              ? titulo(21).copyWith(color: cor)
                              : titulo(21)),
                      if (subtitulo != null) ...[
                        const SizedBox(height: 3),
                        Text(subtitulo!,
                            style: const TextStyle(
                                color: kMudo, fontSize: 12, height: 1.25)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.arrow_forward_ios_rounded,
                    size: 15, color: branco(.48)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

const _sem = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];

/// Anel fino com um brilho que gira em volta do dia selecionado.
class AnelBrilho extends StatefulWidget {
  final Widget child;
  final Color cor;
  final double raio;
  /// 1.0 = brilho cheio; valores menores deixam o anel mais discreto.
  final double intensidade;
  const AnelBrilho(
      {required this.child,
      this.cor = kAzul,
      this.raio = 16,
      this.intensidade = 1.0});
  @override
  State<AnelBrilho> createState() => AnelBrilhoEstado();
}

class AnelBrilhoEstado extends State<AnelBrilho>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2800))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => CustomPaint(
        foregroundPainter: AnelBrilhoPainter(
            _c.value, widget.cor, widget.raio, widget.intensidade),
        child: child,
      ),
    );
  }
}

class AnelBrilhoPainter extends CustomPainter {
  final double t;
  final Color cor;
  final double raio;
  final double intensidade;
  AnelBrilhoPainter(this.t,
      [this.cor = kAzul, this.raio = 16, this.intensidade = 1.0]);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rr =
        RRect.fromRectAndRadius(rect.deflate(1), Radius.circular(raio));
    final k = intensidade.clamp(0.0, 1.0);
    final shader = SweepGradient(
      colors: [
        cor.withOpacity(0),
        cor.withOpacity(k),
        Colors.white.withOpacity(k),
        cor.withOpacity(k),
        cor.withOpacity(0),
      ],
      stops: const [0.0, 0.3, 0.42, 0.54, 1.0],
      transform: GradientRotation(t * 6.283185307),
    ).createShader(rect);
    // brilho suave por baixo
    canvas.drawRRect(
        rr,
        Paint()
          ..shader = shader
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * k
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    // linha fina e nítida
    canvas.drawRRect(
        rr,
        Paint()
          ..shader = shader
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4);
  }

  @override
  bool shouldRepaint(covariant AnelBrilhoPainter old) =>
      old.t != t ||
      old.cor != cor ||
      old.raio != raio ||
      old.intensidade != intensidade;
}

Widget _envolveSel(bool sel, Widget child) =>
    sel ? AnelBrilho(child: child) : child;
String _dois(int n) => n.toString().padLeft(2, '0');
String _fmt(int s) => '${_dois(s ~/ 60)}:${_dois(s % 60)}';

/// Cor e ícone de cada grupo muscular (usados no lugar do número azul).
class EstiloGrupo {
  final Color cor;
  final IconData icone;
  const EstiloGrupo(this.cor, this.icone);
}

EstiloGrupo estiloGrupo(String grupo) {
  final g = norm(grupo);
  if (g.contains('peit')) {
    return const EstiloGrupo(Color(0xFFE53935), Icons.fitness_center);
  }
  if (g.contains('costa') || g.contains('dorsal') || g.contains('lombar')) {
    return const EstiloGrupo(Color(0xFF1E88E5), Icons.accessibility_new);
  }
  if (g.contains('perna') ||
      g.contains('quadr') ||
      g.contains('posterior') ||
      g.contains('gluteo') ||
      g.contains('panturr')) {
    return const EstiloGrupo(Color(0xFF43A047), Icons.directions_walk);
  }
  if (g.contains('ombro')) {
    return const EstiloGrupo(Color(0xFFFB8C00), Icons.pan_tool);
  }
  if (g.contains('triceps')) {
    return const EstiloGrupo(Color(0xFFD81B60), Icons.bolt);
  }
  if (g.contains('biceps') || g.contains('bicep')) {
    return const EstiloGrupo(Color(0xFF8E24AA), Icons.whatshot);
  }
  if (g.contains('antebraco')) {
    return const EstiloGrupo(Color(0xFF6D4C41), Icons.back_hand);
  }
  if (g.contains('abdom') || g.contains('core')) {
    return const EstiloGrupo(Color(0xFFFDD835), Icons.self_improvement);
  }
  if (g.contains('cardio')) {
    return const EstiloGrupo(Color(0xFF00ACC1), Icons.directions_run);
  }
  return const EstiloGrupo(kAzul, Icons.fitness_center);
}

// ---------- Componentes visuais ----------
class Fundo extends StatelessWidget {
  final Widget child;
  const Fundo({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.black),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-0.9, -0.9),
              radius: 1.1,
              colors: [Color.fromRGBO(0, 80, 230, .5), Colors.transparent],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(1, 0.3),
              radius: 0.9,
              colors: [Color.fromRGBO(214, 51, 108, .28), Colors.transparent],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class Vidro extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double raio;
  final VoidCallback? onTap;
  const Vidro({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.raio = 28,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final w = ClipRRect(
      borderRadius: BorderRadius.circular(raio),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: branco(.07),
            borderRadius: BorderRadius.circular(raio),
            border: Border.all(color: branco(.14)),
          ),
          child: child,
        ),
      ),
    );
    if (onTap == null) return w;
    return GestureDetector(
        behavior: HitTestBehavior.opaque, onTap: onTap, child: w);
  }
}

