import 'package:coach_app/config/router/app_router.dart';
import 'package:coach_app/infrastructure/services/weekly_planning_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

String _day(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
DateTime _monday(DateTime d) =>
    DateTime(d.year, d.month, d.day).subtract(Duration(days: d.weekday - 1));
String _label(DateTime d) => DateFormat('d MMM yyyy', 'es').format(d);

class WeeklyPlanningScreen extends ConsumerStatefulWidget {
  const WeeklyPlanningScreen({super.key, this.initialTeamId});
  final int? initialTeamId;
  @override
  ConsumerState<WeeklyPlanningScreen> createState() =>
      _WeeklyPlanningScreenState();
}

class _WeeklyPlanningScreenState extends ConsumerState<WeeklyPlanningScreen> {
  final notes = TextEditingController();
  DateTime week = _monday(DateTime.now());
  List<Map<String, dynamic>> teams = [];
  int? teamId;
  Map<String, dynamic>? planning;
  bool loading = true;
  bool busy = false;
  String? error;
  int request = 0;
  bool get player => currentUserRole != 'coach';
  WeeklyPlanningApi get api => ref.read(weeklyPlanningApiProvider);

  @override
  void initState() {
    super.initState();
    Future.microtask(initialize);
  }

  @override
  void dispose() {
    notes.dispose();
    super.dispose();
  }

  Future<void> initialize() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      if (player) {
        teamId = await api.playerTeam();
      } else {
        teams = await api.teams();
        teamId =
            teams.any((t) => t['id'] == widget.initialTeamId)
                ? widget.initialTeamId
                : teams.isEmpty
                ? null
                : teams.first['id'] as int;
      }
      if (!mounted) return;
      await load();
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          error = 'No se pudieron cargar los datos. Inténtalo de nuevo.';
        });
      }
    }
  }

  Future<void> load() async {
    final current = ++request;
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
        planning = null;
      });
    }
    if (teamId == null) {
      if (mounted) setState(() => loading = false);
      return;
    }
    try {
      final data = await api.week(teamId!, _day(week), player: player);
      if (!mounted || current != request) return;
      setState(() {
        planning = data;
        notes.text = data?['notes']?.toString() ?? '';
        loading = false;
      });
    } catch (_) {
      if (!mounted || current != request) return;
      setState(() {
        loading = false;
        error = 'No se pudo cargar la planificación. Inténtalo de nuevo.';
      });
    }
  }

  Future<void> mutate(Future<Map<String, dynamic>> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final data = await action();
      if (!mounted) return;
      setState(() {
        planning = data;
        notes.text = data['notes']?.toString() ?? '';
      });
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.response?.statusCode == 409) {
        await load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'La planificación cambió o su estado ya no permite esta acción. Se intentó recuperar la información actual.',
              ),
            ),
          );
        }
      } else {
        final body = e.response?.data;
        final code = body is Map ? body['error'] : null;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No se pudo guardar${code == null ? '.' : ': $code'}',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo guardar. Inténtalo de nuevo.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> confirm(String title, String message, String action) async =>
      await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: Text(title),
              content: Text(message),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(action),
                ),
              ],
            ),
      ) ??
      false;

  Future<void> editSession([Map<String, dynamic>? session]) async {
    final p = planning!;
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _SessionEditor(planning: p, session: session),
      ),
    );
    if (!mounted || result == null) return;
    if (result['_delete'] == true) {
      final yes = await confirm(
        '¿Eliminar esta sesión?',
        'Se eliminará permanentemente ${session!['title']} del ${session['date']}.',
        'Sí, eliminar sesión',
      );
      if (yes && mounted) {
        await mutate(
          () => api.deleteSession(
            p['id'] as int,
            session['id'] as int,
            p['version'] as int,
          ),
        );
      }
    } else {
      await mutate(
        () => api.session(p['id'] as int, {
          'version': p['version'],
          ...result,
        }, sessionId: session?['id'] as int?),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = planning;
    final published = p?['status'] == 'PUBLICADA';
    final sessions =
        (p?['sessions'] as List? ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
    final start = p == null ? week : DateTime.parse(p['week_start'] as String);
    final end =
        p == null
            ? week.add(const Duration(days: 6))
            : DateTime.parse(p['week_end'] as String);
    return Scaffold(
      backgroundColor: const Color(0xfff9f5ed),
      appBar: AppBar(
        title: const Text('Planificación semanal'),
        backgroundColor: const Color(0xffd94929),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child:
            loading
                ? const Center(child: CircularProgressIndicator())
                : error != null
                ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(error!),
                      TextButton(
                        onPressed: initialize,
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                )
                : RefreshIndicator(
                  onRefresh: load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (!player && teams.isNotEmpty)
                        DropdownButtonFormField<int>(
                          initialValue: teamId,
                          decoration: const InputDecoration(
                            labelText: 'Equipo',
                            border: OutlineInputBorder(),
                          ),
                          items:
                              teams
                                  .map(
                                    (t) => DropdownMenuItem<int>(
                                      value: t['id'] as int,
                                      child: Text(
                                        '${t['name']} · ${t['category'] ?? ''}',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                          onChanged:
                              busy
                                  ? null
                                  : (id) {
                                    setState(() => teamId = id);
                                    load();
                                  },
                        ),
                      if (!player && teams.isNotEmpty)
                        const SizedBox(height: 16),
                      Card(
                        child: Row(
                          children: [
                            IconButton(
                              onPressed:
                                  busy
                                      ? null
                                      : () {
                                        week = week.subtract(
                                          const Duration(days: 7),
                                        );
                                        load();
                                      },
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Expanded(
                              child: Column(
                                children: [
                                  const Text(
                                    'PLANIFICACIÓN SEMANAL',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '${_label(start)} - ${_label(end)}',
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed:
                                  busy
                                      ? null
                                      : () {
                                        week = week.add(
                                          const Duration(days: 7),
                                        );
                                        load();
                                      },
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (teamId == null)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            player
                                ? 'No se encontró un equipo asignado a tu perfil.'
                                : 'No tienes equipos asignados.',
                          ),
                        )
                      else if (p == null) ...[
                        const Card(
                          child: ListTile(
                            leading: Icon(Icons.event_busy),
                            title: Text('Sin planificación'),
                            subtitle: Text(
                              'No hay planificación disponible para esta semana.',
                            ),
                          ),
                        ),
                        if (!player)
                          FilledButton(
                            onPressed:
                                busy
                                    ? null
                                    : () => mutate(
                                      () => api.create(teamId!, {
                                        'week_start': _day(week),
                                        'week_end': _day(
                                          week.add(const Duration(days: 6)),
                                        ),
                                        'time_zone': 'America/Bogota',
                                        'notes': null,
                                      }),
                                    ),
                            child: const Text('Crear borrador'),
                          ),
                      ] else ...[
                        Row(
                          children: [
                            Chip(
                              label: Text(published ? 'PUBLICADA' : 'BORRADOR'),
                            ),
                            const Spacer(),
                            if (player) const Text('Solo lectura'),
                          ],
                        ),
                        if (!player && !published) ...[
                          TextField(
                            controller: notes,
                            maxLength: 1000,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Observaciones',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          OutlinedButton(
                            onPressed:
                                busy
                                    ? null
                                    : () => mutate(
                                      () => api.update(p['id'] as int, {
                                        'version': p['version'],
                                        'notes':
                                            notes.text.trim().isEmpty
                                                ? null
                                                : notes.text.trim(),
                                      }),
                                    ),
                            child: const Text('Guardar borrador'),
                          ),
                          FilledButton.icon(
                            onPressed: busy ? null : () => editSession(),
                            icon: const Icon(Icons.add),
                            label: const Text('Agregar sesión'),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Text(
                          'AGENDA DE LA SEMANA · ${sessions.length} SESIONES',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        for (
                          var day = start;
                          !day.isAfter(end);
                          day = day.add(const Duration(days: 1))
                        ) ...[
                          const SizedBox(height: 8),
                          Text(
                            DateFormat(
                              'EEEE d MMM',
                              'es',
                            ).format(day).toUpperCase(),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xff286f15),
                            ),
                          ),
                          ...sessions
                              .where((s) => s['date'] == _day(day))
                              .map(
                                (s) => Card(
                                  child: ListTile(
                                    onTap:
                                        !player && !published && !busy
                                            ? () => editSession(s)
                                            : null,
                                    leading: Icon(
                                      s['type'] == 'PARTIDO'
                                          ? Icons.sports_soccer
                                          : s['type'] == 'DESCANSO'
                                          ? Icons.hotel_outlined
                                          : Icons.directions_run,
                                      color: const Color(0xffd94929),
                                    ),
                                    title: Text(
                                      '${s['title'] ?? s['type']}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    subtitle: Text(
                                      [
                                            s['status'],
                                            s['location'],
                                            s['arrival_time'] == null
                                                ? null
                                                : 'Llegada ${s['arrival_time']}',
                                            s['start_time'] == null
                                                ? null
                                                : 'Inicio ${s['start_time']}',
                                            s['load_level'] == null
                                                ? null
                                                : 'Carga ${s['load_level']}/5',
                                          ]
                                          .where(
                                            (e) => e != null && '$e'.isNotEmpty,
                                          )
                                          .join(' · '),
                                    ),
                                    trailing:
                                        !player && !published
                                            ? const Icon(Icons.edit_outlined)
                                            : null,
                                  ),
                                ),
                              ),
                        ],
                        const SizedBox(height: 16),
                        if (!player)
                          FilledButton(
                            onPressed:
                                busy || (!published && sessions.isEmpty)
                                    ? null
                                    : () async {
                                      final yes = await confirm(
                                        published
                                            ? '¿Volver a borrador?'
                                            : '¿Publicar planificación semanal?',
                                        published
                                            ? 'La semana dejará de ser visible para los jugadores.'
                                            : 'Se publicará la planificación de ${_label(start)} a ${_label(end)}. ${sessions.length} sesiones programadas.',
                                        published
                                            ? 'Volver a borrador'
                                            : 'Sí, publicar semana',
                                      );
                                      if (yes && mounted) {
                                        await mutate(
                                          () => api.transition(
                                            p['id'] as int,
                                            p['version'] as int,
                                            publish: !published,
                                          ),
                                        );
                                      }
                                    },
                            child: Text(
                              published
                                  ? 'Volver a borrador'
                                  : 'Publicar semana',
                            ),
                          ),
                      ],
                      if (busy)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                    ],
                  ),
                ),
      ),
    );
  }
}

class _SessionEditor extends StatefulWidget {
  const _SessionEditor({required this.planning, this.session});
  final Map<String, dynamic> planning;
  final Map<String, dynamic>? session;
  @override
  State<_SessionEditor> createState() => _SessionEditorState();
}

class _SessionEditorState extends State<_SessionEditor> {
  final form = GlobalKey<FormState>();
  late final TextEditingController title, location, notes;
  late DateTime date;
  late String type, status;
  String? work, arrival, start, end;
  int? load;
  Map<String, dynamic> get source => widget.session ?? {};
  @override
  void initState() {
    super.initState();
    title = TextEditingController(text: source['title']?.toString() ?? '');
    location = TextEditingController(
      text: source['location']?.toString() ?? '',
    );
    notes = TextEditingController(text: source['notes']?.toString() ?? '');
    date = DateTime.parse(
      (source['date'] ?? widget.planning['week_start']) as String,
    );
    type = source['type']?.toString() ?? 'ENTRENAMIENTO';
    status = source['status']?.toString() ?? 'CONFIRMADA';
    work = source['physical_work']?.toString();
    load = source['load_level'] as int?;
    arrival = source['arrival_time']?.toString().substring(0, 5);
    start = source['start_time']?.toString().substring(0, 5);
    end = source['end_time']?.toString().substring(0, 5);
  }

  @override
  void dispose() {
    title.dispose();
    location.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> pickTime(String field) async {
    final old = switch (field) {
      'arrival' => arrival,
      'start' => start,
      _ => end,
    };
    final parts = old?.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime:
          parts == null
              ? const TimeOfDay(hour: 8, minute: 0)
              : TimeOfDay(
                hour: int.parse(parts[0]),
                minute: int.parse(parts[1]),
              ),
    );
    if (picked == null) return;
    final value =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (field == 'arrival') {
        arrival = value;
      } else if (field == 'start') {
        start = value;
      } else {
        end = value;
      }
    });
  }

  void save() {
    if (!form.currentState!.validate()) return;
    if ((start != null && end != null && start!.compareTo(end!) >= 0) ||
        (arrival != null && start != null && arrival!.compareTo(start!) > 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Revisa el orden de las horas de llegada, inicio y fin.',
          ),
        ),
      );
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      'date': _day(date),
      'type': type,
      'title': title.text.trim(),
      'location': location.text.trim().isEmpty ? null : location.text.trim(),
      'arrival_time': arrival,
      'start_time': start,
      'end_time': end,
      'physical_work': work,
      'load_level': load,
      'status': status,
      'notes': notes.text.trim().isEmpty ? null : notes.text.trim(),
      'match_id': source['match_id'],
    });
  }

  Widget timeTile(String label, String field, String? value) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(value ?? 'Sin definir'),
    onTap: () => pickTime(field),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (value != null)
          IconButton(
            tooltip: 'Quitar hora',
            icon: const Icon(Icons.clear),
            onPressed:
                () => setState(() {
                  if (field == 'arrival') {
                    arrival = null;
                  } else if (field == 'start') {
                    start = null;
                  } else {
                    end = null;
                  }
                }),
          ),
        const Icon(Icons.access_time),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xfff9f5ed),
    appBar: AppBar(
      title: Text(widget.session == null ? 'Crear sesión' : 'Editar sesión'),
      backgroundColor: const Color(0xffd94929),
      foregroundColor: Colors.white,
    ),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            initialValue: type,
            decoration: const InputDecoration(labelText: 'Tipo de día'),
            items:
                const ['ENTRENAMIENTO', 'PARTIDO', 'DESCANSO', 'OTRO']
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                    .toList(),
            onChanged: (v) => setState(() => type = v!),
          ),
          TextFormField(
            controller: title,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Título'),
            validator:
                (v) => (v ?? '').trim().isEmpty ? 'Ingresa un título' : null,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Día y fecha'),
            subtitle: Text(_label(date)),
            trailing: const Icon(Icons.calendar_today),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: date,
                firstDate: DateTime.parse(
                  widget.planning['week_start'] as String,
                ),
                lastDate: DateTime.parse(widget.planning['week_end'] as String),
              );
              if (picked != null) setState(() => date = picked);
            },
          ),
          TextFormField(
            controller: location,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Lugar / cancha'),
          ),
          timeTile('Hora de llegada', 'arrival', arrival),
          timeTile('Hora de inicio', 'start', start),
          timeTile('Hora de fin', 'end', end),
          DropdownButtonFormField<String>(
            initialValue: status,
            decoration: const InputDecoration(labelText: 'Estado'),
            items:
                const ['CONFIRMADA', 'POR_CONFIRMAR', 'CANCELADA']
                    .map(
                      (e) => DropdownMenuItem(
                        value: e,
                        child: Text(e.replaceAll('_', ' ')),
                      ),
                    )
                    .toList(),
            onChanged: (v) => setState(() => status = v!),
          ),
          const SizedBox(height: 20),
          const Text(
            'TRABAJO FÍSICO',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Sin definir'),
                selected: work == null,
                onSelected: (_) => setState(() => work = null),
              ),
              ...['ACTIVACION', 'TENSION', 'DURACION', 'VELOCIDAD'].map(
                (e) => ChoiceChip(
                  label: Text(e),
                  selected: work == e,
                  onSelected: (_) => setState(() => work = e),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'NIVEL DE CARGA · ${load == null ? 'SIN DEFINIR' : '$load / 5'}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Sin definir'),
                selected: load == null,
                onSelected: (_) => setState(() => load = null),
              ),
              ...List.generate(
                5,
                (i) => ChoiceChip(
                  label: Text('${i + 1}'),
                  selected: load == i + 1,
                  onSelected: (_) => setState(() => load = i + 1),
                ),
              ),
            ],
          ),
          TextFormField(
            controller: notes,
            maxLength: 1000,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Notas'),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: save, child: const Text('Guardar cambios')),
          if (widget.session != null)
            TextButton.icon(
              onPressed:
                  () => Navigator.pop(context, <String, dynamic>{
                    '_delete': true,
                  }),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Eliminar sesión'),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
            ),
        ],
      ),
    ),
  );
}
