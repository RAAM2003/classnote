import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'vault_storage_stub.dart' if (dart.library.html) 'vault_storage_web.dart'
    as platform_store;

void main() => runApp(const ClassNoteApp());

const ink = Color(0xFF173B36);
const mint = Color(0xFFE5F3EC);
const paper = Color(0xFFF7F8F4);
const teal = Color(0xFF227C69);
const pdfInk = PdfColor(0.09, 0.23, 0.21);
const pdfMint = PdfColor(0.898, 0.953, 0.925);
const pdfSurface = PdfColor(0.949, 0.961, 0.949);
const labelStyle = TextStyle(
    fontSize: 11,
    letterSpacing: 1.2,
    fontWeight: FontWeight.w800,
    color: Color(0xFF687873));

class ClassNoteApp extends StatelessWidget {
  const ClassNoteApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ClassNote',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
            useMaterial3: true,
            scaffoldBackgroundColor: paper,
            colorScheme: ColorScheme.fromSeed(seedColor: teal, surface: paper),
            fontFamily: 'Roboto',
            inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 15))),
        home: const Gate(),
      );
}

class Vault {
  static const filename = 'classnote_vault.cnv';
  static Future<String?> read() => platform_store.readVault(filename);
  static Future<void> write(String value) =>
      platform_store.writeVault(filename, value);
  static Future<void> writeDailyReport(String date, String value) =>
      platform_store.writeDailyReport(date, value);
}

class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  String? envelope;
  bool loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    envelope = await Vault.read();
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => loading
      ? const Scaffold(body: Center(child: CircularProgressIndicator()))
      : AuthPage(
          envelope: envelope,
          onUnlock: (data, pass) async {
            await Navigator.of(context).pushReplacement(MaterialPageRoute(
                builder: (_) => Dashboard(data: data, password: pass)));
          });
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.envelope, required this.onUnlock});
  final String? envelope;
  final Future<void> Function(Map<String, dynamic>, String) onUnlock;
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final name = TextEditingController(),
      password = TextEditingController(),
      confirm = TextEditingController();
  bool busy = false, show = false;
  String? error;
  bool get creating => widget.envelope == null;
  Future<SecretKey> _derive(String p, List<int> salt) =>
      Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 210000, bits: 256)
          .deriveKey(secretKey: SecretKey(utf8.encode(p)), nonce: salt);
  Future<void> _submit() async {
    final p = password.text;
    if (creating && name.text.trim().isEmpty) {
      setState(() => error = 'Enter your teacher name.');
      return;
    }
    if (p.length < 8) {
      setState(() => error = 'Use a password with at least 8 characters.');
      return;
    }
    if (creating && p != confirm.text) {
      setState(() => error = 'Those passwords do not match.');
      return;
    }
    setState(() => busy = true);
    try {
      Map<String, dynamic> data;
      final salt = creating
          ? List<int>.generate(16, (_) => Random.secure().nextInt(256))
          : base64Decode(jsonDecode(widget.envelope!)['salt']);
      final key = await _derive(p, salt);
      if (creating) {
        data = {
          'teacher': name.text.trim(),
          'classroom': null,
          'attendance': {},
          'history': []
        };
        await Vault.write(await _seal(data, key, salt));
      } else {
        data = await _open(widget.envelope!, key);
      }
      if (mounted) await widget.onUnlock(data, p);
    } catch (_) {
      if (mounted)
        setState(() =>
            error = 'Could not unlock. Check your password and try again.');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return Scaffold(
        body: SafeArea(
            child: Center(
                child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                      color: mint,
                                      borderRadius: BorderRadius.circular(18)),
                                  child: const Icon(Icons.auto_stories_rounded,
                                      color: teal, size: 29)),
                              const SizedBox(height: 34),
                              Text(
                                  creating
                                      ? 'A calmer way to\nstart the school day'
                                      : 'Welcome back,',
                                  style: TextStyle(
                                      fontSize: w < 380 ? 32 : 38,
                                      height: 1.13,
                                      fontWeight: FontWeight.w800,
                                      color: ink,
                                      letterSpacing: -1.2)),
                              const SizedBox(height: 12),
                              Text(
                                  creating
                                      ? 'Your class, attendance, and notes stay in your private vault.'
                                      : 'Sign in to open your private ClassNote vault.',
                                  style: const TextStyle(
                                      color: Color(0xFF6C7B76),
                                      fontSize: 15,
                                      height: 1.5)),
                              const SizedBox(height: 30),
                              if (creating) ...[
                                const Text('TEACHER NAME', style: labelStyle),
                                const SizedBox(height: 8),
                                TextField(
                                    controller: name,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    decoration: const InputDecoration(
                                        hintText: 'e.g. Riya Sharma',
                                        prefixIcon:
                                            Icon(Icons.person_outline))),
                                const SizedBox(height: 18)
                              ],
                              const Text('PASSWORD', style: labelStyle),
                              const SizedBox(height: 8),
                              TextField(
                                  controller: password,
                                  obscureText: !show,
                                  decoration: InputDecoration(
                                      hintText: creating
                                          ? 'At least 8 characters'
                                          : 'Your password',
                                      prefixIcon:
                                          const Icon(Icons.lock_outline),
                                      suffixIcon: IconButton(
                                          onPressed: () =>
                                              setState(() => show = !show),
                                          icon: Icon(show
                                              ? Icons.visibility_off
                                              : Icons.visibility)))),
                              if (creating) ...[
                                const SizedBox(height: 18),
                                const Text('CONFIRM PASSWORD',
                                    style: labelStyle),
                                const SizedBox(height: 8),
                                TextField(
                                    controller: confirm,
                                    obscureText: true,
                                    onSubmitted: (_) => _submit(),
                                    decoration: const InputDecoration(
                                        hintText: 'Enter it once more',
                                        prefixIcon:
                                            Icon(Icons.verified_user_outlined)))
                              ],
                              if (error != null)
                                Padding(
                                    padding: const EdgeInsets.only(top: 14),
                                    child: Text(error!,
                                        style: const TextStyle(
                                            color: Colors.red))),
                              const SizedBox(height: 24),
                              SizedBox(
                                  width: double.infinity,
                                  height: 54,
                                  child: FilledButton(
                                      onPressed: busy ? null : _submit,
                                      style: FilledButton.styleFrom(
                                          backgroundColor: ink,
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(16))),
                                      child: busy
                                          ? const SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Colors.white))
                                          : Text(
                                              creating
                                                  ? 'Create my private account'
                                                  : 'Unlock ClassNote',
                                              style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight:
                                                      FontWeight.w700)))),
                              const SizedBox(height: 20),
                              Center(
                                  child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                    const Icon(Icons.shield_outlined,
                                        size: 16, color: teal),
                                    const SizedBox(width: 7),
                                    Text(
                                        creating
                                            ? 'Encrypted on this device'
                                            : 'Your data stays on this device',
                                        style: const TextStyle(
                                            color: teal,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13))
                                  ])),
                            ]))))));
  }
}

Future<String> _seal(
    Map<String, dynamic> data, SecretKey key, List<int> salt) async {
  return _sealText(jsonEncode(data), key, salt);
}

Future<String> _sealText(String text, SecretKey key, List<int> salt) async {
  final box =
      await AesGcm.with256bits().encrypt(utf8.encode(text), secretKey: key);
  return jsonEncode({
    'v': 1,
    'salt': base64Encode(salt),
    'nonce': base64Encode(box.nonce),
    'mac': base64Encode(box.mac.bytes),
    'cipher': base64Encode(box.cipherText)
  });
}

Future<Map<String, dynamic>> _open(String envelope, SecretKey key) async {
  return Map<String, dynamic>.from(jsonDecode(await _openText(envelope, key)));
}

Future<String> _openText(String envelope, SecretKey key) async {
  final e = jsonDecode(envelope) as Map<String, dynamic>;
  final box = SecretBox(base64Decode(e['cipher']),
      nonce: base64Decode(e['nonce']), mac: Mac(base64Decode(e['mac'])));
  return utf8.decode(await AesGcm.with256bits().decrypt(box, secretKey: key));
}

class Dashboard extends StatefulWidget {
  const Dashboard({super.key, required this.data, required this.password});
  final Map<String, dynamic> data;
  final String password;

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  late Map<String, dynamic> data;
  DateTime selectedDate = DateUtils.dateOnly(DateTime.now());
  final Map<String, Map<String, dynamic>> draft = {};
  int tab = 0;
  String query = '';
  String period = 'Daily';
  DateTimeRange? customRange;
  bool dirty = false;
  bool attendanceDirty = false;
  bool saving = false;

  Map<String, dynamic>? get classroom {
    final value = data['classroom'];
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return value.cast<String, dynamic>();
    return null;
  }

  List<Map<String, dynamic>> get students =>
      List<Map<String, dynamic>>.from(classroom?['students'] ?? const []);

  String get selectedDayKey => DateFormat('yyyy-MM-dd').format(selectedDate);

  Map<String, dynamic> get savedReports {
    final value = data['attendance'];
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return value.cast<String, dynamic>();
    return <String, dynamic>{};
  }

  @override
  void initState() {
    super.initState();
    data = widget.data;
    _migrateLegacyData();
    _loadDraft();
  }

  void _migrateLegacyData() {
    if (data.containsKey('classroom')) return;
    final oldClasses =
        List<Map<String, dynamic>>.from(data['classes'] ?? const []);
    final oldAttendance =
        Map<String, dynamic>.from(data['attendance'] ?? const {});
    data.remove('classes');
    if (oldClasses.isEmpty) {
      data['classroom'] = null;
      data['attendance'] = <String, dynamic>{};
      dirty = true;
      return;
    }

    final old = oldClasses.first;
    final oldStudents =
        List<Map<String, dynamic>>.from(old['students'] ?? const []);
    final isSeedClass = old['id'] == 'lkg-a' &&
        oldStudents.length == 5 &&
        oldStudents
            .map((s) => s['id'])
            .toSet()
            .containsAll({'s1', 's2', 's3', 's4', 's5'});
    if (isSeedClass) {
      data['classroom'] = null;
      data['attendance'] = <String, dynamic>{};
    } else {
      final id = (old['id'] ?? 'class-${DateTime.now().microsecondsSinceEpoch}')
          .toString();
      data['classroom'] = {
        'id': id,
        'name': (old['name'] ?? '').toString(),
        'students': oldStudents
            .map((s) => {
                  'id': s['id'].toString(),
                  'name': s['name'].toString(),
                })
            .toList(),
      };
      final reports = <String, dynamic>{};
      for (final entry in oldAttendance.entries) {
        if (entry.value is! Map) continue;
        final perStudent = Map<String, dynamic>.from(entry.value as Map);
        reports[entry.key] = {
          'date': entry.key,
          'weekday': DateFormat('EEEE').format(DateTime.parse(entry.key)),
          'classId': id,
          'className': old['name'] ?? '',
          'teacher': data['teacher'] ?? '',
          'students': oldStudents.map((s) {
            final mark =
                Map<String, dynamic>.from(perStudent[s['id']] ?? const {});
            return {
              'id': s['id'],
              'name': s['name'],
              'status': mark['state'] ?? 'present',
              'arrival': mark['in'],
              'pickup': mark['out'],
            };
          }).toList(),
        };
      }
      data['attendance'] = reports;
    }
    data['history'] = List<dynamic>.from(data['history'] ?? const []);
    dirty = true;
  }

  void _loadDraft() {
    draft.clear();
    attendanceDirty = false;
    final saved = savedReports[selectedDayKey];
    final savedStudents = saved is Map
        ? List<Map<String, dynamic>>.from(saved['students'] ?? const [])
        : <Map<String, dynamic>>[];
    for (final student in students) {
      Map<String, dynamic>? prior;
      for (final row in savedStudents) {
        if (row['id'] == student['id']) {
          prior = row;
          break;
        }
      }
      draft[student['id'].toString()] = prior == null
          ? {'status': 'present', 'arrival': null, 'pickup': null}
          : {
              'status': prior['status'] ?? 'present',
              'arrival': prior['arrival'],
              'pickup': prior['pickup'],
            };
    }
  }

  Map<String, dynamic> _markFor(String studentId) => Map<String, dynamic>.from(
      draft[studentId] ?? const {'status': 'present'});

  void _changeMark(String studentId, Map<String, dynamic> mark) {
    draft[studentId] = mark;
    dirty = true;
    attendanceDirty = true;
    setState(() {});
  }

  String _timeNow() => DateFormat('h:mm a').format(DateTime.now());

  void _setAbsent(Map<String, dynamic> student, bool absent) {
    final mark = _markFor(student['id'].toString());
    mark['status'] = absent ? 'absent' : 'present';
    if (absent) {
      mark['arrival'] = null;
      mark['pickup'] = null;
    }
    _changeMark(student['id'].toString(), mark);
  }

  void _recordArrival(Map<String, dynamic> student) {
    final mark = _markFor(student['id'].toString());
    if (mark['status'] == 'absent') return;
    mark['arrival'] = _timeNow();
    _changeMark(student['id'].toString(), mark);
  }

  void _recordPickup(Map<String, dynamic> student) {
    final mark = _markFor(student['id'].toString());
    if (mark['arrival'] == null || mark['status'] == 'absent') return;
    mark['pickup'] = _timeNow();
    _changeMark(student['id'].toString(), mark);
  }

  Future<void> _save({bool saveReport = false}) async {
    if (saving) return;
    if (saveReport && classroom != null && students.isEmpty) {
      _snack('Add the classroom students before saving its daily report.');
      return;
    }
    setState(() => saving = true);
    try {
      final envelope =
          jsonDecode((await Vault.read())!) as Map<String, dynamic>;
      final salt = base64Decode(envelope['salt']);
      final key = await Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: 210000,
        bits: 256,
      ).deriveKey(
          secretKey: SecretKey(utf8.encode(widget.password)), nonce: salt);

      Map<String, dynamic>? report;
      String? encryptedReport;
      if (classroom != null && saveReport) {
        final room = classroom!;
        report = {
          'date': selectedDayKey,
          'weekday': DateFormat('EEEE').format(selectedDate),
          'classId': room['id'],
          'className': room['name'],
          'teacher': data['teacher'],
          'students': students.map((student) {
            final mark = _markFor(student['id'].toString());
            return {
              'id': student['id'],
              'name': student['name'],
              'status': mark['status'] ?? 'present',
              'arrival': mark['arrival'],
              'pickup': mark['pickup'],
            };
          }).toList(),
        };
        encryptedReport = await _sealText(jsonEncode(report), key, salt);
      }

      if (report != null && encryptedReport != null) {
        await Vault.writeDailyReport(selectedDayKey, encryptedReport);
        savedReports[selectedDayKey] = report;
      }
      await Vault.write(await _seal(data, key, salt));
      dirty = false;
      attendanceDirty = false;
      if (mounted) {
        setState(() {});
        _snack(report == null
            ? 'Changes saved to your private vault.'
            : 'Whole-class report saved for $selectedDayKey.');
      }
    } catch (_) {
      if (mounted)
        _snack(
            'Could not save. Check that the device has storage space and try again.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  bool get _hasSavedSelectedDay => savedReports.containsKey(selectedDayKey);

  Future<bool> _saveBeforeLeavingDraft() async {
    if (!dirty) return true;
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Unsaved changes'),
        content: const Text(
            'Save the roster and this day’s whole-class report before continuing?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Stay here')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (save != true) return false;
    await _save(saveReport: attendanceDirty);
    return !dirty;
  }

  Future<void> _selectDate(DateTime date) async {
    if (!await _saveBeforeLeavingDraft() || !mounted) return;
    setState(() {
      selectedDate = DateUtils.dateOnly(date);
      _loadDraft();
    });
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2015),
      lastDate: DateTime(2100),
    );
    if (date != null) await _selectDate(date);
  }

  Future<void> _createClassroom() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Set up your classroom'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration:
              const InputDecoration(hintText: 'Class name, e.g. UKG Section A'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Create')),
        ],
      ),
    );
    if (result == null || result.trim().isEmpty) return;
    data['classroom'] = {
      'id': 'class-${DateTime.now().microsecondsSinceEpoch}',
      'name': result.trim(),
      'students': <Map<String, dynamic>>[],
    };
    dirty = true;
    attendanceDirty = true;
    setState(() {});
  }

  Future<void> _editClassroom() async {
    final room = classroom;
    if (room == null) return;
    final controller =
        TextEditingController(text: room['name']?.toString() ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit classroom name'),
        content: TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Save name')),
        ],
      ),
    );
    if (result == null || result.isEmpty) return;
    room['name'] = result;
    dirty = true;
    attendanceDirty = true;
    setState(() {});
  }

  Future<void> _addStudent() async {
    if (classroom == null) {
      await _createClassroom();
      if (classroom == null) return;
    }
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add a student'),
        content: TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'Student full name')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Add student')),
        ],
      ),
    );
    if (result == null || result.isEmpty) return;
    final room = classroom!;
    final roster = students;
    final id = 'student-${DateTime.now().microsecondsSinceEpoch}';
    roster.add({'id': id, 'name': result});
    room['students'] = roster;
    draft[id] = {'status': 'present', 'arrival': null, 'pickup': null};
    dirty = true;
    attendanceDirty = true;
    setState(() {});
  }

  Future<void> _editStudent(Map<String, dynamic> student) async {
    final controller =
        TextEditingController(text: student['name']?.toString() ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit student name'),
        content: TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Save name')),
        ],
      ),
    );
    if (result == null || result.isEmpty) return;
    student['name'] = result;
    dirty = true;
    attendanceDirty = true;
    setState(() {});
  }

  Future<void> _removeStudent(Map<String, dynamic> student) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove student?'),
        content: Text(
            'Remove ${student['name']} from this classroom roster? Saved past reports will keep their original record.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Remove')),
        ],
      ),
    );
    if (remove != true) return;
    final room = classroom!;
    final roster = students..removeWhere((s) => s['id'] == student['id']);
    room['students'] = roster;
    draft.remove(student['id'].toString());
    dirty = true;
    attendanceDirty = true;
    setState(() {});
  }

  Future<void> _showReportDetails(Map<String, dynamic> report) async {
    final rows =
        List<Map<String, dynamic>>.from(report['students'] ?? const []);
    if (!mounted) return;
    _addHistory('Viewed attendance report for ${report['date']}');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: paper,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .78,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(
                  child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 18),
              Text(
                  DateFormat('EEEE, d MMMM yyyy')
                      .format(DateTime.parse(report['date'])),
                  style: const TextStyle(
                      color: ink, fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text('${report['className']} · ${report['teacher']}',
                  style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 16),
              Expanded(
                  child: ListView(
                      children:
                          rows.map((row) => _reportStudentRow(row)).toList())),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _reportStudentRow(Map<String, dynamic> row) {
    final absent = row['status'] == 'absent';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        CircleAvatar(
            backgroundColor: absent ? const Color(0xFFFFE7E4) : mint,
            foregroundColor: ink,
            radius: 19,
            child: Icon(
                absent ? Icons.person_off_outlined : Icons.person_outline,
                size: 19)),
        const SizedBox(width: 11),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(row['name']?.toString() ?? '',
              style: const TextStyle(color: ink, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text(
              'Arrival ${_reportTime(row, 'arrival')}  ·  Out / parent pickup ${_reportTime(row, 'pickup')}',
              style: const TextStyle(fontSize: 12, color: Colors.black54)),
        ])),
        Text(absent ? 'Absent' : 'Present',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: absent ? Colors.red.shade700 : teal)),
      ]),
    );
  }

  List<Map<String, dynamic>> get allClassReports {
    final room = classroom;
    if (room == null) return [];
    return savedReports.values
        .whereType<Map>()
        .map((report) => Map<String, dynamic>.from(report))
        .where((report) => report['classId'] == room['id'])
        .toList()
      ..sort((a, b) => b['date'].toString().compareTo(a['date'].toString()));
  }

  DateTimeRange get selectedReportRange {
    final day = DateUtils.dateOnly(selectedDate);
    if (period == 'Weekly') {
      final start = day.subtract(Duration(days: day.weekday - DateTime.monday));
      return DateTimeRange(
          start: start, end: start.add(const Duration(days: 6)));
    }
    if (period == 'Monthly') {
      return DateTimeRange(
          start: DateTime(day.year, day.month),
          end: DateTime(day.year, day.month + 1, 0));
    }
    if (period == 'Custom' && customRange != null) return customRange!;
    return DateTimeRange(start: day, end: day);
  }

  List<Map<String, dynamic>> get visibleReports {
    final range = selectedReportRange;
    final start = DateFormat('yyyy-MM-dd').format(range.start);
    final end = DateFormat('yyyy-MM-dd').format(range.end);
    return allClassReports.where((report) {
      final date = report['date'].toString();
      return date.compareTo(start) >= 0 && date.compareTo(end) <= 0;
    }).toList();
  }

  Future<void> _choosePeriod(String? value) async {
    if (value == null) return;
    if (value == 'Custom') {
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2015),
        lastDate: DateTime(2100),
        initialDateRange: customRange ?? selectedReportRange,
      );
      if (range == null) return;
      setState(() {
        period = value;
        customRange = range;
      });
      return;
    }
    setState(() => period = value);
  }

  String _csvCell(Object? value) =>
      '"${(value ?? '').toString().replaceAll('"', '""')}"';

  String _reportTime(Map<String, dynamic> row, String field) {
    final aliases = field == 'arrival'
        ? ['arrival', 'inTime', 'timeIn', 'in']
        : ['pickup', 'outTime', 'timeOut', 'out'];
    final value = aliases.map((key) => row[key]).firstWhere(
          (value) => value != null && value.toString().trim().isNotEmpty,
          orElse: () => null,
        );
    if (value == null) return '—';
    if (value is DateTime) return DateFormat('h:mm a').format(value);
    final raw = value.toString().trim();
    for (final pattern in ['h:mm a', 'H:mm', 'HH:mm:ss']) {
      try {
        return DateFormat('h:mm a')
            .format(DateFormat(pattern).parseStrict(raw));
      } on FormatException {
        // Try other known stored time formats before keeping the original text.
      }
    }
    final timestamp = DateTime.tryParse(raw);
    if (timestamp != null) return DateFormat('h:mm a').format(timestamp);
    return raw;
  }

  String _reportsCsv(List<Map<String, dynamic>> reports) {
    final output = StringBuffer(
        'Date,Day,Class,Teacher,Student,Attendance,Arrival,Out / parent pickup\n');
    for (final report in reports) {
      for (final student
          in List<Map<String, dynamic>>.from(report['students'] ?? const [])) {
        output.writeln([
          report['date'],
          report['weekday'],
          report['className'],
          report['teacher'],
          student['name'],
          student['status'],
          _reportTime(student, 'arrival'),
          _reportTime(student, 'pickup'),
        ].map(_csvCell).join(','));
      }
    }
    return output.toString();
  }

  pw.TableRow _pdfTableRow(
    List<String> values, {
    bool header = false,
    int rowIndex = 0,
  }) {
    final foreground = header ? PdfColors.white : PdfColors.grey800;
    return pw.TableRow(
      decoration: header
          ? const pw.BoxDecoration(color: pdfInk)
          : rowIndex.isEven
              ? const pw.BoxDecoration(color: PdfColors.grey100)
              : null,
      children: values
          .map((value) => pw.Padding(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                child: pw.Text(
                  value,
                  style: pw.TextStyle(
                    fontSize: header ? 9 : 8.5,
                    color: foreground,
                    fontWeight:
                        header ? pw.FontWeight.bold : pw.FontWeight.normal,
                  ),
                ),
              ))
          .toList(),
    );
  }

  Future<Uint8List> _buildReportsPdf(List<Map<String, dynamic>> reports) async {
    final range = selectedReportRange;
    final start = DateFormat('d MMM yyyy').format(range.start);
    final end = DateFormat('d MMM yyyy').format(range.end);
    final presentTotal = reports.fold<int>(
        0,
        (sum, report) =>
            sum +
            List<Map<String, dynamic>>.from(report['students'] ?? const [])
                .where((row) => row['status'] != 'absent')
                .length);
    final absentTotal = reports.fold<int>(
        0,
        (sum, report) =>
            sum +
            List<Map<String, dynamic>>.from(report['students'] ?? const [])
                .where((row) => row['status'] == 'absent')
                .length);
    final pickedUpTotal = reports.fold<int>(
        0,
        (sum, report) =>
            sum +
            List<Map<String, dynamic>>.from(report['students'] ?? const [])
                .where((row) => _reportTime(row, 'pickup') != '—')
                .length);
    final pdf = pw.Document();
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(34, 34, 34, 42),
      header: (context) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 8),
        decoration: const pw.BoxDecoration(
            border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.grey300, width: .7))),
        child: pw.Row(children: [
          pw.Container(
            width: 20,
            height: 20,
            alignment: pw.Alignment.center,
            decoration: const pw.BoxDecoration(
                color: pdfInk, shape: pw.BoxShape.circle),
            child: pw.Text('C',
                style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold)),
          ),
          pw.SizedBox(width: 7),
          pw.Text('ClassNote',
              style: pw.TextStyle(
                  color: pdfInk, fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.Spacer(),
          pw.Text('Class attendance report',
              style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 9)),
        ]),
      ),
      footer: (context) => pw.Container(
        alignment: pw.Alignment.centerRight,
        padding: const pw.EdgeInsets.only(top: 8),
        child: pw.Text('Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(color: PdfColors.grey600, fontSize: 8)),
      ),
      build: (context) => [
        pw.SizedBox(height: 14),
        pw.Text('Attendance report',
            style: pw.TextStyle(
                color: pdfInk, fontSize: 24, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 5),
        pw.Text(
            '${classroom?['name'] ?? 'Classroom'}  ·  Class teacher: ${data['teacher']}',
            style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 11)),
        pw.SizedBox(height: 3),
        pw.Text('$period report  ·  $start${start == end ? '' : ' – $end'}',
            style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 10)),
        pw.SizedBox(height: 14),
        pw.Row(children: [
          _pdfSummary('${reports.length}', 'Saved days'),
          pw.SizedBox(width: 8),
          _pdfSummary('$presentTotal', 'Present records'),
          pw.SizedBox(width: 8),
          _pdfSummary('$absentTotal', 'Absent records'),
          pw.SizedBox(width: 8),
          _pdfSummary('$pickedUpTotal', 'Pickups'),
        ]),
        pw.SizedBox(height: 18),
        ...reports.expand((report) {
          final rows =
              List<Map<String, dynamic>>.from(report['students'] ?? const []);
          final present = rows.where((row) => row['status'] != 'absent').length;
          final absent = rows.length - present;
          return <pw.Widget>[
            pw.Container(
              width: double.infinity,
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: const pw.BoxDecoration(color: pdfMint),
              child: pw.Row(children: [
                pw.Expanded(
                    child: pw.Text(
                        '${report['weekday']}  ·  ${DateFormat('d MMM yyyy').format(DateTime.parse(report['date']))}',
                        style: pw.TextStyle(
                            color: pdfInk,
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold))),
                pw.Text('$present present  ·  $absent absent',
                    style: const pw.TextStyle(
                        color: PdfColors.grey800, fontSize: 9)),
              ]),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
                '${report['className']}  ·  Class teacher: ${report['teacher']}',
                style:
                    const pw.TextStyle(color: PdfColors.grey700, fontSize: 9)),
            pw.SizedBox(height: 6),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: .5),
              columnWidths: const {
                0: pw.FlexColumnWidth(2.5),
                1: pw.FlexColumnWidth(1),
                2: pw.FlexColumnWidth(1.15),
                3: pw.FlexColumnWidth(1.5),
              },
              children: [
                _pdfTableRow(
                    ['Student', 'Attendance', 'Arrival', 'Out / parent pickup'],
                    header: true),
                ...rows.indexed.map((item) {
                  final index = item.$1;
                  final row = item.$2;
                  return _pdfTableRow([
                    row['name']?.toString() ?? '',
                    row['status'] == 'absent' ? 'Absent' : 'Present',
                    _reportTime(row, 'arrival'),
                    _reportTime(row, 'pickup'),
                  ], rowIndex: index);
                }),
              ],
            ),
            pw.SizedBox(height: 14),
          ];
        }),
      ],
    ));
    return pdf.save();
  }

  pw.Widget _pdfSummary(String value, String label) => pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 8),
          decoration: const pw.BoxDecoration(color: pdfSurface),
          child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(value,
                    style: pw.TextStyle(
                        color: pdfInk,
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 2),
                pw.Text(label,
                    style: const pw.TextStyle(
                        color: PdfColors.grey700, fontSize: 8)),
              ]),
        ),
      );

  Future<void> _previewPdf() async {
    final reports = visibleReports;
    if (reports.isEmpty) {
      _snack('There are no saved reports in this date range.');
      return;
    }
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => AttendanceReportPreview(
        reports: reports,
        period: period,
        range: selectedReportRange,
        onDownload: _exportPdf,
        formatTime: _reportTime,
      ),
    ));
  }

  Future<void> _exportPdf() async {
    final reports = visibleReports;
    if (reports.isEmpty) {
      _snack('There are no saved reports in this date range.');
      return;
    }
    try {
      final range = selectedReportRange;
      final start = DateFormat('yyyy-MM-dd').format(range.start);
      final end = DateFormat('yyyy-MM-dd').format(range.end);
      final bytes = await _buildReportsPdf(reports);
      final saved = await FilePicker.platform.saveFile(
        dialogTitle: 'Download classroom attendance PDF',
        fileName: 'classnote-${period.toLowerCase()}-$start-$end.pdf',
        bytes: bytes,
      );
      if (saved == null) return;
      _addHistory('Downloaded $period attendance PDF ($start to $end)');
      _snack('PDF attendance report downloaded.');
    } catch (_) {
      _snack(
          'Could not create the PDF. Try again and choose a writable folder.');
    }
  }

  Future<void> _exportReports({required bool protected}) async {
    final reports = visibleReports;
    if (reports.isEmpty) {
      _snack('There are no saved reports in this date range.');
      return;
    }
    try {
      final csv = _reportsCsv(reports);
      final envelope =
          jsonDecode((await Vault.read())!) as Map<String, dynamic>;
      final salt = base64Decode(envelope['salt']);
      final key = await Pbkdf2(
              macAlgorithm: Hmac.sha256(), iterations: 210000, bits: 256)
          .deriveKey(
              secretKey: SecretKey(utf8.encode(widget.password)), nonce: salt);
      final content = protected ? await _sealText(csv, key, salt) : csv;
      final range = selectedReportRange;
      final start = DateFormat('yyyy-MM-dd').format(range.start);
      final end = DateFormat('yyyy-MM-dd').format(range.end);
      final suffix = protected ? '.csv.enc' : '.csv';
      final saved = await FilePicker.platform.saveFile(
        dialogTitle: protected
            ? 'Save password-protected report'
            : 'Download attendance report',
        fileName: 'classnote-${period.toLowerCase()}-$start-$end$suffix',
        bytes: Uint8List.fromList(utf8.encode(content)),
      );
      if (saved == null) return;
      _addHistory(
          '${protected ? 'Protected' : 'Downloaded'} $period attendance report ($start to $end)');
      _snack(
          'Attendance report downloaded. Save your pending app changes to keep this file-view history.');
    } catch (_) {
      _snack(
          'Could not create the report file. Try again and choose a writable folder.');
    }
  }

  void _addHistory(String label) {
    final history = List<dynamic>.from(data['history'] ?? const []);
    history
        .insert(0, {'label': label, 'date': DateTime.now().toIso8601String()});
    data['history'] = history;
    dirty = true;
    setState(() {});
  }

  Future<void> _exportBackup() async {
    try {
      final raw = await Vault.read();
      if (raw == null) return;
      final saved = await FilePicker.platform.saveFile(
        dialogTitle: 'Save encrypted ClassNote backup',
        fileName:
            'classnote-backup-${DateFormat('yyyy-MM-dd').format(DateTime.now())}.classnote',
        bytes: Uint8List.fromList(utf8.encode(raw)),
      );
      if (saved != null) _addHistory('Encrypted vault backup');
    } catch (_) {
      _snack(
          'Could not save the backup. Try again and choose a writable folder.');
    }
  }

  Future<void> _restoreBackup() async {
    final file = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['classnote'],
        withData: true);
    if (file == null || file.files.single.bytes == null) return;
    try {
      final raw = utf8.decode(file.files.single.bytes!);
      final salt =
          base64Decode((jsonDecode(raw) as Map<String, dynamic>)['salt']);
      final key = await Pbkdf2(
              macAlgorithm: Hmac.sha256(), iterations: 210000, bits: 256)
          .deriveKey(
              secretKey: SecretKey(utf8.encode(widget.password)), nonce: salt);
      data = await _open(raw, key);
      _migrateLegacyData();
      selectedDate = DateUtils.dateOnly(DateTime.now());
      _loadDraft();
      dirty = true;
      setState(() {});
      _snack('Backup opened. Save to replace this device’s vault.');
    } catch (_) {
      _snack('Could not open that backup with this account password.');
    }
  }

  Future<void> _lock() async {
    if (!await _saveBeforeLeavingDraft() || !mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const Gate()), (_) => false);
  }

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 780;
    final page = switch (tab) {
      0 => _today(),
      1 => _studentsPage(),
      2 => _reportsPage(),
      _ => _filesPage()
    };
    return Scaffold(
      body: SafeArea(
          child: Row(children: [
        if (wide) _navigationRail(),
        Expanded(
            child: Column(children: [
          if (!wide) _topBar(),
          Expanded(
              child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1000),
                      child: page))),
          _saveBar(),
          if (!wide) _bottomNavigation(),
        ])),
      ])),
    );
  }

  Widget _topBar() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
        child: Row(children: [
          const Icon(Icons.auto_stories_rounded, color: teal),
          const SizedBox(width: 8),
          const Text('ClassNote',
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
          const Spacer(),
          IconButton(
              tooltip: 'Lock vault',
              onPressed: _lock,
              icon: const Icon(Icons.lock_outline)),
        ]),
      );

  Widget _navigationRail() => NavigationRail(
        backgroundColor: Colors.white,
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        labelType: NavigationRailLabelType.all,
        leading: const Padding(
            padding: EdgeInsets.symmetric(vertical: 22),
            child: Icon(Icons.auto_stories_rounded, color: teal, size: 30)),
        trailing: Align(
            alignment: Alignment.bottomCenter,
            child: IconButton(
                tooltip: 'Lock vault',
                onPressed: _lock,
                icon: const Icon(Icons.lock_outline))),
        destinations: const [
          NavigationRailDestination(
              icon: Icon(Icons.wb_sunny_outlined),
              selectedIcon: Icon(Icons.wb_sunny),
              label: Text('Today')),
          NavigationRailDestination(
              icon: Icon(Icons.face_outlined),
              selectedIcon: Icon(Icons.face),
              label: Text('Students')),
          NavigationRailDestination(
              icon: Icon(Icons.assessment_outlined),
              selectedIcon: Icon(Icons.assessment),
              label: Text('Reports')),
          NavigationRailDestination(
              icon: Icon(Icons.folder_open_outlined), label: Text('Files')),
        ],
      );

  Widget _bottomNavigation() => NavigationBar(
        height: 68,
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.wb_sunny_outlined), label: 'Today'),
          NavigationDestination(
              icon: Icon(Icons.face_outlined), label: 'Students'),
          NavigationDestination(
              icon: Icon(Icons.assessment_outlined), label: 'Reports'),
          NavigationDestination(
              icon: Icon(Icons.folder_open_outlined), label: 'Files'),
        ],
      );

  Widget _saveBar() {
    final room = classroom;
    final enabled =
        dirty || (tab == 0 && room != null && !_hasSavedSelectedDay);
    final label = saving
        ? 'Saving…'
        : tab != 0 && dirty
            ? 'Save changes'
            : room == null
                ? 'Save changes'
                : tab != 0
                    ? _hasSavedSelectedDay
                        ? 'Report saved for $selectedDayKey'
                        : 'Open Today to save a report'
                    : _hasSavedSelectedDay && !dirty
                        ? 'Report saved for $selectedDayKey'
                        : 'Save whole-class report';
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
      decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE6EAE5)))),
      child: Row(children: [
        Expanded(
            child: Text(
                dirty
                    ? 'Changes are on this device until saved.'
                    : room == null
                        ? 'Set up one classroom for this teacher.'
                        : 'One report file for the whole class and selected date.',
                style: const TextStyle(color: Colors.black54, fontSize: 12))),
        const SizedBox(width: 12),
        FilledButton.icon(
            onPressed: enabled && !saving
                ? () => _save(saveReport: tab == 0 || attendanceDirty)
                : null,
            icon: const Icon(Icons.save_outlined),
            label: Text(label),
            style: FilledButton.styleFrom(
                backgroundColor: ink, foregroundColor: Colors.white)),
      ]),
    );
  }

  Widget _today() {
    final room = classroom;
    if (room == null) {
      return ListView(padding: const EdgeInsets.all(22), children: [
        Text(DateFormat('EEEE, d MMMM yyyy').format(selectedDate),
            style: const TextStyle(color: teal, fontWeight: FontWeight.w700)),
        const SizedBox(height: 24),
        Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(24)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.meeting_room_outlined, color: teal, size: 34),
              const SizedBox(height: 16),
              const Text('Set up your classroom',
                  style: TextStyle(
                      fontSize: 23, color: ink, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('Teacher: ${data['teacher']}',
                  style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 8),
              const Text(
                  'Create your classroom, add the children on your roster, and save one attendance report at the end of the day.',
                  style: TextStyle(color: Colors.black54, height: 1.5)),
              const SizedBox(height: 18),
              FilledButton.icon(
                  onPressed: _createClassroom,
                  icon: const Icon(Icons.add),
                  label: const Text('Create classroom')),
            ])),
      ]);
    }
    final present =
        draft.values.where((mark) => mark['status'] != 'absent').length;
    final absent =
        draft.values.where((mark) => mark['status'] == 'absent').length;
    final pickedUp =
        draft.values.where((mark) => mark['pickup'] != null).length;
    final filtered = students
        .where((student) => student['name']
            .toString()
            .toLowerCase()
            .contains(query.toLowerCase()))
        .toList();
    return ListView(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
        children: [
          Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(DateFormat('EEEE, d MMMM yyyy').format(selectedDate),
                      style: const TextStyle(
                          color: teal, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  Text('Good morning, ${data['teacher']}',
                      style: const TextStyle(
                          fontSize: 23,
                          color: ink,
                          fontWeight: FontWeight.w800)),
                ])),
            IconButton(
                tooltip: 'Lock vault',
                onPressed: _lock,
                icon: const Icon(Icons.lock_outline)),
          ]),
          const SizedBox(height: 16),
          _classroomCard(room),
          const SizedBox(height: 16),
          Row(children: [
            _stat('${students.length}', 'Class total', Colors.white),
            _stat('$present', 'Present', const Color(0xFFFFD786)),
            _stat('$absent', 'Absent', const Color(0xFFFFB9A8)),
            _stat('$pickedUp', 'Picked up', const Color(0xFF9AD9C1)),
          ]),
          const SizedBox(height: 22),
          Row(children: [
            const Expanded(
                child: Text('Class attendance',
                    style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 19))),
            Text('${students.length} children',
                style: const TextStyle(color: Colors.black54))
          ]),
          const SizedBox(height: 10),
          TextField(
              onChanged: (value) => setState(() => query = value),
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Find a student',
                  isDense: true)),
          const SizedBox(height: 8),
          if (students.isEmpty)
            EmptyHint(
                icon: Icons.face_outlined,
                text:
                    'Add the children in this classroom to start the day’s attendance.'),
          ...filtered.map(_attendanceCard),
        ]);
  }

  Widget _classroomCard(Map<String, dynamic> room) => Container(
        padding: const EdgeInsets.all(17),
        decoration:
            BoxDecoration(color: ink, borderRadius: BorderRadius.circular(22)),
        child: Row(children: [
          Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.menu_book_rounded,
                  color: Color(0xFFFFD786))),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(room['name'],
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text('Class teacher · ${data['teacher']}',
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 12)),
              ])),
          IconButton(
              tooltip: 'Edit classroom name',
              onPressed: _editClassroom,
              icon: const Icon(Icons.edit_outlined, color: Colors.white)),
        ]),
      );

  Widget _stat(String value, String label, Color color) => Expanded(
          child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.fromLTRB(10, 12, 8, 12),
        decoration:
            BoxDecoration(color: ink, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value,
              style: TextStyle(
                  fontSize: 23, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(height: 3),
          Text(label,
              style: const TextStyle(fontSize: 10, color: Colors.white70))
        ]),
      ));

  Widget _attendanceCard(Map<String, dynamic> student) {
    final id = student['id'].toString();
    final mark = _markFor(id);
    final absent = mark['status'] == 'absent';
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        Row(children: [
          CircleAvatar(
              backgroundColor: absent ? const Color(0xFFFFE7E4) : mint,
              foregroundColor: ink,
              radius: 21,
              child: Text(_initials(student['name'].toString()),
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 12))),
          const SizedBox(width: 11),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(student['name'],
                    style: const TextStyle(
                        color: ink, fontWeight: FontWeight.w700)),
                Text(
                    absent
                        ? 'Absent today'
                        : mark['arrival'] == null
                            ? 'Present · arrival not recorded'
                            : 'Arrived at ${mark['arrival']}',
                    style: TextStyle(
                        fontSize: 12,
                        color: absent ? Colors.red.shade700 : Colors.black54)),
              ])),
          IconButton(
              tooltip: 'Edit student name',
              onPressed: () => _editStudent(student),
              icon: const Icon(Icons.edit_outlined, color: teal, size: 19)),
        ]),
        const SizedBox(height: 9),
        Row(children: [
          Expanded(
              child: _statusButton(
                  'Present', !absent, () => _setAbsent(student, false))),
          const SizedBox(width: 8),
          Expanded(
              child: _statusButton(
                  'Absent', absent, () => _setAbsent(student, true))),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
              child: OutlinedButton.icon(
                  onPressed: absent ? null : () => _recordArrival(student),
                  icon: const Icon(Icons.login, size: 18),
                  label: Text(mark['arrival'] == null
                      ? 'Record in time'
                      : 'In ${mark['arrival']}'))),
          const SizedBox(width: 8),
          Expanded(
              child: OutlinedButton.icon(
                  onPressed: absent || mark['arrival'] == null
                      ? null
                      : () => _recordPickup(student),
                  icon: const Icon(Icons.logout, size: 18),
                  label: Text(mark['pickup'] == null
                      ? 'Parent pickup'
                      : 'Out ${mark['pickup']}'))),
        ]),
      ]),
    );
  }

  Widget _statusButton(String label, bool selected, VoidCallback onPressed) =>
      OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
            backgroundColor: selected
                ? (label == 'Absent' ? const Color(0xFFFFE7E4) : mint)
                : Colors.white,
            foregroundColor:
                selected && label == 'Absent' ? Colors.red.shade700 : ink,
            side: BorderSide(
                color: selected
                    ? (label == 'Absent' ? Colors.red.shade200 : teal)
                    : const Color(0xFFE0E5DF))),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      );

  String _initials(String name) => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => part[0].toUpperCase())
      .join();

  Widget _studentsPage() {
    final room = classroom;
    if (room == null)
      return ListView(padding: const EdgeInsets.all(22), children: [
        EmptyHint(
            icon: Icons.meeting_room_outlined,
            text: 'Create your classroom before adding its student roster.'),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: _createClassroom,
            icon: const Icon(Icons.add),
            label: const Text('Create classroom'))
      ]);
    final filtered = students
        .where((student) => student['name']
            .toString()
            .toLowerCase()
            .contains(query.toLowerCase()))
        .toList();
    return ListView(padding: const EdgeInsets.all(22), children: [
      Row(children: [
        Expanded(
            child: Text(room['name'],
                style: const TextStyle(
                    fontSize: 23, color: ink, fontWeight: FontWeight.w800))),
        TextButton.icon(
            onPressed: _editClassroom,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit class'))
      ]),
      Text('Class teacher: ${data['teacher']} · ${students.length} students',
          style: const TextStyle(color: Colors.black54)),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(
            child: TextField(
                onChanged: (value) => setState(() => query = value),
                decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Find a student',
                    isDense: true))),
        const SizedBox(width: 8),
        FilledButton.icon(
            onPressed: _addStudent,
            icon: const Icon(Icons.add),
            label: const Text('Add'))
      ]),
      const SizedBox(height: 8),
      if (filtered.isEmpty)
        EmptyHint(
            icon: Icons.face_outlined,
            text: students.isEmpty
                ? 'Your roster is empty. Add the children assigned to this class.'
                : 'No students match your search.'),
      ...filtered.map((student) => Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              CircleAvatar(
                  backgroundColor: mint,
                  foregroundColor: ink,
                  child: Text(_initials(student['name'].toString()))),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(student['name'],
                      style: const TextStyle(
                          color: ink, fontWeight: FontWeight.w700))),
              IconButton(
                  tooltip: 'Edit name',
                  onPressed: () => _editStudent(student),
                  icon: const Icon(Icons.edit_outlined, color: teal)),
              IconButton(
                  tooltip: 'Remove student',
                  onPressed: () => _removeStudent(student),
                  icon:
                      const Icon(Icons.delete_outline, color: Colors.redAccent))
            ]),
          )),
    ]);
  }

  Widget _reportsPage() {
    final reports = visibleReports;
    final totalPresent = reports.fold<int>(
        0,
        (sum, report) =>
            sum +
            List<Map<String, dynamic>>.from(report['students'] ?? const [])
                .where((row) => row['status'] != 'absent')
                .length);
    final totalAbsent = reports.fold<int>(
        0,
        (sum, report) =>
            sum +
            List<Map<String, dynamic>>.from(report['students'] ?? const [])
                .where((row) => row['status'] == 'absent')
                .length);
    return ListView(padding: const EdgeInsets.all(22), children: [
      const Text('Attendance reports',
          style:
              TextStyle(fontSize: 24, color: ink, fontWeight: FontWeight.w800)),
      const SizedBox(height: 5),
      Text(
          '${classroom?['name'] ?? 'No classroom'} · Class teacher: ${data['teacher']}',
          style: const TextStyle(color: Colors.black54)),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
            child: DropdownButtonFormField<String>(
                value: period,
                decoration: const InputDecoration(labelText: 'Report period'),
                items: const ['Daily', 'Weekly', 'Monthly', 'Custom']
                    .map((value) =>
                        DropdownMenuItem(value: value, child: Text(value)))
                    .toList(),
                onChanged: _choosePeriod)),
        const SizedBox(width: 8),
        IconButton.filledTonal(
            tooltip: 'Choose date',
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_month_outlined)),
      ]),
      const SizedBox(height: 8),
      Text(
          '${DateFormat('d MMM yyyy').format(selectedReportRange.start)} – ${DateFormat('d MMM yyyy').format(selectedReportRange.end)}',
          style: const TextStyle(color: Colors.black54)),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: _summaryTile('${reports.length}', 'Saved days')),
        Expanded(child: _summaryTile('$totalPresent', 'Present records')),
        Expanded(child: _summaryTile('$totalAbsent', 'Absent records'))
      ]),
      const SizedBox(height: 18),
      const Text('Download attendance report',
          style:
              TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 18)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.icon(
            onPressed: _previewPdf,
            icon: const Icon(Icons.preview_outlined),
            label: const Text('Preview PDF')),
        OutlinedButton.icon(
            onPressed: () => _exportReports(protected: false),
            icon: const Icon(Icons.table_chart_outlined),
            label: const Text('CSV')),
        FilledButton.tonalIcon(
            onPressed: () => _exportReports(protected: true),
            icon: const Icon(Icons.lock_outline),
            label: const Text('Protected CSV')),
      ]),
      const SizedBox(height: 6),
      const Text(
          'PDF and plain CSV downloads are readable files. Use Protected CSV when you need an encrypted report.',
          style: TextStyle(color: Colors.black54, fontSize: 12)),
      const SizedBox(height: 16),
      const Text('Saved classroom days',
          style:
              TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 18)),
      if (reports.isEmpty)
        EmptyHint(
            icon: Icons.assessment_outlined,
            text:
                'No saved reports in this range. Save a whole-class report from Today first.'),
      ...reports.map((report) {
        final rows =
            List<Map<String, dynamic>>.from(report['students'] ?? const []);
        final present = rows.where((row) => row['status'] != 'absent').length;
        final absent = rows.length - present;
        return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(17)),
            child: ListTile(
              onTap: () => _showReportDetails(report),
              leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                      color: mint, borderRadius: BorderRadius.circular(13)),
                  child: const Icon(Icons.calendar_today_outlined,
                      color: teal, size: 19)),
              title: Text(
                  '${report['weekday']} · ${DateFormat('d MMM yyyy').format(DateTime.parse(report['date']))}',
                  style:
                      const TextStyle(color: ink, fontWeight: FontWeight.w700)),
              subtitle: Text(
                  '${report['className']} · ${report['teacher']} · $present present, $absent absent'),
              trailing: const Icon(Icons.chevron_right, color: teal),
            ));
      }),
    ]);
  }

  Widget _summaryTile(String value, String label) => Container(
      margin: const EdgeInsets.only(right: 7),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(15)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value,
            style: const TextStyle(
                fontSize: 20, color: ink, fontWeight: FontWeight.w800)),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.black54))
      ]));

  Widget _filesPage() => ListView(padding: const EdgeInsets.all(22), children: [
        const Text('Private files',
            style: TextStyle(
                fontSize: 24, color: ink, fontWeight: FontWeight.w800)),
        const SizedBox(height: 7),
        const Text(
            'Each saved classroom day is written as one encrypted report file.',
            style: TextStyle(color: Colors.black54, height: 1.4)),
        const SizedBox(height: 18),
        _fileCard(
            Icons.lock_outline,
            'Encrypted vault backup',
            'Contains your teacher, classroom roster, and saved daily reports.',
            'Save backup',
            _exportBackup),
        const SizedBox(height: 8),
        OutlinedButton.icon(
            onPressed: _restoreBackup,
            icon: const Icon(Icons.file_open_outlined),
            label: const Text('Restore encrypted backup')),
        const SizedBox(height: 20),
        const Text('Recent file activity',
            style: TextStyle(
                fontSize: 18, color: ink, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        ...(List<dynamic>.from(data['history'] ?? const [])).map((entry) =>
            Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15)),
                child: Row(children: [
                  const Icon(Icons.description_outlined, color: teal),
                  const SizedBox(width: 10),
                  Expanded(child: Text(entry['label'])),
                  Text(
                      DateFormat('d MMM, h:mm a')
                          .format(DateTime.parse(entry['date'])),
                      style:
                          const TextStyle(fontSize: 11, color: Colors.black54))
                ]))),
      ]);

  Widget _fileCard(IconData icon, String title, String subtitle,
          String actionLabel, VoidCallback action) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                  color: mint, borderRadius: BorderRadius.circular(13)),
              child: Icon(icon, color: teal)),
          const SizedBox(width: 11),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title,
                    style: const TextStyle(
                        color: ink, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(subtitle,
                    style: const TextStyle(color: Colors.black54, fontSize: 12))
              ])),
          const SizedBox(width: 6),
          TextButton.icon(
              onPressed: action,
              icon: const Icon(Icons.download_outlined, size: 18),
              label: Text(actionLabel))
        ]),
      );
}

class EmptyHint extends StatelessWidget {
  const EmptyHint({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext c) => Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Column(children: [
        Icon(icon, color: teal, size: 30),
        const SizedBox(height: 10),
        Text(text, style: const TextStyle(color: Colors.black54))
      ]));
}

class AttendanceReportPreview extends StatelessWidget {
  const AttendanceReportPreview({
    super.key,
    required this.reports,
    required this.period,
    required this.range,
    required this.onDownload,
    required this.formatTime,
  });

  final List<Map<String, dynamic>> reports;
  final String period;
  final DateTimeRange range;
  final Future<void> Function() onDownload;
  final String Function(Map<String, dynamic>, String) formatTime;

  @override
  Widget build(BuildContext context) {
    final students = reports
        .expand((report) =>
            List<Map<String, dynamic>>.from(report['students'] ?? const []))
        .toList();
    final present = students.where((row) => row['status'] != 'absent').length;
    final absent = students.length - present;
    final start = DateFormat('d MMM yyyy').format(range.start);
    final end = DateFormat('d MMM yyyy').format(range.end);

    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(
        title: const Text('PDF preview'),
        backgroundColor: paper,
        foregroundColor: ink,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('ClassNote · Attendance report',
                  style: TextStyle(color: teal, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Text('${reports.first['className']}',
                  style: const TextStyle(
                      color: ink, fontSize: 23, fontWeight: FontWeight.w800)),
              Text('Class teacher: ${reports.first['teacher']}',
                  style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 4),
              Text('$period · $start${start == end ? '' : ' – $end'}',
                  style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _previewMetric('${reports.length}', 'Saved days'),
                _previewMetric('$present', 'Present records'),
                _previewMetric('$absent', 'Absent records'),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          ...reports.map((report) {
            final rows =
                List<Map<String, dynamic>>.from(report['students'] ?? const []);
            final date = DateFormat('EEEE, d MMM yyyy')
                .format(DateTime.parse(report['date']));
            final dayPresent =
                rows.where((row) => row['status'] != 'absent').length;
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(18)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(date,
                        style: const TextStyle(
                            color: ink, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(
                        '${report['className']} · ${report['teacher']} · '
                        '$dayPresent present · ${rows.length - dayPresent} absent',
                        style: const TextStyle(
                            color: Colors.black54, fontSize: 12)),
                    const Divider(height: 20),
                    const Row(children: [
                      Expanded(flex: 3, child: Text('STUDENT')),
                      Expanded(child: Text('STATUS')),
                    ]),
                    ...rows.map((row) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 3,
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(row['name']?.toString() ?? '',
                                          style: const TextStyle(
                                              color: ink,
                                              fontWeight: FontWeight.w700)),
                                      const SizedBox(height: 2),
                                      Text(
                                          'Arrival  ${formatTime(row, 'arrival')}  ·  Out / parent pickup  ${formatTime(row, 'pickup')}',
                                          style: const TextStyle(
                                              color: Colors.black54,
                                              fontSize: 11)),
                                    ]),
                              ),
                              Expanded(
                                  child: Text(
                                      row['status'] == 'absent'
                                          ? 'Absent'
                                          : 'Present',
                                      style: TextStyle(
                                          color: row['status'] == 'absent'
                                              ? Colors.red.shade700
                                              : teal,
                                          fontWeight: FontWeight.w700))),
                            ],
                          ),
                        )),
                  ]),
            );
          }),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: onDownload,
          icon: const Icon(Icons.download_outlined),
          label: const Text('Download this PDF'),
        ),
      ),
    );
  }

  Widget _previewMetric(String value, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration:
            BoxDecoration(color: mint, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value,
              style: const TextStyle(
                  color: ink, fontSize: 17, fontWeight: FontWeight.w800)),
          Text(label,
              style: const TextStyle(color: Colors.black54, fontSize: 11)),
        ]),
      );
}
