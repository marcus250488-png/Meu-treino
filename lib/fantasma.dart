import 'package:flutter/material.dart';
import 'state.dart';

/// Barrinha "você vs seu recorde" do treino fantasma.
///
/// Compara a carga digitada para a série atual com o maior peso já
/// registrado nesse exercício ([AppState.recorde]) e mostra, em tempo real,
/// se você está acima ou abaixo do recorde.
class BarraFantasma extends StatelessWidget {
  final String nome;
  final TextEditingController cargaController;
  const BarraFantasma({
    super.key,
    required this.nome,
    required this.cargaController,
  });

  static String _fmt(double v) => v == v.roundToDouble()
      ? v.round().toString()
      : v.toStringAsFixed(1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: cargaController,
      builder: (context, _) {
        final rec = app.recorde(nome);
        final atual = double.tryParse(
                cargaController.text.trim().replaceAll(',', '.')) ??
            0;
        final temRecorde = rec != null && rec > 0;
        final pct = temRecorde && atual > 0
            ? (atual / rec!).clamp(0.0, 1.2)
            : 0.0;
        final acima = temRecorde && atual > rec!;
        final igual = temRecorde && atual == rec!;
        final diff = temRecorde ? (atual - rec!).abs() : 0.0;
        final cor = acima || igual
            ? const Color(0xFF4FFBA5)
            : const Color(0xFF69A8FF);
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(.09)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('👻', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 6),
                  const Text('Fantasma',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14)),
                  const Spacer(),
                  Text(
                    temRecorde
                        ? 'Recorde: ${_fmt(rec!)} kg'
                        : 'Sem recorde ainda',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: temRecorde ? (pct / 1.2).clamp(0.0, 1.0) : 0,
                  minHeight: 8,
                  color: cor,
                  backgroundColor: Colors.white.withOpacity(.12),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                !temRecorde
                    ? 'Sua primeira série registrada vira o recorde a bater.'
                    : atual <= 0
                        ? 'Digite a carga da série para comparar com o recorde.'
                        : acima
                            ? 'Você está ${_fmt(diff)} kg acima do recorde! 👻'
                            : igual
                                ? 'Igual ao recorde! Mais uma repetição e ele é seu. 👻'
                                : 'Faltam ${_fmt(diff)} kg para o recorde.',
                style: TextStyle(color: cor, fontSize: 12.5, height: 1.35),
              ),
            ],
          ),
        );
      },
    );
  }
}
