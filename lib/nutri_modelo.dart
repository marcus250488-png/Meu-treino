import 'package:flutter/material.dart';

String fmtD(double v, [int dec = 0]) {
  if (dec == 0) return v.round().toString();
  final s = v.toStringAsFixed(dec);
  final t = s.contains('.') ? s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '') : s;
  return t.replaceAll('.', ',');
}

class Macros {
  final double kcal, p, c, g;
  const Macros([this.kcal = 0, this.p = 0, this.c = 0, this.g = 0]);
  Macros operator +(Macros o) =>
      Macros(kcal + o.kcal, p + o.p, c + o.c, g + o.g);
  Macros operator *(double f) => Macros(kcal * f, p * f, c * f, g * f);
}

class Alimento {
  final String id, nome, un;
  final double kcal, p, c, g, ug; // valores por 100 g (ou 100 ml)
  final bool custom;
  // Extras do código de barras (opcionais; dados antigos não têm).
  final double? fibras, acucares, gordSat, sodioMg; // por 100 g/ml
  final String? codigoBarras, marca, quantidade;
  const Alimento({
    required this.id,
    required this.nome,
    required this.kcal,
    required this.p,
    required this.c,
    required this.g,
    this.un = '',
    this.ug = 0,
    this.custom = false,
    this.fibras,
    this.acucares,
    this.gordSat,
    this.sodioMg,
    this.codigoBarras,
    this.marca,
    this.quantidade,
  });
  factory Alimento.fromJson(Map<String, dynamic> j) => Alimento(
        id: j['id'] as String,
        nome: j['nome'] as String,
        kcal: (j['kcal'] as num).toDouble(),
        p: (j['p'] as num).toDouble(),
        c: (j['c'] as num).toDouble(),
        g: (j['g'] as num).toDouble(),
        un: (j['un'] ?? '') as String,
        ug: ((j['ug'] ?? 0) as num).toDouble(),
        custom: (j['custom'] ?? false) as bool,
        fibras: (j['fibras'] as num?)?.toDouble(),
        acucares: (j['acucares'] as num?)?.toDouble(),
        gordSat: (j['gordSat'] as num?)?.toDouble(),
        sodioMg: (j['sodioMg'] as num?)?.toDouble(),
        codigoBarras: j['codigoBarras'] as String?,
        marca: j['marca'] as String?,
        quantidade: j['quantidade'] as String?,
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'nome': nome,
        'kcal': kcal,
        'p': p,
        'c': c,
        'g': g,
        'un': un,
        'ug': ug,
        'custom': custom,
        if (fibras != null) 'fibras': fibras,
        if (acucares != null) 'acucares': acucares,
        if (gordSat != null) 'gordSat': gordSat,
        if (sodioMg != null) 'sodioMg': sodioMg,
        if (codigoBarras != null) 'codigoBarras': codigoBarras,
        if (marca != null) 'marca': marca,
        if (quantidade != null) 'quantidade': quantidade,
      };
  Macros porGramas(double gr) =>
      Macros(kcal * gr / 100, p * gr / 100, c * gr / 100, g * gr / 100);
}

class Ingrediente {
  final String id;
  final double g;
  const Ingrediente(this.id, this.g);
}

class Receita {
  final String id, nome, cat, modo;
  final int min;
  final List<Ingrediente> ing;
  const Receita({
    required this.id,
    required this.nome,
    required this.cat,
    required this.modo,
    required this.min,
    required this.ing,
  });
  factory Receita.fromJson(Map<String, dynamic> j) => Receita(
        id: j['id'] as String,
        nome: j['nome'] as String,
        cat: (j['cat'] ?? '') as String,
        modo: (j['modo'] ?? '') as String,
        min: ((j['min'] ?? 0) as num).toInt(),
        ing: (j['ing'] as List)
            .map((e) => Ingrediente(
                (e as List)[0] as String, (e[1] as num).toDouble()))
            .toList(),
      );
}

class Metas {
  final double tmb, gasto, kcal, p, c, g;
  const Metas(this.tmb, this.gasto, this.kcal, this.p, this.c, this.g);
}

class Refeicao {
  final String id, nome, img, horario;
  final double pct;
  final Color cor;
  const Refeicao(this.id, this.nome, this.pct, this.cor, this.img,
      {this.horario = ''});
}

const kRefeicoes = <Refeicao>[
  Refeicao('cafe', 'Café da manhã', 0.20, Color(0xFF4FFBA5), 'assets/nutri/cafe.jpg', horario: '7h30 • pós-treino'),
  Refeicao('almoco', 'Almoço', 0.24, Color(0xFFFA9D50), 'assets/nutri/almoco.jpg', horario: '11h30'),
  Refeicao('cafe_tarde', 'Café da tarde', 0.22, Color(0xFFFB507C), 'assets/nutri/lanche.jpg', horario: '15h'),
  Refeicao('lanche', 'Lanche da tarde', 0.12, Color(0xFFB66CFF), 'assets/nutri/lanche.jpg', horario: '17h30'),
  Refeicao('jantar', 'Jantar', 0.22, Color(0xFFFAD24F), 'assets/nutri/jantar.jpg', horario: '20h30'),
  Refeicao('outros', 'Outros', 0.0, Color(0xFFB3B3B3), 'assets/nutri/outros.jpg'),
];

const kFatoresAtividade = <double>[1.2, 1.375, 1.55, 1.725, 1.9];
const kAjusteObjetivo = <double>[0.80, 1.0, 1.10];
// proteína, carboidrato, gordura (fração das calorias)
const kDivisaoMacros = <List<double>>[
  [0.35, 0.35, 0.30],
  [0.30, 0.40, 0.30],
  [0.25, 0.50, 0.25],
];
