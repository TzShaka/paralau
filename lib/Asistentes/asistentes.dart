import 'package:flutter/material.dart';
import '/prefs_helper.dart';
import '/login.dart';
import '/admin/logica/generar_qr.dart';

class AsistentesScreen extends StatefulWidget {
  const AsistentesScreen({super.key});

  @override
  State<AsistentesScreen> createState() => _AsistentesScreenState();
}

class _AsistentesScreenState extends State<AsistentesScreen> {
  String _userName = '';

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final userName = await PrefsHelper.getUserName();
    setState(() {
      _userName = userName ?? 'Asistente';
    });
  }

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar Sesión'),
        content: const Text('¿Estás seguro de que quieres cerrar sesión?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cerrar Sesión'),
          ),
        ],
      ),
    );

    if (shouldLogout == true) {
      await PrefsHelper.logout();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Mostrar directamente la pantalla de generar QR con el botón de logout
      body: GenerarQRScreen(logoutCallback: _logout),
    );
  }
}
