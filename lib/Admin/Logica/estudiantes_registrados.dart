import 'package:flutter/material.dart';
import '/prefs_helper.dart';

class EstudiantesRegistradosScreen extends StatefulWidget {
  const EstudiantesRegistradosScreen({super.key});

  @override
  State<EstudiantesRegistradosScreen> createState() =>
      _EstudiantesRegistradosScreenState();
}

class _EstudiantesRegistradosScreenState
    extends State<EstudiantesRegistradosScreen> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _allStudents = [];
  List<Map<String, dynamic>> _filteredStudents = [];
  String? _selectedFacultad;
  String? _selectedCarrera;
  final _searchController = TextEditingController();

  // Definir facultades y sus carreras correspondientes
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
      'Ingeniería de Sistemasw',
    ],
  };

  @override
  void initState() {
    super.initState();
    _loadStudents();
    _searchController.addListener(_applyFilters);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadStudents() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final students = await PrefsHelper.getStudents();
      setState(() {
        _allStudents = students;
        _filteredStudents = students;
      });
    } catch (e) {
      _showMessage('Error cargando estudiantes: $e');
    }

    setState(() {
      _isLoading = false;
    });
  }

  void _applyFilters() {
    final searchTerm = _searchController.text.toLowerCase().trim();

    setState(() {
      _filteredStudents = _allStudents.where((student) {
        // Filtro por facultad
        if (_selectedFacultad != null &&
            student['facultad'] != _selectedFacultad) {
          return false;
        }

        // Filtro por carrera
        if (_selectedCarrera != null &&
            student['carrera'] != _selectedCarrera) {
          return false;
        }

        // Filtro por búsqueda (nombre, código, DNI)
        if (searchTerm.isNotEmpty) {
          final name = (student['name'] ?? '').toString().toLowerCase();
          final codigo = (student['codigoUniversitario'] ?? '')
              .toString()
              .toLowerCase();
          final dni = (student['dni'] ?? '').toString().toLowerCase();

          return name.contains(searchTerm) ||
              codigo.contains(searchTerm) ||
              dni.contains(searchTerm);
        }

        return true;
      }).toList();
    });
  }

  void _onFacultadChanged(String? facultad) {
    setState(() {
      _selectedFacultad = facultad;
      _selectedCarrera = null; // Reset carrera when facultad changes
    });
    _applyFilters();
  }

  void _onCarreraChanged(String? carrera) {
    setState(() {
      _selectedCarrera = carrera;
    });
    _applyFilters();
  }

  void _clearFilters() {
    setState(() {
      _selectedFacultad = null;
      _selectedCarrera = null;
      _searchController.clear();
    });
    _applyFilters();
  }

  // Función para mostrar selector de facultad mejorado
  void _showFacultadSelector() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollController) => Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text(
                'Seleccionar Facultad',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.clear_all),
                      title: const Text('Todas las facultades'),
                      subtitle: const Text('Mostrar todas'),
                      selected: _selectedFacultad == null,
                      onTap: () {
                        _onFacultadChanged(null);
                        Navigator.pop(context);
                      },
                    ),
                    const Divider(),
                    ..._facultadesCarreras.keys.map((facultad) {
                      final carreras = _facultadesCarreras[facultad]!;
                      return ListTile(
                        leading: const Icon(Icons.school),
                        title: Text(
                          facultad,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        subtitle: Text(
                          '${carreras.length} carreras disponibles',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                        selected: _selectedFacultad == facultad,
                        selectedTileColor: Theme.of(
                          context,
                        ).primaryColor.withOpacity(0.1),
                        onTap: () {
                          _onFacultadChanged(facultad);
                          Navigator.pop(context);
                        },
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Función para mostrar selector de carrera mejorado
  void _showCarreraSelector() {
    final availableCarreras = _selectedFacultad != null
        ? _facultadesCarreras[_selectedFacultad]!
        : <String>[];

    if (availableCarreras.isEmpty && _selectedFacultad != null) {
      _showMessage('Selecciona una facultad primero');
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.8,
        minChildSize: 0.4,
        expand: false,
        builder: (context, scrollController) => Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text(
                'Seleccionar Carrera',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              if (_selectedFacultad != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _selectedFacultad!,
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).primaryColor,
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.clear_all),
                      title: const Text('Todas las carreras'),
                      subtitle: Text(
                        _selectedFacultad != null
                            ? 'De la facultad seleccionada'
                            : 'De todas las facultades',
                      ),
                      selected: _selectedCarrera == null,
                      onTap: () {
                        _onCarreraChanged(null);
                        Navigator.pop(context);
                      },
                    ),
                    const Divider(),
                    if (_selectedFacultad == null)
                      // Mostrar todas las carreras agrupadas por facultad
                      ..._facultadesCarreras.entries.expand(
                        (entry) => [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Text(
                              entry.key,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(
                                    color: Theme.of(context).primaryColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ),
                          ...entry.value.map(
                            (carrera) => ListTile(
                              leading: const Icon(Icons.book, size: 20),
                              title: Text(carrera),
                              contentPadding: const EdgeInsets.only(
                                left: 32,
                                right: 16,
                              ),
                              selected: _selectedCarrera == carrera,
                              selectedTileColor: Theme.of(
                                context,
                              ).primaryColor.withOpacity(0.1),
                              onTap: () {
                                _onCarreraChanged(carrera);
                                Navigator.pop(context);
                              },
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      )
                    else
                      // Mostrar solo las carreras de la facultad seleccionada
                      ...availableCarreras.map(
                        (carrera) => ListTile(
                          leading: const Icon(Icons.book),
                          title: Text(carrera),
                          selected: _selectedCarrera == carrera,
                          selectedTileColor: Theme.of(
                            context,
                          ).primaryColor.withOpacity(0.1),
                          onTap: () {
                            _onCarreraChanged(carrera);
                            Navigator.pop(context);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deleteStudent(String studentId, String studentName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar eliminación'),
        content: Text('¿Estás seguro de que quieres eliminar a $studentName?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        _isLoading = true;
      });

      try {
        final success = await PrefsHelper.deleteStudent(studentId);
        if (success) {
          _showMessage('Estudiante eliminado exitosamente');
          await _loadStudents(); // Recargar lista
        } else {
          _showMessage('Error eliminando estudiante');
        }
      } catch (e) {
        _showMessage('Error: $e');
      }

      setState(() {
        _isLoading = false;
      });
    }
  }

  void _showMessage(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Estudiantes Registrados'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: _loadStudents,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar lista',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Column(
                children: [
                  // Panel de filtros
                  Card(
                    margin: const EdgeInsets.all(16),
                    elevation: 4,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.filter_list,
                                color: Theme.of(context).primaryColor,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Filtros',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const Spacer(),
                              TextButton.icon(
                                onPressed: _clearFilters,
                                icon: const Icon(Icons.clear_all),
                                label: const Text('Limpiar'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Campo de búsqueda mejorado
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextField(
                                controller: _searchController,
                                decoration: InputDecoration(
                                  labelText: 'Buscar estudiante',
                                  prefixIcon: const Icon(Icons.search),
                                  border: const OutlineInputBorder(),
                                  hintText:
                                      'Ingresa nombre, código universitario o DNI',
                                  suffixIcon: _searchController.text.isNotEmpty
                                      ? IconButton(
                                          onPressed: () {
                                            _searchController.clear();
                                            _applyFilters();
                                          },
                                          icon: const Icon(Icons.clear),
                                        )
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 8),
                              // Información de ayuda para la búsqueda
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.blue.shade50,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: Colors.blue.shade200,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline,
                                      size: 16,
                                      color: Colors.blue.shade700,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Puedes buscar por: Nombre completo • Código universitario • DNI',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.blue.shade700,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Botones de filtro mejorados
                          Row(
                            children: [
                              // Botón Facultad
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _showFacultadSelector,
                                  icon: const Icon(Icons.school),
                                  label: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'Facultad',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                      Text(
                                        _selectedFacultad ?? 'Todas',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                      horizontal: 12,
                                    ),
                                    alignment: Alignment.centerLeft,
                                    side: BorderSide(
                                      color: _selectedFacultad != null
                                          ? Theme.of(context).primaryColor
                                          : Colors.grey,
                                      width: _selectedFacultad != null ? 2 : 1,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),

                              // Botón Carrera
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _showCarreraSelector,
                                  icon: const Icon(Icons.book),
                                  label: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'Carrera',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                      Text(
                                        _selectedCarrera ?? 'Todas',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                      horizontal: 12,
                                    ),
                                    alignment: Alignment.centerLeft,
                                    side: BorderSide(
                                      color: _selectedCarrera != null
                                          ? Theme.of(context).primaryColor
                                          : Colors.grey,
                                      width: _selectedCarrera != null ? 2 : 1,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 12),

                          // Información de resultados
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Mostrando ${_filteredStudents.length} estudiantes',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).primaryColor,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Lista de estudiantes filtrados
                  _filteredStudents.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(32.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.search_off,
                                size: 64,
                                color: Colors.grey,
                              ),
                              SizedBox(height: 16),
                              Text(
                                'No se encontraron estudiantes',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Colors.grey,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Intenta ajustar los filtros de búsqueda',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            children: _filteredStudents.map((student) {
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ExpansionTile(
                                  leading: CircleAvatar(
                                    backgroundColor: Theme.of(
                                      context,
                                    ).primaryColor,
                                    child: Text(
                                      student['name']
                                              ?.toString()
                                              .substring(0, 1)
                                              .toUpperCase() ??
                                          'E',
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    student['name'] ?? 'Sin nombre',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 4),
                                      // Información principal visible para búsqueda
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.blue.shade50,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.badge,
                                              size: 14,
                                              color: Colors.blue.shade700,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Código: ${student['codigoUniversitario'] ?? 'Sin código'}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.blue.shade700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.green.shade50,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.credit_card,
                                              size: 14,
                                              color: Colors.green.shade700,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'DNI: ${student['dni'] ?? 'Sin DNI'}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.green.shade700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.person,
                                            size: 14,
                                            color: Colors.grey.shade600,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Usuario: ${student['username'] ?? 'Sin usuario'}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  trailing: PopupMenuButton<String>(
                                    itemBuilder: (context) => [
                                      const PopupMenuItem<String>(
                                        value: 'delete',
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.delete,
                                              color: Colors.red,
                                            ),
                                            SizedBox(width: 8),
                                            Text('Eliminar'),
                                          ],
                                        ),
                                      ),
                                    ],
                                    onSelected: (value) {
                                      if (value == 'delete') {
                                        _deleteStudent(
                                          student['id'],
                                          student['name'] ?? 'Estudiante',
                                        );
                                      }
                                    },
                                  ),
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(16.0),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          _buildInfoRow(
                                            'Email:',
                                            student['email'] ?? 'Sin email',
                                            Icons.email,
                                          ),
                                          const SizedBox(height: 8),
                                          _buildInfoRow(
                                            'Facultad:',
                                            student['facultad'] ??
                                                'Sin facultad',
                                            Icons.school,
                                          ),
                                          const SizedBox(height: 8),
                                          _buildInfoRow(
                                            'Carrera:',
                                            student['carrera'] ?? 'Sin carrera',
                                            Icons.book,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                ],
              ),
            ),
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 14))),
      ],
    );
  }
}
