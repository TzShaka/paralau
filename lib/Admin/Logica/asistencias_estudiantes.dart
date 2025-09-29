import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '/prefs_helper.dart';

class AsistenciasEstudiantesScreen extends StatefulWidget {
  const AsistenciasEstudiantesScreen({super.key});

  @override
  State<AsistenciasEstudiantesScreen> createState() =>
      _AsistenciasEstudiantesScreenState();
}

class _AsistenciasEstudiantesScreenState
    extends State<AsistenciasEstudiantesScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Variables de control
  bool _isLoading = false;
  bool _isLoadingFiltros = true;
  String? _currentUserType;

  // Variables para filtros
  List<String> _facultades = [];
  List<String> _carreras = [];
  String? _facultadSeleccionada;
  String? _carreraSeleccionada;

  // Variables para asistencias
  List<Map<String, dynamic>> _estudiantes = [];
  List<Map<String, dynamic>> _asistencias = [];
  Map<String, List<Map<String, dynamic>>> _asistenciasPorEstudiante = {};

  @override
  void initState() {
    super.initState();
    _inicializar();
  }

  Future<void> _inicializar() async {
    await _getCurrentUserType();
    if (_currentUserType == PrefsHelper.userTypeAdmin ||
        _currentUserType == PrefsHelper.userTypeAsistente) {
      await _cargarFiltros();
    }
  }

  Future<void> _getCurrentUserType() async {
    try {
      final userType = await PrefsHelper.getUserType();
      setState(() {
        _currentUserType = userType;
      });
    } catch (e) {
      _showSnackBar('Error al obtener usuario: $e', isError: true);
    }
  }

  Future<void> _cargarFiltros() async {
    setState(() {
      _isLoadingFiltros = true;
    });

    try {
      final estudiantesSnapshot = await _firestore
          .collection('users')
          .where('userType', isEqualTo: PrefsHelper.userTypeStudent)
          .get();

      Set<String> facultadesSet = {};
      Set<String> carrerasSet = {};

      for (var doc in estudiantesSnapshot.docs) {
        final data = doc.data();
        if (data['facultad'] != null &&
            data['facultad'].toString().isNotEmpty) {
          facultadesSet.add(data['facultad']);
        }
        if (data['carrera'] != null && data['carrera'].toString().isNotEmpty) {
          carrerasSet.add(data['carrera']);
        }
      }

      setState(() {
        _facultades = facultadesSet.toList()..sort();
        _carreras = carrerasSet.toList()..sort();
      });

      _showSnackBar(
        'Filtros cargados: ${_facultades.length} facultades, ${_carreras.length} carreras',
      );
    } catch (e) {
      _showSnackBar('Error cargando filtros: $e', isError: true);
      print('Error detallado: $e');
    } finally {
      setState(() {
        _isLoadingFiltros = false;
      });
    }
  }

  Future<void> _cargarAsistencias() async {
    if (_facultadSeleccionada == null || _carreraSeleccionada == null) {
      _showSnackBar('Debes seleccionar facultad y carrera', isError: true);
      return;
    }

    setState(() {
      _isLoading = true;
      _estudiantes.clear();
      _asistencias.clear();
      _asistenciasPorEstudiante.clear();
    });

    try {
      Query query = _firestore
          .collection('users')
          .where('userType', isEqualTo: PrefsHelper.userTypeStudent)
          .where('facultad', isEqualTo: _facultadSeleccionada)
          .where('carrera', isEqualTo: _carreraSeleccionada);

      final estudiantesSnapshot = await query.get();

      List<Map<String, dynamic>> estudiantesList = [];
      List<String> estudiantesIds = [];

      for (var doc in estudiantesSnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        estudiantesList.add(data);
        estudiantesIds.add(doc.id);
      }

      setState(() {
        _estudiantes = estudiantesList;
      });

      if (estudiantesIds.isNotEmpty) {
        await _cargarAsistenciasEstudiantes(estudiantesIds);
      }

      _showSnackBar(
        'Cargados ${_estudiantes.length} estudiantes con sus asistencias',
      );
    } catch (e) {
      _showSnackBar('Error cargando datos: $e', isError: true);
      print('Error detallado: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _cargarAsistenciasEstudiantes(
    List<String> estudiantesIds,
  ) async {
    try {
      List<Map<String, dynamic>> todasAsistencias = [];

      for (int i = 0; i < estudiantesIds.length; i += 10) {
        final batch = estudiantesIds.skip(i).take(10).toList();

        final asistenciasSnapshot = await _firestore
            .collection('asistencias')
            .where('studentId', whereIn: batch)
            .orderBy('timestamp', descending: true)
            .get();

        for (var doc in asistenciasSnapshot.docs) {
          final data = doc.data();
          data['id'] = doc.id;
          todasAsistencias.add(data);
        }
      }

      Map<String, List<Map<String, dynamic>>> asistenciasPorEstudiante = {};

      for (var asistencia in todasAsistencias) {
        final studentId = asistencia['studentId'];
        if (!asistenciasPorEstudiante.containsKey(studentId)) {
          asistenciasPorEstudiante[studentId] = [];
        }
        asistenciasPorEstudiante[studentId]!.add(asistencia);
      }

      setState(() {
        _asistencias = todasAsistencias;
        _asistenciasPorEstudiante = asistenciasPorEstudiante;
      });
    } catch (e) {
      print('Error cargando asistencias: $e');
    }
  }

  Future<void> _actualizarCarreras(String? facultad) async {
    if (facultad == null) {
      setState(() {
        _carreras.clear();
        _carreraSeleccionada = null;
      });
      return;
    }

    try {
      final estudiantesSnapshot = await _firestore
          .collection('users')
          .where('userType', isEqualTo: PrefsHelper.userTypeStudent)
          .where('facultad', isEqualTo: facultad)
          .get();

      Set<String> carrerasSet = {};
      for (var doc in estudiantesSnapshot.docs) {
        final data = doc.data();
        if (data['carrera'] != null && data['carrera'].toString().isNotEmpty) {
          carrerasSet.add(data['carrera']);
        }
      }

      setState(() {
        _carreras = carrerasSet.toList()..sort();
        _carreraSeleccionada = null;
      });
    } catch (e) {
      print('Error actualizando carreras: $e');
    }
  }

  Color _getColorByCategoria(String? categoria) {
    if (categoria == null || categoria.isEmpty) return Colors.grey;
    final hash = categoria.hashCode;
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.indigo,
      Colors.pink,
      Colors.amber,
      Colors.cyan,
      Colors.lime,
    ];
    return colors[hash.abs() % colors.length];
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Widget _buildFiltros() {
    return Container(
      padding: const EdgeInsets.all(16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Filtros de Búsqueda',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: _facultadSeleccionada,
            decoration: const InputDecoration(
              labelText: 'Facultad',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.account_balance),
              hintText: 'Facultad',
            ),
            items: _facultades
                .map(
                  (facultad) =>
                      DropdownMenuItem(value: facultad, child: Text(facultad)),
                )
                .toList(),
            onChanged: (value) {
              setState(() {
                _facultadSeleccionada = value;
              });
              _actualizarCarreras(value);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _carreraSeleccionada,
            decoration: const InputDecoration(
              labelText: 'Carrera',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.school),
              hintText: 'Carrera',
            ),
            items: _carreras
                .map(
                  (carrera) =>
                      DropdownMenuItem(value: carrera, child: Text(carrera)),
                )
                .toList(),
            onChanged: (value) {
              setState(() {
                _carreraSeleccionada = value;
              });
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _cargarAsistencias,
              icon: _isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.search),
              label: Text(_isLoading ? 'Cargando...' : 'Buscar Asistencias'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEstadisticasAsistencias() {
    if (_estudiantes.isEmpty) return const SizedBox.shrink();

    final totalAsistencias = _asistencias.length;
    final estudiantesConAsistencias = _asistenciasPorEstudiante.keys.length;
    final estudiantesSinAsistencias =
        _estudiantes.length - estudiantesConAsistencias;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.blue.shade50, Colors.purple.shade50],
        ),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Estadísticas de Asistencias',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildEstadisticaCard(
                  'Total Estudiantes',
                  '${_estudiantes.length}',
                  Icons.people,
                  Colors.blue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildEstadisticaCard(
                  'Total Asistencias',
                  '$totalAsistencias',
                  Icons.event_available,
                  Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildEstadisticaCard(
                  'Con Asistencias',
                  '$estudiantesConAsistencias',
                  Icons.check_circle,
                  Colors.orange,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildEstadisticaCard(
                  'Sin Asistencias',
                  '$estudiantesSinAsistencias',
                  Icons.cancel,
                  Colors.red,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEstadisticaCard(
    String titulo,
    String valor,
    IconData icono,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Icon(icono, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            valor,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildListaEstudiantes() {
    if (_estudiantes.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Estudiantes y sus Asistencias (${_estudiantes.length})',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _estudiantes.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final estudiante = _estudiantes[index];
              final asistenciasEstudiante =
                  _asistenciasPorEstudiante[estudiante['id']] ?? [];
              return _buildEstudianteCard(estudiante, asistenciasEstudiante);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEstudianteCard(
    Map<String, dynamic> estudiante,
    List<Map<String, dynamic>> asistencias,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: Colors.blue.shade100,
                child: Text(
                  _getIniciales(estudiante['name'] ?? ''),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue.shade700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      estudiante['name'] ?? 'Sin nombre',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${estudiante['facultad']} - ${estudiante['carrera']}',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    if (estudiante['username'] != null)
                      Text(
                        'Usuario: ${estudiante['username']}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade500,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: asistencias.isNotEmpty ? Colors.green : Colors.red,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  '${asistencias.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          if (asistencias.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Asistencias registradas:',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            ...asistencias
                .take(5)
                .map((asistencia) => _buildAsistenciaResumen(asistencia)),
            if (asistencias.length > 5) ...[
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: () =>
                      _mostrarTodasAsistencias(estudiante, asistencias),
                  child: Text(
                    'Ver todas las ${asistencias.length} asistencias',
                  ),
                ),
              ),
            ],
          ] else ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.red.shade600,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Este estudiante no tiene asistencias registradas',
                    style: TextStyle(fontSize: 13, color: Colors.black87),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAsistenciaResumen(Map<String, dynamic> asistencia) {
    final timestamp = (asistencia['timestamp'] as Timestamp?)?.toDate();
    final categoria =
        asistencia['categoria'] ??
        asistencia['tipoInvestigacion'] ??
        'Sin categoría';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 40,
            decoration: BoxDecoration(
              color: _getColorByCategoria(categoria),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  asistencia['eventName'] ?? 'Sin nombre',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _getColorByCategoria(categoria),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        categoria,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (timestamp != null)
                      Text(
                        '${timestamp.day}/${timestamp.month}/${timestamp.year}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getIniciales(String nombre) {
    if (nombre.isEmpty) return '?';
    final partes = nombre.trim().split(' ');
    if (partes.length >= 2) {
      return '${partes[0][0]}${partes[1][0]}'.toUpperCase();
    }
    return nombre[0].toUpperCase();
  }

  void _mostrarTodasAsistencias(
    Map<String, dynamic> estudiante,
    List<Map<String, dynamic>> asistencias,
  ) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            width: MediaQuery.of(context).size.width * 0.9,
            height: MediaQuery.of(context).size.height * 0.8,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Asistencias de ${estudiante['name']}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.separated(
                    itemCount: asistencias.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      return _buildAsistenciaResumen(asistencias[index]);
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUserType != PrefsHelper.userTypeAdmin &&
        _currentUserType != PrefsHelper.userTypeAsistente) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Asistencias de Estudiantes'),
          backgroundColor: Theme.of(context).primaryColor,
          foregroundColor: Colors.white,
        ),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock, size: 64, color: Colors.grey),
              SizedBox(height: 16),
              Text(
                'Acceso Denegado',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text(
                'Solo administradores y asistentes pueden acceder a los reportes',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Asistencias de Estudiantes'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _cargarFiltros();
              setState(() {
                _estudiantes.clear();
                _asistencias.clear();
                _asistenciasPorEstudiante.clear();
              });
            },
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: _isLoadingFiltros
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildFiltros(),
                  const SizedBox(height: 20),
                  if (_estudiantes.isNotEmpty) ...[
                    _buildEstadisticasAsistencias(),
                    const SizedBox(height: 20),
                  ],
                  _buildListaEstudiantes(),
                ],
              ),
            ),
    );
  }
}
