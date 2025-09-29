import 'package:flutter/material.dart';
import '/prefs_helper.dart';
import '/Admin/logica/admin.dart';
import '/usuarios/logica/estudiante.dart';
import '/Asistentes/asistentes.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _userController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _userController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_userController.text.trim().isEmpty ||
        _passwordController.text.isEmpty) {
      _showMessage('Por favor, completa todos los campos');
      return;
    }

    setState(() {
      _isLoading = true;
    });

    bool success = false;
    String? loggedInUserType;

    try {
      final username = _userController.text.trim();
      final password = _passwordController.text;

      // Primero intentar login como admin/asistente
      if (username == PrefsHelper.adminEmail ||
          username == PrefsHelper.asistenteEmail) {
        success = await PrefsHelper.loginAdmin(username, password);
        if (success) {
          loggedInUserType = await PrefsHelper.getUserType();
        }
      } else {
        // Si no es admin/asistente, intentar como estudiante
        success = await PrefsHelper.loginStudent(username, password);
        if (success) {
          loggedInUserType = PrefsHelper.userTypeStudent;
        }
      }

      if (success) {
        // Navegar según el tipo de usuario
        if (loggedInUserType == PrefsHelper.userTypeAdmin) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (context) => const AdminScreen()),
          );
        } else if (loggedInUserType == PrefsHelper.userTypeAsistente) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (context) => const AsistentesScreen()),
          );
        } else if (loggedInUserType == PrefsHelper.userTypeStudent) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (context) => const EstudianteScreen()),
          );
        }
      } else {
        _showMessage('Usuario o contraseña incorrectos');
      }
    } catch (e) {
      _showMessage('Error al iniciar sesión: $e');
    }

    setState(() {
      _isLoading = false;
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Card(
            elevation: 8,
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.event,
                    size: 64,
                    color: Theme.of(context).primaryColor,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Sistema de Eventos',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),

                  // Campo usuario
                  TextFormField(
                    controller: _userController,
                    keyboardType: TextInputType.text,
                    decoration: const InputDecoration(
                      labelText: 'Usuario',
                      hintText: 'Ingresa tu usuario',
                      prefixIcon: Icon(Icons.person),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Campo contraseña
                  TextFormField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Contraseña',
                      hintText: 'Ingresa tu contraseña',
                      prefixIcon: Icon(Icons.lock),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Botón de login
                  ElevatedButton(
                    onPressed: _isLoading ? null : _login,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Theme.of(context).primaryColor,
                      foregroundColor: Colors.white,
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                            'Iniciar Sesión',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
