import 'package:flutter/material.dart';
import 'state.dart';
import 'telas.dart' show kAzul, kMudo, branco, titulo;

/// Tela de login do app (deslogado abre direto aqui, sem abertura
/// animada): Entrar com Google ou Continuar sem conta.
class LoginTela extends StatefulWidget {
  const LoginTela({super.key});
  @override
  State<LoginTela> createState() => _LoginTelaEstado();
}

class _LoginTelaEstado extends State<LoginTela> {
  bool _carregando = false;
  String? _erro;

  Future<void> _entrar() async {
    if (_carregando) return;
    setState(() {
      _carregando = true;
      _erro = null;
    });
    final e = await app.entrar();
    if (!mounted) return;
    setState(() {
      _carregando = false;
      _erro = e;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 3),
              Center(
                child: Image.asset(
                  'assets/marca/logo_mt.png',
                  width: 96,
                  height: 96,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Meu treino',
                textAlign: TextAlign.center,
                style: titulo(40).copyWith(letterSpacing: -1),
              ),
              const SizedBox(height: 8),
              const Text(
                'Bem-vindo de volta.',
                textAlign: TextAlign.center,
                style: TextStyle(color: kMudo, fontSize: 16),
              ),
              const Spacer(flex: 4),
              if (_erro != null) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xE61C1C1E),
                    borderRadius: BorderRadius.circular(16),
                    border:
                        Border.all(color: Colors.redAccent.withOpacity(.5)),
                  ),
                  child: Text(
                    _erro!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              FilledButton(
                onPressed: _carregando ? null : _entrar,
                style: FilledButton.styleFrom(
                  backgroundColor: kAzul,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: _carregando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Entrar com Google',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600),
                      ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _carregando ? null : () => app.pularLogin(),
                style: TextButton.styleFrom(
                  foregroundColor: branco(.85),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text(
                  'Continuar sem conta',
                  style: TextStyle(fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
