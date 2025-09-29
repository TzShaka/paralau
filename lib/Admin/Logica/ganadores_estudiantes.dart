import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '/prefs_helper.dart';

class GanadoresEstudiantesScreen extends StatefulWidget {
  const GanadoresEstudiantesScreen({super.key});

  @override
  State<GanadoresEstudiantesScreen> createState() =>
      _GanadoresEstudiantesScreenState();
}

class _GanadoresEstudiantesScreenState
    extends State<GanadoresEstudiantesScreen> {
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

  // Variables para ganadores
  List<Map<String, dynamic>> _eventos = [];
  List<Map<String, dynamic>> _ganadores = [];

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

  Future<void> _cargarGanadores() async {
    if (_facultadSeleccionada == null || _carreraSeleccionada == null) {
      _showSnackBar('Debes seleccionar facultad y carrera', isError: true);
      return;
    }

    setState(() {
      _isLoading = true;
      _eventos.clear();
      _ganadores.clear();
    });

    try {
      Query query = _firestore
          .collection('events')
          .where('facultad', isEqualTo: _facultadSeleccionada)
          .where('carrera', isEqualTo: _carreraSeleccionada);

      final eventosSnapshot = await query.get();

      List<Map<String, dynamic>> eventosList = [];
      List<Map<String, dynamic>> ganadoresList = [];

      for (var eventoDoc in eventosSnapshot.docs) {
        final eventoData = eventoDoc.data() as Map<String, dynamic>;
        eventoData['id'] = eventoDoc.id;
        eventosList.add(eventoData);

        final proyectosSnapshot = await _firestore
            .collection('events')
            .doc(eventoDoc.id)
            .collection('proyectos')
            .where('isWinner', isEqualTo: true)
            .get();

        for (var proyectoDoc in proyectosSnapshot.docs) {
          final proyectoData = proyectoDoc.data();
          proyectoData['id'] = proyectoDoc.id;
          proyectoData['eventId'] = eventoDoc.id;
          proyectoData['eventName'] = eventoData['name'];
          proyectoData['eventFacultad'] = eventoData['facultad'];
          proyectoData['eventCarrera'] = eventoData['carrera'];
          ganadoresList.add(proyectoData);
        }
      }

      setState(() {
        _eventos = eventosList;
        _ganadores = ganadoresList;
      });

      _showSnackBar(
        'Cargados ${_eventos.length} eventos con ${_ganadores.length} ganadores',
      );
    } catch (e) {
      _showSnackBar('Error cargando ganadores: $e', isError: true);
      print('Error detallado: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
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

  List<String> _parseIntegrantes(dynamic integrantesData) {
    if (integrantesData == null) return [];

    String integrantesStr = integrantesData.toString();

    if (integrantesStr.contains(',')) {
      return integrantesStr
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    return integrantesStr.isNotEmpty ? [integrantesStr.trim()] : [];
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
              onPressed: _isLoading ? null : _cargarGanadores,
              icon: _isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.search),
              label: Text(_isLoading ? 'Cargando...' : 'Buscar Ganadores'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEstadisticasGanadores() {
    if (_ganadores.isEmpty && _eventos.isEmpty) return const SizedBox.shrink();

    final totalEventos = _eventos.length;
    final totalGanadores = _ganadores.length;
    final eventosConGanadores = _ganadores
        .map((g) => g['eventId'])
        .toSet()
        .length;
    final eventosSinGanadores = totalEventos - eventosConGanadores;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.amber.shade50, Colors.orange.shade50],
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
            'Estadísticas de Ganadores',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildEstadisticaCard(
                  'Total Eventos',
                  '$totalEventos',
                  Icons.event,
                  Colors.blue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildEstadisticaCard(
                  'Total Ganadores',
                  '$totalGanadores',
                  Icons.emoji_events,
                  Colors.amber,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildEstadisticaCard(
                  'Eventos con Ganadores',
                  '$eventosConGanadores',
                  Icons.check_circle,
                  Colors.green,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildEstadisticaCard(
                  'Eventos sin Ganadores',
                  '$eventosSinGanadores',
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

  Widget _buildListaGanadores() {
    if (_ganadores.isEmpty && _eventos.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(40),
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
        child: const Center(
          child: Column(
            children: [
              Icon(Icons.emoji_events, size: 64, color: Colors.grey),
              SizedBox(height: 16),
              Text(
                'No se encontraron datos',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey,
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Selecciona filtros y presiona "Buscar Ganadores"',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    if (_ganadores.isEmpty && _eventos.isNotEmpty) {
      return Container(
        padding: const EdgeInsets.all(40),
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
        child: Center(
          child: Column(
            children: [
              const Icon(
                Icons.emoji_events_outlined,
                size: 64,
                color: Colors.grey,
              ),
              const SizedBox(height: 16),
              Text(
                'No hay ganadores en ${_eventos.length} evento(s)',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.grey,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Los ganadores se asignan desde la pantalla de selección de ganadores',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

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
            'Proyectos Ganadores (${_ganadores.length})',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _ganadores.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final ganador = _ganadores[index];
              return _buildGanadorCard(ganador);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildGanadorCard(Map<String, dynamic> ganador) {
    final projectName = ganador['Título'] ?? 'Proyecto sin nombre';
    final integrantes = _parseIntegrantes(ganador['Integrantes']);
    final codigo = ganador['Código'] ?? 'Sin código';
    final clasificacion = ganador['Clasificación'] ?? 'Sin clasificación';
    final eventName = ganador['eventName'] ?? 'Sin evento';
    final winnerDate = (ganador['winnerDate'] as Timestamp?)?.toDate();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.amber.shade50, Colors.orange.shade50],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade300, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.amber.withOpacity(0.2),
            spreadRadius: 2,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.amber.withOpacity(0.3),
                      blurRadius: 8,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.emoji_events,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PROYECTO GANADOR',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.amber,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      projectName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.event, size: 16, color: Colors.blue),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        eventName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.code, size: 16, color: Colors.grey),
                    const SizedBox(width: 8),
                    Text(
                      'Código: $codigo',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.category, size: 16, color: Colors.grey),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Clasificación: $clasificacion',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
                if (winnerDate != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today,
                        size: 16,
                        color: Colors.green,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Ganador desde: ${winnerDate.day}/${winnerDate.month}/${winnerDate.year}',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (integrantes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.group, size: 16, color: Colors.purple),
                      const SizedBox(width: 8),
                      Text(
                        'Integrantes (${integrantes.length}):',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...integrantes
                      .take(3)
                      .map(
                        (integrante) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.person,
                                size: 14,
                                color: Colors.grey,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  integrante,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  if (integrantes.length > 3)
                    TextButton(
                      onPressed: () => _mostrarDetallesGanador(ganador),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 30),
                      ),
                      child: Text(
                        'Ver todos los ${integrantes.length} integrantes',
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _mostrarDetallesGanador(ganador),
              icon: const Icon(Icons.info_outline),
              label: const Text('Ver detalles completos'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.amber.shade700,
                side: BorderSide(color: Colors.amber.shade700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarDetallesGanador(Map<String, dynamic> ganador) {
    final projectName = ganador['Título'] ?? 'Proyecto sin nombre';
    final integrantes = _parseIntegrantes(ganador['Integrantes']);
    final codigo = ganador['Código'] ?? 'Sin código';
    final clasificacion = ganador['Clasificación'] ?? 'Sin clasificación';
    final sala = ganador['Sala'] ?? 'Sin sala';
    final eventName = ganador['eventName'] ?? 'Sin evento';
    final winnerDate = (ganador['winnerDate'] as Timestamp?)?.toDate();

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            width: MediaQuery.of(context).size.width * 0.9,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.amber,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.emoji_events,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'PROYECTO GANADOR',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.amber,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    projectName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildInfoSection(
                    'Información del Evento',
                    Icons.event,
                    Colors.blue,
                    [
                      _buildInfoRow(Icons.event, 'Evento', eventName),
                      _buildInfoRow(Icons.code, 'Código', codigo),
                      _buildInfoRow(
                        Icons.category,
                        'Clasificación',
                        clasificacion,
                      ),
                      _buildInfoRow(Icons.meeting_room, 'Sala', sala),
                      if (winnerDate != null)
                        _buildInfoRow(
                          Icons.calendar_today,
                          'Fecha de victoria',
                          '${winnerDate.day}/${winnerDate.month}/${winnerDate.year}',
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildInfoSection(
                    'Integrantes del Proyecto (${integrantes.length})',
                    Icons.group,
                    Colors.purple,
                    integrantes
                        .map(
                          (integrante) =>
                              _buildInfoRow(Icons.person, '', integrante),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cerrar'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoSection(
    String title,
    IconData icon,
    Color color,
    List<Widget> children,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: Colors.grey),
          const SizedBox(width: 8),
          if (label.isNotEmpty) ...[
            Text(
              '$label: ',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
          Expanded(child: Text(value, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUserType != PrefsHelper.userTypeAdmin &&
        _currentUserType != PrefsHelper.userTypeAsistente) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Proyectos Ganadores'),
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
        title: const Text('Proyectos Ganadores'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _cargarFiltros();
              setState(() {
                _eventos.clear();
                _ganadores.clear();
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
                  if (_ganadores.isNotEmpty || _eventos.isNotEmpty) ...[
                    _buildEstadisticasGanadores(),
                    const SizedBox(height: 20),
                  ],
                  _buildListaGanadores(),
                ],
              ),
            ),
    );
  }
}
