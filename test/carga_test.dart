import 'package:flutter_test/flutter_test.dart';
import 'package:treino_app/carga_util.dart';

void main() {
  test('DetalheSessao serializa igual ao mapa antigo', () {
    final m = <String, dynamic>{
      'nome': 'Supino reto',
      'grupo': 'Peito',
      'reps': '10/10/8',
      'cargas': [60.0, 60.0, 62.5],
      'rpe': '8',
      'pr': true,
    };
    expect(DetalheSessao.fromJson(m).toJson(), equals(m));
    final semFlags = <String, dynamic>{
      'nome': 'Rosca direta',
      'grupo': 'Bíceps',
      'reps': '12',
      'cargas': [20.0],
      'rpe': '',
    };
    expect(DetalheSessao.fromJson(semFlags).toJson(), equals(semFlags));
  });

  test('1RM Epley usa reps reais por série e ignora crescente', () {
    final d = [
      const DetalheSessao(nome: 'Supino', reps: '10/8', cargas: [60, 70]),
      const DetalheSessao(
          nome: 'Supino', reps: '20', cargas: [100], cresc: true),
    ];
    // 70 x (1 + 8/30) = 88,67 é a melhor; a crescente de 100 não entra.
    expect(umRMDeDetalhes(d), closeTo(88.67, 0.01));
    expect(umRMDeDetalhes(const []), isNull);
    expect(
        umRMDeDetalhes(
            [const DetalheSessao(nome: 'X', reps: '', cargas: [50])]),
        isNull);
  });

  test('carga sugerida é 75% do 1RM no passo certo', () {
    expect(cargaSugeridaDe1RM(100), 75.0);
    expect(cargaSugeridaDe1RM(88.67), 67.5);
    expect(cargaSugeridaDe1RM(16), 12.0);
    expect(cargaSugeridaDe1RM(null), isNull);
    expect(cargaSugeridaDe1RM(0), isNull);
  });

  test('repsMedioCalc entende faixa e vazio', () {
    expect(repsMedioCalc('8-12'), 10);
    expect(repsMedioCalc('12'), 12);
    expect(repsMedioCalc(''), 0);
  });
}
