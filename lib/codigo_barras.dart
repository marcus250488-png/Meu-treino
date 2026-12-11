import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';
import 'dialogos.dart';
import 'telas.dart';
import 'texto_placar.dart';

/// Produto encontrado pelo código de barras (Open Food Facts).
/// Valores nutricionais por 100 g (ou 100 ml).
class ProdutoCodigo {
  final String codigo, nome, marca, quantidade;
  final double? kcal, p, c, g, fibras, acucares, gordSat, sodioMg, salG;
  final double? porcao; // g ou ml da porção de referência
  final bool liquido;
  final List<String> faltando;
  const ProdutoCodigo({
    required this.codigo,
    required this.nome,
    required this.marca,
    required this.quantidade,
    this.kcal,
    this.p,
    this.c,
    this.g,
    this.fibras,
    this.acucares,
    this.gordSat,
    this.sodioMg,
    this.salG,
    this.porcao,
    this.liquido = false,
    this.faltando = const [],
  });
}

class CodigoNaoEncontrado implements Exception {
  final String codigo;
  const CodigoNaoEncontrado(this.codigo);
}

class FalhaBuscaCodigo implements Exception {
  final String mensagem;
  const FalhaBuscaCodigo(this.mensagem);
}

/// Só dígitos, 8 a 14 (EAN-8, UPC-A, EAN-13, ITF-14).
String? normalizarCodigo(String bruto) {
  final d = bruto.replaceAll(RegExp(r'\D'), '');
  if (d.length < 8 || d.length > 14) return null;
  return d;
}

/// Confere o dígito verificador (EAN-8/UPC-A/EAN-13/ITF-14).
bool codigoValido(String codigo) {
  final d = normalizarCodigo(codigo);
  if (d == null) return false;
  var soma = 0;
  // Da direita para a esquerda (sem o verificador): pesos 3,1,3,1...
  for (var i = 0; i < d.length - 1; i++) {
    final digito = int.parse(d[d.length - 2 - i]);
    soma += digito * (i.isEven ? 3 : 1);
  }
  final esperado = (10 - (soma % 10)) % 10;
  return esperado == int.parse(d[d.length - 1]);
}

double? _n(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse('$v'.replaceAll(',', '.'));
}

ProdutoCodigo _parseProduto(String codigo, Map prod) {
  final nome = ('${prod['product_name_pt'] ?? prod['product_name'] ?? ''}')
      .trim();
  final marca = ('${prod['brands'] ?? ''}').split(',').first.trim();
  final quantidade = ('${prod['quantity'] ?? ''}').trim();
  final n = (prod['nutriments'] is Map) ? prod['nutriments'] as Map : const {};
  final kcal = _n(n['energy-kcal_100g']) ??
      (_n(n['energy_100g']) != null ? _n(n['energy_100g'])! / 4.184 : null);
  final p = _n(n['proteins_100g']);
  final c = _n(n['carbohydrates_100g']);
  final g = _n(n['fat_100g']);
  final sodioG = _n(n['sodium_100g']);
  final salG = _n(n['salt_100g']);
  // Porção: serving_quantity (g/ml) ou product_quantity (embalagem inteira).
  var porcao = _n(prod['serving_quantity']);
  if (porcao == null || porcao <= 0) porcao = _n(prod['product_quantity']);
  if (porcao != null && porcao <= 0) porcao = null;
  final qtdLower = quantidade.toLowerCase();
  final liquido = qtdLower.contains('ml') ||
      qtdLower.contains(' l') ||
      ('${prod['serving_size'] ?? ''}').toLowerCase().contains('ml');
  final faltando = <String>[
    if (nome.isEmpty) 'nome',
    if (kcal == null) 'calorias',
    if (p == null) 'proteínas',
    if (c == null) 'carboidratos',
    if (g == null) 'gorduras',
  ];
  return ProdutoCodigo(
    codigo: codigo,
    nome: nome,
    marca: marca,
    quantidade: quantidade,
    kcal: kcal,
    p: p,
    c: c,
    g: g,
    fibras: _n(n['fiber_100g']),
    acucares: _n(n['sugars_100g']),
    gordSat: _n(n['saturated-fat_100g']),
    sodioMg: sodioG != null
        ? sodioG * 1000
        : (salG != null ? salG * 400 : null),
    salG: salG,
    porcao: porcao,
    liquido: liquido,
    faltando: faltando,
  );
}

Future<ProdutoCodigo?> _consultarHost(String host, String codigo) async {
  final uri = Uri.https(host, '/api/v2/product/$codigo.json', {
    'fields':
        'product_name,product_name_pt,brands,quantity,product_quantity,serving_quantity,serving_size,nutriments',
    'lc': 'pt',
  });
  final r = await http.get(uri, headers: {
    'User-Agent': 'MeuTreino/1.0 (app pessoal de treino)',
  }).timeout(const Duration(seconds: 8));
  if (r.statusCode == 404) return null;
  if (r.statusCode != 200) {
    throw FalhaBuscaCodigo('A base de produtos respondeu com erro '
        '(${r.statusCode}).');
  }
  final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
  if (j['status'] != 1 || j['product'] is! Map) return null;
  return _parseProduto(codigo, j['product'] as Map);
}

/// Busca o produto pelo código na Open Food Facts (Brasil, depois mundial),
/// com nova tentativa automática em falha transitória de rede.
/// Lança [CodigoNaoEncontrado] ou [FalhaBuscaCodigo].
Future<ProdutoCodigo> buscarProdutoPorCodigo(String codigoBruto) async {
  final codigo = normalizarCodigo(codigoBruto);
  if (codigo == null) {
    throw const FalhaBuscaCodigo(
        'Código inválido. Confira os números do código de barras.');
  }
  Object? ultimoErro;
  for (final host in ['br.openfoodfacts.org', 'world.openfoodfacts.org']) {
    for (var tentativa = 0; tentativa < 2; tentativa++) {
      try {
        final prod = await _consultarHost(host, codigo);
        if (prod != null) return prod;
        break; // não achou neste host: tenta o próximo
      } on TimeoutException catch (e) {
        ultimoErro = e;
      } on SocketException catch (e) {
        ultimoErro = e;
      } on http.ClientException catch (e) {
        ultimoErro = e;
      } on FalhaBuscaCodigo catch (e) {
        ultimoErro = e;
      }
      if (tentativa == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 700));
      }
    }
  }
  if (ultimoErro != null) {
    throw const FalhaBuscaCodigo(
        'Não consegui buscar o produto. Verifique a internet e tente de novo.');
  }
  throw CodigoNaoEncontrado(codigo);
}

/// Diálogo para digitar o código manualmente. Retorna o código ou null.
Future<String?> digitarCodigoBarras(BuildContext context) async {
  final ctrl = TextEditingController();
  String? erro;
  final codigo = await mostrarPainelApp<String>(
    context,
    builder: (ctx) => PainelApp(
      nome: 'Digitar código de barras',
      icone: Icons.qr_code_2_rounded,
      child: StatefulBuilder(
      builder: (ctx, setLocal) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Digite os números que ficam embaixo das barrinhas da embalagem.',
            style: TextStyle(color: kMudo),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: campoApp('Código de barras',
                dica: 'ex.: 7891000100103', icone: Icons.qr_code_2_rounded),
            onSubmitted: (_) {
              final c = normalizarCodigo(ctrl.text);
              if (c == null) {
                setLocal(() => erro =
                    'Código inválido: são de 8 a 14 números. Confira e tente de novo.');
              } else {
                Navigator.pop(ctx, c);
              }
            },
          ),
          if (erro != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 8),
              child: Text(erro!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
            ),
          const SizedBox(height: 16),
          FilledButton(
            style: estiloPrimario,
            onPressed: () {
              final c = normalizarCodigo(ctrl.text);
              if (c == null) {
                setLocal(() => erro =
                    'Código inválido: são de 8 a 14 números. Confira e tente de novo.');
              } else {
                Navigator.pop(ctx, c);
              }
            },
            child: const Text('Buscar produto'),
          ),
        ],
      ),
      ),
    ),
  );
  ctrl.dispose();
  return codigo;
}

/// Tela do scanner. Retorna o código lido, ou null se cancelar.
/// Se a câmera falhar/for negada, oferece digitar o código.
class ScannerCodigoTela extends StatefulWidget {
  const ScannerCodigoTela({super.key});
  @override
  State<ScannerCodigoTela> createState() => _ScannerEstado();
}

class _ScannerEstado extends State<ScannerCodigoTela> {
  final _controller = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.itf,
    ],
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
  );
  bool _lido = false;
  bool _lanterna = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _aoDetectar(BarcodeCapture capture) {
    if (_lido) return;
    for (final b in capture.barcodes) {
      final bruto = b.rawValue;
      if (bruto == null) continue;
      final codigo = normalizarCodigo(bruto);
      if (codigo == null) continue;
      if (!codigoValido(codigo)) continue; // leitura parcial: segue tentando
      _lido = true;
      Navigator.pop(context, codigo);
      return;
    }
  }

  Future<void> _digitar() async {
    await _controller.stop();
    if (!mounted) return;
    final codigo = await digitarCodigoBarras(context);
    if (!mounted) return;
    if (codigo != null) {
      Navigator.pop(context, codigo);
    } else {
      await _controller.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextoPlacar('Ler código de barras', style: tituloPagina, umaLinha: true, reservaMarca: false),
        actions: [
          IconButton(
            tooltip: 'Lanterna',
            icon: Icon(_lanterna
                ? Icons.flashlight_on_rounded
                : Icons.flashlight_off_rounded),
            onPressed: () async {
              await _controller.toggleTorch();
              if (mounted) setState(() => _lanterna = !_lanterna);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _controller,
                  onDetect: _aoDetectar,
                  errorBuilder: (context, error) {
                    final negada =
                        error.errorCode == MobileScannerErrorCode.permissionDenied;
                    return Container(
                      color: Colors.black,
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.no_photography_rounded,
                              size: 56, color: kMudo),
                          const SizedBox(height: 16),
                          Text(
                            negada
                                ? 'Sem permissão para usar a câmera.\nVocê pode liberar nas configurações do celular ou digitar o código.'
                                : 'A câmera não abriu neste aparelho.\nVocê pode digitar o código da embalagem.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: kMudo),
                          ),
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            style: estiloPrimario,
                            onPressed: _digitar,
                            icon: const Icon(Icons.keyboard_rounded),
                            label: const Text('Digitar código'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                // Moldura de leitura
                Center(
                  child: Container(
                    width: 280,
                    height: 170,
                    decoration: BoxDecoration(
                      border: Border.all(color: kAzul, width: 3),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            child: Column(
              children: [
                const Text(
                  'Aponte a câmera para o código de barras da embalagem.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kMudo),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: estiloContorno,
                  onPressed: _digitar,
                  icon: const Icon(Icons.keyboard_rounded),
                  label: const Text('Digitar código manualmente'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
