import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'dart:convert';
import '/prefs_helper.dart';

class EscanearQRScreen extends StatefulWidget {
  const EscanearQRScreen({super.key});

  @override
  State<EscanearQRScreen> createState() => _EscanearQRScreenState();
}

class _EscanearQRScreenState extends State<EscanearQRScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  MobileScannerController cameraController = MobileScannerController();
  String? _currentUserId;
  String? _currentUserName;
  bool _isProcessing = false;
  bool _hasScanned = false;
  bool _isFlashOn = false;

  @override
  void initState() {
    super.initState();
    _getCurrentUser();
  }

  // Obtener usuario actual
  Future<void> _getCurrentUser() async {
    try {
      final userId = await PrefsHelper.getCurrentUserId();
      final userName = await PrefsHelper.getUserName();

      setState(() {
        _currentUserId = userId;
        _currentUserName = userName;
      });
    } catch (e) {
      _showSnackBar('Error al obtener usuario: $e', isError: true);
    }
  }

  // Procesar código QR escaneado
  Future<void> _procesarQR(String qrData) async {
    if (_isProcessing || _hasScanned) return;

    setState(() {
      _isProcessing = true;
      _hasScanned = true;
    });

    try {
      // Pausar la cámara
      await cameraController.stop();

      Map<String, dynamic> qrInfo;

      // Intentar decodificar como URL con parámetros (deep link)
      try {
        if (qrData.startsWith('myapp://')) {
          final uri = Uri.parse(qrData);
          final encodedData = uri.queryParameters['data'];
          if (encodedData != null) {
            final decodedData = Uri.decodeComponent(encodedData);
            qrInfo = jsonDecode(decodedData);
          } else {
            throw Exception('No data parameter found in deep link');
          }
        } else {
          // Intentar decodificar como JSON directo
          qrInfo = jsonDecode(qrData);
        }
      } catch (e) {
        _showResult(
          success: false,
          message:
              'QR inválido: No contiene datos de asistencia válidos\nError: $e',
        );
        return;
      }

      // Verificar que es un QR de asistencia por categorías
      if (qrInfo['type'] != 'asistencia_categoria') {
        _showResult(
          success: false,
          message: 'Este QR no es para registro de asistencia por categorías',
        );
        return;
      }

      // Verificar campos requeridos
      final requiredFields = [
        'eventId',
        'eventName',
        'facultad',
        'carrera',
        'categoria',
      ];
      for (final field in requiredFields) {
        if (qrInfo[field] == null || qrInfo[field].toString().trim().isEmpty) {
          _showResult(
            success: false,
            message: 'QR incompleto: Falta el campo $field',
          );
          return;
        }
      }

      // Verificar que tenemos usuario
      if (_currentUserId == null) {
        _showResult(
          success: false,
          message: 'Debes iniciar sesión para registrar asistencia',
        );
        return;
      }

      // Verificar si el evento existe
      final eventDoc = await _firestore
          .collection('events')
          .doc(qrInfo['eventId'])
          .get();

      if (!eventDoc.exists) {
        _showResult(
          success: false,
          message: 'El evento ya no existe o fue eliminado',
        );
        return;
      }

      final eventData = eventDoc.data() as Map<String, dynamic>;

      // Verificar si ya existe una asistencia para este evento y categoría
      final existingAttendance = await _firestore
          .collection('asistencias')
          .where('studentId', isEqualTo: _currentUserId)
          .where('eventId', isEqualTo: qrInfo['eventId'])
          .where('categoria', isEqualTo: qrInfo['categoria'])
          .get();

      if (existingAttendance.docs.isNotEmpty) {
        _showResult(
          success: false,
          message:
              'Ya tienes registrada la asistencia para este evento y categoría: "${qrInfo['categoria']}"',
        );
        return;
      }

      // Obtener datos del usuario para validar facultad/carrera
      final userDoc = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .get();

      if (!userDoc.exists) {
        _showResult(
          success: false,
          message: 'Usuario no encontrado en el sistema',
        );
        return;
      }

      final userData = userDoc.data()!;

      // Verificar si el usuario pertenece a la facultad/carrera del evento
      if (userData['facultad'] != qrInfo['facultad'] ||
          userData['carrera'] != qrInfo['carrera']) {
        _showResult(
          success: false,
          message:
              'Este evento no corresponde a tu facultad/carrera.\nEvento: ${qrInfo['facultad']} - ${qrInfo['carrera']}\nTu perfil: ${userData['facultad']} - ${userData['carrera']}',
        );
        return;
      }

      // *** ASISTENCIA LIBRE - NO SE REQUIERE PROYECTO REGISTRADO ***
      print('✅ Registrando asistencia libre para: ${userData['name']}');
      print('✅ Evento: ${qrInfo['eventName']}');
      print('✅ Categoría: ${qrInfo['categoria']}');

      // Buscar proyecto relacionado (opcional, solo para información adicional)
      DocumentSnapshot? relatedProject;
      try {
        final userProjects = await _firestore
            .collection('events')
            .doc(qrInfo['eventId'])
            .collection('proyectos')
            .where('studentId', isEqualTo: _currentUserId)
            .get();

        if (userProjects.docs.isNotEmpty) {
          relatedProject = userProjects.docs.first;
          print('📄 Proyecto relacionado encontrado: ${relatedProject.id}');
        } else {
          print('📄 No hay proyectos relacionados (asistencia libre)');
        }
      } catch (e) {
        print(
          '⚠️ Error buscando proyectos (continuando con asistencia libre): $e',
        );
      }

      // Registrar la asistencia (SIEMPRE exitoso, con o sin proyecto)
      final asistenciaData = {
        'studentId': _currentUserId,
        'studentName': _currentUserName ?? userData['name'] ?? 'Sin nombre',
        'eventId': qrInfo['eventId'],
        'eventName': qrInfo['eventName'],
        'facultad': qrInfo['facultad'],
        'carrera': qrInfo['carrera'],
        'categoria': qrInfo['categoria'],
        'timestamp': FieldValue.serverTimestamp(),
        'qrTimestamp': qrInfo['timestamp'],
        'registeredBy': 'qr_scan',
        'registrationMethod': 'qr_scan',
        'userFacultad': userData['facultad'],
        'userCarrera': userData['carrera'],
        // Datos del evento
        'eventDescription': eventData['description'] ?? '',
        'eventDate': eventData['date'],
        'eventLocation': eventData['location'] ?? 'Sin ubicación',
        'eventFacultad': eventData['facultad'] ?? qrInfo['facultad'],
        'eventCarrera': eventData['carrera'] ?? qrInfo['carrera'],
        // Proyecto relacionado (opcional - puede ser null)
        'proyectoId': relatedProject?.id,
        'proyectoData': relatedProject?.data(),
        // Marcar como asistencia libre
        'asistenciaLibre': relatedProject == null,
      };

      // Crear el documento de asistencia
      final docRef = await _firestore
          .collection('asistencias')
          .add(asistenciaData);

      print('✅ Asistencia registrada exitosamente: ${docRef.id}');

      _showResult(
        success: true,
        message: 'Asistencia registrada exitosamente',
        eventName: qrInfo['eventName'],
        categoria: qrInfo['categoria'],
        asistenciaId: docRef.id,
      );
    } catch (e) {
      print('❌ Error detallado al procesar QR: $e');
      _showResult(success: false, message: 'Error al procesar asistencia: $e');
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  // Mostrar resultado del escaneo
  void _showResult({
    required bool success,
    required String message,
    String? eventName,
    String? categoria,
    String? asistenciaId,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(
                success ? Icons.check_circle : Icons.error,
                color: success ? Colors.green : Colors.red,
                size: 30,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(success ? '¡Éxito!' : 'Error')),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message),
              if (success && eventName != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.event_available,
                            color: Colors.green.shade600,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              eventName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (categoria != null) ...[
                        Row(
                          children: [
                            Icon(
                              Icons.category,
                              color: Colors.blue.shade600,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Categoría: $categoria',
                              style: const TextStyle(fontSize: 14),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                      ],
                      Row(
                        children: [
                          Icon(
                            Icons.person,
                            color: Colors.grey.shade600,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_currentUserName ?? ""}',
                            style: const TextStyle(fontSize: 14),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.access_time,
                            color: Colors.grey.shade600,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            DateTime.now().toString().split('.')[0],
                            style: const TextStyle(fontSize: 14),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Cerrar diálogo
                if (success) {
                  Navigator.of(context).pop(); // Volver a la pantalla anterior
                } else {
                  // Reiniciar escaneo para otro intento
                  _resetScanner();
                }
              },
              child: Text(
                success ? 'Ver Mis Asistencias' : 'Intentar de Nuevo',
                style: TextStyle(
                  color: success ? Colors.green.shade600 : Colors.blue.shade600,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (!success)
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop(); // Cerrar diálogo
                  Navigator.of(context).pop(); // Volver a pantalla anterior
                },
                child: const Text('Cancelar'),
              ),
          ],
        );
      },
    );
  }

  // Reiniciar el escáner
  void _resetScanner() async {
    setState(() {
      _hasScanned = false;
      _isProcessing = false;
    });
    await cameraController.start();
  }

  // Alternar flash
  Future<void> _toggleFlash() async {
    await cameraController.toggleTorch();
    setState(() {
      _isFlashOn = !_isFlashOn;
    });
  }

  // Mostrar SnackBar
  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Escanear QR - Asistencia'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: Icon(_isFlashOn ? Icons.flash_on : Icons.flash_off),
            onPressed: _toggleFlash,
            tooltip: 'Activar/Desactivar Flash',
          ),
        ],
      ),
      body: _currentUserId == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Información del usuario
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                  child: Column(
                    children: [
                      Text(
                        'Usuario: ${_currentUserName ?? "Cargando..."}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Escanea el código QR para registrar tu asistencia libre',
                        style: TextStyle(fontSize: 14, color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'No necesitas proyecto registrado',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.green,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Scanner QR
                Expanded(
                  flex: 4,
                  child: Stack(
                    children: [
                      MobileScanner(
                        controller: cameraController,
                        onDetect: (capture) {
                          final List<Barcode> barcodes = capture.barcodes;
                          for (final barcode in barcodes) {
                            if (barcode.rawValue != null &&
                                !_hasScanned &&
                                !_isProcessing) {
                              _procesarQR(barcode.rawValue!);
                              break;
                            }
                          }
                        },
                      ),
                      // Overlay personalizado
                      Center(
                        child: Container(
                          width: 250,
                          height: 250,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Theme.of(context).primaryColor,
                              width: 3,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Stack(
                            children: [
                              // Esquinas del overlay
                              Positioned(
                                top: 0,
                                left: 0,
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    border: Border(
                                      top: BorderSide(
                                        color: Theme.of(context).primaryColor,
                                        width: 4,
                                      ),
                                      left: BorderSide(
                                        color: Theme.of(context).primaryColor,
                                        width: 4,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 0,
                                right: 0,
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    border: Border(
                                      top: BorderSide(
                                        color: Theme.of(context).primaryColor,
                                        width: 4,
                                      ),
                                      right: BorderSide(
                                        color: Theme.of(context).primaryColor,
                                        width: 4,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                left: 0,
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color: Theme.of(context).primaryColor,
                                        width: 4,
                                      ),
                                      left: BorderSide(
                                        color: Theme.of(context).primaryColor,
                                        width: 4,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color: Theme.of(context).primaryColor,
                                        width: 4,
                                      ),
                                      right: BorderSide(
                                        color: Theme.of(context).primaryColor,
                                        width: 4,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_isProcessing)
                        Container(
                          color: Colors.black54,
                          child: const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                CircularProgressIndicator(color: Colors.white),
                                SizedBox(height: 16),
                                Text(
                                  'Registrando asistencia...',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Instrucciones
                Expanded(
                  flex: 1,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.qr_code_scanner,
                          size: 40,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Asistencia libre - No necesitas tener un proyecto registrado',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  @override
  void dispose() {
    cameraController.dispose();
    super.dispose();
  }
}
