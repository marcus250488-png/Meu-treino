import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Efeito "placar de aeroporto" (split-flap): cada letra gira pelo
/// alfabeto ate travar na certa, uma depois da outra, da esquerda
/// para a direita, com um leve flip vertical a cada troca.
/// Usado SOMENTE nos titulos das paginas, uma vez ao entrar na tela
/// (inclusive ao trocar de aba: [placarAba] avisa a troca).
/// Aba atual do menu de rodape; mudar o valor refaz o efeito nos
/// titulos (a tela que entra anima de novo).
final ValueNotifier<int> placarAba = ValueNotifier<int>(0);

class TextoPlacar extends StatefulWidget {
  final String texto;
  final TextStyle style;

  /// Repetir em ciclo (ex.: "Descanso"). Titulos nao repetem.
  final bool repetir;
  final Duration pausa;
  final TextAlign textAlign;

  /// Nunca quebra de linha (titulos de AppBar): encolhe so o
  /// necessario para caber, mantendo o tamanho padrao quando cabe.
  final bool umaLinha;

  /// Com [umaLinha], reserva o canto direito da marca MT
  /// (44 de logo + 16 da borda): titulo longo encolhe o minimo
  /// em vez de passar por baixo da marca d'agua. Desligar onde
  /// ja ha actions no AppBar (elas ja reservam o canto) ou onde
  /// o titulo e centralizado fora de AppBar.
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
  State<TextoPlacar> createState() => _TextoPlacarEstado();
}

class _TextoPlacarEstado extends State<TextoPlacar>
    with SingleTickerProviderStateMixin {
  static const _letras = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const _digitos = '0123456789';

  // Cada caractere troca a cada _passo ms; o inicio de cada um e
  // escalonado por _atraso ms, entao travam em sequencia.
  static const _passo = 45.0;
  static const _atraso = 55.0;

  late final AnimationController _ctrl;
  bool _pausando = false;

  /// Tempo (ms) em que o caractere [i] trava no definitivo.
  double _travaEm(int i, String ch) {
    // Caracteres fixos (espaco, pontuacao) nao giram.
    if (!_gira(ch)) return 0;
    // Gira pelo menos ~6 trocas, mais um tanto conforme a posicao
    // do caractere no alfabeto, como no placar de verdade.
    final base = _indiceNoCiclo(ch);
    final voltas = 6 + (base % 7);
    return i * _atraso + voltas * _passo;
  }

  bool _gira(String ch) =>
      _letras.contains(ch.toUpperCase()) && ch.toUpperCase() != ch.toLowerCase() ||
      _digitos.contains(ch) ||
      'ÁÀÂÃÉÊÍÓÔÕÚÇ'.contains(ch.toUpperCase());

  int _indiceNoCiclo(String ch) {
    final up = ch.toUpperCase();
    final li = _letras.indexOf(up);
    if (li >= 0) return li;
    final di = _digitos.indexOf(ch);
    if (di >= 0) return di;
    const acentos = 'ÁÀÂÃÉÊÍÓÔÕÚÇ';
    final ai = acentos.indexOf(up);
    return ai >= 0 ? ai * 2 : 0;
  }

  Duration get _duracao {
    var maior = 0.0;
    final runas = widget.texto.runes.map(String.fromCharCode).toList();
    for (var i = 0; i < runas.length; i++) {
      maior = math.max(maior, _travaEm(i, runas[i]));
    }
    // Entre ~0,7s e ~1,6s no total, mesmo com nomes longos.
    return Duration(milliseconds: maior.clamp(700, 1600).round());
  }

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: _duracao);
    _ctrl.addStatusListener((s) {
      if (s == AnimationStatus.completed && widget.repetir && mounted) {
        _pausando = true;
        Future.delayed(widget.pausa, () {
          if (mounted && widget.repetir) {
            _pausando = false;
            _ctrl.forward(from: 0);
          }
        });
      }
    });
    placarAba.addListener(_aoTrocarAba);
    _ctrl.forward();
  }

  void _aoTrocarAba() {
    if (mounted) _ctrl.forward(from: 0);
  }

  @override
  void didUpdateWidget(TextoPlacar old) {
    super.didUpdateWidget(old);
    if (old.texto != widget.texto) {
      _ctrl.duration = _duracao;
      _pausando = false;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    placarAba.removeListener(_aoTrocarAba);
    _ctrl.dispose();
    super.dispose();
  }

  String _charEm(int i, String ch, double ms) {
    if (!_gira(ch)) return ch;
    final trava = _travaEm(i, ch);
    if (ms >= trava) return ch;
    final inicio = i * _atraso;
    if (ms < inicio) {
      // Ainda nao comecou: mostra o primeiro do ciclo.
      return _ciclo(ch)[0];
    }
    final trocas = ((ms - inicio) / _passo).floor();
    final ciclo = _ciclo(ch);
    // Comeca perto do inicio do alfabeto e avanca ate travar.
    final idx = (trocas + _semente(i)) % ciclo.length;
    return ciclo[idx];
  }

  int _semente(int i) => (i * 7) % 13;

  String _ciclo(String ch) {
    if (_digitos.contains(ch)) return _digitos;
    final maiuscula = ch == ch.toUpperCase();
    return maiuscula ? _letras : _letras.toLowerCase();
  }

  double _largura(String ch, TextStyle estilo) {
    final tp = TextPainter(
      text: TextSpan(text: ch, style: estilo),
      textDirection: TextDirection.ltr,
    )..layout();
    return tp.width;
  }

  Widget _celula(int i, String ch, double ms, TextStyle estilo) {
    final atual = _charEm(i, ch, ms);
    final girando = atual != ch;
    // Flip: a cada troca a letra achata na vertical e volta,
    // como a aba do placar caindo.
    var escalaY = 1.0;
    if (girando) {
      final fase = ((ms - i * _atraso) % _passo) / _passo;
      escalaY = 0.45 + 0.55 * math.sin(fase * math.pi).abs();
    }
    // O letterSpacing do estilo aperta/afasta as celulas; a letra
    // em si renderiza sem espacamento para nao contar duas vezes.
    final semEspaco = estilo.copyWith(letterSpacing: 0);
    final largura = math.max(
        1.0, _largura(ch, semEspaco) + (estilo.letterSpacing ?? 0));
    return SizedBox(
      width: largura,
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(1, escalaY, 1),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(atual, style: semEspaco, maxLines: 1),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final estilo = DefaultTextStyle.of(context).style.merge(widget.style);
    final runas = widget.texto.runes.map(String.fromCharCode).toList();
    return Semantics(
      label: widget.texto,
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            final ms = _pausando
                ? _duracao.inMilliseconds.toDouble()
                : _ctrl.value * _duracao.inMilliseconds;
            // Quebra por palavras para nomes longos quebrarem de
            // linha como um Text normal, sem pular o layout: a
            // largura de cada celula e a do caractere final.
            final palavras = <Widget>[];
            var palavra = <Widget>[];
            var idx = 0;
            void fechaPalavra() {
              if (palavra.isNotEmpty) {
                palavras.add(Row(mainAxisSize: MainAxisSize.min, children: palavra));
                palavra = <Widget>[];
              }
            }

            for (final ch in runas) {
              if (ch == ' ') {
                fechaPalavra();
                idx++;
              } else {
                palavra.add(_celula(idx, ch, ms, estilo));
                idx++;
              }
            }
            fechaPalavra();
            final espaco = math.max(
                1.0,
                _largura(' ', estilo.copyWith(letterSpacing: 0)) +
                    (estilo.letterSpacing ?? 0));
            final conteudo = Wrap(
              spacing: espaco,
              runSpacing: 0,
              alignment: widget.textAlign == TextAlign.center
                  ? WrapAlignment.center
                  : WrapAlignment.start,
              children: palavras,
            );
            if (!widget.umaLinha) return conteudo;
            final ajustado = FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: conteudo,
            );
            if (!widget.reservaMarca) return ajustado;
            return Padding(
              padding: const EdgeInsets.only(right: 60),
              child: ajustado,
            );
          },
        ),
      ),
    );
  }
}
