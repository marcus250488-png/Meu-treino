import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:sensors_plus/sensors_plus.dart';

import 'state.dart';
import 'telas.dart';

/// O exercício usa banco? Vem do campo "Equipamento" do cadastro do exercício
/// (ex.: "Halter, Banco" ou "Banco inclinado").
bool usaBanco(Item it) {
  final eq = app.ex(it.exId)?.equip ?? '';
  return norm(eq).contains('banco');
}

/// Cartão opcional na tela de treino: aparece quando o exercício atual usa banco
/// ou, durante o descanso, quando o próximo usa. Tocar abre o nível; ignorar é livre.
Widget cartaoBanco(BuildContext context, Item atual, Item? prox, int descanso) {
  if (!app.avisoBanco) return const SizedBox.shrink();
  String? tit, sub;
  if (usaBanco(atual)) {
    tit = 'Este exercício usa banco';
    sub = 'Toque para conferir o ângulo do banco';
  } else if (prox != null && descanso > 0 && usaBanco(prox)) {
    tit = 'Próximo exercício usa banco';
    sub = 'Aproveite o descanso para ajustar o ângulo';
  }
  if (tit == null) return const SizedBox.shrink();
  return ItemAcao(
    icone: Icons.straighten_rounded,
    tit: tit,
    subtitulo: sub,
    espacoAbaixo: 12,
    onTap: () => abrirNivelBanco(context),
  );
}

void abrirNivelBanco(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF141416),
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (_) => const _NivelBanco(),
  );
}

class _NivelBanco extends StatefulWidget {
  const _NivelBanco();

  @override
  State<_NivelBanco> createState() => _NivelBancoEstado();
}

class _NivelBancoEstado extends State<_NivelBanco> {
  // Lembrados enquanto o app está aberto.
  static double _offset = 0; // calibração (zerar)
  static int? _alvo; // ângulo desejado, em graus
  static const _alvos = [0, 15, 30, 45, 60, 75, 90];
  static const _tolerancia = 1.5;

  StreamSubscription<AccelerometerEvent>? _sub;
  double _bruto = 0; // ângulo suavizado, sem calibração
  bool _recebeu = false;
  bool _semSensor = false;
  bool _noAlvo = false;

  @override
  void initState() {
    super.initState();
    try {
      _sub = accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval)
          .listen(_aoLer, onError: (_) {
        if (mounted) setState(() => _semSensor = true);
      });
    } catch (_) {
      _semSensor = true;
    }
  }

  void _aoLer(AccelerometerEvent e) {
    final g = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
    if (g < 1) return; // leitura inválida
    // Inclinação da tela em relação à horizontal (celular deitado sobre o banco).
    final ang = math.acos((e.z.abs() / g).clamp(0.0, 1.0)) * 180 / math.pi;
    final suave = _recebeu ? _bruto * .8 + ang * .2 : ang;
    final alvo = _alvo;
    final atual = (suave - _offset).abs();
    final dentro = alvo != null && (atual - alvo).abs() <= _tolerancia;
    if (dentro && !_noAlvo) HapticFeedback.mediumImpact();
    if (!mounted) return;
    setState(() {
      _bruto = suave;
      _recebeu = true;
      _noAlvo = dentro;
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  double get _angulo => (_bruto - _offset).abs();

  @override
  Widget build(BuildContext context) {
    final alvo = _alvo;
    final dentro = alvo != null && (_angulo - alvo).abs() <= _tolerancia;
    final cor = dentro ? const Color(0xFF30D158) : Colors.white;
    final txt = _angulo.toStringAsFixed(1).replaceAll('.', ',');
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Nível do banco', style: titulo(26)),
            const SizedBox(height: 6),
            const Text(
              'Deite o celular sobre o banco, com a tela para cima, e ajuste até chegar no ângulo.',
              textAlign: TextAlign.center,
              style: TextStyle(color: kMudo, fontSize: 13),
            ),
            const SizedBox(height: 14),
            if (_semSensor)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 30),
                child: Text('Este aparelho não tem sensor de inclinação disponível.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.redAccent)),
              )
            else ...[
              SizedBox(
                height: 120,
                width: double.infinity,
                child: CustomPaint(
                  painter: _NivelPintor(_angulo, alvo?.toDouble(), cor),
                ),
              ),
              Text('$txt°', style: titulo(64).copyWith(color: cor)),
              Text(
                alvo == null
                    ? (_recebeu ? 'Escolha um ângulo desejado abaixo (opcional)' : 'Lendo o sensor...')
                    : dentro
                        ? 'Ajustado! Ângulo de $alvo°'
                        : 'Alvo: $alvo° • faltam ${(alvo - _angulo).abs().toStringAsFixed(1).replaceAll('.', ',')}°',
                style: TextStyle(
                    color: dentro ? const Color(0xFF30D158) : kMudo,
                    fontSize: 14),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.center,
                children: [
                  for (final a in _alvos)
                    ChoiceChip(
                      label: Text('$a°'),
                      selected: _alvo == a,
                      onSelected: (v) => setState(() {
                        _alvo = v ? a : null;
                        _noAlvo = false;
                      }),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: estiloContorno,
                    onPressed: _semSensor
                        ? null
                        : () => setState(() => _offset = _bruto),
                    child: const Text('Zerar aqui'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: estiloPrimario,
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Pronto'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Dica: para calibrar, deite o celular em uma superfície plana e toque em "Zerar aqui".',
              textAlign: TextAlign.center,
              style: TextStyle(color: kMudo, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

/// Desenha o chão (linha fixa), o banco inclinado e, se houver, a marca do alvo.
class _NivelPintor extends CustomPainter {
  final double angulo;
  final double? alvo;
  final Color cor;
  const _NivelPintor(this.angulo, this.alvo, this.cor);

  @override
  void paint(Canvas canvas, Size size) {
    final base = Offset(size.width * .22, size.height * .85);
    final comp = math.min(size.width * .56, size.height * 1.5);
    final chao = Paint()
      ..color = Colors.white24
      ..strokeWidth = 2;
    canvas.drawLine(Offset(base.dx - 20, base.dy),
        Offset(base.dx + comp + 20, base.dy), chao);

    Offset ponta(double graus) {
      final r = graus * math.pi / 180;
      return Offset(base.dx + comp * math.cos(r), base.dy - comp * math.sin(r));
    }

    if (alvo != null) {
      final p = Paint()
        ..color = const Color(0xFF30D158).withOpacity(.55)
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke;
      final a = ponta(alvo!);
      const passos = 14;
      for (var i = 0; i < passos; i += 2) {
        final t0 = i / passos, t1 = (i + 1) / passos;
        canvas.drawLine(Offset.lerp(base, a, t0)!, Offset.lerp(base, a, t1)!, p);
      }
    }

    final banco = Paint()
      ..color = cor
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(base, ponta(angulo.clamp(0, 90).toDouble()), banco);
    canvas.drawCircle(base, 7, Paint()..color = Colors.white54);
  }

  @override
  bool shouldRepaint(covariant _NivelPintor old) =>
      old.angulo != angulo || old.alvo != alvo || old.cor != cor;
}
