import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'abertura_caminhos.dart';
import 'icone_app.dart';
import 'state.dart';

/// Abertura do app recriada fielmente dos HTML enviados pelo Marcus
/// (abertura_meu_treino_v5_2 = login, abertura_logado = ja logado).
///
/// Sequencia (tempo t do HTML, em segundos):
/// 0,15-3,3  tracado da logo se desenhando (moldura, brancos, azuis),
///           com pontinha branca e ancoras nos tracados longos;
/// 2,0-3,3   imagem da logo revelada por mascara radial (wipe) de dentro
///           pra fora, desfocada -> nitida, brilho pulsante 2,9-3,7;
/// 3,2-3,5   tracados somem;
/// 3,3-4,2   logo assenta: sobe 7,5% da altura e encolhe 16%;
/// 3,7-4,7   linha + "Seu treino, sua evolucao, todo dia." (blur -> nitido);
/// 4,4-6,2   respiracao leve da logo;
/// 6,2-7,4   zoom 26x deslocado, frase some, flash azul 6,9-7,9;
/// 7,5+      login: hero + card entram em sequencia (deslogado) ou a
///           tela inicial entra (logado, relogio 1,35x mais rapido,
///           como no HTML: render(t*1.35)).
/// No login, depois de 8,3s, raios aleatorios de fundo (como no HTML).
class Abertura extends StatefulWidget {
  /// true: ja logado -> abertura termina revelando [destino] (home).
  /// false: deslogado -> termina no painel de login funcional.
  final bool logado;
  final Widget? destino;
  final VoidCallback? aoTerminar;

  const Abertura({super.key, required this.logado, this.destino, this.aoTerminar});

  @override
  State<Abertura> createState() => _AberturaEstado();
}

double _cl(double x) => x < 0 ? 0 : (x > 1 ? 1 : x);
double _eo(double p) => 1 - math.pow(1 - p, 3).toDouble();
double _eio(double p) =>
    p < .5 ? 4 * p * p * p : 1 - math.pow(-2 * p + 2, 3).toDouble() / 2;
double _sg(double t, double a, double b) => _cl((t - a) / (b - a));

class _Traco {
  final Path caminho;
  final Color cor;
  final double t0, dur;
  final double comprimento;
  final List<(double, double, double)> ancoras; // x, y, fracao
  _Traco(this.caminho, this.cor, this.t0, this.dur, this.comprimento, this.ancoras);
}

List<_Traco>? _tracosCache;

List<_Traco> _tracos() {
  if (_tracosCache != null) return _tracosCache!;
  final lista = <_Traco>[];
  // Moldura arredondada (82,70)-(1454,1445), raio 250.
  final moldura = Path()
    ..addRRect(RRect.fromRectAndRadius(
        const Rect.fromLTRB(82, 70, 1454, 1445), const Radius.circular(250)));
  lista.add(_Traco(moldura, const Color(0xFF5AA5FF), .15, 1.5,
      moldura.computeMetrics().first.length, const []));
  void add(List<List<int>> grupo, Color cor, double base) {
    for (var i = 0; i < grupo.length; i++) {
      final p = grupo[i];
      final n = p.length ~/ 2;
      final caminho = Path()..moveTo(p[0].toDouble(), p[1].toDouble());
      for (var k = 1; k < n; k++) {
        caminho.lineTo(p[2 * k].toDouble(), p[2 * k + 1].toDouble());
      }
      caminho.close();
      final comp = caminho.computeMetrics().first.length;
      final ancoras = <(double, double, double)>[];
      if (comp > 600) {
        // Mesma amostragem do HTML: ate 8 ancoras por indice de ponto,
        // fracao pela distancia acumulada no perimetro.
        final acum = <double>[0];
        for (var k = 1; k < n; k++) {
          acum.add(acum[k - 1] +
              math.sqrt(math.pow(p[2 * k] - p[2 * k - 2], 2) +
                  math.pow(p[2 * k + 1] - p[2 * k - 1], 2)));
        }
        final total = acum[n - 1] +
            math.sqrt(math.pow(p[0] - p[2 * n - 2], 2) +
                math.pow(p[1] - p[2 * n - 1], 2));
        final m = math.min(8, n);
        for (var j = 0; j < m; j++) {
          final k = (j * n / m).floor();
          ancoras.add((p[2 * k].toDouble(), p[2 * k + 1].toDouble(), acum[k] / total));
        }
      }
      lista.add(_Traco(caminho, cor, base + 1.0 * i / grupo.length,
          .45 + .75 * math.min(1.0, p.length / 200), comp, ancoras));
    }
  }

  // HTML: brancos comecam em .6 espalhados por 1,1s; azuis em 1,0 por 1,0s.
  // (add usa espalhamento de 1,0s; ajusta os brancos depois.)
  add(aberturaTracosBrancos, const Color(0xFFEAF2FF), .6);
  for (var i = 1; i <= aberturaTracosBrancos.length; i++) {
    final tr = lista[i];
    lista[i] = _Traco(tr.caminho, tr.cor,
        .6 + 1.1 * (i - 1) / aberturaTracosBrancos.length, tr.dur,
        tr.comprimento, tr.ancoras);
  }
  add(aberturaTracosAzuis, const Color(0xFF4B9BFF), 1.0);
  return _tracosCache = lista;
}

class _AberturaEstado extends State<Abertura>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  double _t = 0; // tempo do HTML (ja multiplicado se logado)
  ui.Image? _logo;
  bool _terminou = false;

  // Raio de fundo (so login, t>8,3): caminho + instante do disparo.
  List<Offset>? _raio;
  double _raioT0 = -10;
  Timer? _raioTimer;
  final _rnd = math.Random();

  bool carregando = false;
  String? erro;

  @override
  void initState() {
    super.initState();
    decodeImageFromList(iconeAppBytes, (img) {
      if (mounted) setState(() => _logo = img);
    });
    _ticker = createTicker((elapsed) {
      final bruto = elapsed.inMicroseconds / 1e6;
      final t = widget.logado ? bruto * 1.35 : bruto;
      if (widget.logado && t >= 8.4 && !_terminou) {
        _terminou = true;
        _ticker.stop();
        widget.aoTerminar?.call();
        return;
      }
      setState(() => _t = t);
      if (!widget.logado && t > 8.3 && _raioTimer == null) _dispararRaio();
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _raioTimer?.cancel();
    super.dispose();
  }

  void _dispararRaio() {
    final size = MediaQuery.of(context).size;
    final w = size.width, h = size.height;
    var x = w * (.35 + _rnd.nextDouble() * .3);
    final pontos = <Offset>[Offset(x, 0)];
    const n = 30;
    for (var i = 1; i <= n; i++) {
      final y = h * i / n;
      x = (x + (_rnd.nextDouble() - .5) * 46).clamp(20, w - 20).toDouble();
      pontos.add(Offset(x, y));
      if (i % 7 == 3) {
        var bx = x, by = y;
        final dir = i % 14 == 3 ? 1 : -1;
        final ramo = <Offset>[Offset(bx, by)];
        for (var j = 0; j < 6; j++) {
          bx += (_rnd.nextDouble() - .3) * 30 * dir;
          by += 34;
          ramo.add(Offset(bx, by));
        }
        pontos.addAll([const Offset(double.nan, double.nan), ...ramo]);
      }
    }
    setState(() {
      _raio = pontos;
      _raioT0 = _t;
    });
    _raioTimer = Timer(
        Duration(milliseconds: 2200 + _rnd.nextInt(2200)), _dispararRaio);
  }

  Future<void> _entrar() async {
    setState(() {
      carregando = true;
      erro = null;
    });
    final e = await app.entrar();
    if (!mounted) return;
    setState(() {
      carregando = false;
      erro = e;
    });
  }

  /// Item que entra com fade + subida (data-s/data-d/data-y do HTML).
  Widget _item(double s, double d, double y, Widget filho) {
    final q = _eo(_sg(_t, s, s + d));
    return Opacity(
      opacity: q,
      child: Transform.translate(offset: Offset(0, (1 - q) * y), child: filho),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final w = size.width, h = size.height;
    final s = math.min(w * .66, h * .36);
    final t = _t;

    // Frase (tagline)
    final tagTopo = h / 2 - .075 * h + s * .84 / 2 + 30;
    final linhaLargura = 64 * _eo(_sg(t, 3.7, 4.4));
    final fraseOp = _eo(_sg(t, 3.9, 4.7));
    final fraseSome = 1 - _sg(t, 6.2, 6.55);

    return ColoredBox(
      color: const Color(0xFF04060B),
      child: Stack(
        children: [
          // Home revelada no fim (logado), como o placeholder do HTML
          // entrando em 7,6-8,4.
          if (widget.logado && widget.destino != null && t > 7.4)
            Positioned.fill(
              child: Opacity(
                opacity: _eo(_sg(t, 7.6, 8.4)),
                child: widget.destino!,
              ),
            ),
          Positioned.fill(
            child: CustomPaint(
              painter: _AberturaPainter(
                t: t,
                logo: _logo,
                raio: _raio,
                raioIdade: t - _raioT0,
                mostrarFundo: !widget.logado || t <= 7.9,
              ),
            ),
          ),
          // Frase
          if (fraseSome > 0)
            Positioned(
              top: tagTopo,
              left: 0,
              right: 0,
              child: Opacity(
                opacity: fraseSome,
                child: Column(
                  children: [
                    Container(
                      width: linhaLargura,
                      height: 2,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(colors: [
                          Colors.transparent,
                          Color(0xFF3D8BFF),
                          Colors.transparent,
                        ]),
                        boxShadow: [
                          BoxShadow(color: Color(0xFF2A7BFF), blurRadius: 10)
                        ],
                      ),
                    ),
                    Opacity(
                      opacity: fraseOp,
                      child: ImageFiltered(
                        imageFilter: ui.ImageFilter.blur(
                            sigmaX: 8 * (1 - fraseOp),
                            sigmaY: 8 * (1 - fraseOp)),
                        child: const Text(
                          'Seu treino, sua evolução, todo dia.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFFA1A1A6),
                            fontSize: 14.5,
                            fontWeight: FontWeight.w500,
                            letterSpacing: .3,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (!widget.logado) ..._login(w, h),
        ],
      ),
    );
  }

  List<Widget> _login(double w, double h) {
    final ativo = _t > 8.4;
    return [
      Positioned(
        top: h * .13,
        left: 0,
        right: 0,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              _item(
                7.5,
                .7,
                18,
                Container(
                  width: 96,
                  height: 96,
                  margin: const EdgeInsets.only(bottom: 22),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(96 * .19),
                    boxShadow: const [
                      BoxShadow(color: Color(0x730050E6), blurRadius: 44)
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(96 * .19),
                    child: Image.memory(iconeAppBytes, fit: BoxFit.cover),
                  ),
                ),
              ),
              _item(
                7.65,
                .7,
                18,
                const Text(
                  'Bem-vindo de volta.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.5,
                      color: Colors.white),
                ),
              ),
              _item(
                7.8,
                .7,
                18,
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Retome o treino de onde você parou.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFFA1A1A6), fontSize: 15),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      Positioned(
        left: 22,
        right: 22,
        bottom: 28,
        child: IgnorePointer(
          ignoring: !ativo,
          child: _item(
            7.9,
            .9,
            46,
            ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 14),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(.055),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.white.withOpacity(.12)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Entre com sua conta Google. Seus treinos e registros ficam salvos na nuvem, separados por conta.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Color(0xFFA1A1A6),
                            fontSize: 14.5,
                            height: 1.45),
                      ),
                      const SizedBox(height: 18),
                      if (erro != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(erro!,
                              textAlign: TextAlign.center,
                              style:
                                  const TextStyle(color: Colors.redAccent)),
                        ),
                      _item(8.25, .7, 20, _botaoGoogle()),
                      _item(
                        8.4,
                        .7,
                        20,
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: TextButton(
                            onPressed: carregando ? null : app.pularLogin,
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFA1A1A6),
                              textStyle: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w500),
                            ),
                            child: const Text('Continuar sem conta'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  Widget _botaoGoogle() {
    return _BotaoEscala(
      onTap: carregando ? null : _entrar,
      child: Container(
        width: double.infinity,
        height: 54,
        decoration: BoxDecoration(
          color: const Color(0xFF0050E6),
          borderRadius: BorderRadius.circular(27),
          boxShadow: const [
            BoxShadow(
                color: Color(0x6B0050E6), blurRadius: 28, offset: Offset(0, 8))
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (carregando)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              )
            else
              const Icon(Icons.login, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Text(
              carregando ? 'Entrando…' : 'Entrar com Google',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// Botao que encolhe ao tocar e volta com mola
/// (transition .16s cubic-bezier(.3,1.6,.6,1), scale .965 no HTML).
class _BotaoEscala extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _BotaoEscala({required this.child, this.onTap});
  @override
  State<_BotaoEscala> createState() => _BotaoEscalaEstado();
}

class _BotaoEscalaEstado extends State<_BotaoEscala> {
  bool _pressionado = false;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: widget.onTap == null
          ? null
          : (_) => setState(() => _pressionado = true),
      onTapUp: (_) => setState(() => _pressionado = false),
      onTapCancel: () => setState(() => _pressionado = false),
      child: AnimatedScale(
        scale: _pressionado ? .965 : 1,
        duration: const Duration(milliseconds: 160),
        curve: const Cubic(.3, 1.6, .6, 1),
        child: widget.child,
      ),
    );
  }
}

class _AberturaPainter extends CustomPainter {
  final double t;
  final ui.Image? logo;
  final List<Offset>? raio;
  final double raioIdade;
  final bool mostrarFundo;

  _AberturaPainter({
    required this.t,
    required this.logo,
    required this.raio,
    required this.raioIdade,
    required this.mostrarFundo,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (mostrarFundo) {
      canvas.drawRect(
          Offset.zero & size, Paint()..color = const Color(0xFF04060B));
      // Brilho radial de fundo (#grid)
      final gridOp = _sg(t, 0, .9) * (1 - .5 * _sg(t, 3, 4));
      if (gridOp > 0) {
        final centro = Offset(w / 2, h * .46);
        final raioGrad = math.sqrt(w * w + h * h) * .62;
        canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = ui.Gradient.radial(centro, raioGrad, [
              const Color(0x590A2A6B).withOpacity(.35 * gridOp),
              Colors.transparent,
            ], [
              0,
              1
            ]),
        );
      }
    }

    if (t <= 7.45) _desenharLogo(canvas, size);

    // Flash azul do zoom
    final flash = t < 7.4 ? _sg(t, 6.9, 7.35) : 1 - _sg(t, 7.4, 7.9);
    if (flash > 0) {
      final centro = Offset(w / 2, h / 2);
      final raioGrad = math.sqrt(w * w + h * h) * .72;
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(centro, raioGrad, [
            const Color(0xFF0A3FB0).withOpacity(flash),
            const Color(0xFF04060B).withOpacity(flash),
          ], [
            0,
            1
          ]),
      );
    }

    _desenharRaio(canvas);
  }

  void _desenharLogo(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final s = math.min(w * .66, h * .36);
    final sc = s / 1536;
    final st = _eo(_sg(t, 3.3, 4.2));
    final zp = _sg(t, 6.2, 7.4);
    final e = _eio(zp);
    final yb = -.075 * h * st;
    final k = (.9 + .1 * _eo(_sg(t, 0, 3.3))) *
        (1 - .16 * st) *
        (1 + .006 * math.sin(t * 2.2) * _sg(t, 4.4, 4.8) * (1 - zp)) *
        math.pow(26, e).toDouble();
    final tx = -.203 * s * e * k;
    final ty = yb * (1 - e) + .044 * s * e * k;

    canvas.save();
    canvas.translate(w / 2 + tx, h / 2 + ty);
    canvas.scale(k * sc);
    canvas.translate(-768, -768);

    final wipe = _eio(_sg(t, 2.0, 3.3));
    _desenharImagem(canvas, wipe, k * sc);
    _desenharTracos(canvas, sc, wipe);
    canvas.restore();
  }

  /// Mascara radial do wipe: alfa 1 dentro, 0 fora, pena de 25%.
  /// Centro 50%/46%, raio de referencia = canto mais distante.
  ui.Shader _shaderWipe(double wipe) {
    final b = wipe * 1.25;
    const centro = Offset(768, 1536 * .46);
    const ref = 1086.0; // ~0,707*1536
    final alfaCentro = _cl(b / .25);
    return ui.Gradient.radial(centro, math.max(ref * b, .001), [
      Colors.black.withOpacity(alfaCentro),
      Colors.transparent,
    ], [
      0,
      1
    ]);
  }

  void _desenharImagem(Canvas canvas, double wipe, double escalaTela) {
    final img = logo;
    if (img == null || wipe <= 0) return;
    final rect = const Rect.fromLTWH(0, 0, 1536, 1536);
    final brilho = 1 + .5 * math.sin(math.pi * _sg(t, 2.9, 3.7));
    final desfoque = 10 * (1 - wipe);
    canvas.saveLayer(rect.inflate(80), Paint());
    canvas.clipRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(1536 * .19)));
    final paint = Paint()
      ..colorFilter = ColorFilter.matrix([
        brilho, 0, 0, 0, 0, //
        0, brilho, 0, 0, 0, //
        0, 0, brilho, 0, 0, //
        0, 0, 0, 1, 0,
      ]);
    if (desfoque > .1) {
      // blur em px de tela: converte pra coordenadas da logo
      final sigma = desfoque / escalaTela;
      paint.imageFilter =
          ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma);
    }
    canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        rect,
        paint);
    // dstIn com o gradiente radial
    canvas.drawRect(
        rect.inflate(600),
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = _shaderWipe(wipe));
    canvas.restore();
  }

  void _desenharTracos(Canvas canvas, double sc, double wipe) {
    final fade = 1 - _sg(t, 3.2, 3.5);
    if (fade <= 0) return;
    canvas.saveLayer(const Rect.fromLTWH(-200, -200, 1936, 1936), Paint());
    final largura = 1.8 / sc;
    for (final tr in _tracos()) {
      final p = _eio(_sg(t, tr.t0, tr.t0 + tr.dur));
      if (p <= 0) continue;
      final metrica = tr.caminho.computeMetrics().first;
      final parcial = p >= 1
          ? tr.caminho
          : metrica.extractPath(0, metrica.length * p);
      // Brilho (drop-shadow 0 0 3px #2a7bff99)
      canvas.drawPath(
        parcial,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = largura
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0x992A7BFF).withOpacity(.6 * fade)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 / sc),
      );
      canvas.drawPath(
        parcial,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = largura
          ..strokeJoin = StrokeJoin.round
          ..color = tr.cor.withOpacity(fade),
      );
      // Pontinha branca na frente do tracado
      if (tr.comprimento > 600 && p < 1) {
        final tangente = metrica.getTangentForOffset(metrica.length * p);
        if (tangente != null) {
          canvas.drawCircle(tangente.position, 3.2 / sc,
              Paint()..color = Colors.white.withOpacity(fade));
        }
      }
      // Ancoras
      final lado = 6 / sc;
      for (final a in tr.ancoras) {
        if (p >= a.$3) {
          final r = Rect.fromCenter(
              center: Offset(a.$1, a.$2), width: lado, height: lado);
          canvas.drawRect(r, Paint()..color = const Color(0xFF04060B).withOpacity(fade));
          canvas.drawRect(
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = largura * .8
              ..color = const Color(0xFF8FBFFF).withOpacity(fade),
          );
        }
      }
    }
    // Mascara inversa: tracados somem de dentro pra fora
    if (wipe > 0) {
      canvas.drawRect(
        const Rect.fromLTWH(-600, -600, 2736, 2736),
        Paint()
          ..blendMode = BlendMode.dstOut
          ..shader = _shaderWipe(wipe),
      );
    }
    canvas.restore();
  }

  void _desenharRaio(Canvas canvas) {
    final pontos = raio;
    if (pontos == null || raioIdade > 1) return;
    // Keyframes de opacidade do HTML (1s)
    final x = raioIdade;
    double op;
    if (x < .1) {
      op = x / .1;
    } else if (x < .22) {
      op = 1 - (x - .1) / .12 * .85;
    } else if (x < .34) {
      op = .15 + (x - .22) / .12 * .75;
    } else if (x < .55) {
      op = .9 - (x - .34) / .21 * .8;
    } else {
      op = .1 * (1 - (x - .55) / .45);
    }
    if (op <= 0) return;
    final caminho = Path();
    var primeiro = true;
    for (final p in pontos) {
      if (p.dx.isNaN) {
        primeiro = true;
        continue;
      }
      if (primeiro) {
        caminho.moveTo(p.dx, p.dy);
        primeiro = false;
      } else {
        caminho.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      caminho,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 10
        ..color = const Color(0xFF3D8BFF).withOpacity(.55 * op)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawPath(
      caminho,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 1.6
        ..color = const Color(0xFFE3EEFF).withOpacity(op),
    );
  }

  @override
  bool shouldRepaint(_AberturaPainter old) =>
      old.t != t || old.logo != logo || old.raio != raio;
}
