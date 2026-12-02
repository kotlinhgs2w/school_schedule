import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:flutter/material.dart';

const _adminUid = 'mEDrbVl2fPbdDT7gC9uVOtIF7nV2';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const SchoolScheduleApp());
}

const _weekdays = <String>[
  'Пн',
  'Вт',
  'Ср',
  'Чт',
  'Пт',
  'Сб',
  'Вс',
];

class Lesson {
  Lesson({this.subject = '', this.room = ''});

  String subject;
  String room;

  Map<String, dynamic> toJson() => {'subject': subject, 'room': room};

  factory Lesson.fromJson(Map<String, dynamic> json) => Lesson(
        subject: json['subject'] as String? ?? '',
        room: json['room'] as String? ?? '',
      );
}

class SchoolScheduleApp extends StatelessWidget {
  const SchoolScheduleApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF8A7CFF);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Школьное расписание',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF101226),
        fontFamily: 'Roboto',
      ),
      home: const TimetablePage(),
    );
  }
}

class TimetablePage extends StatefulWidget {
  const TimetablePage({super.key});

  @override
  State<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends State<TimetablePage> {
  final Map<String, Map<int, List<Lesson>>> _schedules = {
    '8А': {
      for (var day = 0; day < 7; day++)
        day: day == 0
            ? [
                Lesson(subject: 'Русский'),
                Lesson(subject: 'География'),
                Lesson(subject: 'Ров'),
                Lesson(subject: 'Литература'),
                Lesson(subject: 'ОБЗР'),
              ]
            : <Lesson>[],
    },
    '8Б': {
      for (var day = 0; day < 7; day++)
        day: day == 0
            ? [
                Lesson(subject: 'Русский'),
                Lesson(subject: 'ОБЗР'),
                Lesson(subject: 'География'),
                Lesson(subject: 'Ров'),
              ]
            : <Lesson>[],
    },
    '8В': {
      for (var day = 0; day < 7; day++)
        day: day == 0
            ? [
                Lesson(subject: 'География'),
                Lesson(subject: 'Ров'),
                Lesson(subject: 'Физкультура'),
                Lesson(subject: 'ОБЗР'),
              ]
            : <Lesson>[],
    },
  };

  String _selectedClass = '8А';
  int _selectedDay = 0;
  bool _isLoading = true;
  Timer? _cloudRefreshTimer;

  @override
  void initState() {
    super.initState();
    _loadSchedules();
  }

  @override
  void dispose() {
    _cloudRefreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadSchedules() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('school_schedules_v1');
    if (saved != null) {
      try {
        final decoded = jsonDecode(saved) as Map<String, dynamic>;
        _schedules
          ..clear()
          ..addAll(decoded.map((className, days) {
            final dayMap = days as Map<String, dynamic>;
            return MapEntry(
              className,
              {
                for (var day = 0; day < 7; day++)
                  day: ((dayMap['$day'] as List<dynamic>?) ?? [])
                      .map((item) => Lesson.fromJson(
                          Map<String, dynamic>.from(item as Map)))
                      .toList(),
              },
            );
          }));
        if (_schedules.isEmpty) _restoreDefaults();
        if (!_schedules.containsKey(_selectedClass)) {
          _selectedClass = _schedules.keys.first;
        }
      } catch (_) {
        _restoreDefaults();
      }
    }
    await _refreshFromCloud(showErrors: false);
    if (mounted) {
      setState(() => _isLoading = false);
      _cloudRefreshTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _refreshFromCloud(showErrors: false),
      );
    }
  }

  Future<void> _refreshFromCloud({required bool showErrors}) async {
    try {
      if (!mounted || (ModalRoute.of(context)?.isCurrent == false)) return;
      final snapshot = await FirebaseFirestore.instance
          .collection('schedule_state')
          .doc('main')
          .get();
      final raw = snapshot.data()?['data'];
      if (raw is Map && raw.isNotEmpty && mounted) {
        final decoded = Map<String, dynamic>.from(raw);
        final updated = <String, Map<int, List<Lesson>>>{};
        for (final entry in decoded.entries) {
          final dayMap = Map<String, dynamic>.from(entry.value as Map);
          updated[entry.key] = {
            for (var day = 0; day < 7; day++)
              day: ((dayMap['$day'] as List<dynamic>?) ?? [])
                  .map((item) => Lesson.fromJson(
                      Map<String, dynamic>.from(item as Map)))
                  .toList(),
          };
        }
        if (updated.isNotEmpty) {
          setState(() {
            _schedules
              ..clear()
              ..addAll(updated);
            if (!_schedules.containsKey(_selectedClass)) {
              _selectedClass = _schedules.keys.first;
            }
          });
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('school_schedules_v1', jsonEncode(decoded));
        }
      }
    } catch (error) {
      if (showErrors && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось обновить расписание: $error')),
        );
      }
    }
  }

  void _restoreDefaults() {
    _schedules.addAll({
      '8А': {
        for (var day = 0; day < 7; day++)
          day: day == 0
              ? [Lesson(subject: 'Русский'), Lesson(subject: 'География'),
                  Lesson(subject: 'Ров'), Lesson(subject: 'Литература'),
                  Lesson(subject: 'ОБЗР')]
              : <Lesson>[],
      },
      '8Б': {
        for (var day = 0; day < 7; day++)
          day: day == 0
              ? [Lesson(subject: 'Русский'), Lesson(subject: 'ОБЗР'),
                  Lesson(subject: 'География'), Lesson(subject: 'Ров')]
              : <Lesson>[],
      },
      '8В': {
        for (var day = 0; day < 7; day++)
          day: day == 0
              ? [Lesson(subject: 'География'), Lesson(subject: 'Ров'),
                  Lesson(subject: 'Физкультура'), Lesson(subject: 'ОБЗР')]
              : <Lesson>[],
      },
    });
  }

  Future<void> _saveSchedules() async {
    final prefs = await SharedPreferences.getInstance();
    final data = {
      for (final entry in _schedules.entries)
        entry.key: {
          for (var day = 0; day < 7; day++)
            '$day': (entry.value[day] ?? <Lesson>[])
                .map((lesson) => lesson.toJson()).toList(),
        },
    };
    await prefs.setString('school_schedules_v1', jsonEncode(data));
    try {
      if (FirebaseAuth.instance.currentUser?.uid != _adminUid) {
        throw StateError('Войдите в аккаунт администратора для облачного сохранения');
      }
      await FirebaseFirestore.instance
          .collection('schedule_state')
          .doc('main')
          .set({
        'data': data,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Сохранено только на этом телефоне: $error'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final lessons = _schedules[_selectedClass]?[_selectedDay] ?? <Lesson>[];
    return Scaffold(
      body: Stack(
        children: [
          const _BackgroundGlow(),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 14, 18, 8),
                  child: Row(
                    children: [
                      Container(
                        height: 46,
                        width: 46,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF9D8BFF), Color(0xFF5CCBFF)],
                          ),
                        ),
                        child: const Icon(Icons.auto_awesome_rounded,
                            color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SCHOOL SPACE',
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 2.2,
                                color: Color(0xFFB7B8D3),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Расписание',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Панель администратора',
                        onPressed: _openAdmin,
                        icon: const Icon(Icons.tune_rounded),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 10),
                  child: _GlassPanel(
                    padding: const EdgeInsets.all(17),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ТВОЙ КЛАСС',
                          style: TextStyle(
                            color: Color(0xFFB8B8D3),
                            fontSize: 10,
                            letterSpacing: 1.8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedClass,
                            isExpanded: true,
                            dropdownColor: const Color(0xFF282A49),
                            icon: const Icon(Icons.keyboard_arrow_down_rounded),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                            ),
                            items: _schedules.keys
                                .map(
                                  (name) => DropdownMenuItem(
                                    value: name,
                                    child: Text(name),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _selectedClass = value);
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Выбери день и посмотри свои уроки',
                          style: TextStyle(color: Color(0xFFB8B8D3)),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  height: 58,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    scrollDirection: Axis.horizontal,
                    itemCount: _weekdays.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final selected = _selectedDay == index;
                      return ChoiceChip(
                        label: Text(_weekdays[index]),
                        selected: selected,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _selectedDay = index),
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : const Color(0xFFC1C2D9),
                          fontWeight: FontWeight.w700,
                        ),
                        selectedColor: const Color(0xFF7667E9),
                        backgroundColor: const Color(0x552B2D4D),
                        side: BorderSide(
                          color: selected
                              ? const Color(0xFFB4A9FF)
                              : Colors.white.withOpacity(0.10),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(23, 12, 23, 12),
                  child: Row(
                    children: [
                      Text(
                        _weekdayFull(_selectedDay),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${lessons.length} уроков',
                        style: const TextStyle(color: Color(0xFFB8B8D3)),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: lessons.isEmpty
                      ? _EmptyDay(
                          onAdmin: _openAdmin,
                          className: _selectedClass,
                          dayName: _weekdayFull(_selectedDay),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
                          itemCount: lessons.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 11),
                          itemBuilder: (context, index) {
                            final lesson = lessons[index];
                            return _LessonCard(
                              number: index + 1,
                              lesson: lesson,
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _weekdayFull(int day) => const [
        'Понедельник',
        'Вторник',
        'Среда',
        'Четверг',
        'Пятница',
        'Суббота',
        'Воскресенье',
      ][day];

  Future<void> _openAdmin() async {
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    final credentials = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Вход администратора'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailController,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Электронная почта'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Пароль'),
              onSubmitted: (_) => Navigator.pop(dialogContext, {
                'email': emailController.text.trim(),
                'password': passwordController.text,
              }),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, {
              'email': emailController.text.trim(),
              'password': passwordController.text,
            }),
            child: const Text('Войти'),
          ),
        ],
      ),
    );
    emailController.dispose();
    passwordController.dispose();
    if (!mounted || credentials == null) return;

    try {
      final result = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: credentials['email']!,
        password: credentials['password']!,
      );
      if (result.user?.uid != _adminUid) {
        await FirebaseAuth.instance.signOut();
        throw StateError('У этой учётной записи нет прав администратора');
      }
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AdminPage(
            schedules: _schedules,
            onChanged: () {
              setState(() {});
              _saveSchedules();
            },
          ),
        ),
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось войти: ${error.message ?? error.code}')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Доступ запрещён: $error')),
      );
    }
  }
}

class _BackgroundGlow extends StatelessWidget {
  const _BackgroundGlow();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF20234A),
              Color(0xFF111327),
              Color(0xFF171A36),
            ],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -110,
              right: -80,
              child: _GlowOrb(color: Color(0xFF7967E9), size: 260),
            ),
            Positioned(
              top: 320,
              left: -150,
              child: _GlowOrb(color: Color(0xFF287FB5), size: 260),
            ),
            Positioned(
              bottom: -180,
              right: -80,
              child: _GlowOrb(color: Color(0xFF5947A7), size: 300),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 75, sigmaY: 75),
      child: Container(
        height: size,
        width: size,
        decoration: BoxDecoration(
          color: color.withOpacity(0.35),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _GlassPanel extends StatelessWidget {
  const _GlassPanel({required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          width: double.infinity,
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.075),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.15)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({required this.number, required this.lesson});

  final int number;
  final Lesson lesson;

  @override
  Widget build(BuildContext context) {
    return _GlassPanel(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      child: Row(
        children: [
          Container(
            height: 45,
            width: 45,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              color: const Color(0xFF8B7BFF).withOpacity(0.22),
              border: Border.all(color: const Color(0xFFB8ACFF).withOpacity(0.3)),
            ),
            child: Text(
              '$number',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lesson.subject.isEmpty ? 'Предмет не указан' : lesson.subject,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
                const SizedBox(height: 5),
                Text(
                  lesson.room.isEmpty ? 'Кабинет не указан' : 'Кабинет ${lesson.room}',
                  style: const TextStyle(color: Color(0xFFBFC0D8), fontSize: 12),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Color(0xFFBFC0D8)),
        ],
      ),
    );
  }
}

class _EmptyDay extends StatelessWidget {
  const _EmptyDay({
    required this.onAdmin,
    required this.className,
    required this.dayName,
  });

  final VoidCallback onAdmin;
  final String className;
  final String dayName;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 10, 28, 35),
        child: _GlassPanel(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 66,
                width: 66,
                decoration: BoxDecoration(
                  color: const Color(0xFF8B7BFF).withOpacity(0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.event_note_rounded, size: 31),
              ),
              const SizedBox(height: 16),
              const Text(
                'Пока нет расписания',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Для класса $className на день «$dayName» уроки ещё не добавлены.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFBFC0D8), height: 1.45),
              ),
              const SizedBox(height: 18),
              FilledButton.tonalIcon(
                onPressed: onAdmin,
                icon: const Icon(Icons.edit_calendar_rounded),
                label: const Text('Добавить расписание'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdminPage extends StatefulWidget {
  const AdminPage({
    super.key,
    required this.schedules,
    required this.onChanged,
  });

  final Map<String, Map<int, List<Lesson>>> schedules;
  final VoidCallback onChanged;

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  late String _className;
  int _day = 0;

  @override
  void initState() {
    super.initState();
    _className = widget.schedules.keys.first;
  }

  @override
  Widget build(BuildContext context) {
    final lessons = widget.schedules[_className]![_day]!;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Панель администратора'),
        backgroundColor: Colors.transparent,
      ),
      body: Stack(
        children: [
          const _BackgroundGlow(),
          ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
            children: [
              _GlassPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'УПРАВЛЕНИЕ КЛАССАМИ',
                      style: TextStyle(
                        color: Color(0xFFBFC0D8),
                        fontSize: 10,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _className,
                      dropdownColor: const Color(0xFF282A49),
                      decoration: const InputDecoration(
                        labelText: 'Выбери класс',
                        border: OutlineInputBorder(),
                      ),
                      items: widget.schedules.keys
                          .map((name) => DropdownMenuItem(
                                value: name,
                                child: Text(name),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => _className = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _addClass,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Добавить класс'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'РАСПИСАНИЕ',
                style: TextStyle(
                  color: Color(0xFFBFC0D8),
                  fontSize: 10,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                value: _day,
                dropdownColor: const Color(0xFF282A49),
                decoration: const InputDecoration(
                  labelText: 'День недели',
                  border: OutlineInputBorder(),
                ),
                items: List.generate(
                  7,
                  (index) => DropdownMenuItem(
                    value: index,
                    child: Text(_weekday(index)),
                  ),
                ),
                onChanged: (value) {
                  if (value != null) setState(() => _day = value);
                },
              ),
              const SizedBox(height: 14),
              ...List.generate(
                lessons.length,
                (index) => Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _GlassPanel(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: const Color(0xFF7667E9),
                          child: Text('${index + 1}'),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            lessons[index].subject.isEmpty
                                ? 'Новый урок'
                                : lessons[index].subject,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Изменить предмет и кабинет',
                          onPressed: () => _editLesson(index),
                          icon: const Icon(Icons.edit_rounded),
                        ),
                        IconButton(
                          tooltip: 'Удалить урок',
                          onPressed: () {
                            setState(() => lessons.removeAt(index));
                            widget.onChanged();
                          },
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  setState(() => lessons.add(Lesson()));
                  widget.onChanged();
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('Добавить урок'),
              ),
              const SizedBox(height: 18),
              const _GlassPanel(
                child: Text(
                  'Изменения сохраняются локально и синхронизируются через Firebase Firestore. Для облачного сохранения требуется вход в аккаунт администратора.',
                  style: TextStyle(color: Color(0xFFCFD0E3), height: 1.45),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _weekday(int day) => const [
        'Понедельник',
        'Вторник',
        'Среда',
        'Четверг',
        'Пятница',
        'Суббота',
        'Воскресенье',
      ][day];

  Future<void> _addClass() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Новый класс'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(hintText: 'Например, 9А'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Добавить'),
          ),
        ],
      ),
    );
    final normalized = name?.toUpperCase().replaceAll(' ', '');
    if (normalized == null || normalized.isEmpty) return;
    if (widget.schedules.containsKey(normalized)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Такой класс уже существует')),
      );
      return;
    }
    setState(() {
      widget.schedules[normalized] = {
        for (var day = 0; day < 7; day++) day: <Lesson>[],
      };
      _className = normalized;
    });
    widget.onChanged();
  }

  Future<void> _editLesson(int index) async {
    final lesson = widget.schedules[_className]![_day]![index];
    final subjectController = TextEditingController(text: lesson.subject);
    final roomController = TextEditingController(text: lesson.room);
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Урок ${index + 1}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: subjectController,
              decoration: const InputDecoration(
                labelText: 'Предмет',
                hintText: 'Например, математика',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: roomController,
              decoration: const InputDecoration(
                labelText: 'Кабинет',
                hintText: 'Например, 204',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    if (result == true) {
      setState(() {
        lesson.subject = subjectController.text.trim();
        lesson.room = roomController.text.trim();
      });
      widget.onChanged();
    }
  }
}
