import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'dart:convert';

class GenerarQRScreen extends StatefulWidget {
  final VoidCallback? logoutCallback;

  const GenerarQRScreen({super.key, this.logoutCallback});

  @override
  State<GenerarQRScreen> createState() => _GenerarQRScreenState();
}

class _GenerarQRScreenState extends State<GenerarQRScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _selectedFacultad;
  String? _selectedCarrera;
  String? _selectedEventId;
  String? _selectedEventName;
  String? _selectedCategoria;
  bool _isLoadingEvents = false;
  bool _isLoadingCategorias = false;

  List<QueryDocumentSnapshot> _eventos = [];
  List<String> _categorias = [];
  Map<String, String> _qrDataByCategorias =
      {}; // Almacena QR para cada categoría
  Map<String, String> _deepLinksByCategorias =
      {}; // Almacena deep links para cada categoría

  // Estructura de facultades y carreras
  final Map<String, List<String>> _facultadesCarreras = {
    'Facultad de Ciencias Empresariales': [
      'Administración',
      'Contabilidad',
      'Gestión Tributaria y Aduanera',
    ],
    'Facultad de Ciencias Humanas y Educación': [
      'Educación, Especialidad Inicial y Puericultura',
      'Educación, Especialidad Primaria y Pedagogía Terapéutica',
      'Educación, Especialidad Inglés y Español',
    ],
    'Facultad de Ciencias de la Salud': [
      'Enfermería',
      'Nutrición Humana',
      'Psicología',
    ],
    'Facultad de Ingeniería y Arquitectura': [
      'Ingeniería Civil',
      'Arquitectura y Urbanismo',
      'Ingeniería Ambiental',
      'Ingeniería de Industrias Alimentarias',
      'Ingeniería de Sistemas',
    ],
  };

  @override
  void initState() {
    super.initState();
  }

  // Buscar eventos por facultad y carrera
  Future<void> _buscarEventos() async {
    if (_selectedFacultad == null || _selectedCarrera == null) {
      _showSnackBar('Selecciona facultad y carrera primero', isError: true);
      return;
    }

    setState(() {
      _isLoadingEvents = true;
      _selectedEventId = null;
      _selectedEventName = null;
      _selectedCategoria = null;
      _categorias.clear();
      _qrDataByCategorias.clear();
      _deepLinksByCategorias.clear();
    });

    try {
      final QuerySnapshot snapshot = await _firestore
          .collection('events')
          .where('facultad', isEqualTo: _selectedFacultad)
          .where('carrera', isEqualTo: _selectedCarrera)
          .orderBy('createdAt', descending: true)
          .get();

      setState(() {
        _eventos = snapshot.docs;
      });

      if (_eventos.isEmpty) {
        _showSnackBar('No se encontraron eventos para esta carrera');
      } else {
        _showSnackBar('Se encontraron ${_eventos.length} evento(s)');
      }
    } catch (e) {
      _showSnackBar('Error al buscar eventos: $e', isError: true);
    } finally {
      setState(() {
        _isLoadingEvents = false;
      });
    }
  }

  // Cargar categorías del evento seleccionado
  Future<void> _cargarCategorias() async {
    if (_selectedEventId == null) return;

    setState(() {
      _isLoadingCategorias = true;
      _categorias.clear();
      _selectedCategoria = null;
      _qrDataByCategorias.clear();
      _deepLinksByCategorias.clear();
    });

    try {
      // Obtener todas las categorías únicas de los proyectos del evento
      final QuerySnapshot proyectosSnapshot = await _firestore
          .collection('events')
          .doc(_selectedEventId)
          .collection('proyectos')
          .get();

      final Set<String> categoriasSet = {};
      for (final doc in proyectosSnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final clasificacion = data['Clasificación']?.toString().trim();
        if (clasificacion != null && clasificacion.isNotEmpty) {
          categoriasSet.add(clasificacion);
        }
      }

      setState(() {
        _categorias = categoriasSet.toList()..sort();
      });

      if (_categorias.isEmpty) {
        _showSnackBar(
          'No se encontraron categorías en este evento. Asegúrate de haber importado proyectos primero.',
          isError: true,
        );
      } else {
        _showSnackBar('Se encontraron ${_categorias.length} categoría(s)');
      }
    } catch (e) {
      _showSnackBar('Error al cargar categorías: $e', isError: true);
    } finally {
      setState(() {
        _isLoadingCategorias = false;
      });
    }
  }

  // Generar códigos QR para todas las categorías
  void _generarQRParaTodasLasCategorias() {
    if (_selectedEventId == null || _categorias.isEmpty) {
      _showSnackBar(
        'Selecciona un evento con categorías primero',
        isError: true,
      );
      return;
    }

    final Map<String, String> qrData = {};
    final Map<String, String> deepLinks = {};

    for (final categoria in _categorias) {
      // Crear datos del QR para cada categoría
      final Map<String, dynamic> qrInfo = {
        'eventId': _selectedEventId,
        'eventName': _selectedEventName,
        'facultad': _selectedFacultad,
        'carrera': _selectedCarrera,
        'categoria': categoria,
        'timestamp': DateTime.now().toIso8601String(),
        'type': 'asistencia_categoria',
      };

      // Convertir a JSON
      final jsonData = jsonEncode(qrInfo);

      // Para evitar problemas de encoding, usar solo el JSON directo
      // sin deep links complicados
      qrData[categoria] = jsonData;
      deepLinks[categoria] =
          jsonData; // Usar el JSON directo como deep link también
    }

    setState(() {
      _qrDataByCategorias = qrData;
      _deepLinksByCategorias = deepLinks;
    });

    _showSnackBar('¡Códigos QR generados para todas las categorías!');
  }

  // Generar QR para una categoría específica
  void _generarQRParaCategoria(String categoria) {
    if (_selectedEventId == null) {
      _showSnackBar('Selecciona un evento primero', isError: true);
      return;
    }

    // Crear datos del QR para la categoría específica
    final Map<String, dynamic> qrInfo = {
      'eventId': _selectedEventId,
      'eventName': _selectedEventName,
      'facultad': _selectedFacultad,
      'carrera': _selectedCarrera,
      'categoria': categoria,
      'timestamp': DateTime.now().toIso8601String(),
      'type': 'asistencia_categoria',
    };

    // Convertir a JSON directo
    final jsonData = jsonEncode(qrInfo);

    setState(() {
      _qrDataByCategorias[categoria] = jsonData;
      _deepLinksByCategorias[categoria] = jsonData;
      _selectedCategoria = categoria;
    });

    _showSnackBar('¡Código QR generado para la categoría "$categoria"!');
  }

  // Limpiar formulario
  void _limpiarFormulario() {
    setState(() {
      _selectedFacultad = null;
      _selectedCarrera = null;
      _selectedEventId = null;
      _selectedEventName = null;
      _selectedCategoria = null;
      _eventos.clear();
      _categorias.clear();
      _qrDataByCategorias.clear();
      _deepLinksByCategorias.clear();
    });
  }

  // Mostrar mensaje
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
        title: const Text('Generar QR por Categorías'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _limpiarFormulario,
            tooltip: 'Limpiar formulario',
          ),
          if (widget.logoutCallback != null)
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: widget.logoutCallback,
              tooltip: 'Cerrar Sesión',
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Paso 1: Selección de Facultad y Carrera
            _buildStepCard(
              step: '1',
              title: 'Seleccionar Facultad y Escuela Profesional',
              child: Column(
                children: [
                  // Selector de Facultad
                  DropdownButtonFormField<String>(
                    value: _selectedFacultad,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Facultad',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.school),
                    ),
                    items: _facultadesCarreras.keys.map((String facultad) {
                      return DropdownMenuItem<String>(
                        value: facultad,
                        child: Text(
                          facultad,
                          style: const TextStyle(fontSize: 14),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      setState(() {
                        _selectedFacultad = newValue;
                        _selectedCarrera = null;
                        _selectedEventId = null;
                        _selectedEventName = null;
                        _selectedCategoria = null;
                        _eventos.clear();
                        _categorias.clear();
                        _qrDataByCategorias.clear();
                        _deepLinksByCategorias.clear();
                      });
                    },
                  ),
                  const SizedBox(height: 16),

                  // Selector de Carrera
                  DropdownButtonFormField<String>(
                    value: _selectedCarrera,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Escuela Profesional',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.book),
                    ),
                    items: _selectedFacultad != null
                        ? _facultadesCarreras[_selectedFacultad]!.map((
                            carrera,
                          ) {
                            return DropdownMenuItem<String>(
                              value: carrera,
                              child: Text(
                                carrera,
                                style: const TextStyle(fontSize: 14),
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList()
                        : null,
                    onChanged: _selectedFacultad != null
                        ? (String? newValue) {
                            setState(() {
                              _selectedCarrera = newValue;
                              _selectedEventId = null;
                              _selectedEventName = null;
                              _selectedCategoria = null;
                              _eventos.clear();
                              _categorias.clear();
                              _qrDataByCategorias.clear();
                              _deepLinksByCategorias.clear();
                            });
                          }
                        : null,
                  ),
                  const SizedBox(height: 16),

                  // Botón buscar eventos
                  ElevatedButton.icon(
                    onPressed:
                        (_selectedFacultad != null && _selectedCarrera != null)
                        ? _buscarEventos
                        : null,
                    icon: _isLoadingEvents
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.search),
                    label: Text(
                      _isLoadingEvents ? 'Buscando...' : 'Buscar Eventos',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).primaryColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),

            // Paso 2: Selección de Evento
            if (_eventos.isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildStepCard(
                step: '2',
                title: 'Seleccionar Evento',
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      value: _selectedEventId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Evento',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.event),
                      ),
                      items: _eventos.map((evento) {
                        final data = evento.data() as Map<String, dynamic>;
                        return DropdownMenuItem<String>(
                          value: evento.id,
                          child: Text(
                            data['name'] ?? 'Sin nombre',
                            style: const TextStyle(fontSize: 14),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (String? newValue) {
                        setState(() {
                          _selectedEventId = newValue;
                          if (newValue != null) {
                            final eventoData =
                                _eventos
                                        .firstWhere((e) => e.id == newValue)
                                        .data()
                                    as Map<String, dynamic>;
                            _selectedEventName = eventoData['name'];
                          }
                          _selectedCategoria = null;
                          _categorias.clear();
                          _qrDataByCategorias.clear();
                          _deepLinksByCategorias.clear();
                        });
                        if (newValue != null) {
                          _cargarCategorias();
                        }
                      },
                    ),
                    if (_selectedEventName != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Evento seleccionado:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.blue.shade700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _selectedEventName!,
                              style: const TextStyle(fontSize: 16),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            // Paso 3: Categorías y Generación de QR
            if (_selectedEventId != null) ...[
              const SizedBox(height: 16),
              _buildStepCard(
                step: '3',
                title: 'Categorías Disponibles',
                child: Column(
                  children: [
                    if (_isLoadingCategorias) ...[
                      const Center(child: CircularProgressIndicator()),
                      const SizedBox(height: 16),
                      const Text('Cargando categorías...'),
                    ] else if (_categorias.isNotEmpty) ...[
                      // Información sobre las categorías
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info, color: Colors.green.shade700),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Se encontraron ${_categorias.length} categorías. Puedes generar QR para todas o para categorías específicas.',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Botón para generar todos los QR
                      ElevatedButton.icon(
                        onPressed: _generarQRParaTodasLasCategorias,
                        icon: const Icon(Icons.qr_code_2),
                        label: const Text(
                          'Generar QR para Todas las Categorías',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Lista de categorías individuales
                      const Text(
                        'O selecciona una categoría específica:',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      ..._categorias.map(
                        (categoria) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(categoria),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_qrDataByCategorias.containsKey(categoria))
                                  Icon(
                                    Icons.check_circle,
                                    color: Colors.green.shade600,
                                  ),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  onPressed: () =>
                                      _generarQRParaCategoria(categoria),
                                  icon: const Icon(Icons.qr_code, size: 16),
                                  label: const Text('Generar QR'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.blue,
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Icon(
                              Icons.warning,
                              color: Colors.orange.shade600,
                              size: 48,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'No se encontraron categorías',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Asegúrate de haber importado proyectos para este evento en la sección de Gestión de Grupos',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            // Paso 4: Mostrar QRs generados
            if (_qrDataByCategorias.isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildStepCard(
                step: '4',
                title: 'Códigos QR Generados',
                child: Column(
                  children: [
                    // Información general
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info, color: Colors.blue.shade700),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Los estudiantes pueden escanear estos QR para registrar su asistencia según la categoría de su proyecto.',
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Lista de QRs por categoría
                    ..._qrDataByCategorias.entries.map((entry) {
                      final categoria = entry.key;
                      final qrData = entry.value;
                      final deepLink = _deepLinksByCategorias[categoria]!;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 16),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              // Título de la categoría
                              Text(
                                categoria,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),

                              // Código QR
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.grey.withOpacity(0.2),
                                      blurRadius: 8,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: QrImageView(
                                  data: deepLink,
                                  version: QrVersions.auto,
                                  size: 200.0,
                                  backgroundColor: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Información del QR
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildInfoRow(
                                      'Evento:',
                                      _selectedEventName!,
                                    ),
                                    _buildInfoRow('Categoría:', categoria),
                                    _buildInfoRow(
                                      'Facultad:',
                                      _selectedFacultad!,
                                    ),
                                    _buildInfoRow(
                                      'Carrera:',
                                      _selectedCarrera!,
                                    ),
                                    _buildInfoRow(
                                      'Generado:',
                                      DateTime.now().toString().split('.')[0],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),

                    const SizedBox(height: 16),

                    // Botón para nuevo QR
                    ElevatedButton.icon(
                      onPressed: _limpiarFormulario,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Generar Nuevos QR'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Widget para construir cada paso
  Widget _buildStepCard({
    required String step,
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 2,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: Theme.of(context).primaryColor,
                child: Text(
                  step,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  // Widget para mostrar información
  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Colors.black87),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ),
        ],
      ),
    );
  }
}
