import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:universal_html/html.dart' as html;
import 'package:share_plus/share_plus.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'サッカー予定表',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('サッカー 予定表アプリ')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _menuCard(
              context,
              Icons.today,
              '平日練習ルール',
              '月〜の練習を登録',
              const WeekdayRuleScreen(),
            ),
            _menuCard(
              context,
              Icons.weekend,
              '土日練習ルール',
              '土日の練習を登録',
              const WeekendRuleScreen(),
            ),
            _menuCard(
              context,
              Icons.event,
              'イベント登録',
              'TMや大会を登録',
              const EventScreen(),
            ),
            _menuCard(
              context,
              Icons.notifications,
              'お知らせ',
              '自由記載のお知らせ',
              const NoticeScreen(),
            ),
            _menuCard(
              context,
              Icons.picture_as_pdf,
              'スケジュール生成・PDF出力',
              '3か月分を生成',
              const PreviewScreen(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuCard(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    Widget page,
  ) {
    return Card(
      child: ListTile(
        leading: Icon(icon, size: 36, color: Colors.green[700]),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios),
        onTap: () =>
            Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
      ),
    );
  }
}

// ==================== 祝日計算 ====================
class HolidayCalculator {
  static bool isHoliday(DateTime date) {
    return getHolidayName(date) != null;
  }

  static String? getHolidayName(DateTime date) {
    final y = date.year;
    final m = date.month;
    final d = date.day;
    final w = date.weekday;

    if (m == 1 && d == 1) return '元日';
    if (m == 2 && d == 11) return '建国記念の日';
    if (m == 4 && d == 29) return '昭和の日';
    if (m == 5 && d == 3) return '憲法記念日';
    if (m == 5 && d == 4) return 'みどりの日';
    if (m == 5 && d == 5) return 'こどもの日';
    if (m == 11 && d == 3) return '文化の日';
    if (m == 11 && d == 23) return '勤労感謝の日';
    if (m == 2 && d == 23) return '天皇誕生日';
    if (m == 8 && d == 11) return '山の日';

    if (m == 1 && w == 1 && _weekNumber(date) == 2) return '成人の日';
    if (m == 7 && w == 1 && _weekNumber(date) == 3) return '海の日';
    if (m == 9 && w == 1 && _weekNumber(date) == 3) return '敬老の日';
    if (m == 10 && w == 1 && _weekNumber(date) == 2) return '体育の日';

    final vernal = _vernalEquinox(y);
    if (m == 3 && d == vernal) return '春分の日';
    final autumn = _autumnalEquinox(y);
    if (m == 9 && d == autumn) return '秋分の日';

    if (w == 1) {
      final yesterday = date.subtract(const Duration(days: 1));
      if (yesterday.weekday == 7 && getHolidayName(yesterday) != null) {
        return '振替休日';
      }
    }

    return null;
  }

  static int _weekNumber(DateTime date) {
    return ((date.day - 1) / 7).floor() + 1;
  }

  static int _vernalEquinox(int year) {
    return (20.8431 + 0.242194 * (year - 1980)).floor() -
        ((year - 1980) / 4).floor();
  }

  static int _autumnalEquinox(int year) {
    return (23.2488 + 0.242194 * (year - 1980)).floor() -
        ((year - 1980) / 4).floor();
  }
}

int getWeekNumber(DateTime date) {
  return ((date.day - 1) / 7).floor() + 1;
}

// ==================== 平日練習ルール ====================
class WeekdayRuleScreen extends StatefulWidget {
  const WeekdayRuleScreen({super.key});

  @override
  State<WeekdayRuleScreen> createState() => _WeekdayRuleScreenState();
}

class _WeekdayRuleScreenState extends State<WeekdayRuleScreen> {
  final grades = ['1年生', '2年生', '3年生', '4年生', '5年生', '6年生'];
  final weekdays = ['月', '火', '水', '木', '金'];
  final timeOptions = ['放課後', 'AM', 'PM', 'なし'];

  final Set<String> selectedGrades = {};
  final Set<int> selectedWeekdays = {};
  String selectedTime = '放課後';
  List<Map<String, dynamic>> rules = [];
  int? editingIndex;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('weekday_rules') ?? [];
    if (list.isEmpty) {
      rules = [
        {
          'grades': ['1年生', '2年生', '3年生', '4年生', '5年生', '6年生'],
          'weekdays': [2, 4],
          'time': '放課後',
          'enabled': true,
        },
      ];
    } else {
      rules = list.map((s) => jsonDecode(s) as Map<String, dynamic>).toList();
    }
    setState(() {});
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'weekday_rules',
      rules.map((r) => jsonEncode(r)).toList(),
    );
  }

  void _startEdit(int index) {
    final r = rules[index];
    setState(() {
      editingIndex = index;
      selectedGrades.clear();
      selectedGrades.addAll((r['grades'] as List).cast<String>());
      selectedWeekdays.clear();
      selectedWeekdays.addAll((r['weekdays'] as List).cast<int>());
      selectedTime = r['time'] as String;
    });
  }

  void _cancelEdit() {
    setState(() {
      editingIndex = null;
      selectedGrades.clear();
      selectedWeekdays.clear();
      selectedTime = '放課後';
    });
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = editingIndex != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? '平日練習ルール（編集）' : '平日練習ルール')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '対象学年',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Wrap(
              spacing: 8,
              children: grades
                  .map(
                    (g) => FilterChip(
                      label: Text(g),
                      selected: selectedGrades.contains(g),
                      onSelected: (v) => setState(
                        () => v
                            ? selectedGrades.add(g)
                            : selectedGrades.remove(g),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),
            const Text(
              '練習曜日（月〜金）',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Wrap(
              spacing: 8,
              children: List.generate(
                5,
                (i) => FilterChip(
                  label: Text(weekdays[i]),
                  selected: selectedWeekdays.contains(i + 1),
                  onSelected: (v) => setState(
                    () => v
                        ? selectedWeekdays.add(i + 1)
                        : selectedWeekdays.remove(i + 1),
                  ),
                ),
              ).toList(),
            ),
            const SizedBox(height: 16),
            const Text(
              '練習時間',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Wrap(
              spacing: 8,
              children: timeOptions
                  .map(
                    (t) => ChoiceChip(
                      label: Text(t),
                      selected: selectedTime == t,
                      onSelected: (_) => setState(() => selectedTime = t),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      if (selectedGrades.isEmpty || selectedWeekdays.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('学年と曜日を選んでください')),
                        );
                        return;
                      }
                      if (selectedTime == 'なし') {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('「なし」は削除ボタンで削除してください')),
                        );
                        return;
                      }
                      if (isEditing) {
                        rules[editingIndex!] = {
                          'grades': selectedGrades.toList()..sort(),
                          'weekdays': selectedWeekdays.toList()..sort(),
                          'time': selectedTime,
                          'enabled': true,
                        };
                      } else {
                        rules.add({
                          'grades': selectedGrades.toList()..sort(),
                          'weekdays': selectedWeekdays.toList()..sort(),
                          'time': selectedTime,
                          'enabled': true,
                        });
                      }
                      await _save();
                      _cancelEdit();
                    },
                    child: Text(isEditing ? '変更を保存' : 'ルールを追加'),
                  ),
                ),
                if (isEditing) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _cancelEdit,
                    child: const Text('キャンセル'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              '登録済みルール（タップで編集）',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            ...rules.asMap().entries.map((entry) {
              final i = entry.key;
              final r = entry.value;
              final isEditingThis = editingIndex == i;
              return Card(
                color: isEditingThis ? Colors.yellow[50] : null,
                child: ListTile(
                  onTap: () => _startEdit(i),
                  leading: Switch(
                    value: r['enabled'] as bool,
                    onChanged: (v) async {
                      setState(() => rules[i]['enabled'] = v);
                      await _save();
                    },
                  ),
                  title: Text(
                    '${(r['grades'] as List).join('・')} / ${(r['weekdays'] as List).map((w) => weekdays[(w as int) - 1]).join('・')} / ${r['time']}',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () async {
                      setState(() => rules.removeAt(i));
                      if (editingIndex == i) _cancelEdit();
                      await _save();
                    },
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

// ==================== 土日練習ルール ====================
class WeekendRuleScreen extends StatefulWidget {
  const WeekendRuleScreen({super.key});

  @override
  State<WeekendRuleScreen> createState() => _WeekendRuleScreenState();
}

class _WeekendRuleScreenState extends State<WeekendRuleScreen> {
  final allGrades = ['1年生', '2年生', '3年生', '4年生', '5年生', '6年生'];

  List<String> lowerGrades = ['1年生', '2年生', '3年生', '4年生'];
  List<String> upperGrades = ['5年生', '6年生'];

  int selectedWeekday = 6;
  int selectedWeekNumber = 1;
  bool isUpperAM = false;
  bool lowerOnly = false;
  bool upperOnly = false;
  List<Map<String, dynamic>> rules = [];
  int? editingIndex;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final prefs = await SharedPreferences.getInstance();

    final lower = prefs.getStringList('weekend_lower_grades');
    final upper = prefs.getStringList('weekend_upper_grades');
    if (lower != null) lowerGrades = lower;
    if (upper != null) upperGrades = upper;

    final list = prefs.getStringList('weekend_rules_v2') ?? [];
    if (list.isEmpty) {
      rules = [
        {
          'weekday': 6,
          'weekNumber': 1,
          'lowerTime': 'PM',
          'upperTime': 'AM',
          'enabled': true,
        },
        {
          'weekday': 7,
          'weekNumber': 2,
          'lowerTime': 'AM',
          'upperTime': 'PM',
          'enabled': true,
        },
        {
          'weekday': 6,
          'weekNumber': 3,
          'lowerTime': null,
          'upperTime': 'AM',
          'enabled': true,
        },
        {
          'weekday': 7,
          'weekNumber': 3,
          'lowerTime': 'PM',
          'upperTime': null,
          'enabled': true,
        },
        {
          'weekday': 6,
          'weekNumber': 4,
          'lowerTime': null,
          'upperTime': 'PM',
          'enabled': true,
        },
        {
          'weekday': 7,
          'weekNumber': 4,
          'lowerTime': 'AM',
          'upperTime': 'PM',
          'enabled': true,
        },
        {
          'weekday': 6,
          'weekNumber': 5,
          'lowerTime': 'AM',
          'upperTime': null,
          'enabled': true,
        },
      ];
    } else {
      rules = list.map((s) => jsonDecode(s) as Map<String, dynamic>).toList();
    }
    setState(() {});
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'weekend_rules_v2',
      rules.map((r) => jsonEncode(r)).toList(),
    );
    await prefs.setStringList('weekend_lower_grades', lowerGrades);
    await prefs.setStringList('weekend_upper_grades', upperGrades);
  }

  void _startEdit(int index) {
    final r = rules[index];
    setState(() {
      editingIndex = index;
      selectedWeekday = r['weekday'] as int;
      selectedWeekNumber = r['weekNumber'] as int;
      final lt = r['lowerTime'];
      final ut = r['upperTime'];
      lowerOnly = lt != null && ut == null;
      upperOnly = lt == null && ut != null;
      isUpperAM = (lt == 'PM' && ut == 'AM');
    });
  }

  void _cancelEdit() {
    setState(() {
      editingIndex = null;
      selectedWeekday = 6;
      selectedWeekNumber = 1;
      isUpperAM = false;
      lowerOnly = false;
      upperOnly = false;
    });
  }

  String _ruleLabel(Map<String, dynamic> r) {
    final lt = r['lowerTime'];
    final ut = r['upperTime'];
    final wd = r['weekday'] == 6 ? '土' : '日';
    final wn = r['weekNumber'];
    if (lt != null && ut != null) return '低学年$lt / 高学年$ut / 第$wn$wd曜';
    if (lt != null) return '低学年$ltのみ / 第$wn$wd曜';
    if (ut != null) return '高学年$utのみ / 第$wn$wd曜';
    return '第$wn$wd曜';
  }

  Future<void> _editCategories() async {
    final lowerSet = lowerGrades.toSet();
    final upperSet = upperGrades.toSet();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('学年カテゴリ設定'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('低学年', style: TextStyle(fontWeight: FontWeight.bold)),
              Wrap(
                spacing: 8,
                children: allGrades
                    .map(
                      (g) => FilterChip(
                        label: Text(g),
                        selected: lowerSet.contains(g),
                        onSelected: (v) => setState(
                          () => v ? lowerSet.add(g) : lowerSet.remove(g),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 16),
              const Text('高学年', style: TextStyle(fontWeight: FontWeight.bold)),
              Wrap(
                spacing: 8,
                children: allGrades
                    .map(
                      (g) => FilterChip(
                        label: Text(g),
                        selected: upperSet.contains(g),
                        onSelected: (v) => setState(
                          () => v ? upperSet.add(g) : upperSet.remove(g),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () async {
              setState(() {
                lowerGrades = lowerSet.toList()..sort();
                upperGrades = upperSet.toList()..sort();
              });
              await _save();
              Navigator.pop(context);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = editingIndex != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? '土日練習ルール（編集）' : '土日練習ルール')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: _editCategories,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue[200]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          '現在のカテゴリ',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.edit, size: 14, color: Colors.blue[700]),
                      ],
                    ),
                    Text(
                      '低学年: ${lowerGrades.join('・')}',
                      style: const TextStyle(fontSize: 13),
                    ),
                    Text(
                      '高学年: ${upperGrades.join('・')}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '曜日',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('土曜日'),
                  selected: selectedWeekday == 6,
                  onSelected: (_) => setState(() => selectedWeekday = 6),
                ),
                ChoiceChip(
                  label: const Text('日曜日'),
                  selected: selectedWeekday == 7,
                  onSelected: (_) => setState(() => selectedWeekday = 7),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              '第何週',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Wrap(
              spacing: 8,
              children: [1, 2, 3, 4, 5]
                  .map(
                    (n) => ChoiceChip(
                      label: Text('第$n'),
                      selected: selectedWeekNumber == n,
                      onSelected: (_) => setState(() => selectedWeekNumber = n),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),
            const Text(
              '振り分けパターン',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('低学年AM / 高学年PM'),
                  selected: !isUpperAM && !lowerOnly && !upperOnly,
                  onSelected: (_) => setState(() {
                    isUpperAM = false;
                    lowerOnly = false;
                    upperOnly = false;
                  }),
                ),
                ChoiceChip(
                  label: const Text('低学年PM / 高学年AM'),
                  selected: isUpperAM && !lowerOnly && !upperOnly,
                  onSelected: (_) => setState(() {
                    isUpperAM = true;
                    lowerOnly = false;
                    upperOnly = false;
                  }),
                ),
                ChoiceChip(
                  label: const Text('低学年のみ'),
                  selected: lowerOnly,
                  onSelected: (_) => setState(() {
                    lowerOnly = true;
                    upperOnly = false;
                    isUpperAM = false;
                  }),
                ),
                ChoiceChip(
                  label: const Text('高学年のみ'),
                  selected: upperOnly,
                  onSelected: (_) => setState(() {
                    upperOnly = true;
                    lowerOnly = false;
                    isUpperAM = false;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      String? lt;
                      String? ut;
                      if (lowerOnly) {
                        lt = isUpperAM ? 'PM' : 'AM';
                      } else if (upperOnly) {
                        ut = isUpperAM ? 'AM' : 'PM';
                      } else {
                        lt = isUpperAM ? 'PM' : 'AM';
                        ut = isUpperAM ? 'AM' : 'PM';
                      }
                      final newRule = {
                        'weekday': selectedWeekday,
                        'weekNumber': selectedWeekNumber,
                        'lowerTime': lt,
                        'upperTime': ut,
                        'enabled': true,
                      };
                      if (isEditing) {
                        rules[editingIndex!] = newRule;
                      } else {
                        rules.add(newRule);
                      }
                      await _save();
                      _cancelEdit();
                    },
                    child: Text(isEditing ? '変更を保存' : 'ルールを追加'),
                  ),
                ),
                if (isEditing) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _cancelEdit,
                    child: const Text('キャンセル'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              '登録済みルール（タップで編集）',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            ...rules.asMap().entries.map((entry) {
              final i = entry.key;
              final r = entry.value;
              final isEditingThis = editingIndex == i;
              return Card(
                color: isEditingThis ? Colors.yellow[50] : null,
                child: ListTile(
                  onTap: () => _startEdit(i),
                  leading: Switch(
                    value: r['enabled'] as bool,
                    onChanged: (v) async {
                      setState(() => rules[i]['enabled'] = v);
                      await _save();
                    },
                  ),
                  title: Text(_ruleLabel(r)),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () async {
                      setState(() => rules.removeAt(i));
                      if (editingIndex == i) _cancelEdit();
                      await _save();
                    },
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

// ==================== イベント登録 ====================
class EventScreen extends StatefulWidget {
  const EventScreen({super.key});

  @override
  State<EventScreen> createState() => _EventScreenState();
}

class _EventScreenState extends State<EventScreen> {
  final grades = ['1年生', '2年生', '3年生', '4年生', '5年生', '6年生'];
  final Set<String> selectedGrades = {};
  DateTime selectedDate = DateTime.now();
  final nameController = TextEditingController();
  final locationController = TextEditingController();
  final timeController = TextEditingController();
  List<Map<String, dynamic>> events = [];
  int? editingIndex;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('events') ?? [];
    events = list.map((s) => jsonDecode(s) as Map<String, dynamic>).toList();
    setState(() {});
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'events',
      events.map((e) => jsonEncode(e)).toList(),
    );
  }

  void _startEdit(int index) {
    final e = events[index];
    setState(() {
      editingIndex = index;
      selectedDate = DateTime.parse(e['date'] as String);
      selectedGrades.clear();
      selectedGrades.addAll((e['grades'] as List).cast<String>());
      nameController.text = e['name'] as String;
      locationController.text = e['location'] as String;
      timeController.text = e['time'] as String;
    });
  }

  void _cancelEdit() {
    setState(() {
      editingIndex = null;
      selectedDate = DateTime.now();
      selectedGrades.clear();
      nameController.clear();
      locationController.clear();
      timeController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = editingIndex != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? 'イベント（編集）' : 'イベント登録')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              title: const Text('日付'),
              subtitle: Text(
                '${selectedDate.year}/${selectedDate.month}/${selectedDate.day}',
              ),
              trailing: const Icon(Icons.calendar_today),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: selectedDate,
                  firstDate: DateTime(2024),
                  lastDate: DateTime(2030),
                );
                if (picked != null) setState(() => selectedDate = picked);
              },
            ),
            const Text(
              '対象学年',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Wrap(
              spacing: 8,
              children: grades
                  .map(
                    (g) => FilterChip(
                      label: Text(g),
                      selected: selectedGrades.contains(g),
                      onSelected: (v) => setState(
                        () => v
                            ? selectedGrades.add(g)
                            : selectedGrades.remove(g),
                      ),
                    ),
                  )
                  .toList(),
            ),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'イベント名（例: TM, 市内大会）',
              ),
            ),
            TextField(
              controller: locationController,
              decoration: const InputDecoration(labelText: '場所（例: 多目的G, 高司G）'),
            ),
            TextField(
              controller: timeController,
              decoration: const InputDecoration(
                labelText: '時間（例: 10:00開始, 13:00-15:00）',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      if (selectedGrades.isEmpty ||
                          nameController.text.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('学年とイベント名を入力してください')),
                        );
                        return;
                      }
                      final newEvent = {
                        'date': selectedDate.toIso8601String(),
                        'grades': selectedGrades.toList()..sort(),
                        'name': nameController.text,
                        'location': locationController.text,
                        'time': timeController.text,
                      };
                      if (isEditing) {
                        events[editingIndex!] = newEvent;
                      } else {
                        events.add(newEvent);
                      }
                      await _save();
                      _cancelEdit();
                    },
                    child: Text(isEditing ? '変更を保存' : 'イベントを追加'),
                  ),
                ),
                if (isEditing) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _cancelEdit,
                    child: const Text('キャンセル'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              '登録済みイベント（タップで編集）',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            ...events.asMap().entries.map((entry) {
              final i = entry.key;
              final e = entry.value;
              final d = DateTime.parse(e['date'] as String);
              final isEditingThis = editingIndex == i;
              return Card(
                color: isEditingThis ? Colors.yellow[50] : null,
                child: ListTile(
                  onTap: () => _startEdit(i),
                  title: Text('${d.month}/${d.day} ${e['name']}'),
                  subtitle: Text(
                    '${(e['grades'] as List).join('・')} / ${e['location']} / ${e['time']}',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () async {
                      setState(() => events.removeAt(i));
                      if (editingIndex == i) _cancelEdit();
                      await _save();
                    },
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

// ==================== お知らせ ====================
class NoticeScreen extends StatefulWidget {
  const NoticeScreen({super.key});

  @override
  State<NoticeScreen> createState() => _NoticeScreenState();
}

class _NoticeScreenState extends State<NoticeScreen> {
  final controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    controller.text = prefs.getString('schedule_notice') ?? '';
    setState(() {});
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('schedule_notice', controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('お知らせ')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'プレビューとPDFの下部に表示されるお知らせを記入してください。',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 6,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: '例: 11月の大会は雨天順延となります。',
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () async {
                await _save();
                if (mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('保存しました')));
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== スケジュール生成・PDF出力 ====================
class PreviewScreen extends StatefulWidget {
  const PreviewScreen({super.key});

  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  int selectedYear = DateTime.now().year;
  int selectedStartMonth = DateTime.now().month;
  List<Map<String, dynamic>>? scheduleData;
  bool isLoading = false;
  String noteText = '火・木: 放課 16:00~\n土日: AM 9:00~ / PM 13:00~';
  String noticeText = '';

  final lowerGrades = ['1年生', '2年生', '3年生', '4年生'];
  final upperGrades = ['5年生', '6年生'];
  final weekdays = ['月', '火', '水', '木', '金', '土', '日'];

  @override
  void initState() {
    super.initState();
    _loadNote();
    _loadNotice();
  }

  String _buildMonthRangeText() {
    final startMonth = selectedStartMonth;
    final endMonth = ((selectedStartMonth + 2 - 1) % 12) + 1;
    final endYear = selectedYear + ((selectedStartMonth + 2 - 1) ~/ 12);
    if (endYear == selectedYear) {
      return '$selectedYear年${startMonth}月~${endMonth}月';
    } else {
      return '$selectedYear年${startMonth}月~${endYear}年${endMonth}月';
    }
  }

  Future<void> _loadNote() async {
    final prefs = await SharedPreferences.getInstance();
    noteText = prefs.getString('schedule_note') ?? noteText;
    setState(() {});
  }

  Future<void> _saveNote(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('schedule_note', value);
  }

  Future<void> _loadNotice() async {
    final prefs = await SharedPreferences.getInstance();
    noticeText = prefs.getString('schedule_notice') ?? '';
    setState(() {});
  }

  Future<void> _saveNotice(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('schedule_notice', value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('スケジュール生成・PDF出力')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<int>(
                  value: selectedYear,
                  items: [for (int y = 2026; y <= 2036; y++) y]
                      .map(
                        (y) => DropdownMenuItem(value: y, child: Text('$y年')),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => selectedYear = v!),
                ),
                const SizedBox(width: 8),
                DropdownButton<int>(
                  value: selectedStartMonth,
                  items: List.generate(12, (i) => i + 1)
                      .map(
                        (m) => DropdownMenuItem(value: m, child: Text('$m月開始')),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => selectedStartMonth = v!),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: isLoading ? null : _generate,
                  child: isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('生成'),
                ),
                ElevatedButton.icon(
                  onPressed: scheduleData == null || isLoading
                      ? null
                      : _previewPdf,
                  icon: const Icon(Icons.picture_as_pdf, size: 16),
                  label: const Text('プレビュー'),
                ),
                ElevatedButton.icon(
                  onPressed: scheduleData == null || isLoading
                      ? null
                      : _sharePdf,
                  icon: const Icon(Icons.share, size: 16),
                  label: const Text('共有'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Icon(Icons.access_time, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () async {
                      final controller = TextEditingController(text: noteText);
                      await showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('練習時間の注釈を編集'),
                          content: TextField(
                            controller: controller,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('キャンセル'),
                            ),
                            TextButton(
                              onPressed: () {
                                setState(() => noteText = controller.text);
                                _saveNote(controller.text);
                                Navigator.pop(context);
                              },
                              child: const Text('保存'),
                            ),
                          ],
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: Text(
                        noteText.isEmpty ? '（注釈をタップして編集）' : noteText,
                        style: TextStyle(
                          fontSize: 11,
                          color: noteText.isEmpty
                              ? Colors.grey
                              : Colors.black87,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: scheduleData == null
                ? const Center(child: Text('「生成」ボタンを押してください'))
                : _buildPreview(),
          ),
        ],
      ),
    );
  }

  Widget _buildPreview() {
    final months = <String>[];
    for (final item in scheduleData!) {
      final d = DateTime.parse(item['date'] as String);
      final key = '${d.year}年${d.month}月';
      if (!months.contains(key)) months.add(key);
    }

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: months
                    .map((monthKey) => _buildMonthCard(monthKey))
                    .toList(),
              ),
              GestureDetector(
                onTap: () async {
                  final controller = TextEditingController(text: noticeText);
                  await showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('お知らせを編集'),
                      content: TextField(
                        controller: controller,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'お知らせを入力',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('キャンセル'),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() => noticeText = controller.text);
                            _saveNotice(controller.text);
                            Navigator.pop(context);
                          },
                          child: const Text('保存'),
                        ),
                      ],
                    ),
                  );
                },
                child: Container(
                  width: months.length * 440.0,
                  margin: const EdgeInsets.only(top: 8, left: 6, right: 6),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.yellow.shade50,
                    border: Border.all(color: Colors.black54),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.notifications,
                        size: 16,
                        color: Colors.orange.shade700,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: noticeText.isEmpty
                            ? Text(
                                '（お知らせをタップして編集）',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey,
                                ),
                              )
                            : Text(
                                '【お知らせ】$noticeText',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.black,
                                  height: 1.4,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMonthCard(String monthKey) {
    final monthItems = scheduleData!.where((item) {
      final d = DateTime.parse(item['date'] as String);
      return '${d.year}年${d.month}月' == monthKey;
    }).toList();

    return Card(
      margin: const EdgeInsets.all(6),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              monthKey,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Table(
              columnWidths: const {
                0: FixedColumnWidth(32),
                1: FixedColumnWidth(44),
                2: FixedColumnWidth(100),
                3: FixedColumnWidth(100),
                4: FixedColumnWidth(150),
              },
              border: TableBorder.all(color: Colors.grey.shade400, width: 0.5),
              children: [
                _buildHeaderRow(),
                ...monthItems.map((item) => _buildDataRow(item)).toList(),
              ],
            ),
          ],
        ),
      ),
    );
  }

  TableRow _buildHeaderRow() {
    return TableRow(
      decoration: BoxDecoration(color: Colors.grey.shade200),
      children: const [
        Padding(
          padding: EdgeInsets.all(3),
          child: Text(
            '日',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
          ),
        ),
        Padding(
          padding: EdgeInsets.all(3),
          child: Text(
            '曜',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
          ),
        ),
        Padding(
          padding: EdgeInsets.all(3),
          child: Text(
            '低学年\n(1~4年)',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 9),
          ),
        ),
        Padding(
          padding: EdgeInsets.all(3),
          child: Text(
            '高学年\n(5~6年)',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 9),
          ),
        ),
        Padding(
          padding: EdgeInsets.all(3),
          child: Text(
            'イベント',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  TableRow _buildDataRow(Map<String, dynamic> item) {
    final d = DateTime.parse(item['date'] as String);
    final wd = d.weekday;
    final holidayName = item['holiday'] as String?;
    final practice = item['practice'] as Map<String, dynamic>;
    final events = item['events'] as Map<String, dynamic>;

    Color wdColor = Colors.black;
    Color? bg;
    if (wd == 6) {
      wdColor = Colors.blue;
      bg = Colors.blue.shade50;
    } else if (wd == 7) {
      wdColor = Colors.red;
      bg = Colors.red.shade50;
    } else if (holidayName != null) {
      wdColor = Colors.orange;
      bg = Colors.orange.shade50;
    }

    final lowerPractice = _aggregatePractice(practice, lowerGrades);
    final upperPractice = _aggregatePractice(practice, upperGrades);
    final allEvents = _aggregateEvents(events);

    return TableRow(
      decoration: BoxDecoration(color: bg),
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          alignment: Alignment.center,
          constraints: const BoxConstraints(minHeight: 28),
          child: Text(
            '${d.day}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10, color: wdColor),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 2),
          alignment: Alignment.center,
          constraints: const BoxConstraints(minHeight: 28),
          child: holidayName != null
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    holidayName,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 8,
                      color: Colors.orange[800],
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              : Text(
                  '(${weekdays[wd - 1]})',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 9, color: wdColor),
                ),
        ),
        GestureDetector(
          onTap: () => _editPracticeCellGroup(context, d, 'lower', practice),
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.all(3),
            alignment: Alignment.center,
            constraints: const BoxConstraints(minHeight: 28),
            color: lowerPractice == 'なし' ? Colors.grey.shade100 : null,
            child: _practiceCellContent(lowerPractice),
          ),
        ),
        GestureDetector(
          onTap: () => _editPracticeCellGroup(context, d, 'upper', practice),
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.all(3),
            alignment: Alignment.center,
            constraints: const BoxConstraints(minHeight: 28),
            color: upperPractice == 'なし' ? Colors.grey.shade100 : null,
            child: _practiceCellContent(upperPractice),
          ),
        ),
        GestureDetector(
          onTap: () => _editEventCellMerged(context, d, allEvents),
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.all(3),
            alignment: Alignment.center,
            constraints: const BoxConstraints(minHeight: 28),
            color: allEvents.isNotEmpty ? Colors.orange.shade50 : null,
            child: _eventCellContent(allEvents),
          ),
        ),
      ],
    );
  }

  String? _aggregatePractice(
    Map<String, dynamic> practice,
    List<String> grades,
  ) {
    final values = <String>{};
    for (final g in grades) {
      if (practice.containsKey(g)) values.add(practice[g] as String);
    }
    if (values.isEmpty) return null;
    if (values.length == 1) return values.first;
    return values.join('/');
  }

  List<Map<String, dynamic>> _aggregateEvents(Map<String, dynamic> events) {
    final map = <String, Map<String, dynamic>>{};
    for (final entry in events.entries) {
      final g = entry.key;
      final e = entry.value as Map<String, dynamic>;
      final key = '${e['name']}|${e['location']}|${e['time']}';
      if (!map.containsKey(key)) {
        map[key] = {...e, 'grades': <String>{}};
      }
      (map[key]!['grades'] as Set<String>).add(g);
    }
    return map.values.toList();
  }

  String _eventGradeLabel(Set<String> gradeSet) {
    final nums = gradeSet.map((g) => g.replaceAll('年生', '')).toList()
      ..sort((a, b) => int.parse(a).compareTo(int.parse(b)));
    return '${nums.join('・')}年';
  }

  Widget _practiceCellContent(String? practice) {
    if (practice == null) {
      return const Text(
        '-',
        style: TextStyle(fontSize: 10, color: Colors.grey),
        textAlign: TextAlign.center,
      );
    }
    if (practice == 'なし') {
      return const Text(
        'なし',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
        ),
        textAlign: TextAlign.center,
      );
    }
    return Text(
      practice,
      style: const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.bold,
        color: Colors.black,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _eventCellContent(List<Map<String, dynamic>> events) {
    if (events.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: events.map((e) {
        final label = _eventGradeLabel(e['grades'] as Set<String>);
        return Container(
          margin: const EdgeInsets.only(bottom: 1),
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.orange.shade100,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: Colors.orange.shade300, width: 0.5),
          ),
          child: Text(
            '[$label] ${e['name']}\n${e['time']} ${e['location']}',
            style: TextStyle(
              fontSize: 9,
              color: Colors.orange.shade900,
              height: 1.2,
            ),
            textAlign: TextAlign.center,
          ),
        );
      }).toList(),
    );
  }

  Future<void> _editPracticeCellGroup(
    BuildContext context,
    DateTime date,
    String group,
    Map<String, dynamic> practice,
  ) async {
    final targetGrades = group == 'lower' ? lowerGrades : upperGrades;
    final existing = targetGrades
        .map((g) => practice[g] as String?)
        .where((v) => v != null)
        .toSet();
    String? selectedTime = existing.isNotEmpty ? existing.first : null;

    final result = await showDialog<String?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx2, setState2) => AlertDialog(
          title: Text(
            '${date.month}/${date.day} ${group == 'lower' ? '低学年' : '高学年'} 練習',
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Wrap(
              spacing: 8,
              children: ['放課後', 'AM', 'PM', 'なし', '削除']
                  .map(
                    (t) => ChoiceChip(
                      label: Text(t),
                      selected: selectedTime == t,
                      onSelected: (_) => setState2(() => selectedTime = t),
                    ),
                  )
                  .toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text('キャンセル'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, selectedTime),
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );

    if (result != null) {
      setState(() {
        for (final item in scheduleData!) {
          final d = DateTime.parse(item['date'] as String);
          if (d.year == date.year &&
              d.month == date.month &&
              d.day == date.day) {
            final p = item['practice'] as Map<String, dynamic>;
            if (result == '削除') {
              for (final g in targetGrades) p.remove(g);
            } else {
              for (final g in targetGrades) p[g] = result;
            }
            break;
          }
        }
      });
      await _savePracticeOverride(date, group, result);
    }
  }

  Future<void> _savePracticeOverride(
    DateTime date,
    String group,
    String? value,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final overridesStr = prefs.getString('practice_overrides') ?? '{}';
    final overrides = jsonDecode(overridesStr) as Map<String, dynamic>;
    final dateKey =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    if (!overrides.containsKey(dateKey)) {
      overrides[dateKey] = <String, dynamic>{};
    }
    final dayMap = overrides[dateKey] as Map<String, dynamic>;

    final targetGrades = group == 'lower' ? lowerGrades : upperGrades;

    if (value == '削除') {
      for (final g in targetGrades) dayMap.remove(g);
    } else {
      for (final g in targetGrades) dayMap[g] = value;
    }

    if (dayMap.isEmpty) {
      overrides.remove(dateKey);
    }

    await prefs.setString('practice_overrides', jsonEncode(overrides));
  }

  Future<void> _editEventCellMerged(
    BuildContext context,
    DateTime date,
    List<Map<String, dynamic>> existingEvents,
  ) async {
    final result = await showDialog<Map<String, dynamic>?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${date.month}/${date.day} イベント'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (existingEvents.isNotEmpty) ...[
                  const Text(
                    '登録済みイベント（タップで編集）',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...existingEvents.map((e) {
                    final label = _eventGradeLabel(e['grades'] as Set<String>);
                    return ListTile(
                      dense: true,
                      title: Text('[$label] ${e['name']}'),
                      subtitle: Text('${e['time']} ${e['location']}'),
                      trailing: IconButton(
                        icon: const Icon(
                          Icons.delete,
                          color: Colors.red,
                          size: 20,
                        ),
                        onPressed: () => Navigator.pop(ctx, {
                          'action': 'delete',
                          'event': e,
                        }),
                      ),
                      onTap: () =>
                          Navigator.pop(ctx, {'action': 'edit', 'event': e}),
                    );
                  }),
                  const Divider(),
                ],
                Center(
                  child: TextButton.icon(
                    onPressed: () => Navigator.pop(ctx, {'action': 'add'}),
                    icon: const Icon(Icons.add),
                    label: const Text('新規イベントを追加'),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );

    if (result == null) return;
    final action = result['action'] as String;

    if (action == 'delete') {
      _removeEventByKey(date, result['event'] as Map<String, dynamic>);
      return;
    }
    if (action == 'edit' || action == 'add') {
      await _showEventEditDialog(
        date,
        action == 'edit' ? result['event'] as Map<String, dynamic> : null,
      );
    }
  }

  Future<void> _showEventEditDialog(
    DateTime date,
    Map<String, dynamic>? existing,
  ) async {
    final nameCtrl = TextEditingController(text: existing?['name'] ?? '');
    final locCtrl = TextEditingController(text: existing?['location'] ?? '');
    final timeCtrl = TextEditingController(text: existing?['time'] ?? '');
    final allGrades = ['1年生', '2年生', '3年生', '4年生', '5年生', '6年生'];
    final selectedGrades = <String>{};

    if (existing != null) {
      selectedGrades.addAll(existing['grades'] as Set<String>);
    }

    final result = await showDialog<Map<String, dynamic>?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx2, setState2) => AlertDialog(
          title: Text(
            '${date.month}/${date.day} イベント ${existing != null ? '編集' : '追加'}',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '対象学年（複数選択可）',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('全学年'),
                      selected: selectedGrades.length == allGrades.length,
                      onSelected: (v) => setState2(() {
                        if (v) {
                          selectedGrades.addAll(allGrades);
                        } else {
                          selectedGrades.clear();
                        }
                      }),
                    ),
                    ...allGrades.map(
                      (g) => FilterChip(
                        label: Text(g),
                        selected: selectedGrades.contains(g),
                        onSelected: (v) => setState2(
                          () => v
                              ? selectedGrades.add(g)
                              : selectedGrades.remove(g),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'イベント名'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: locCtrl,
                  decoration: const InputDecoration(labelText: '場所'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: timeCtrl,
                  decoration: const InputDecoration(labelText: '時間'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text('キャンセル'),
            ),
            TextButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty || selectedGrades.isEmpty) {
                  Navigator.pop(ctx, null);
                  return;
                }
                Navigator.pop(ctx, {
                  'name': nameCtrl.text.trim(),
                  'location': locCtrl.text.trim(),
                  'time': timeCtrl.text.trim(),
                  'grades': selectedGrades.toList()..sort(),
                });
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );

    if (result == null) return;

    setState(() {
      for (final item in scheduleData!) {
        final d = DateTime.parse(item['date'] as String);
        if (d.year == date.year && d.month == date.month && d.day == date.day) {
          final evts = item['events'] as Map<String, dynamic>;
          final pract = item['practice'] as Map<String, dynamic>;

          if (existing != null) {
            final oldKey =
                '${existing['name']}|${existing['location']}|${existing['time']}';
            for (final g in allGrades) {
              if (evts.containsKey(g)) {
                final e = evts[g] as Map<String, dynamic>;
                if ('${e['name']}|${e['location']}|${e['time']}' == oldKey)
                  evts.remove(g);
              }
            }
          }

          final targetGrades = result['grades'] as List<String>;
          for (final g in targetGrades) {
            evts[g] = {
              'name': result['name'],
              'location': result['location'],
              'time': result['time'],
            };
            pract.remove(g);
          }
          break;
        }
      }
    });
    _syncEventToPrefs(date);
  }

  void _removeEventByKey(DateTime date, Map<String, dynamic> evt) {
    final key = '${evt['name']}|${evt['location']}|${evt['time']}';
    setState(() {
      for (final item in scheduleData!) {
        final d = DateTime.parse(item['date'] as String);
        if (d.year == date.year && d.month == date.month && d.day == date.day) {
          final evts = item['events'] as Map<String, dynamic>;
          for (final g in [...lowerGrades, ...upperGrades]) {
            if (evts.containsKey(g)) {
              final e = evts[g] as Map<String, dynamic>;
              if ('${e['name']}|${e['location']}|${e['time']}' == key)
                evts.remove(g);
            }
          }
          break;
        }
      }
    });
    _syncEventToPrefs(date);
  }

  Future<void> _syncEventToPrefs(DateTime date) async {
    final prefs = await SharedPreferences.getInstance();
    final evtList = prefs.getStringList('events') ?? [];
    final prefEvents = evtList
        .map((s) => jsonDecode(s) as Map<String, dynamic>)
        .toList();

    prefEvents.removeWhere((e) {
      final ed = DateTime.parse(e['date'] as String);
      return ed.year == date.year &&
          ed.month == date.month &&
          ed.day == date.day;
    });

    for (final item in scheduleData!) {
      final d = DateTime.parse(item['date'] as String);
      if (d.year == date.year && d.month == date.month && d.day == date.day) {
        final evts = item['events'] as Map<String, dynamic>;
        final groups = <String, List<String>>{};
        for (final entry in evts.entries) {
          final e = entry.value as Map<String, dynamic>;
          final k = '${e['name']}|${e['location']}|${e['time']}';
          groups.putIfAbsent(k, () => []).add(entry.key);
        }
        for (final entry in groups.entries) {
          final parts = entry.key.split('|');
          prefEvents.add({
            'date': date.toIso8601String(),
            'grades': entry.value,
            'name': parts[0],
            'location': parts[1],
            'time': parts[2],
          });
        }
        break;
      }
    }
    await prefs.setStringList(
      'events',
      prefEvents.map((e) => jsonEncode(e)).toList(),
    );
  }

  Future<void> _generate() async {
    setState(() => isLoading = true);
    final prefs = await SharedPreferences.getInstance();

    final wdrList =
        prefs.getStringList('weekday_rules') ??
        [
          '{"grades":["1年生","2年生","3年生","4年生","5年生","6年生"],"weekdays":[2,4],"time":"放課後","enabled":true}',
        ];
    var werList = prefs.getStringList('weekend_rules_v2') ?? [];
    if (werList.isEmpty) {
      werList = [
        '{"weekday":6,"weekNumber":1,"lowerTime":"PM","upperTime":"AM","enabled":true}',
        '{"weekday":7,"weekNumber":2,"lowerTime":"AM","upperTime":"PM","enabled":true}',
        '{"weekday":6,"weekNumber":3,"lowerTime":null,"upperTime":"AM","enabled":true}',
        '{"weekday":7,"weekNumber":3,"lowerTime":"PM","upperTime":null,"enabled":true}',
        '{"weekday":6,"weekNumber":4,"lowerTime":null,"upperTime":"PM","enabled":true}',
        '{"weekday":7,"weekNumber":4,"lowerTime":"AM","upperTime":"PM","enabled":true}',
        '{"weekday":6,"weekNumber":5,"lowerTime":"AM","upperTime":null,"enabled":true}',
      ];
    }
    final evtList = prefs.getStringList('events') ?? [];
    final lowerList =
        prefs.getStringList('weekend_lower_grades') ??
        ['1年生', '2年生', '3年生', '4年生'];
    final upperList =
        prefs.getStringList('weekend_upper_grades') ?? ['5年生', '6年生'];

    final weekdayRules = wdrList
        .map((s) => jsonDecode(s) as Map<String, dynamic>)
        .toList();
    final weekendRules = werList
        .map((s) => jsonDecode(s) as Map<String, dynamic>)
        .toList();
    final eventItems = evtList
        .map((s) => jsonDecode(s) as Map<String, dynamic>)
        .toList();

    final result = <Map<String, dynamic>>[];
    for (int m = 0; m < 3; m++) {
      final month = selectedStartMonth + m;
      final year = selectedYear + (month > 12 ? 1 : 0);
      final actualMonth = month > 12 ? month - 12 : month;
      final daysInMonth = DateTime(year, actualMonth + 1, 0).day;
      final swap = actualMonth % 2 == 0;

      for (int day = 1; day <= daysInMonth; day++) {
        final date = DateTime(year, actualMonth, day);
        final weekday = date.weekday;
        final holidayName = HolidayCalculator.getHolidayName(date);
        final practice = <String, dynamic>{};
        final events = <String, dynamic>{};

        if (holidayName == null) {
          if (weekday >= 1 && weekday <= 5) {
            for (final rule in weekdayRules) {
              if (rule['enabled'] == false) continue;
              if (rule['time'] == 'なし') continue;
              if (!(rule['weekdays'] as List).contains(weekday)) continue;
              for (final g in rule['grades'] as List) {
                practice[g as String] = rule['time'] as String;
              }
            }
          }
          if (weekday >= 6) {
            final wn = getWeekNumber(date);
            for (final rule in weekendRules) {
              if (rule['enabled'] == false) continue;
              if (rule['weekday'] != weekday) continue;
              if (rule['weekNumber'] != wn) continue;
              String? lt = rule['lowerTime'] as String?;
              String? ut = rule['upperTime'] as String?;
              // 偶数月の入れ替えを一時的に無効化
              // if (swap && lt != null && ut != null) {
              //   final tmp = lt;
              //   lt = ut;
              //   ut = tmp;
              // }
              if (lt != null) for (final g in lowerList) practice[g] = lt;
              if (ut != null) for (final g in upperList) practice[g] = ut;
            }
          }
        }

        // 練習時間の上書きを適用
        final overrideStr = prefs.getString('practice_overrides') ?? '{}';
        final overrides = jsonDecode(overrideStr) as Map<String, dynamic>;
        final dateKey =
            '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
        if (overrides.containsKey(dateKey)) {
          final dayOverrides = overrides[dateKey] as Map<String, dynamic>;
          for (final entry in dayOverrides.entries) {
            practice[entry.key] = entry.value;
          }
        }

        for (final evt in eventItems) {
          final evtDate = DateTime.parse(evt['date'] as String);
          if (evtDate.year == year &&
              evtDate.month == actualMonth &&
              evtDate.day == day) {
            for (final g in evt['grades'] as List) {
              events[g as String] = {
                'name': evt['name'] as String,
                'location': evt['location'] as String,
                'time': evt['time'] as String,
              };
              practice.remove(g);
            }
          }
        }

        result.add({
          'date': date.toIso8601String(),
          'practice': practice,
          'events': events,
          'holiday': holidayName,
        });
      }
    }
    setState(() {
      scheduleData = result;
      isLoading = false;
    });
  }

  Future<pw.Document> _buildPdf() async {
    final fontData = await rootBundle.load(
      'assets/fonts/NotoSansJP-Regular.ttf',
    );
    final font = pw.Font.ttf(fontData);
    final pdf = pw.Document();

    final months = <String>[];
    for (final item in scheduleData!) {
      final d = DateTime.parse(item['date'] as String);
      final key = '${d.year}年${d.month}月';
      if (!months.contains(key)) months.add(key);
    }

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(6),
        build: (context) {
          final pdfChildren = <pw.Widget>[
            pw.Text(
              'サッカー部 練習・イベント予定表',
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                font: font,
              ),
            ),
            pw.SizedBox(height: 1),
            pw.Text(
              _buildMonthRangeText(),
              style: pw.TextStyle(fontSize: 6, font: font),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              '【練習時間】$noteText',
              style: pw.TextStyle(fontSize: 5, font: font),
            ),
            pw.SizedBox(height: 3),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.start,
              children: months.map((monthKey) {
                final monthItems = scheduleData!.where((item) {
                  final d = DateTime.parse(item['date'] as String);
                  return '${d.year}年${d.month}月' == monthKey;
                }).toList();
                return pw.Container(
                  width: (PdfPageFormat.a4.landscape.availableWidth - 12) / 3,
                  padding: const pw.EdgeInsets.symmetric(horizontal: 2),
                  child: _buildPdfMonthTable(monthKey, monthItems, font),
                );
              }).toList(),
            ),
          ];
          if (noticeText.isNotEmpty) {
            pdfChildren.add(
              pw.Container(
                margin: const pw.EdgeInsets.only(top: 4),
                padding: const pw.EdgeInsets.all(4),
                decoration: pw.BoxDecoration(
                  color: PdfColors.yellow50,
                  border: pw.Border.all(color: PdfColors.black),
                ),
                child: pw.Text(
                  '【お知らせ】$noticeText',
                  style: pw.TextStyle(
                    fontSize: 7,
                    font: font,
                    color: PdfColors.black,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            );
          }
          return pw.FittedBox(
            fit: pw.BoxFit.scaleDown,
            alignment: pw.Alignment.topLeft,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisSize: pw.MainAxisSize.min,
              children: pdfChildren,
            ),
          );
        },
      ),
    );
    return pdf;
  }

  pw.Widget _buildPdfMonthTable(
    String monthKey,
    List<Map<String, dynamic>> monthItems,
    pw.Font font,
  ) {
    final textStyle = pw.TextStyle(font: font, fontSize: 6);
    final boldStyle = pw.TextStyle(
      font: font,
      fontSize: 6,
      fontWeight: pw.FontWeight.bold,
    );
    final headerStyle = pw.TextStyle(
      font: font,
      fontSize: 6.5,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.white,
    );

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          monthKey,
          style: pw.TextStyle(
            font: font,
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Table(
          columnWidths: const {
            0: pw.FixedColumnWidth(18),
            1: pw.FixedColumnWidth(28),
            2: pw.FlexColumnWidth(1),
            3: pw.FlexColumnWidth(1),
            4: pw.FlexColumnWidth(1.4),
          },
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey700),
              children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.all(2),
                  child: pw.Text(
                    '日',
                    style: headerStyle,
                    textAlign: pw.TextAlign.center,
                  ),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(2),
                  child: pw.Text(
                    '曜',
                    style: headerStyle,
                    textAlign: pw.TextAlign.center,
                  ),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(2),
                  child: pw.Text(
                    '低学年(1~4)',
                    style: headerStyle,
                    textAlign: pw.TextAlign.center,
                  ),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(2),
                  child: pw.Text(
                    '高学年(5~6)',
                    style: headerStyle,
                    textAlign: pw.TextAlign.center,
                  ),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(2),
                  child: pw.Text(
                    'イベント',
                    style: headerStyle,
                    textAlign: pw.TextAlign.center,
                  ),
                ),
              ],
            ),
            ...monthItems.map(
              (item) => _buildPdfDataRow(item, textStyle, boldStyle),
            ),
          ],
        ),
      ],
    );
  }

  pw.TableRow _buildPdfDataRow(
    Map<String, dynamic> item,
    pw.TextStyle textStyle,
    pw.TextStyle boldStyle,
  ) {
    final d = DateTime.parse(item['date'] as String);
    final wd = d.weekday;
    final holidayName = item['holiday'] as String?;
    final practice = item['practice'] as Map<String, dynamic>;
    final events = item['events'] as Map<String, dynamic>;

    PdfColor wdColor = PdfColors.black;
    PdfColor bg = PdfColors.white;
    if (wd == 6) {
      wdColor = PdfColors.blue700;
      bg = PdfColors.blue50;
    } else if (wd == 7) {
      wdColor = PdfColors.red700;
      bg = PdfColors.red50;
    } else if (holidayName != null) {
      wdColor = PdfColors.orange700;
      bg = PdfColors.orange50;
    }

    final lowerPractice = _aggregatePractice(practice, lowerGrades);
    final upperPractice = _aggregatePractice(practice, upperGrades);
    final allEvents = _aggregateEvents(events);

    return pw.TableRow(
      decoration: pw.BoxDecoration(color: bg),
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.all(2),
          child: pw.Text(
            '${d.day}',
            style: textStyle.copyWith(color: wdColor),
            textAlign: pw.TextAlign.center,
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(1),
          child: holidayName != null
              ? pw.Text(
                  holidayName,
                  style: textStyle.copyWith(
                    color: PdfColors.orange800,
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 4.5,
                  ),
                  textAlign: pw.TextAlign.center,
                )
              : pw.Text(
                  '(${weekdays[wd - 1]})',
                  style: textStyle.copyWith(color: wdColor),
                  textAlign: pw.TextAlign.center,
                ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(2),
          child: lowerPractice != null
              ? pw.Text(
                  lowerPractice,
                  style: lowerPractice == 'なし'
                      ? textStyle.copyWith(color: PdfColors.grey600)
                      : boldStyle.copyWith(color: PdfColors.black),
                  textAlign: pw.TextAlign.center,
                )
              : pw.SizedBox.shrink(),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(2),
          child: upperPractice != null
              ? pw.Text(
                  upperPractice,
                  style: upperPractice == 'なし'
                      ? textStyle.copyWith(color: PdfColors.grey600)
                      : boldStyle.copyWith(color: PdfColors.black),
                  textAlign: pw.TextAlign.center,
                )
              : pw.SizedBox.shrink(),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(2),
          child: allEvents.isNotEmpty
              ? _pdfEventStack(allEvents, textStyle)
              : pw.SizedBox.shrink(),
        ),
      ],
    );
  }

  pw.Widget _pdfEventStack(
    List<Map<String, dynamic>> events,
    pw.TextStyle textStyle,
  ) {
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: events.map((e) {
        final label = _eventGradeLabel(e['grades'] as Set<String>);
        return pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 1),
          padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 1),
          decoration: pw.BoxDecoration(
            color: PdfColors.orange100,
            borderRadius: pw.BorderRadius.circular(1),
          ),
          child: pw.Text(
            '[$label] ${e['name']}\n${e['time']} ${e['location']}',
            style: textStyle.copyWith(
              color: PdfColors.orange900,
              fontSize: 5.5,
            ),
            textAlign: pw.TextAlign.center,
          ),
        );
      }).toList(),
    );
  }

  Future<void> _previewPdf() async {
    setState(() => isLoading = true);
    try {
      final pdf = await _buildPdf();
      final bytes = await pdf.save();

      if (kIsWeb) {
        final blob = html.Blob([bytes], 'application/pdf');
        final url = html.Url.createObjectUrlFromBlob(blob);
        html.window.open(url, '_blank');
        html.Url.revokeObjectUrl(url);
      } else {
        await Printing.layoutPdf(
          format: PdfPageFormat.a4.landscape,
          onLayout: (format) => bytes,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('プレビューエラー: $e')));
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _sharePdf() async {
    setState(() => isLoading = true);
    try {
      final pdf = await _buildPdf();
      final bytes = await pdf.save();
      final filename =
          'soccer_schedule_${selectedYear}_${selectedStartMonth}.pdf';

      if (kIsWeb) {
        final xFile = XFile.fromData(
          bytes,
          name: filename,
          mimeType: 'application/pdf',
        );
        await Share.shareXFiles([xFile], text: 'サッカースケジュール');
      } else {
        await Printing.sharePdf(bytes: bytes, filename: filename);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('PDFエラー: $e')));
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }
}
