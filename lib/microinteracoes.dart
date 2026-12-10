import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Microinterações estilo "liquid glass" (Liquid Copy, Hold to Delete e
/// Elastic stepper), feitas só com AnimationController + spring curves,
/// sem pacote novo. Padrão visual do app: azul, fundo escuro, pill.

const _azul = Color(0xFF0050E6);
const _verde = Color(0xFF2ECC71);

// ============================================================
// 1) Liquid Copy — botão copiar líquido
// ============================================================

/// Botão pill que, ao tocar, copia [texto] (ou o retorno de [gerarTexto]),
/// deforma com elasticidade, solta uma bolha com o ícone que sobe e vira
/// um check, e o rótulo muda para "Copiado" por alguns segundos.
class BotaoLiquidCopy extends StatefulWidget {
  final String rotulo;
  final String? texto;
  final String Function()? gerarTexto;
  final Color cor;
  const BotaoLiquidCopy({
    super.key,
    required this.rotulo,
    this.texto,
    this.gerarTexto,
    this.cor = _azul,
  });

  @override
  State<BotaoLiquidCopy> createState() => _BotaoLiquidCopyEstado();
}

class _BotaoLiquidCopyEstado extends State<BotaoLiquidCopy>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );
  bool _copiado = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _tocar() async {
    final t = widget.gerarTexto?.call() ?? widget.texto ?? '';
    if (t.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: t));
    HapticFeedback.mediumImpact();
    if (!mounted) return;
    setState(() => _copiado = true);
    _c.forward(from: 0);
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      setState(() => _copiado = false);
      _c.reverse();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.rotulo,
      child: GestureDetector(
        onTap: _tocar,
        child: SizedBox(
          height: 64,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              // Deformação líquida do pill (spring).
              final estica = 1 + 0.06 * math.sin(t * math.pi * 2) * (1 - t);
              final achata = 1 - 0.10 * math.sin(t * math.pi) * (1 - t * 0.5);
              // Bolha que se desprende e sobe.
              final bolhaT = Curves.easeOutBack.transform(
                  (t / 0.55).clamp(0.0, 1.0));
              final bolhaY = -34 * bolhaT;
              final bolhaEscala = 0.4 + 0.6 * bolhaT;
              final mostraCheck = t > 0.35;
              return Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.diagonal3Values(estica, achata, 1),
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: _copiado ? _verde : widget.cor,
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: [
                          BoxShadow(
                            color: (_copiado ? _verde : widget.cor)
                                .withOpacity(0.35),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            transitionBuilder: (child, anim) =>
                                ScaleTransition(scale: anim, child: child),
                            child: Icon(
                              _copiado ? Icons.check_rounded : Icons.copy_rounded,
                              key: ValueKey(_copiado),
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 8),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: Text(
                              _copiado ? 'Copiado' : widget.rotulo,
                              key: ValueKey(_copiado),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (t > 0 && t < 1)
                    Positioned(
                      right: 26,
                      top: 6 + bolhaY,
                      child: Transform.scale(
                        scale: bolhaEscala,
                        child: Opacity(
                          opacity: (1 - (t - 0.55).clamp(0.0, 0.45) / 0.45)
                              .clamp(0.0, 1.0),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: mostraCheck ? _verde : widget.cor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: Colors.white.withOpacity(0.35),
                                  width: 1.5),
                            ),
                            child: Icon(
                              mostraCheck
                                  ? Icons.check_rounded
                                  : Icons.copy_rounded,
                              color: Colors.white,
                              size: 17,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// ============================================================
// 2) Hold to Delete — segurar para excluir
// ============================================================

/// Ícone de excluir que só apaga segurando pressionado: um anel de
/// progresso enche ao redor do ícone; soltar antes cancela. Toque rápido
/// mostra a dica "Segure para excluir".
class SegurarExcluirIcone extends StatefulWidget {
  final VoidCallback aoExcluir;
  final IconData icone;
  final String dica;
  const SegurarExcluirIcone({
    super.key,
    required this.aoExcluir,
    this.icone = Icons.delete_outline,
    this.dica = 'Segure para excluir',
  });

  @override
  State<SegurarExcluirIcone> createState() => _SegurarExcluirIconeEstado();
}

class _SegurarExcluirIconeEstado extends State<SegurarExcluirIcone>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  )..addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        HapticFeedback.heavyImpact();
        widget.aoExcluir();
        _c.reset();
      }
    });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.dica,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(
              content: Text(widget.dica),
              duration: const Duration(milliseconds: 1200),
            ));
        },
        onLongPressStart: (_) {
          HapticFeedback.selectionClick();
          _c.forward(from: 0);
        },
        onLongPressEnd: (_) {
          if (_c.status != AnimationStatus.completed) _c.reverse();
        },
        onLongPressCancel: () => _c.reverse(),
        child: SizedBox(
          width: 48,
          height: 48,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              return Stack(
                alignment: Alignment.center,
                children: [
                  if (t > 0)
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(
                        value: t,
                        strokeWidth: 3,
                        color: Colors.redAccent,
                        backgroundColor: Colors.redAccent.withOpacity(0.15),
                      ),
                    ),
                  Transform.scale(
                    scale: 1 - 0.18 * t,
                    child: Icon(widget.icone,
                        color: Colors.redAccent, size: 24),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Botão largo de excluir que só confirma segurando: o fundo vermelho
/// preenche da esquerda para a direita enquanto segura.
class BotaoSegurarExcluir extends StatefulWidget {
  final String rotulo;
  final VoidCallback aoExcluir;
  const BotaoSegurarExcluir({
    super.key,
    required this.rotulo,
    required this.aoExcluir,
  });

  @override
  State<BotaoSegurarExcluir> createState() => _BotaoSegurarExcluirEstado();
}

class _BotaoSegurarExcluirEstado extends State<BotaoSegurarExcluir>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        HapticFeedback.heavyImpact();
        widget.aoExcluir();
        _c.reset();
      }
    });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${widget.rotulo}. Segure para confirmar.',
      child: GestureDetector(
        onTap: () {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(const SnackBar(
              content: Text('Segure o botão para excluir'),
              duration: Duration(milliseconds: 1200),
            ));
        },
        onLongPressStart: (_) {
          HapticFeedback.selectionClick();
          _c.forward(from: 0);
        },
        onLongPressEnd: (_) {
          if (_c.status != AnimationStatus.completed) _c.reverse();
        },
        onLongPressCancel: () => _c.reverse(),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            return Container(
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: Colors.redAccent),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: Stack(
                  children: [
                    FractionallySizedBox(
                      widthFactor: t,
                      child: Container(color: Colors.redAccent),
                    ),
                    Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.delete_outline,
                              color: t > 0.5 ? Colors.white : Colors.redAccent,
                              size: 20),
                          const SizedBox(width: 8),
                          Text(
                            t > 0 ? 'Segure…' : widget.rotulo,
                            style: TextStyle(
                              color:
                                  t > 0.5 ? Colors.white : Colors.redAccent,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ============================================================
// 3) Elastic stepper — ajuste elástico de valor
// ============================================================

/// Controle − valor + com elasticidade: ao ajustar, o conjunto estica na
/// direção do toque com spring e o valor dá um "pop".
class PassoElastico extends StatefulWidget {
  final String rotulo;
  final String valor;
  final VoidCallback aoMenos;
  final VoidCallback aoMais;
  const PassoElastico({
    super.key,
    required this.rotulo,
    required this.valor,
    required this.aoMenos,
    required this.aoMais,
  });

  @override
  State<PassoElastico> createState() => _PassoElasticoEstado();
}

class _PassoElasticoEstado extends State<PassoElastico>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  int _direcao = 1;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ajustar(int dir, VoidCallback acao) {
    _direcao = dir;
    acao();
    HapticFeedback.selectionClick();
    _c.forward(from: 0);
  }

  Widget _botao(IconData icone, int dir, VoidCallback acao) {
    return Semantics(
      button: true,
      label: dir > 0 ? 'Aumentar ${widget.rotulo}' : 'Diminuir ${widget.rotulo}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _ajustar(dir, acao),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: _azul.withOpacity(0.16),
            shape: BoxShape.circle,
            border: Border.all(color: _azul.withOpacity(0.55)),
          ),
          child: Icon(icone, color: Colors.white, size: 22),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value;
        final spring = math.sin(t * math.pi * 2.2) * (1 - t);
        final escalaX = 1 + 0.045 * spring * _direcao.abs();
        final escalaY = 1 - 0.05 * spring;
        final desloca = 5 * spring * _direcao;
        return Transform.translate(
          offset: Offset(desloca, 0),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(escalaX, escalaY, 1),
            child: child,
          ),
        );
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _botao(Icons.remove_rounded, -1, widget.aoMenos),
          const SizedBox(width: 10),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (child, anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: Text(
                  widget.valor,
                  key: ValueKey(widget.valor),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              Text(widget.rotulo,
                  style: const TextStyle(
                      color: Color(0xFFA1A1A6), fontSize: 11)),
            ],
          ),
          const SizedBox(width: 10),
          _botao(Icons.add_rounded, 1, widget.aoMais),
        ],
      ),
    );
  }
}
