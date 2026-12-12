import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'extras.dart';
import 'notificacoes.dart';
import 'evolucao.dart';
import 'state.dart';
import 'telas.dart';
import 'transicao.dart';
import 'nutricao.dart';
import 'texto_placar.dart';
import 'fonte_creato.dart';
import 'abertura.dart';

/// Marca d'agua do canto: escondida durante a abertura animada
/// (os HTML de abertura nao tem marca no canto).
final mostrarMarca = ValueNotifier<bool>(true);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await carregarFonteCreato();
  await app.init();
  await app.aplicarManterTela();
  runApp(const TreinoApp());
}

class TreinoApp extends StatelessWidget {
  const TreinoApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Meu treino',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'CreatoDisplay',
        brightness: Brightness.dark,
        pageTransitionsTheme: kTransicoes,
        chipTheme: ChipThemeData(
          side: BorderSide(color: branco(.14)),
          backgroundColor: branco(.07),
          selectedColor: kAzul.withOpacity(0.30),
          checkmarkColor: Colors.white,
          labelStyle: const TextStyle(fontSize: 13, color: Colors.white),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        scaffoldBackgroundColor: Colors.transparent,
        colorScheme: const ColorScheme.dark(primary: kAzul, surface: kSuperf),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF171D29),
          contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
          elevation: 12,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: branco(.16)),
          ),
          insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 104),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          // Titulo perto da setinha de voltar, com a MESMA distancia
          // seta->titulo em todas as paginas (padrao unico): a seta
          // ocupa 44 e o titulo comeca 4 depois dela, em vez dos
          // 56+16 padrao. Assim titulo longo nao avanca sobre a
          // marca MT no canto direito.
          leadingWidth: 44,
          titleSpacing: 4,
          // Deixa o canto superior direito livre para a logo (marca d'água).
          actionsPadding: EdgeInsetsDirectional.only(end: 68),
        ),
      ),
      builder: (context, child) =>
          Fundo(child: MarcaDagua(child: child ?? const SizedBox())),
      home: const _Portao(),
    );
  }
}

/// Decide a abertura: deslogado -> abertura terminando no login;
/// ja logado (abertura do app) -> abertura revelando a home.
/// Quem acabou de logar nao ve a abertura de novo.
class _Portao extends StatefulWidget {
  const _Portao();
  @override
  State<_Portao> createState() => _PortaoEstado();
}

class _PortaoEstado extends State<_Portao> {
  bool _aberturaFeita = false;
  bool _veioDoLogin = false;
  final _shellKey = GlobalKey();

  void _marca(bool mostrar) {
    if (mostrarMarca.value == mostrar) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      mostrarMarca.value = mostrar;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final dentro = app.logado || app.pulouLogin;
        if (!dentro) {
          _veioDoLogin = true;
          _aberturaFeita = false;
          _marca(false);
          return const Abertura(logado: false);
        }
        if (_aberturaFeita || _veioDoLogin) {
          _marca(true);
          return Shell(key: _shellKey);
        }
        _marca(false);
        return Abertura(
          logado: true,
          destino: Shell(key: _shellKey),
          aoTerminar: () {
            _marca(true);
            if (mounted) setState(() => _aberturaFeita = true);
          },
        );
      },
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellEstado();
}

class _ShellEstado extends State<Shell>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int i = 0;
  bool _compacto = false;
  late final AnimationController _pulso;

  @override
  void initState() {
    super.initState();
    _pulso = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
    app.xpAviso.addListener(_aoXp);
    WidgetsBinding.instance.addObserver(this);
    Notificacoes.iniciar();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      // Treino em andamento? Volta direto para ele.
      // Permissões só no momento do uso (Play Store): nada é pedido na
      // abertura. GPS na busca da academia, atividade no card de passos,
      // notificações na tela de notificações, bateria ao iniciar o treino.
      await retomarTreinoSalvo(context);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    // Ao sair ou voltar para o app, confirma que os dados foram para a nuvem.
    app.sincronizarSeNecessario();
    // Ao sair, atualiza os lembretes (o plano pode ter mudado).
    if (estado == AppLifecycleState.paused) Notificacoes.reagendar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    app.xpAviso.removeListener(_aoXp);
    _pulso.dispose();
    super.dispose();
  }

  /// Aviso rápido quando o app dá XP (e quando sobe de nível).
  void _aoXp() {
    final a = app.xpAviso.value;
    if (a == null || !mounted) return;
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 110),
      backgroundColor: kSuperf,
      duration: const Duration(seconds: 3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: branco(.14)),
      ),
      content: Row(
        children: [
          const Icon(Icons.bolt, color: kAzul),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.texto,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600)),
                if (a.extra != null)
                  Text(a.extra!,
                      style: const TextStyle(color: kMudo, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    ));
  }

  void _ir(int n) {
    if (n != i) placarAba.value = n;
    setState(() => i = n);
  }

  bool _aoRolar(ScrollNotification n) {
    if (n is UserScrollNotification) {
      final reduzir = n.direction == ScrollDirection.reverse;
      if (reduzir != _compacto) setState(() => _compacto = reduzir);
    }
    return false;
  }

  Widget _btn(int n, IconData icone, String rotulo) {
    final sel = i == n;
    final w = _compacto ? 36.0 : 42.0;
    final h = _compacto ? 34.0 : 38.0;
    return Semantics(
      label: rotulo,
      button: true,
      child: GestureDetector(
        onTap: () => _ir(n),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: w,
              height: h,
              decoration: BoxDecoration(
                color: sel ? branco(.18) : Colors.transparent,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Icon(icone,
                  size: _compacto ? 17 : 18,
                  color: sel ? Colors.white : kMudo),
            ),
            // Mesmo brilho da marca d'água, percorrendo o contorno do retângulo.
            if (sel)
              IgnorePointer(
                child: SizedBox(
                  width: w,
                  height: h,
                  child: BrilhoRetangulo(key: ValueKey('brilho$n')),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: _aoRolar,
            child: IndexedStack(
              index: i,
              children: [
                InicioTela(irPara: _ir),
                const EvolucaoTela(),
                const BibliotecaTela(),
                const NutricaoTela(),
                MaisTela(irPara: _ir),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 14,
            child: SafeArea(
              child: Center(
                child: Vidro(
                  padding: EdgeInsets.all(_compacto ? 5 : 8),
                  raio: 40,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _btn(0, Icons.home_rounded, 'Início'),
                      _btn(1, Icons.show_chart, 'Evolução'),
                      _btn(2, Icons.fitness_center, 'Biblioteca'),
                      _btn(3, Icons.restaurant_menu, 'Nutrição'),
                      _btn(4, Icons.more_horiz, 'Mais'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


/// Logo do app como marca d'água no canto superior direito de todas as telas.
/// Fica no mesmo lugar em qualquer tela e não bloqueia toques.
/// Um ponto brilhante e discreto percorre o contorno da logo, some e volta
/// depois de alguns segundos.
class MarcaDagua extends StatefulWidget {
  final Widget child;
  const MarcaDagua({super.key, required this.child});

  static const double tamanho = 44;

  @override
  State<MarcaDagua> createState() => _MarcaDaguaEstado();
}

class _MarcaDaguaEstado extends State<MarcaDagua>
    with SingleTickerProviderStateMixin {
  // Ciclo total: percurso rápido (~1,3 s) + pausa (~2,7 s).
  late final AnimationController _ctl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4000),
  )..repeat();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topo = MediaQuery.of(context).padding.top;
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        ValueListenableBuilder<bool>(
          valueListenable: mostrarMarca,
          builder: (context, mostrar, _) => mostrar
              ? Positioned(
                  top: topo + 10,
                  right: 16,
                  width: MarcaDagua.tamanho,
                  height: MarcaDagua.tamanho,
                  child: IgnorePointer(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Opacity(
                          opacity: .5,
                          child: Image.asset(
                            'assets/marca/logo_mt.png',
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                        RepaintBoundary(
                          child: AnimatedBuilder(
                            animation: _ctl,
                            builder: (_, __) => CustomPaint(
                              painter: _BrilhoContorno(_ctl.value),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// Contorno externo da logo (coordenadas de 0 a 1, em pares x,y).
const List<double> _contornoLogo = [
  0.996,0.277,0.978,0.272,0.964,0.259,0.950,0.246,0.935,0.234,0.921,0.221,
  0.904,0.213,0.887,0.205,0.869,0.198,0.851,0.193,0.832,0.189,0.814,0.185,
  0.795,0.183,0.776,0.183,0.757,0.182,0.738,0.181,0.719,0.181,0.700,0.180,
  0.681,0.180,0.669,0.166,0.665,0.148,0.666,0.129,0.668,0.110,0.659,0.094,
  0.652,0.078,0.652,0.059,0.652,0.040,0.645,0.023,0.636,0.006,0.621,0.000,
  0.602,0.000,0.583,0.000,0.563,0.000,0.552,0.012,0.541,0.028,0.524,0.036,
  0.507,0.044,0.490,0.053,0.478,0.067,0.468,0.083,0.464,0.102,0.463,0.120,
  0.469,0.137,0.473,0.155,0.484,0.170,0.488,0.188,0.478,0.203,0.465,0.215,
  0.446,0.215,0.431,0.207,0.417,0.195,0.398,0.195,0.380,0.201,0.362,0.206,
  0.343,0.211,0.325,0.217,0.307,0.222,0.290,0.230,0.273,0.239,0.256,0.247,
  0.239,0.256,0.223,0.266,0.207,0.276,0.191,0.287,0.175,0.297,0.159,0.308,
  0.143,0.318,0.128,0.329,0.114,0.342,0.100,0.355,0.086,0.368,0.072,0.381,
  0.061,0.397,0.050,0.412,0.038,0.427,0.026,0.442,0.010,0.451,0.001,0.465,
  0.003,0.483,0.011,0.485,0.024,0.471,0.037,0.457,0.050,0.443,0.063,0.429,
  0.081,0.426,0.099,0.427,0.111,0.442,0.113,0.460,0.107,0.478,0.100,0.496,
  0.093,0.513,0.086,0.531,0.079,0.549,0.072,0.567,0.065,0.584,0.058,0.602,
  0.051,0.620,0.044,0.637,0.037,0.655,0.027,0.671,0.016,0.687,0.000,0.693,
  0.000,0.712,0.005,0.727,0.024,0.730,0.042,0.726,0.060,0.720,0.078,0.714,
  0.096,0.709,0.115,0.710,0.129,0.723,0.134,0.741,0.146,0.750,0.160,0.762,
  0.167,0.780,0.171,0.798,0.168,0.817,0.156,0.830,0.141,0.841,0.124,0.848,
  0.105,0.848,0.088,0.843,0.072,0.832,0.054,0.835,0.040,0.844,0.034,0.862,
  0.028,0.880,0.013,0.891,0.000,0.902,0.000,0.921,0.000,0.940,0.014,0.946,
  0.033,0.948,0.050,0.946,0.062,0.931,0.080,0.930,0.097,0.934,0.109,0.949,
  0.106,0.968,0.094,0.981,0.095,0.996,0.114,0.996,0.133,0.996,0.152,0.996,
  0.171,0.996,0.190,0.996,0.209,0.996,0.228,0.996,0.247,0.996,0.266,0.996,
  0.285,0.996,0.304,0.996,0.323,0.996,0.342,0.996,0.361,0.996,0.380,0.996,
  0.399,0.996,0.418,0.996,0.437,0.996,0.456,0.996,0.475,0.996,0.494,0.996,
  0.513,0.996,0.532,0.996,0.551,0.996,0.570,0.996,0.589,0.996,0.608,0.996,
  0.627,0.996,0.646,0.996,0.665,0.996,0.684,0.996,0.703,0.996,0.722,0.996,
  0.741,0.996,0.760,0.996,0.780,0.996,0.799,0.996,0.818,0.996,0.837,0.996,
  0.856,0.996,0.875,0.996,0.881,0.982,0.889,0.965,0.902,0.953,0.921,0.950,
  0.938,0.943,0.954,0.932,0.962,0.916,0.969,0.898,0.986,0.889,0.996,0.876,
  0.994,0.858,0.977,0.849,0.960,0.840,0.943,0.832,0.924,0.832,0.905,0.832,
  0.887,0.838,0.869,0.837,0.850,0.833,0.832,0.830,0.816,0.820,0.812,0.802,
  0.812,0.783,0.818,0.766,0.831,0.753,0.844,0.744,0.847,0.725,0.841,0.709,
  0.827,0.697,0.817,0.681,0.810,0.663,0.802,0.647,0.786,0.637,0.769,0.628,
  0.757,0.615,0.755,0.597,0.766,0.582,0.782,0.572,0.799,0.563,0.815,0.554,
  0.831,0.542,0.846,0.531,0.862,0.520,0.877,0.509,0.892,0.498,0.906,0.484,
  0.920,0.471,0.933,0.458,0.946,0.444,0.958,0.429,0.969,0.414,0.981,0.398,
  0.996,0.391,0.996,0.372,0.996,0.353,0.996,0.334,0.996,0.315,0.996,0.296,
];

class _BrilhoContorno extends CustomPainter {
  final double v; // 0..1 no ciclo
  _BrilhoContorno(this.v);

  static const double _fracPercurso = .33;
  static const int _cauda = 34;

  @override
  void paint(Canvas canvas, Size size) {
    if (v >= _fracPercurso) return; // pausa entre um percurso e outro
    final t = v / _fracPercurso; // 0..1 durante o percurso
    final n = _contornoLogo.length ~/ 2;
    // Aparece e enfraquece: sobe rápido no início e apaga no final.
    final fade = t < .12 ? t / .12 : (t > .6 ? (1 - t) / .4 : 1.0);
    if (fade <= 0) return;
    final cabeca = t * n;
    Offset pt(int i) {
      final k = ((i % n) + n) % n;
      return Offset(_contornoLogo[k * 2] * size.width,
          _contornoLogo[k * 2 + 1] * size.height);
    }

    final h = cabeca.floor();
    // Cauda que vai esmaecendo.
    for (var j = _cauda; j >= 1; j--) {
      final a = pt(h - j);
      final b = pt(h - j + 1);
      final f = 1 - j / _cauda;
      final p = Paint()
        ..color = Color.fromRGBO(190, 215, 255, .55 * f * f * fade)
        ..strokeWidth = 1.2 + 1.2 * f
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(a, b, p);
    }
    final c = Offset.lerp(pt(h), pt(h + 1), cabeca - h)!;
    canvas.drawCircle(
      c,
      4.5,
      Paint()
        ..color = Color.fromRGBO(120, 170, 255, .35 * fade)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawCircle(
      c,
      1.8,
      Paint()..color = Color.fromRGBO(255, 255, 255, .85 * fade),
    );
  }

  @override
  bool shouldRepaint(_BrilhoContorno o) => o.v != v;
}


/// Ponto brilhante que percorre o contorno de um retângulo arredondado
/// (mesmo efeito e ritmo da marca d'água), usado no item selecionado do rodapé.
class BrilhoRetangulo extends StatefulWidget {
  const BrilhoRetangulo({super.key});
  @override
  State<BrilhoRetangulo> createState() => _BrilhoRetanguloEstado();
}

class _BrilhoRetanguloEstado extends State<BrilhoRetangulo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4000),
  )..repeat();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: _ctl,
          builder: (_, __) =>
              CustomPaint(painter: _BrilhoRetanguloPainter(_ctl.value)),
        ),
      );
}

class _BrilhoRetanguloPainter extends CustomPainter {
  final double v;
  _BrilhoRetanguloPainter(this.v);

  static const double _fracPercurso = .33;

  @override
  void paint(Canvas canvas, Size size) {
    if (v >= _fracPercurso) return;
    final t = v / _fracPercurso;
    final fade = t < .12 ? t / .12 : (t > .6 ? (1 - t) / .4 : 1.0);
    if (fade <= 0) return;
    final r = size.height / 2;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(.5), Radius.circular(r)));
    final metrica = path.computeMetrics().first;
    final total = metrica.length;
    final cauda = total * .22;
    Offset ponto(double d) {
      final k = ((d % total) + total) % total;
      return metrica.getTangentForOffset(k)!.position;
    }

    final cabeca = t * total;
    const passos = 22;
    for (var j = passos; j >= 1; j--) {
      final a = ponto(cabeca - cauda * j / passos);
      final b = ponto(cabeca - cauda * (j - 1) / passos);
      final f = 1 - j / passos;
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = Color.fromRGBO(190, 215, 255, .6 * f * f * fade)
          ..strokeWidth = 1.0 + 1.2 * f
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
    }
    final c = ponto(cabeca);
    canvas.drawCircle(
      c,
      4,
      Paint()
        ..color = Color.fromRGBO(120, 170, 255, .4 * fade)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawCircle(
        c, 1.7, Paint()..color = Color.fromRGBO(255, 255, 255, .9 * fade));
  }

  @override
  bool shouldRepaint(_BrilhoRetanguloPainter o) => o.v != v;
}
