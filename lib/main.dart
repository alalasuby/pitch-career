import 'dart:async';
import 'dart:convert';
import 'dart:math' show max, min;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'career.dart';

part 'market_chart.dart';

const _background = Color(0xff0c141d);
const _panel = Color(0xff14212c);
const _line = Color(0xff2a3b49);
const _ink = Color(0xfff1f5f1);
const _muted = Color(0xffa4b5be);
const _lime = Color(0xffc2f96d);
const _gold = Color(0xffffd483);
const _goldFrame = Color(0xffb79051);
const _loss = Color(0xffffc0b6);
const _growthPop = 260;
const _campBeat = 320;
int _growthDelay(int index) => 140 + index * 190;
typedef _GrowthTile = ({Ability ability, int gain, String? detail});
typedef _StatEntry = ({String name, String club, bool own, int played, Map<String, num?> values, SquadPlayer? player});
typedef _RankedStat = ({_StatEntry entry, int rank, String amount});

final _normalTheme = _buildCareerTheme();
final _hotStreakTheme = _buildCareerTheme(hotStreak: true);

ThemeData _buildCareerTheme({bool hotStreak = false}) {
  final accent = hotStreak ? _gold : _lime;
  final line = hotStreak ? _goldFrame : _line;
  final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark)
      .copyWith(primary: accent, onPrimary: _background, surface: _panel, onSurface: _ink, outline: line);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: _background,
    dividerTheme: DividerThemeData(color: line),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(46),
        foregroundColor: _ink,
        side: BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    ),
    chipTheme: hotStreak ? const ChipThemeData(side: BorderSide(color: _goldFrame)) : null,
    inputDecorationTheme: InputDecorationTheme(
      border: const OutlineInputBorder(),
      enabledBorder: hotStreak ? const OutlineInputBorder(borderSide: BorderSide(color: _goldFrame)) : null,
    ),
  );
}

Color _frameColor(BuildContext context, [Color standard = _line]) =>
    Theme.of(context).colorScheme.outline == _goldFrame ? _goldFrame : standard;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final source = await rootBundle.loadString('assets/game_balance.json');
  final balance = GameBalance(jsonDecode(source) as Map<String, dynamic>);
  final preferences = await SharedPreferences.getInstance();
  runApp(PitchCareerApp(balance: balance, preferences: preferences));
}

class PitchCareerApp extends StatelessWidget {
  const PitchCareerApp({super.key, required this.balance, this.preferences});

  final GameBalance balance;
  final SharedPreferences? preferences;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'ピッチキャリア',
    theme: _normalTheme,
    home: _CareerScreen(balance: balance, preferences: preferences),
  );
}

enum _Stage { title, welcome, innate, youth, youthSummary, position, debutOffers, day, formEvent, trainingEvent, training, fixture, match, result, summary, camp, skillDraw, retired, calendar, report, player, league, cup, leaders, teamStats, transfers, club }

class _CareerScreen extends StatefulWidget {
  const _CareerScreen({required this.balance, required this.preferences});

  final GameBalance balance;
  final SharedPreferences? preferences;

  @override
  State<_CareerScreen> createState() => _CareerScreenState();
}

class _CareerScreenState extends State<_CareerScreen> {
  final _name = TextEditingController();
  final _scroll = ScrollController();
  late Position _position = widget.balance.defaultPosition;
  PreferredFoot _preferredFoot = PreferredFoot.right;
  late String _nationality = widget.balance.defaultNationality;
  late Birthday _birthday = widget.balance.defaultBirthday;
  late String _innateChoice = _talentOptions.keys.first;
  int _browsedTier = 1;
  String _browsedLeague = 'japan';
  String? _expandedStandingClub;
  final _unlockedTalents = <String>{};
  Map<String, String> get _talentOptions => {
    for (final entry in widget.balance.traits.innate.entries)
      if (entry.value.starter || _unlockedTalents.contains(entry.key)) entry.key: entry.value.label,
  };
  _Stage _stage = _Stage.title;
  _Stage _resumeStage = _Stage.day;
  String _currency = 'EUR';
  String? _leaderStat;
  String? _teamStat;
  _Stage _playStage = _Stage.day;
  static const _playStages = {
    _Stage.day, _Stage.formEvent, _Stage.trainingEvent, _Stage.training, _Stage.fixture,
    _Stage.match, _Stage.result, _Stage.summary, _Stage.camp, _Stage.skillDraw, _Stage.retired,
  };
  _Stage _clubReturn = _Stage.league;
  String _targetCandidate = '';
  (String, int)? _targetDivision;
  String? _selectedClub;
  int? _reportWeek;
  int? _reportCupRound;
  Career? _career;
  MatchResult? _result;
  TrainingResult? _training;
  Timer? _scheduleTimer;
  Timer? _youthTimer;
  Timer? _awardTimer;
  int? _awardVisible;
  Timer? _trainingTimer;
  bool _animateYouthGrowth = false;
  bool _animateTrainingGrowth = false;
  bool _animateCamp = false;
  bool _revealingHotStreak = false;
  bool _revealingDiagnosis = false;
  Timer? _matchRollTimer;
  YouthResult? _youthResult;
  List<MatchRoll> _matchRolls = const [];
  int _revealedMatchRolls = 0;

  static const _saveKey = 'pitch-career.save.v1';
  static const _currencyKey = 'pitch-career.currency';
  static const _talentsKey = 'pitch-career.talent-unlocks.v1';
  Future<void> _saveWrite = Future.value();
  String? _saveIssue;
  bool _confirmingNewCareer = false;

  @override
  void initState() {
    super.initState();
    try {
      final currency = widget.preferences?.getString(_currencyKey);
      if (widget.balance.marketCurrencies.containsKey(currency)) _currency = currency!;
      _unlockedTalents.addAll((widget.preferences?.getStringList(_talentsKey) ?? const <String>[])
          .where((code) => widget.balance.traits.innate[code]?.unlockable == true));
      final source = widget.preferences?.getString(_saveKey);
      if (source == null) return;
      final data = jsonDecode(source) as Map<String, dynamic>;
      final careerData = data['career'] as Map<String, dynamic>;
      final career = restoreCareer(widget.balance, careerData, unlockedTalents: _unlockedTalents);
      _unlockedTalents.addAll(career.unlockedTalents);
      var stage = _Stage.values.byName(data['stage'] as String);
      final clubReturn = _Stage.values.byName((data['clubReturn'] as String?) ?? 'league');
      final transfers = stage == _Stage.transfers || (stage == _Stage.club && clubReturn == _Stage.transfers);
      final legacyReturn = data[transfers ? 'transferReturn' : 'leagueReturn'] as String?;
      var playStage = _Stage.values.byName(
        data['playStage'] as String? ?? (_playStages.contains(stage) ? stage.name : legacyReturn ?? 'day'));
      final resolvedAbsence = (stage == _Stage.fixture || playStage == _Stage.fixture) && career.finishInjuredFixture();
      if (resolvedAbsence) {
        if (stage == _Stage.fixture) stage = _Stage.result;
        if (playStage == _Stage.fixture) playStage = _Stage.result;
      }
      final prepareCamp = careerData['campChoices'] == null && (stage == _Stage.camp || playStage == _Stage.camp);
      if (prepareCamp) career.prepareCampChoices();
      final position = widget.balance.positions[data['position']]!;
      final club = data['club'] as String?;
      final training = data['training'] as Map<String, dynamic>?;
      final trainingResult = training == null ? null : _restoreTraining(career, training);
      _career = career;
      _resumeStage = stage;
      _stage = data['atTitle'] == true ? _Stage.title : stage;
      _leaderStat = data['leaderStat'] as String?;
      _teamStat = data['teamStat'] as String?;
      final savedTier = data['browsedTier'];
      final savedLeague = data['browsedLeague'] as String? ?? career.leagueCode;
      final validCompetition = career.competitions.any((entry) => entry.$1 == savedLeague && entry.$2 == savedTier);
      _browsedLeague = validCompetition ? savedLeague : career.leagueCode;
      _browsedTier = validCompetition ? savedTier as int : career.tier;
      _playStage = playStage;
      _clubReturn = clubReturn;
      final candidate = data['targetCandidate'] as String? ?? '';
      _targetCandidate = career.transferClubs.contains(candidate) ? candidate : '';
      final savedTargetLeague = data['targetLeague'];
      final savedTargetTier = data['targetTier'];
      _targetDivision = null;
      for (final (league, tier) in career.competitions) {
        if (league == savedTargetLeague && tier == savedTargetTier) _targetDivision = (league, tier);
      }
      if (career.hasWorld && _targetCandidate.isNotEmpty) {
        _targetDivision = (career.leagueForClub(_targetCandidate), career.clubTier(_targetCandidate));
      }
      _selectedClub = club;
      _reportWeek = data['reportWeek'] as int?;
      _reportCupRound = data['reportCupRound'] as int?;
      _position = position;
      _training = trainingResult;
      _result = career.results.isEmpty ? null : career.results.last;
      _matchRolls = career.pendingMatchRolls;
      _revealedMatchRolls = _matchRolls.length;
      if (data['youthReveal'] == true) {
        _youthResult = career.youthResults.last;
        _finishYouthReveal();
      }
      if (resolvedAbsence || prepareCamp || (career.trainingChoices.isNotEmpty && careerData['trainingChoices'] == null) ||
          (career.finished && careerData['transferOffers'] == null)) _save();
    } catch (_) {
      _career = null;
      _stage = _Stage.title;
      _saveIssue = 'セーブデータを読み込めませんでした。';
    }
  }

  void _save() {
    final career = _career;
    if (career == null) return;
    _unlockedTalents.addAll(career.unlockedTalents);
    if (widget.preferences == null) return;
    final training = _playStage == _Stage.training ? _training : null;
    final atTitle = _stage == _Stage.title || _stage == _Stage.welcome;
    _writeSave(jsonEncode({
      'career': career.toSave(),
      'stage': (atTitle ? _resumeStage : _stage).name,
      'atTitle': atTitle,
      'leaderStat': _leaderStat,
      'teamStat': _teamStat,
      'browsedTier': _browsedTier,
      'browsedLeague': _browsedLeague,
      'playStage': _playStage.name,
      'clubReturn': _clubReturn.name,
      'targetCandidate': _targetCandidate,
      'targetLeague': _targetDivision?.$1,
      'targetTier': _targetDivision?.$2,
      'reportWeek': _reportWeek,
      'reportCupRound': _reportCupRound,
      'club': _selectedClub,
      'position': _position.code,
      'youthReveal': _youthResult != null,
      'training': training == null ? null : {
        'intensity': career.balance.training.entries.firstWhere((entry) => entry.value == training.intensity).key,
        'label': training.label,
        'changes': [
          for (final change in training.changes) [change.ability.name, change.before, change.after],
        ],
        'style': training.style,
        'skillNote': training.skillNote,
      },
    }), _unlockedTalents.toList());
  }

  TrainingResult _restoreTraining(Career career, Map<String, dynamic> data) {
    final changes = data['changes'] as List?;
    final List<TrainingChange> restored;
    if (changes == null) {
      final ability = Ability.values.byName(data['ability'] as String);
      final after = career.ability(ability);
      restored = [TrainingChange(ability, after - (data['gain'] as int), after)];
    } else {
      restored = [
        for (final row in changes.cast<List>())
          TrainingChange(Ability.values.byName(row[0] as String), row[1] as int, row[2] as int),
      ];
    }
    return TrainingResult(
      career.balance.training[data['intensity']]!,
      (data['label'] as String?) ?? '練習結果',
      restored,
      data['style'] as String,
      skillNote: data['skillNote'] as String?,
    );
  }

  void _writeSave(String value, List<String> unlockedTalents) {
    final preferences = widget.preferences;
    if (preferences == null) return;
    _saveWrite = _saveWrite.then((_) async {
      try {
        final ok = await preferences.setString(_saveKey, value);
        if (!ok) throw StateError('The save could not be written.');
        final stored = preferences.getStringList(_talentsKey) ?? const <String>[];
        final combined = {...stored, ...unlockedTalents};
        if (combined.length > stored.length && !(await preferences.setStringList(_talentsKey, combined.toList()))) {
          throw StateError('The unlocked talents could not be written.');
        }
        if (mounted && _saveIssue != null) setState(() => _saveIssue = null);
      } catch (_) {
        if (mounted) setState(() => _saveIssue = 'セーブデータを更新できませんでした。');
      }
    });
  }

  static const _matchSpin = Duration(milliseconds: 357);
  bool get _matchRollsComplete => _matchRolls.isNotEmpty && _revealedMatchRolls == _matchRolls.length;

  @override
  void dispose() {
    _scheduleTimer?.cancel();
    _youthTimer?.cancel();
    _awardTimer?.cancel();
    _trainingTimer?.cancel();
    _matchRollTimer?.cancel();
    _name.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _show(_Stage stage) {
    if (stage == _Stage.camp) _career!.prepareCampChoices();
    if (_stage == _Stage.result && stage != _Stage.result && _revealingDiagnosis) {
      _matchRollTimer?.cancel();
      _revealingDiagnosis = false;
    }
    if (_stage == _Stage.formEvent && stage != _Stage.formEvent) _revealingHotStreak = false;
    if (_stage == _Stage.training && stage != _Stage.training) {
      _trainingTimer?.cancel();
      _animateTrainingGrowth = false;
    }
    if (_stage == _Stage.camp && stage != _Stage.camp) {
      _trainingTimer?.cancel();
      _animateCamp = false;
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _stage = stage;
      if (_playStages.contains(stage)) _playStage = stage;
    });
    _save();
  }

  int? get _tabIndex => switch (_stage) {
    _Stage.formEvent when _career?.formIsCondition == true => null,
    _Stage.title || _Stage.welcome || _Stage.innate || _Stage.youth || _Stage.youthSummary || _Stage.position || _Stage.debutOffers || _Stage.match || _Stage.skillDraw => null,
    _Stage.calendar || _Stage.report => 1,
    _Stage.player => 2,
    _Stage.league || _Stage.cup || _Stage.leaders || _Stage.teamStats => 3,
    _Stage.transfers => 4,
    _Stage.club => _clubReturn == _Stage.transfers ? 4 : 3,
    _ => 0,
  };

  void _openTab(int index) {
    if (index == _tabIndex) return;
    _scheduleTimer?.cancel();
    switch (index) {
      case 0: _show(_playStage);
      case 1: _show(_Stage.calendar);
      case 2: _show(_Stage.player);
      case 3: _openLeague();
      case 4: _openTransfers();
    }
  }

  void _openLeague() {
    _scheduleTimer?.cancel();
    _browsedLeague = _career!.leagueCode;
    _browsedTier = _career!.tier;
    _expandedStandingClub = null;
    _show(_Stage.league);
  }

  void _openTransfers() {
    _scheduleTimer?.cancel();
    _clearTransferTargetDraft();
    _show(_Stage.transfers);
  }

  void _openClub(String club) {
    if (_stage != _Stage.league && _stage != _Stage.teamStats && _stage != _Stage.transfers) return;
    _selectedClub = club;
    _clubReturn = _stage;
    _show(_Stage.club);
  }

  void _confirmTargetClub() {
    if (_stage != _Stage.transfers || _targetCandidate.isEmpty) return;
    _career!.chooseTargetClub(_targetCandidate);
    setState(_clearTransferTargetDraft);
    _save();
  }

  void _clearTransferTargetDraft() {
    _targetCandidate = '';
    _targetDivision = null;
  }

  Future<void> _pickTargetDivision(Career career) async {
    final division = await _chooseCompetition(career,
      title: '目標クラブの国・ディビジョン',
      selected: _targetDivision,
    );
    if (!mounted || _stage != _Stage.transfers || career != _career || division == null) return;
    setState(() {
      if (_targetDivision != division) _targetCandidate = '';
      _targetDivision = division;
    });
    _save();
  }

  Future<void> _start() async {
    if (_stage != _Stage.welcome || _confirmingNewCareer) return;
    if (_career != null) {
      _confirmingNewCareer = true;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('新しいキャリアを始めますか？'),
          content: const Text('新しく始めると、現在のセーブが置き換わります。'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('選手設定に戻る')),
            TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('新しく始める')),
          ],
        ),
      );
      _confirmingNewCareer = false;
      if (!mounted || _stage != _Stage.welcome || confirmed != true) return;
    }
    FocusScope.of(context).unfocus();
    _scheduleTimer?.cancel();
    _youthTimer?.cancel();
    _matchRollTimer?.cancel();
    _trainingTimer?.cancel();
    _awardTimer?.cancel();
    _career = Career(
      widget.balance,
      _name.text,
      preferredFoot: _preferredFoot,
      nationality: _nationality,
      birthday: _birthday,
      unlockedTalents: _unlockedTalents,
    )..selectInnate(_innateChoice);
    _browsedTier = _career!.tier;
    _browsedLeague = _career!.leagueCode;
    _position = widget.balance.defaultPosition;
    _playStage = _Stage.day;
    _selectedClub = null;
    _reportWeek = null;
    _reportCupRound = null;
    _clearTransferTargetDraft();
    _result = null;
    _training = null;
    _youthResult = null;
    _matchRolls = const [];
    _revealedMatchRolls = 0;
    _awardVisible = null;
    _animateYouthGrowth = false;
    _animateTrainingGrowth = false;
    _animateCamp = false;
    _revealingHotStreak = false;
    _revealingDiagnosis = false;
    _show(_Stage.youth);
  }

  String _marketText(int manYen) {
    String group(int amount) => amount.toString().replaceAllMapped(RegExp(r'(\d)(?=(?:\d{3})+$)'), (match) => '${match[1]},');
    if (_currency == 'JPY') {
      final oku = manYen ~/ 10000;
      final rest = manYen % 10000;
      return '${oku > 0 ? '${group(oku)}億' : ''}${rest > 0 || oku == 0 ? '${group(rest)}万' : ''}円';
    }
    final currencies = widget.balance.marketCurrencies;
    final setting = currencies[_currency]!;
    final amount = manYen * 10000 / currencies['JPY']!.perEuro * setting.perEuro;
    final (divisor, suffix) = amount >= 1000000 ? (1000000, 'M') : amount >= 1000 ? (1000, 'K') : (1, '');
    final value = suffix.isEmpty ? group(amount.round()) : (amount / divisor).toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    return '${setting.symbol}$value$suffix';
  }

  Future<void> _setCurrency(String code) async {
    setState(() => _currency = code);
    final preferences = widget.preferences;
    if (preferences == null) return;
    try {
      if (!await preferences.setString(_currencyKey, code)) throw StateError('The setting could not be written.');
    } catch (_) {
      if (mounted) setState(() => _saveIssue = '設定を保存できませんでした。');
    }
  }

  void _openSettings() {
    if (_running) setState(() => _scheduleTimer?.cancel());
    showDialog<void>(context: context, builder: (dialogContext) => Theme(
      data: _hotStreakActive ? _hotStreakTheme : _normalTheme,
      child: StatefulBuilder(builder: (context, refresh) => AlertDialog(
        title: const Text('設定'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const ListTile(contentPadding: EdgeInsets.zero, title: Text('言語'), trailing: Text('日本語')),
          DropdownButtonFormField<String>(value: _currency, isExpanded: true,
            decoration: const InputDecoration(labelText: '市場価値の通貨'),
            items: [for (final option in widget.balance.marketCurrencies.entries)
              DropdownMenuItem(value: option.key, child: Text(option.value.label))],
            onChanged: (code) {
              if (code == null) return;
              unawaited(_setCurrency(code));
              refresh(() {});
            }),
          Padding(padding: const EdgeInsets.only(top: 10), child: _Hint('表示例  ${_marketText(16000)}')),
        ]),
        actions: [
          if (_career != null && _stage != _Stage.title)
            TextButton(onPressed: () {
              Navigator.pop(dialogContext);
              if (_stage != _Stage.welcome) _resumeStage = _stage;
              _show(_Stage.title);
            }, child: const Text('タイトルに戻る')),
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('閉じる')),
        ],
      )),
    ));
  }

  void _openNewCareer() {
    if (_stage != _Stage.title && _career != null) _resumeStage = _stage;
    _name.clear();
    _preferredFoot = PreferredFoot.right;
    _nationality = widget.balance.defaultNationality;
    _birthday = widget.balance.defaultBirthday;
    _innateChoice = _talentOptions.keys.first;
    _show(_Stage.welcome);
  }

  void _changeBirthMonth(int month) {
    final lastDay = Birthday.daysInMonth(month);
    final day = _birthday.day > lastDay ? lastDay : _birthday.day;
    setState(() => _birthday = Birthday(month, day));
  }

  void _rollYouth() {
    final career = _career!;
    if (_youthResult != null || !career.canRollYouth) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    final animated = !MediaQuery.disableAnimationsOf(context);
    setState(() {
      _youthResult = career.playYouthYear();
      _animateYouthGrowth = animated;
    });
    _save();
    final count = animated ? _youthResult!.bonuses.values.where((gain) => gain > 0).length : 0;
    _finishYouthReveal(count);
  }

  void _finishYouthReveal([int count = 0]) {
    final last = _growthDelay(count - 1) + 750;
    _youthTimer = Timer(Duration(milliseconds: last > 1250 ? last : 1250), () {
      setState(() {
        _youthResult = null;
        _animateYouthGrowth = false;
        if (_career!.youthComplete) {
          if (_stage == _Stage.title || _stage == _Stage.welcome) _resumeStage = _Stage.youthSummary;
          else _stage = _Stage.youthSummary;
        }
      });
      _save();
    });
  }

  void _confirmPosition() {
    _career!.prepareDebutOffers(_position);
    _show(_Stage.debutOffers);
  }

  Future<void> _rerollYouth(Career career) async {
    if (_stage != _Stage.youthSummary || !career.canRerollYouth) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('ジュニアを引き直しますか？'),
        content: const Text('選手設定と生まれ持った特性を引き継ぎ、初期能力と育成結果を引き直して10歳から始めます。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('戻る')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('引き直す')),
        ],
      ),
    );
    if (!mounted || confirmed != true || _career != career || _stage != _Stage.youthSummary || !career.canRerollYouth) return;
    career.rerollYouth();
    _position = career.balance.defaultPosition;
    _show(_Stage.youth);
  }

  void _acceptDebutOffer(String club) {
    final career = _career!;
    career.acceptDebutOffer(club);
    _browsedTier = career.tier;
    _browsedLeague = career.leagueCode;
    career.beginSkillDraw('debut');
    _show(_Stage.skillDraw);
  }

  void _rollSkillDraw({bool reroll = false}) {
    final career = _career!;
    if (_awardVisible != null) return;
    if (!career.revealSkillDraw(reroll: reroll)) return;
    final count = career.skillDraw!.cards!.length;
    final animate = count > 0 && !MediaQuery.disableAnimationsOf(context);
    setState(() => _awardVisible = animate ? 0 : null);
    _save();
    if (!animate) return;
    var visible = 0;
    _awardTimer = Timer.periodic(const Duration(milliseconds: 270), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      visible++;
      if (visible >= count) timer.cancel();
      setState(() => _awardVisible = visible >= count ? null : visible);
    });
  }

  void _finishSkillDraw(String? code) {
    final career = _career!;
    final source = career.skillDraw?.source;
    if (_awardVisible != null || !career.selectSkillDraw(code)) return;
    switch (source) {
      case 'retirement': _show(career.skillDraw == null ? _Stage.retired : _Stage.skillDraw);
      case 'debut': _show(_Stage.day);
      case 'offseason': _show(_Stage.camp);
      case 'seasonal': _finishResolvedDay();
    }
  }

  void _rollTraining(String code, {bool risky = false}) {
    if (_stage != _Stage.trainingEvent) return;
    final result = _career!.rollTraining(code, risky: risky);
    _training = result;
    _animateTrainingGrowth = result.changes.isNotEmpty && !MediaQuery.disableAnimationsOf(context);
    _show(_Stage.training);
    if (_animateTrainingGrowth) {
      _trainingTimer = Timer(Duration(milliseconds: _growthDelay(result.changes.length - 1) + _growthPop), () {
        setState(() => _animateTrainingGrowth = false);
      });
    }
  }

  void _rollCamp(String? code) {
    final career = _career!;
    if (_stage != _Stage.camp || career.camp != null) return;
    final result = career.rollCamp(code);
    _animateCamp = !MediaQuery.disableAnimationsOf(context);
    _show(_Stage.camp);
    if (_animateCamp) {
      final duration = _growthDelay(0) + _campBeat * (result.rolls.length - 1) + _growthPop;
      _trainingTimer = Timer(Duration(milliseconds: duration), () => setState(() => _animateCamp = false));
    }
  }

  bool get _running => _scheduleTimer?.isActive ?? false;

  void _startSchedule() {
    _scheduleTimer = Timer.periodic(const Duration(milliseconds: 550), _tickSchedule);
  }

  void _toggleSchedule() {
    setState(() {
      if (_running) {
        _scheduleTimer?.cancel();
      } else {
        _startSchedule();
      }
    });
  }

  void _tickSchedule(Timer timer) {
    final career = _career!;
    switch (career.processDay()) {
      case ScheduleStep.day:
        if (career.finished) {
          timer.cancel();
          _show(_Stage.summary);
          return;
        }
        setState(() {});
        _save();
      case ScheduleStep.injury:
        timer.cancel();
        setState(() {});
        _save();
      case ScheduleStep.training:
        timer.cancel();
        _show(_Stage.trainingEvent);
      case ScheduleStep.formEvent:
        timer.cancel();
        _show(_Stage.formEvent);
      case ScheduleStep.match:
        timer.cancel();
        _show(_Stage.fixture);
      case ScheduleStep.matchResult:
        timer.cancel();
        _result = career.latestResult!;
        _show(_Stage.result);
    }
  }

  void _startFixture() {
    if (_stage != _Stage.fixture) return;
    _result = _career!.startFixture(simulated: true);
    _show(_Stage.result);
  }

  void _resolve(Skill skill) {
    if (_stage != _Stage.match || _matchRolls.isNotEmpty) return;
    final rolls = _career!.rollMatchAction(skill);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    setState(() {
      _matchRolls = rolls;
      _revealedMatchRolls = reduceMotion ? rolls.length : 0;
    });
    _save();
    if (!reduceMotion) _animateMatchRoll();
  }

  void _animateMatchRoll() {
    _matchRollTimer = Timer(_matchSpin, () {
      setState(() => _revealedMatchRolls++);
      if (!_matchRollsComplete) _animateMatchRoll();
    });
  }

  void _completeMatchAction() {
    if (_stage != _Stage.match || !_matchRollsComplete) return;
    _result = _career!.finishMatchAction();
    _matchRolls = const [];
    _revealedMatchRolls = 0;
    _show(_result == null ? _Stage.match : _Stage.result);
  }

  void _advance() {
    if ((_stage != _Stage.training && _stage != _Stage.result && _stage != _Stage.formEvent) || _animateTrainingGrowth) return;
    if (_stage == _Stage.formEvent && _career!.resumeAfterDailyCondition()) {
      _startSchedule();
      _show(_Stage.day);
      return;
    }
    if (_stage == _Stage.result) {
      final injury = _result?.injury;
      if (_revealingDiagnosis || (injury != null && injury.label == null)) return;
      if (_career!.takeMatchHotEvent()) {
        _show(_Stage.formEvent);
        return;
      }
    }
    if (_career!.takeMatchSlumpRecovery()) {
      _show(_Stage.formEvent);
      return;
    }
    if (_career!.takeMatchSkillDraw()) {
      _show(_Stage.skillDraw);
      return;
    }
    _finishResolvedDay();
  }

  void _finishResolvedDay() {
    if (_career!.finished) {
      _show(_Stage.summary);
      return;
    }
    _career!.advanceDay();
    _startSchedule();
    _show(_Stage.day);
  }

  void _diagnoseMatch() {
    if (_stage != _Stage.result || !_career!.diagnoseMatchInjury()) return;
    final animate = !MediaQuery.disableAnimationsOf(context);
    setState(() => _revealingDiagnosis = animate);
    _save();
    if (animate) {
      _matchRollTimer = Timer(const Duration(milliseconds: 320), () => setState(() => _revealingDiagnosis = false));
    }
  }

  void _chooseTransfer(String? club) {
    if (_stage != _Stage.transfers) return;
    setState(() => _career!.chooseTransfer(club));
    _save();
  }

  String _retirementTerms(Career career) {
    final start = career.balance.traits.retirementUnlockAge;
    final bonus = career.balance.traits.retirementBonusAge;
    return '${start}歳未満で引退すると、新しい特性は解放されません。$start〜${bonus - 1}歳で引退すると1つ、'
        '${bonus}歳以上で引退すると最大2つの特性を解放できます。';
  }

  Future<void> _retire() async {
    final stage = _stage;
    final career = _career;
    if (career == null || career.retired || (stage != _Stage.player && stage != _Stage.summary)) return;
    final count = career.retirementChoiceCount;
    final hint = count > 0 ? '今引退すると、特性を$countつ解放できます。' :
        career.hasRetirementTalents ? '今引退すると、特性の解放はありません。' : 'すべての特性が解放済みです。';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('現役を引退しますか？'),
        content: Text('${_retirementTerms(career)}\n\n$hint'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('戻る')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('引退する')),
        ],
      ),
    );
    if (!mounted || confirmed != true || _stage != stage || _career != career) return;
    _scheduleTimer?.cancel();
    career.retire();
    if (career.retired) _show(career.skillDraw?.source == 'retirement' ? _Stage.skillDraw : _Stage.retired);
  }

  void _nextSeason() {
    final career = _career!;
    final injury = career.latestResult?.injury;
    if ((injury != null && injury.label == null) || career.matchHotEventPending || career.matchSkillPending ||
        career.matchSlumpRecoveryPending ||
        (_playStage == _Stage.formEvent && career.formRoll == null)) {
      _show(_playStage);
      return;
    }
    final fromTransfer = _stage == _Stage.transfers && career.acceptedClub != null;
    if (_animateCamp || (_stage != _Stage.summary && _stage != _Stage.camp && !fromTransfer)) return;
    if (career.camp == null) {
      _show(_Stage.camp);
      return;
    }
    if (career.canDrawOffseasonSkill) {
      career.beginSkillDraw('offseason');
      _show(_Stage.skillDraw);
      return;
    }
    career.startNextSeason();
    _browsedTier = career.tier;
    _browsedLeague = career.leagueCode;
    _clearTransferTargetDraft();
    _reportWeek = null;
    _result = null;
    _training = null;
    _show(_Stage.day);
  }

  bool get _hotStreakActive => _stage != _Stage.title && _stage != _Stage.welcome &&
      _career?.isOnHotStreak == true && !_career!.retired && !_revealingHotStreak;

  @override
  Widget build(BuildContext context) {
    final content = switch (_stage) {
      _Stage.title => _titleScreen(),
      _Stage.welcome => _welcome(),
      _Stage.innate => _innate(_career!),
      _Stage.youth => _youth(_career!),
      _Stage.youthSummary => _youthSummary(_career!),
      _Stage.position => _selectPosition(_career!),
      _Stage.debutOffers => _debutOffers(_career!),
      _Stage.day => _day(_career!),
      _Stage.formEvent => _formEvent(_career!),
      _Stage.trainingEvent => _trainingEvent(_career!),
      _Stage.training => _trainingScreen(_career!, _training!),
      _Stage.fixture => _fixtureScreen(_career!),
      _Stage.match => _match(_career!, _career!.pendingMatch),
      _Stage.result => _matchResult(_career!, _result!),
      _Stage.summary => _summary(_career!),
      _Stage.camp => _campScreen(_career!),
      _Stage.skillDraw => _skillDrawScreen(_career!),
      _Stage.retired => _retired(_career!),
      _Stage.calendar => _calendar(_career!),
      _Stage.report => _report(_career!),
      _Stage.player => _player(_career!),
      _Stage.league => _league(_career!),
      _Stage.cup => _cup(_career!),
      _Stage.leaders => _leaders(_career!),
      _Stage.teamStats => _teamStats(_career!),
      _Stage.transfers => _transfers(_career!),
      _Stage.club => _club(_career!, _selectedClub!),
    };
    final tab = _tabIndex;
    final isHot = _hotStreakActive;
    final scaffold = Scaffold(
      bottomNavigationBar: tab == null ? null : Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(border: Border(top: BorderSide(color: isHot ? _goldFrame : _line))),
            child: NavigationBar(
              height: 64,
              backgroundColor: _panel,
              indicatorColor: isHot ? const Color(0xff4a3b2b) : const Color(0xff30553b),
              selectedIndex: tab,
              onDestinationSelected: _openTab,
              destinations: const [
                NavigationDestination(icon: Icon(Icons.home_outlined), label: 'ホーム'),
                NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: '日程'),
                NavigationDestination(icon: Icon(Icons.person_outline), label: '選手'),
                NavigationDestination(icon: Icon(Icons.emoji_events_outlined), label: 'リーグ'),
                NavigationDestination(icon: Icon(Icons.swap_horiz), label: '移籍'),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: _stage == _Stage.league ? 920 : 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.sports_soccer, color: isHot ? _gold : _lime, size: 21),
                      const SizedBox(width: 9),
                      const Text('ピッチキャリア', style: TextStyle(fontWeight: FontWeight.w800)),
                      const Spacer(),
                      IconButton(tooltip: '設定', onPressed: _openSettings, icon: const Icon(Icons.settings_outlined)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 20),
                  if (_saveIssue case final issue?) ...[
                    _Hint(issue),
                    const SizedBox(height: 10),
                  ],
                  ...content,
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Theme(data: isHot ? _hotStreakTheme : _normalTheme, child: scaffold);
  }

  List<Widget> _titleScreen() => [
    const _PitchPanel(child: _Heading('ピッチキャリア')),
    const SizedBox(height: 14),
    if (_career != null) ...[
      FilledButton(onPressed: () => _show(_resumeStage), child: const Text('続きから')),
      const SizedBox(height: 8),
    ],
    OutlinedButton(onPressed: _openNewCareer, child: const Text('新しいキャリア')),
  ];

  List<Widget> _welcome() => [
    _PitchPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('新規キャリア', style: TextStyle(color: _lime, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          _Heading('${widget.balance.youthYears.first.age}歳、キャリアの始まり。'),
          const SizedBox(height: 12),
          const _Hint('ジュニア時代を経て、プロデビューする。'),
        ],
      ),
    ),
    const SizedBox(height: 20),
    TextField(
      controller: _name,
      maxLength: 16,
      decoration: InputDecoration(labelText: '選手名（任意）', hintText: widget.balance.defaultName),
    ),
    const SizedBox(height: 12),
    Row(children: [
      Expanded(child: _ProfileSelect(
        label: '利き足',
        value: _preferredFoot,
        options: {for (final foot in PreferredFoot.values) foot: foot.label},
        onChanged: (foot) => setState(() => _preferredFoot = foot),
      )),
      const SizedBox(width: 8),
      Expanded(child: _ProfileSelect(
        label: '国籍',
        value: _nationality,
        options: widget.balance.nationalities,
        onChanged: (code) => setState(() => _nationality = code),
      )),
    ]),
    const SizedBox(height: 11),
    const _Section('誕生日'),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: _ProfileSelect(
        label: '月',
        value: _birthday.month,
        options: {for (var month = 1; month <= 12; month++) month: '$month月'},
        onChanged: _changeBirthMonth,
      )),
      const SizedBox(width: 8),
      Expanded(child: _ProfileSelect(
        label: '日',
        value: _birthday.day,
        options: {for (var day = 1; day <= Birthday.daysInMonth(_birthday.month); day++) day: '$day日'},
        onChanged: (day) => setState(() => _birthday = Birthday(_birthday.month, day)),
      )),
    ]),
    const SizedBox(height: 12),
    ..._talentPicker(),
    const SizedBox(height: 12),
    FilledButton(onPressed: _start, child: const Text('キャリアを始める')),
    OutlinedButton(onPressed: () => _show(_Stage.title), child: const Text('タイトルに戻る')),
  ];

  List<Widget> _talentPicker() => [
    _ProfileSelect<String>(
      label: '生まれ持った特性',
      value: _innateChoice,
      options: _talentOptions,
      onChanged: (code) => setState(() => _innateChoice = code),
    ),
    const SizedBox(height: 6),
    _Hint(widget.balance.traits.innate[_innateChoice]!.hint),
  ];

  List<Widget> _innate(Career career) {
    final trait = career.innate;
    return [
      const _Heading('生まれ持った特性'),
      if (trait == null) ..._talentPicker()
      else ...[_Section(trait.label), _Hint(trait.hint)],
      FilledButton(onPressed: () {
        if (trait == null) career.selectInnate(_innateChoice);
        _show(_Stage.youth);
      }, child: const Text('ジュニア時代へ')),
    ];
  }

  (String, Color) _rarity(String code) => switch (code) {
    'uncommon' => ('アンコモン', const Color(0xff78dc98)),
    'rare' => ('レア', const Color(0xff83bfff)),
    'legend' => ('レジェンド', _gold),
    _ => ('コモン', const Color(0xffdbe4ef)),
  };

  List<Widget> _skillDrawScreen(Career career) {
    final draw = career.skillDraw;
    final cards = draw?.cards;
    final innate = draw?.source == 'retirement';
    final selected = draw?.selected ?? const <String>[];
    final limit = career.retirementChoiceCount;
    final heading = switch (draw?.source) {
      'debut' => 'プロ入り前のスキル',
      'offseason' => 'シーズン終了のスキル',
      'seasonal' => 'シーズン中のスキル発見',
      'retirement' => '生まれ持った特性の解放',
      _ => 'スキルの習得',
    };
    return [
      _PitchPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Heading(heading),
        _Hint(innate ? '候補から${limit}つ選べます。解放した特性は次のキャリアの選手作成で使えます。' : '候補から1つ覚えられる。'),
        if (selected.isNotEmpty)
          _Hint('${selected.map((code) => career.balance.traits.innate[code]!.label).join('、')}を選択済み · あと${limit - selected.length}つ'),
      ])),
      const SizedBox(height: 12),
      if (cards == null) FilledButton(onPressed: () => _rollSkillDraw(), child: const Text('候補を見る'))
      else ...[
        for (final code in cards.take(_awardVisible ?? cards.length)) ...[
          _drawCard(career, code, innate, selected: selected.contains(code)),
          const SizedBox(height: 8),
        ],
        if (_awardVisible == null) ...[
          if (cards.isEmpty) ...[
            _Hint(innate ? '解放できる特性はありません。' : '今回習得できるスキルはありません。'),
            FilledButton(onPressed: () => _finishSkillDraw(null), child: const Text('進む')),
          ],
          if (selected.isEmpty)
            if (draw!.rerolled) const _Hint('引き直し済み')
            else OutlinedButton(onPressed: () => _rollSkillDraw(reroll: true), child: const Text('もう一度引く（1回まで）')),
        ],
      ],
    ];
  }

  Widget _drawCard(Career career, String code, bool innate, {required bool selected}) {
    final trait = career.balance.traits.innate[code];
    final skill = career.balance.traits.skills[code];
    final name = innate ? trait!.label : skill!.label;
    final (label, color) = _rarity(skill?.rarity ?? 'common');
    return OutlinedButton(
      key: ValueKey('draw-option-$code'),
      style: OutlinedButton.styleFrom(side: BorderSide(color: color), padding: const EdgeInsets.all(14)),
      onPressed: _awardVisible != null || selected ? null : () => _finishSkillDraw(code),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!innate) Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        _Section(selected ? '$name（選択済み）' : name),
        _Hint(innate ? trait!.hint : skill!.hint),
      ]),
    );
  }

  List<Widget> _youth(Career career) {
    final result = _youthResult;
    final year = result?.year ?? career.currentYouthYear;
    final years = career.balance.youthYears;
    final selectedFocus = career.youthFocus;
    final choosingFocus = result == null && career.canChooseYouthFocus;
    final metrics = _Box(child: _AbilityMetrics(title: '現在の能力値', balance: career.balance, values: {
      for (final ability in Ability.values) ability: career.youthAbility(ability),
    }));
    return [
      _PitchPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('ジュニア時代　${year.age - years.first.age + 1} / ${years.length}年',
          style: const TextStyle(color: _lime, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        _Heading('${year.age}歳'),
        const SizedBox(height: 6),
        _Hint(year.prompt),
      ])),
      const SizedBox(height: 12),
      if (result == null) ...[
        _youthTimeline(career, currentAge: year.age),
        const SizedBox(height: 12),
        if (choosingFocus) ...[
          metrics,
          const SizedBox(height: 12),
          const _Section('育成方針を選ぶ'),
          Wrap(spacing: 8, children: [
            for (final ability in Ability.values)
              ChoiceChip(
                label: Text(ability.label),
                selected: selectedFocus == ability,
                onSelected: (_) {
                  setState(() => career.chooseYouthFocus(ability));
                  _save();
                },
              ),
          ]),
          _Hint(career.balance.youthFocusOdds),
          const SizedBox(height: 12),
        ] else if (selectedFocus != null) ...[
          _Hint('育成方針　${selectedFocus.label}'),
          const SizedBox(height: 6),
        ],
        FilledButton(onPressed: career.canRollYouth ? _rollYouth : null, child: const Text('この年の成長を見る')),
        const SizedBox(height: 6),
        ExpansionTile(
          title: const Text('成長ポイントの出目', style: TextStyle(color: _muted, fontSize: 12)),
          children: [Padding(padding: const EdgeInsets.all(8), child: _Hint(career.balance.youthPrizeOdds))],
        ),
      ] else ...[
        _youthGrowthResult(result),
        const SizedBox(height: 12),
        _youthTimeline(career, currentAge: year.age),
      ],
      if (!choosingFocus && result == null) ...[
        const SizedBox(height: 12),
        metrics,
      ],
    ];
  }

  Widget _youthGrowthResult(YouthResult result) {
    final changes = <_GrowthTile>[
      for (final entry in result.bonuses.entries)
        if (entry.value > 0) (ability: entry.key, gain: entry.value, detail: null),
    ]..sort((a, b) => a.gain.compareTo(b.gain));
    return Semantics(liveRegion: true, child: _PitchPanel(
      border: result.style == 'normal' ? _line : _gold,
      child: Column(children: [
        _Section('${result.year.age}歳の成長'),
        const SizedBox(height: 8),
        if (changes.isEmpty)
          const _Hint('この年は能力の上昇なし')
        else
          _GrowthTiles(changes: changes, highlight: result.mainAbility, style: result.style, animated: _animateYouthGrowth),
      ]),
    ));
  }

  Widget _youthTimeline(Career career, {int? currentAge}) {
    final results = career.youthResults;
    return _Box(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        for (final (index, year) in career.balance.youthYears.indexed)
          Expanded(child: Column(children: [
            Text('${year.age}歳', style: TextStyle(fontSize: 10, color: year.age == currentAge ? _lime : _muted)),
            Text(index < results.length ? '✓' : '—',
              semanticsLabel: index < results.length ? '完了' : '未完了',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          ])),
      ]),
    ]));
  }

  List<Widget> _youthSummary(Career career) => [
    _PitchPanel(child: _Heading('${career.balance.age}歳、プロへ。')),
    const SizedBox(height: 12),
    _youthTimeline(career),
    const SizedBox(height: 12),
    _Box(child: _AbilityMetrics(
      title: '初期能力値',
      balance: career.balance,
      values: {for (final ability in Ability.values) ability: career.youthAbility(ability)},
      notes: {for (final ability in Ability.values) ability: '+${career.youthBonus(ability)}'},
    )),
    const SizedBox(height: 14),
    Wrap(spacing: 8, runSpacing: 8, children: [
      FilledButton(onPressed: () => _show(_Stage.position), child: const Text('ポジション選択へ')),
      OutlinedButton(onPressed: () => _rerollYouth(career), child: const Text('ジュニアを引き直す')),
    ]),
  ];

  List<Widget> _selectPosition(Career career) {
    final base = career.balance;
    return [
      const _Heading('ポジション選択'),
      const SizedBox(height: 6),
      const _Hint('能力値を見てポジションを決めましょう。もちろん、好きなポジションを選ぶこともできます。'),
      const SizedBox(height: 14),
      _ProfileSelect(
        label: 'ポジション',
        value: _position,
        options: {for (final position in base.positions.values) position: position.optionLabel},
        onChanged: (position) {
          setState(() => _position = position);
          _save();
        },
      ),
      const SizedBox(height: 12),
      _Box(child: _AbilityMetrics(title: '初期能力値', balance: base, values: career.youthAbilities)),
      const SizedBox(height: 14),
      FilledButton(onPressed: _confirmPosition, child: const Text('このポジションでオファーを見る')),
    ];
  }

  List<Widget> _debutOffers(Career career) => [
    const _Heading('プロ契約オファー'),
    _Hint('${career.debutPosition!.code} · 届いたオファーから最初の所属クラブを選んでください。'),
    const SizedBox(height: 12),
    for (final (index, club) in career.debutOffers.indexed) ...[
      _Box(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _clubName(career, club),
        _Hint('${career.hasWorld ? career.leagueNameForClub(club) : 'リーグ戦'}'
          ' · 起用見込み ${career.debutRole(club).label}'),
        const SizedBox(height: 8),
        FilledButton(key: ValueKey('debut-offer-$index'), onPressed: () => _acceptDebutOffer(club),
          child: Text('$clubに入団する')),
      ])),
      const SizedBox(height: 10),
    ],
  ];

  Widget _trainingPlan(Career career) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _Hint('練習方針'),
      Wrap(spacing: 7, runSpacing: 4, children: [
        for (final entry in career.balance.training.entries)
          ChoiceChip(
            label: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(entry.value.label),
              Text('疲労 ${entry.value.fatigue < 0 ? '−' : '+'}${entry.value.fatigue.abs()} / 日',
                style: const TextStyle(fontSize: 10)),
            ]),
            selected: career.intensityCode == entry.key,
            onSelected: (_) {
              setState(() => career.selectIntensity(entry.key));
              _save();
            },
          ),
      ]),
    ],
  );

  List<Widget> _trainingEvent(Career career) {
    final chance = career.trainingDeclineChance;
    return [
      _WeekProgress(season: career.season, week: career.week, weekday: career.weekday, total: career.totalWeeks),
      const SizedBox(height: 14),
      _PitchPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const _Heading('今日の練習'),
        _Hint('${career.pendingTraining.label} · 伸ばしたい能力を選ぶ'),
        _Hint('${chance > 0 ? '通常メニューで成長した場合' : '通常メニューの合計'}　'
            '${career.pendingTraining.oddsLabel(career.growthPoints)}'),
        if (chance > 0)
          _Hint('加齢による減少　${_signedAbility(career.balance.aging.trainingLoss.gain)}（${(chance * 100).round()}%）'),
      ])),
      const SizedBox(height: 12),
      _trainingOptions(career),
      const SizedBox(height: 14),
      _trainingPlan(career),
    ];
  }

  Widget _trainingOptions(Career career, {bool camp = false}) {
    final codes = camp ? career.campChoices : career.trainingChoices;
    return Column(children: [
      for (var index = 0; index < codes.length; index += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Expanded(child: _trainingOption(career, codes[index], camp: camp)),
            const SizedBox(width: 8),
            Expanded(child: index + 1 < codes.length
              ? _trainingOption(career, codes[index + 1], camp: camp) : const SizedBox.shrink()),
          ]),
        ),
    ]);
  }

  Widget _trainingOption(Career career, String code, {bool camp = false}) {
    final focus = career.balance.trainingFocus[code]!;
    final risky = !camp && career.riskyTraining == code;
    final emphasis = focus.abilities.map((ability) => ability.label).join('・');
    final button = OutlinedButton(
      key: ValueKey('${camp ? 'camp' : 'training'}-focus-$code'),
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.fromLTRB(8, 8, risky ? 46 : 8, 8),
        minimumSize: const Size.fromHeight(62),
        side: risky ? const BorderSide(color: _gold) : null,
      ),
      onPressed: camp ? () => _rollCamp(code) :
        career.canTrainFocus(code) ? () => _rollTraining(code, risky: risky) : null,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(focus.label, style: TextStyle(color: risky ? _gold : null)),
        _Hint('${risky ? '高強度 · ' : '重点 '}$emphasis'),
      ]),
    );
    if (!risky) return button;
    return Stack(children: [
      SizedBox(width: double.infinity, child: button),
      Positioned(
        top: 0, bottom: 0, right: 0,
        child: Center(child: IconButton(
          icon: const Icon(Icons.help_outline, color: _gold, size: 20),
          tooltip: '高強度メニューの説明',
          onPressed: () => _showTrainingHelp(career),
        )),
      ),
    ]);
  }

  Future<void> _showTrainingHelp(Career career) async {
    final prizes = career.balance.riskTrainingPrizes;
    final total = prizes.fold<double>(0, (sum, prize) => sum + prize.weight);
    final odds = prizes.map((prize) =>
        '${_campNumber(career.growthPoints(prize.gain))}（${(prize.weight / total * 100).round()}%）').join('、');
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('高強度メニュー'),
        content: Text('通常より大きく伸びる可能性があります。失敗すると重点の能力が下がります。\n\n能力の増減の合計は$oddsです。'),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('閉じる'))],
      ),
    );
  }

  List<Widget> _trainingScreen(Career career, TrainingResult result) {
    final changes = <_GrowthTile>[
      for (final change in result.changes)
        (ability: change.ability, gain: change.gain, detail: '${change.before} → ${change.after}'),
    ];
    final border = result.style == 'loss' ? _loss : result.style == 'normal' ? _line : _gold;
    return [
      _WeekProgress(season: career.season, week: career.week, weekday: career.weekday, total: career.totalWeeks),
      const SizedBox(height: 14),
      _PitchPanel(border: border, child: Column(children: [
        _Hint('練習結果 · ${result.intensity.label}'),
        const SizedBox(height: 8),
        _Heading(result.label),
        const SizedBox(height: 8),
        if (changes.isEmpty) const _Hint('能力の変化なし')
        else _GrowthTiles(
          changes: changes,
          highlight: changes.last.ability,
          style: result.style,
          animated: _animateTrainingGrowth,
        ),
        if (result.skillNote case final note?) _Hint('$noteで追加成長'),
      ])),
      const SizedBox(height: 14),
      FilledButton(onPressed: _animateTrainingGrowth ? null : _advance, child: const Text('日程を進める')),
      const SizedBox(height: 14),
      _trainingPlan(career),
    ];
  }

  List<Widget> _formEvent(Career career) {
    final roll = career.formRoll;
    final event = career.formEventInfo;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return [
      _WeekProgress(season: career.season, week: career.week, weekday: career.weekday, total: career.totalWeeks),
      const SizedBox(height: 14),
      TweenAnimationBuilder<int>(
        key: ValueKey(roll),
        duration: Duration(milliseconds: roll == null || reduced ? 0 : 357),
        tween: IntTween(begin: 0, end: roll == null ? 0 : 5),
        onEnd: () {
          if (_revealingHotStreak) setState(() => _revealingHotStreak = false);
        },
        builder: (context, step, child) {
          final settled = roll != null && step == 5;
          final jackpot = settled && career.formRollWon;
          final loss = settled && career.formRollLost;
          final color = jackpot ? _gold : loss ? _loss : _lime;
          final number = roll == null ? '―' : '${settled ? roll : (roll + 31 * (step + 1)) % 100 + 1}';
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _PitchPanel(border: jackpot || loss ? color : _line, child: Column(children: [
              _Heading(event.title),
              _Hint(career.formHint),
              _Hint('当たり ${career.formGoodFrom}以上${event.badThrough > 0 ? ' · 悪い結果 ${event.badThrough}以下' : ''}'),
              Text(number, style: TextStyle(fontSize: 42, fontWeight: FontWeight.w800, color: color)),
              if (settled) Text(career.formMessage),
            ])),
            const SizedBox(height: 14),
            if (settled) FilledButton(onPressed: _advance, child: const Text('日程を進める'))
            else FilledButton(onPressed: roll == null ? () {
              setState(() {
                final wasHot = career.isOnHotStreak;
                career.rollFormEvent();
                _revealingHotStreak = !reduced && !wasHot && career.isOnHotStreak;
              });
              _save();
            } : null, child: const Text('結果を確認する')),
          ]);
        },
      ),
    ];
  }

  List<Widget> _day(Career career) => [
    _PitchPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Hint('${career.club} · ${career.position.code}'),
      _Heading(career.name),
      const SizedBox(height: 10),
      _WeekProgress(season: career.season, week: career.week, weekday: career.weekday, total: career.totalWeeks),
    ])),
    const SizedBox(height: 13),
    _Section(_upcomingLabel(career)),
    _Hint('起用見込み　${career.lineupRole(career.club).label}'),
    if (career.isOnHotStreak) const Text('絶好調', style: TextStyle(color: _gold, fontWeight: FontWeight.w800)),
    const SizedBox(height: 8),
    Text('疲労値 ${career.fatigue.toStringAsFixed(career.fatigue % 1 == 0 ? 0 : 1)} / 100',
      style: const TextStyle(fontWeight: FontWeight.w700)),
    const SizedBox(height: 6),
    LinearProgressIndicator(value: career.fatigue / 100, backgroundColor: _hotStreakActive ? _goldFrame : _line,
      borderRadius: BorderRadius.circular(4)),
    const SizedBox(height: 6),
    _Hint('練習日のケガ率 ${(career.injuryChance * 100).toStringAsFixed(2)}%'),
    if (career.injuryDaysRemaining > 0) ...[
      const SizedBox(height: 6),
      _Hint('${career.injuryLabel ?? 'ケガ'}で療養中 · 復帰まで${career.injuryDaysRemaining}日'),
    ],
    const SizedBox(height: 8),
    _trainingPlan(career),
    const SizedBox(height: 8),
    FilledButton(onPressed: _toggleSchedule, child: Text(_running ? '日程を止める' : '日程を進める')),
    const SizedBox(height: 14),
    if (career.latestResult case final result?) ...[
      _Box(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _Section('直近の試合'),
        Text('${_competition(career, result.cupRound)} · ${result.opponent}　${result.homeGoals}–${result.awayGoals}${_pk(result.pk)}　${result.outcome}'),
        _Hint(result.minutes == 0 ? result.role.label : '${result.role.label} · ${result.goals}ゴール${result.assists}アシスト'),
        if (result.hotStreakContinues case final continues?) _hotStreakStatus(continues),
        const SizedBox(height: 6),
        OutlinedButton(onPressed: () {
          _scheduleTimer?.cancel();
          _reportWeek = result.week;
          _reportCupRound = result.cupRound;
          _show(_Stage.report);
        }, child: const Text('試合詳細')),
      ])),
      const SizedBox(height: 14),
    ],
    _seasonStats(career, '今季の成績'),
  ];

  Widget _hotStreakStatus(bool continues) => Text(continues ? '絶好調 継続！' : '絶好調 終了',
    style: const TextStyle(color: _gold, fontWeight: FontWeight.w800));

  Widget _seasonStats(Career career, String heading) => _Box(child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Section(heading),
      const SizedBox(height: 8),
      _Metrics(values: {
        '出場': '${career.appearances}', 'ゴール': '${career.goals}', 'アシスト': '${career.assists}',
        '平均評価': career.seasonAverageRating?.toStringAsFixed(1) ?? '―',
      }),
      const SizedBox(height: 8),
      _Hint('出場時間 ${career.minutes}分'),
    ],
  ));

  Widget _traitProfile(Career career) => _Box(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const _Section('生まれ持った特性'),
    if (career.innate case final trait?) ...[Text(trait.label), _Hint(trait.hint)],
    const SizedBox(height: 10),
    const _Section('スキル'),
    const _Hint('枠ごとに変更後1年間ロック'),
    for (final (index, slot) in career.skillSlots.indexed) ...[
      const SizedBox(height: 7),
      DropdownButtonFormField<String>(key: ValueKey((index, slot.code)), value: slot.code ?? '', isExpanded: true,
        decoration: InputDecoration(labelText: 'スロット ${index + 1}'),
        items: [const DropdownMenuItem(value: '', child: Text('未装備')),
          for (final code in career.learnedSkills)
            if (code == slot.code || career.canEquipSkill(index, code))
              DropdownMenuItem(value: code, child: Text(career.balance.traits.skills[code]!.label))],
        onChanged: career.retired || slot.unlockDay > career.absoluteDay ? null : (code) {
          if (code != null && career.equipSkill(index, code.isEmpty ? null : code)) {
            setState(() {});
            _save();
          }
        }),
      if (career.balance.traits.skills[slot.code] case final skill?) _Hint(skill.hint),
      if (slot.unlockDay > career.absoluteDay) _Hint('変更まで${slot.unlockDay - career.absoluteDay}日'),
    ],
    ExpansionTile(title: Text('習得済みのスキル（${career.learnedSkills.length}）'), children: [
      for (final code in career.learnedSkills)
        ListTile(title: Text(career.balance.traits.skills[code]!.label),
          subtitle: Text(career.balance.traits.skills[code]!.hint),
          leading: Text(_rarity(career.balance.traits.skills[code]!.rarity).$1,
            style: TextStyle(color: _rarity(career.balance.traits.skills[code]!.rarity).$2))),
    ]),
    const SizedBox(height: 12),
    const _Section('一時特性'),
    if (career.temporaryTraits.isEmpty) const _Hint('現在なし')
    else for (final trait in career.temporaryTraits) _Hint(trait),
  ]));

  List<Widget> _player(Career career) => [
    _PitchPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Hint('${career.club} · ${career.retired ? '引退' : 'シーズン${career.season}'}'),
      _Heading(career.name),
      _Hint(_profileDetails(career)),
    ])),
    const SizedBox(height: 12),
    _Box(child: _professionalAbilityMetrics(career, '能力値 / ${career.balance.maxAbility}')),
    const SizedBox(height: 12),
    _traitProfile(career),
    const SizedBox(height: 12),
    _seasonStats(career, '今季の成績'),
    const SizedBox(height: 12),
    _record(career),
    if (!career.retired) ...[
      const SizedBox(height: 12),
      _Hint(_retirementTerms(career)),
      OutlinedButton(onPressed: _retire, child: const Text('引退する')),
    ],
  ];

  String _competition(Career career, int? round) =>
      round == null ? (career.hasWorld ? career.leagueName : 'リーグ戦') : '${career.cupName} ${cupStages[round]}';

  String _venue(Career career, bool isHome) => career.hasWorld ? (isHome ? ' · ホーム' : ' · アウェイ') : '';
  String _pk(List<int>? pk) => pk == null ? '' : ' · PK ${pk.join('–')}';

  String _upcomingLabel(Career career) {
    final next = career.upcomingFixture;
    if (next == null) return '今週は自クラブの試合なし';
    final fixture = next.fixture;
    final day = next.remaining == 0 ? '今日の試合' : '次の試合まであと${next.remaining}日';
    final cup = fixture.cupRound == null ? '' : '${career.cupName} · ';
    return '$day · $cup${fixture.opponent}${_venue(career, fixture.isHome)}';
  }

  List<Widget> _calendar(Career career) {
    final league = {for (final result in career.results) if (result.cupRound == null) result.week: result};
    final cup = {for (final result in career.results) if (result.cupRound != null) result.cupRound: result};
    return [
      const _Heading('日程'),
      _Hint('シーズン${career.season} · ${career.club}'),
      const SizedBox(height: 12),
      _Box(child: Column(children: [
        for (var week = 1; week <= career.totalWeeks; week++) ...[
          if (week > 1) const Divider(),
          if (career.cupFixture(career.cupRoundInWeek(week)) case final fixture?)
            _calendarRow(career, week, fixture, cup[fixture.cupRound], '水曜'),
          _calendarRow(career, week, career.leagueFixture(week), league[week], '日曜'),
        ],
      ])),
    ];
  }

  Widget _calendarRow(Career career, int week, ScheduledMatch? fixture, MatchResult? result, String day) {
    final round = fixture?.cupRound;
    final label = round == null ? '第${week}節' : _competition(career, round);
    final status = result != null ? '${result.homeGoals}–${result.awayGoals}${_pk(result.pk)}' :
      fixture == null ? '試合なし' : '予定';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$label · $day${fixture == null ? '' : _venue(career, fixture.isHome)}',
            style: TextStyle(color: week == career.week && !career.finished ? _lime : _muted)),
          Text(fixture?.opponent ?? '休節'),
        ])),
        if (result == null)
          Text(status, style: const TextStyle(fontWeight: FontWeight.w800))
        else
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(52, 44)),
            onPressed: () {
              _reportWeek = week;
              _reportCupRound = round;
              _show(_Stage.report);
            },
            child: Text(status, semanticsLabel: '${label}の試合詳細 $status'),
          ),
      ]),
    );
  }

  List<Widget> _fixtureScreen(Career career) => [
    _WeekProgress(season: career.season, week: career.week, total: career.totalWeeks),
    const SizedBox(height: 14),
    _PitchPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Hint(_competition(career, career.fixture.cupRound) + _venue(career, career.fixture.isHome)),
      _Heading('対 ${career.fixture.opponent}'),
      _Section(career.fixture.knockAbsence ? '足の違和感で欠場' :
        career.fixture.coachStart ? '監督からのチャンス · 先発起用' : career.fixture.role.label),
      _Hint('同ポジションのライバル　${career.lineupRival(career.club).name}'),
    ])),
    const SizedBox(height: 14),
    FilledButton(onPressed: _startFixture, child: const Text('試合開始')),
    const SizedBox(height: 8),
    _matchLog(const [], empty: 'キックオフ前です。'),
    const SizedBox(height: 8),
    _leagueButton(),
  ];

  Widget _professionalAbilityMetrics(Career career, String title) {
    final starting = career.professionalStartingAbilities;
    final base = {for (final ability in Ability.values) ability: career.ability(ability)};
    return _AbilityMetrics(
      title: title, balance: career.balance, values: career.effectiveAbilities,
      baseValues: base, percents: career.abilityModifiers,
      notes: {
        for (final entry in base.entries)
          if (entry.value != starting[entry.key])
            entry.key: '${_signedAbility(entry.value - starting[entry.key]!)}（プロ入り比）',
      },
    );
  }

  void _showMatchHelp() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('試合の判定'),
        scrollable: true,
        content: const Text('基礎値 ＋ ロール ≧ 10.0 で成功\n例　5.6 ＋ 4.4 ＝ 10.0 → 成功\n\n'
            '基礎値　通常は5.0を起点に、シュートは打つ選手のシュート力と相手GKのセーブ力、パスとドリブルは選手の能力と相手DFの守備力を比べます。場面や疲労、味方との連携でも変わります。\n\n'
            'ロール　判定のたびに0.1〜10.0を等確率で引きます。判定を強くするスキルの補正は基礎値に入ります。\n\n'
            'パスや突破が通ると、続くシュートでもう一度判定します。\n\n守備の見せ場はポジションで変わります。守備力と相手のシュート・パス・ドリブルを比べ、阻止に成功すると評価点が0.45上がります。失敗すると相手のシュートと味方GKで再判定します。味方・相手だけの決定機や守備を抜かれた後のシュートは、基礎値3.5を起点にします。'),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('閉じる'))],
      ),
    );
  }

  Widget _matchLog(List<MatchLogEntry> logs, {String empty = 'この試合の記録はありません。'}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Row(children: [
      const Expanded(child: _Section('試合ログ')),
      IconButton(onPressed: _showMatchHelp, icon: const Icon(Icons.help_outline), tooltip: '試合の判定の説明'),
    ]),
    const SizedBox(height: 6),
    _Box(child: ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 190),
      child: SingleChildScrollView(
        reverse: true,
        primary: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (logs.isEmpty) _Hint(empty),
          for (final entry in logs) ...[
            Text('${entry.minute}分　${entry.text}', style: TextStyle(color: switch (entry.kind) {
              'yellow' => _gold, 'red' => _loss, _ => null,
            })),
            for (final roll in entry.rolls)
              Text('${roll.label}　${MatchRoll.display(roll.base)} ＋ ${MatchRoll.display(roll.draw)}'
                  ' ＝ ${MatchRoll.display(roll.total)}　${roll.success ? '成功' : '失敗'}',
                style: const TextStyle(color: _lime, fontSize: 12)),
            const SizedBox(height: 6),
          ],
        ]),
      ),
    )),
  ]);

  Widget _matchRoulette(MatchRoll roll, {required bool settled}) {
    final color = !settled ? _muted : roll.success ? _lime : const Color(0xffffc0b6);
    const digits = TextStyle(fontSize: 20, fontWeight: FontWeight.w800);
    return _PitchPanel(border: color, child: Column(children: [
      _Section('${roll.label}の判定'),
      const SizedBox(height: 6),
      ExcludeSemantics(child: FittedBox(fit: BoxFit.scaleDown, child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${MatchRoll.display(roll.base)} ＋ ', style: digits),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: ColoredBox(
              color: _background,
              child: SizedBox(width: 64, height: 34, child: settled
                ? Center(child: Text(MatchRoll.display(roll.draw), style: digits.copyWith(color: _lime)))
                : TweenAnimationBuilder<double>(
                    key: ObjectKey(roll),
                    tween: Tween(begin: 0, end: 5),
                    duration: _matchSpin,
                    curve: Curves.easeOut,
                    builder: (_, frame, _) {
                      final number = (roll.draw + 31 * (frame.floor() + 1)) % 100 + 1;
                      return Transform.translate(
                        offset: Offset(0, ((frame % 1) - 0.5) * 20),
                        child: Center(child: Text(MatchRoll.display(number), style: digits.copyWith(color: _lime))),
                      );
                    },
                  )),
            ),
          ),
          Text(' ＝ ${settled ? MatchRoll.display(roll.total) : '―'}', style: digits),
        ],
      ))),
      Semantics(liveRegion: true, child: Text(
        settled ? '${MatchRoll.display(roll.total)} · ${roll.success ? '成功' : '失敗'}' : '目標 10',
        style: TextStyle(color: color, fontWeight: FontWeight.w800),
      )),
    ]));
  }

  List<Widget> _match(Career career, MatchMoment moment) => [
    _WeekProgress(season: career.season, week: career.week, total: career.totalWeeks),
    const SizedBox(height: 14),
    _score(
      career, career.liveOpponent,
      career.liveHomeGoals + (_matchRollsComplete && _matchRolls.last.success ? 1 : 0),
      career.liveAwayGoals, '${moment.minute}分',
    ),
    const SizedBox(height: 14),
    _Heading(moment.scene.title),
    const SizedBox(height: 6),
    _Hint('${moment.scene.description} 味方は${moment.teammateName}。対するDFは${moment.defenderName}。'),
    const SizedBox(height: 12),
    if (_matchRolls.isNotEmpty) ...[
      for (var index = 0; index < _matchRolls.length && index <= _revealedMatchRolls; index++) ...[
        _matchRoulette(_matchRolls[index], settled: index < _revealedMatchRolls),
        const SizedBox(height: 8),
      ],
      if (_matchRollsComplete) ...[
        Semantics(liveRegion: true, child: Text(career.pendingMatchCommentary)),
        const SizedBox(height: 8),
        FilledButton(onPressed: _completeMatchAction, child: const Text('完了')),
      ],
    ] else ...[
      for (final skill in Skill.values) ...[
        OutlinedButton(
          onPressed: () => _resolve(skill),
          child: Row(children: [
            Expanded(child: Text(skill == Skill.pass ? '${moment.teammateName}にパス' : skill.action)),
            const SizedBox(width: 8),
            Text('基礎 ${MatchRoll.display(career.matchActionBase(skill))}',
              style: const TextStyle(color: _lime, fontWeight: FontWeight.w800)),
          ]),
        ),
        const SizedBox(height: 8),
      ],
      const _Hint('合計10以上で成功。パス・ドリブルが通ればシュートも判定。'),
    ],
    const SizedBox(height: 12),
    _matchLog(career.liveLogs),
  ];

  List<Widget> _report(Career career) {
    final result = career.results.firstWhere((match) => match.week == _reportWeek && match.cupRound == _reportCupRound);
    return [
      _Heading(result.cupRound == null ? '第${result.week}節の試合詳細' : '${_competition(career, result.cupRound)}の試合詳細'),
      const SizedBox(height: 14),
      _score(career, result.opponent, result.homeGoals, result.awayGoals, '試合終了 · ${result.outcome}${_pk(result.pk)}'),
      const SizedBox(height: 12),
      if (result.hotStreakContinues case final continues?) _hotStreakStatus(continues),
      if (result.injury case final injury?) _Hint(injury.description),
      for (final note in result.eventNotes) _Hint(note),
      _matchResultMetrics(result),
      const SizedBox(height: 12),
      _matchLog(result.logs),
      const SizedBox(height: 12),
      OutlinedButton(onPressed: () => _show(_Stage.calendar), child: const Text('日程へ戻る')),
    ];
  }

  Widget _matchResultMetrics(MatchResult result) => _Metrics(values: {
    'ゴール': '${result.goals}', 'アシスト': '${result.assists}', '決定機阻止': result.stops?.toString() ?? '―',
    '評価点': result.rating?.toStringAsFixed(1) ?? '―', '出場': '${result.minutes}分',
  });

  List<Widget> _matchResult(Career career, MatchResult result) => [
    _WeekProgress(season: career.season, week: result.week, total: career.totalWeeks),
    const SizedBox(height: 14),
    _score(career, result.opponent, result.homeGoals, result.awayGoals, '${_competition(career, result.cupRound)} · ${result.outcome}${_pk(result.pk)}'),
    const SizedBox(height: 19),
    _Section(result.commentary),
    if (_revealingDiagnosis && result.injury?.roll != null)
      TweenAnimationBuilder<int>(tween: IntTween(begin: 0, end: 5), duration: const Duration(milliseconds: 320),
        builder: (context, value, child) => _Heading('${(result.injury!.roll! + value * 29) % 100 + 1}'))
    else if (result.injury case final injury?) _Hint(injury.description),
    if (result.hotStreakContinues case final continues?) _hotStreakStatus(continues),
    for (final note in result.eventNotes) _Hint(note),
    if (result.minutes > 0) _Hint(result.role.label),
    const SizedBox(height: 12),
    _matchResultMetrics(result),
    if (result.lastStop case final stop?) _Hint('${stop.minute}分 · ${stop.text}'),
    const SizedBox(height: 18),
    if (_revealingDiagnosis || (result.injury != null && result.injury!.label == null))
      FilledButton(onPressed: _revealingDiagnosis ? null : _diagnoseMatch, child: const Text('診断を受ける'))
    else FilledButton(onPressed: _advance, child: Text(career.matchHotEventPending || career.matchSlumpRecoveryPending ?
      '試合後のイベントへ' : career.finished ? '最終成績を見る' : '次の日へ')),
    const SizedBox(height: 8),
    _matchLog(result.logs),
    const SizedBox(height: 8),
    _leagueButton(),
  ];

  List<Widget> _campScreen(Career career) {
    final camp = career.camp;
    final aging = camp == null ? career.agingOffseason : camp.focus == null;
    final count = career.balance.campRollCount;
    final bonus = camp?.bonus.fold<int>(0, (sum, change) => sum + change.gain) ?? 0;
    final changes = <_GrowthTile>[
      for (final change in camp?.changes ?? const <TrainingChange>[])
        (ability: change.ability, gain: change.gain, detail: '${change.before} → ${change.after}'),
    ];
    return [
      _PitchPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Hint('シーズン${career.season}終了'),
        _Heading(aging ? 'オフシーズンの能力変化' : 'オフシーズン合宿'),
      ])),
      const SizedBox(height: 12),
      if (camp == null && aging) ...[
        _Hint('加齢による能力の変化を${count}回確認します。良い結果なら能力を維持できます。'),
        const SizedBox(height: 8),
        FilledButton(onPressed: () => _rollCamp(null), child: const Text('能力の変化を見る')),
      ] else if (camp == null) ...[
        _Hint('翌シーズンの前に${count}回の強化練習。重点を選んで合宿に入ります。'),
        const SizedBox(height: 8),
        _trainingOptions(career, camp: true),
      ] else ...[
        _Box(child: Column(children: [
          _Section(aging ? '能力変化 · ${count}回の結果' : '${career.balance.trainingFocus[camp.focus]!.label} · ${count}連結果'),
          const SizedBox(height: 8),
          Row(children: [
            for (final (index, roll) in camp.rolls.indexed) ...[
              if (index > 0) const SizedBox(width: 5),
              Expanded(child: _campRoll(roll, index)),
            ],
          ]),
        ])),
        if (!_animateCamp) ...[
          const SizedBox(height: 12),
          _Box(child: Column(children: [
            _Section('合計 ${_campNumber(camp.total)}'),
            const SizedBox(height: 8),
            if (changes.isEmpty) const _Hint('能力の変化なし')
            else _GrowthTiles(changes: changes, highlight: changes.last.ability, style: 'normal', animated: false),
            if (bonus > 0) _Hint('${career.balance.traits.skills['campGenius']!.label}　'
              '${aging ? '能力低下を${bonus}ポイント相殺' : '+$bonus'}'),
          ])),
        ],
      ],
      const SizedBox(height: 12),
      if (camp != null) ...[
        _nextSeasonButton(career, disabled: _animateCamp),
        const SizedBox(height: 8),
      ],
      OutlinedButton(
        onPressed: _animateCamp ? null : () => _show(_Stage.summary),
        child: const Text('シーズン成績へ'),
      ),
    ];
  }

  String _campNumber(int value) => value < 0 ? '−${value.abs()}' : value > 0 ? '+$value' : '0';

  Widget _campRoll(CampRound roll, int index) {
    final total = roll.total;
    final color = switch (roll.style) {
      'loss' => total == 0 ? _muted : _loss,
      'rainbow' => const Color(0xffecd1ff),
      'gold' => _gold,
      _ => total == 0 ? _muted : _lime,
    };
    final number = FittedBox(fit: BoxFit.scaleDown,
      child: Text(_campNumber(total), style: TextStyle(color: color, fontSize: 29, fontWeight: FontWeight.w900)));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _hotStreakActive ? _goldFrame : _line),
      ),
      child: Column(children: [
        _Hint('${index + 1}回目'),
        _animateCamp ? _growthReveal(number, _growthDelay(0) + index * _campBeat) : number,
      ]),
    );
  }

  List<Widget> _summary(Career career) {
    final standings = career.standings;
    final place = standings.indexWhere((row) => row.club == career.club);
    return [
      _PitchPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Hint('${career.name}  ·  ${career.club}'),
        const SizedBox(height: 8),
        _Heading('シーズン${career.season}終了'),
        _Hint('${career.club}は${place + 1}位 · 勝点${standings[place].points}'),
        if (career.cupChampion case final champion?) _Hint('${career.cupName}優勝　$champion'),
        const SizedBox(height: 8),
        _Hint(_profileDetails(career)),
        _Hint('合計出場 ${career.minutes}分'),
      ])),
      const SizedBox(height: 10),
      if (career.camp != null) ...[
        OutlinedButton(onPressed: () => _show(_Stage.camp),
          child: Text(career.camp!.focus == null ? '能力変化の結果を見る' : '合宿結果を見る')),
        const SizedBox(height: 8),
      ],
      if (career.usesJapan && career.leagueMovement != null) ...[_leagueMovement(career.leagueMovement!), const SizedBox(height: 8)],
      _transferButton(career),
      const SizedBox(height: 8),
      _nextSeasonButton(career),
      const SizedBox(height: 8),
      _leagueButton(),
      const SizedBox(height: 8),
      _record(career),
      const SizedBox(height: 15),
      _Box(child: _professionalAbilityMetrics(career, '最終能力値')),
      const SizedBox(height: 15),
      const _Section('試合履歴'),
      const SizedBox(height: 8),
      for (final result in career.results)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _Box(child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${result.cupRound == null ? '第${result.week}節' : cupStages[result.cupRound!]}　${result.opponent}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
              _Hint(result.rating == null ? result.commentary : '${result.goals}G  ${result.assists}A  ·  評価 ${result.rating!.toStringAsFixed(1)}'),
            ])),
            Text('${result.homeGoals}–${result.awayGoals}${_pk(result.pk)}',
              style: const TextStyle(color: _lime, fontWeight: FontWeight.w800)),
          ])),
        ),
      const SizedBox(height: 10),
      _Hint(_retirementTerms(career)),
      OutlinedButton(onPressed: _retire, child: const Text('引退する')),
    ];
  }

  List<Widget> _retired(Career career) => [
    _PitchPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Hint('${career.name} · ${career.club}'),
      const _Heading('現役引退'),
      _Hint('${_profileDetails(career)} · プロ通算${career.season}シーズン'),
      if (career.retiredTalents.isNotEmpty)
        _Hint('${career.retiredTalents.map((talent) => talent.label).join('、')}を解放しました。次のキャリアで選べます。'),
    ])),
    const SizedBox(height: 12),
    _record(career),
    const SizedBox(height: 12),
    _seasonStats(career, 'ラストシーズン'),
    const SizedBox(height: 12),
    OutlinedButton(onPressed: _openNewCareer, child: const Text('新しいキャリアへ')),
  ];

  Widget _leagueButton() => OutlinedButton(onPressed: _openLeague, child: const Text('リーグ順位表'));

  Widget _nextSeasonButton(Career career, {bool disabled = false}) {
    final club = career.acceptedClub;
    return FilledButton(
      onPressed: disabled ? null : _nextSeason,
      child: Text(career.camp != null && career.canDrawOffseasonSkill ? 'スキル候補へ' :
        club == null ? '翌シーズンへ' : '${club}で翌シーズンへ'),
    );
  }

  Widget _transferButton(Career career) {
    final count = career.transferOffers?.length ?? 0;
    return OutlinedButton(
      onPressed: _openTransfers,
      child: Text(count > 0 ? '移籍（オファー${count}件）' : '移籍'),
    );
  }

  List<Widget> _transfers(Career career) {
    final target = career.targetClub;
    final offers = career.transferOffers;
    final accepted = career.acceptedClub;
    Widget clubButton(String club) => OutlinedButton(onPressed: () => _openClub(club), child: Text(club));
    return [
      const _Heading('移籍'),
      const SizedBox(height: 12),
      _PitchPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Hint('シーズン${career.season} · ${career.club}'),
        const SizedBox(height: 6),
        const _Section('推定市場価値'),
        _Heading(_marketText(career.marketValue)),
        const _Hint('折り返しとシーズン終了時に査定'),
      ])),
      const SizedBox(height: 12),
      if (career.marketHistory.isNotEmpty) ...[
        _MarketHistoryChart(valuations: career.marketHistory, rounds: career.totalWeeks, formatValue: _marketText),
        const SizedBox(height: 12),
      ],
      _Box(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _Section('オファー一覧'),
        const SizedBox(height: 8),
        if (accepted != null) ...[
          _Hint('翌シーズンから${accepted}に加入します。'),
          const SizedBox(height: 8),
        ],
        if (offers == null) const _Hint('オファーはシーズン終了時に決まります')
        else if (offers.isEmpty) const _Hint('今季のオファーはありません')
        else
          for (final club in offers)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                clubButton(club),
                if (career.hasWorld) _Hint('来季 ${career.leagueNameForClub(club, nextSeason: true)}'),
                if (!career.retired) _Hint('想定起用　${career.lineupRole(club).label}'),
                if (club == target) const _Hint('目標クラブ'),
                if (!career.retired && club == accepted) ...[
                  const _Hint('受諾済み'),
                  TextButton(onPressed: () => _chooseTransfer(null), child: const Text('取り消す')),
                ] else if (!career.retired)
                  OutlinedButton(
                    key: ValueKey('offer-$club'),
                    onPressed: () => _chooseTransfer(club),
                    child: const Text('オファーを受ける'),
                  ),
              ]),
            ),
      ])),
      const SizedBox(height: 12),
      if (accepted != null) ...[_nextSeasonButton(career), const SizedBox(height: 12)],
      _Box(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _Section('目標クラブ'),
        const SizedBox(height: 8),
        if (career.retired)
          const _Hint('引退済み')
        else if (target != null) ...[
          clubButton(target),
          const _Hint('今季の目標クラブに設定済み'),
        ] else if (offers != null)
          const _Hint('今季は未設定')
        else ...[
          if (career.hasWorld) ...[
            if (_targetDivision case (final league, final tier)) _Hint(career.divisionName(tier, league)),
            OutlinedButton(
              onPressed: () => _pickTargetDivision(career),
              child: Text(_targetDivision == null ? '国・ディビジョンを選ぶ' : '国・ディビジョンを変更'),
            ),
          ],
          if (!career.hasWorld || _targetDivision != null)
            _ProfileSelect<String>(
              label: '今季の目標にするクラブ',
              value: _targetCandidate,
              options: {
                '': 'クラブを選ぶ',
                for (final club in career.transferClubs)
                  if (!career.hasWorld || _targetDivision == (career.leagueForClub(club), career.clubTier(club))) club: club,
              },
              onChanged: (club) {
                setState(() => _targetCandidate = club);
                _save();
              },
            ),
          const SizedBox(height: 8),
          const _Hint('設定は1シーズンに1回。選んだクラブからシーズン終了時にオファーが届きやすくなる。'),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _targetCandidate.isEmpty ? null : _confirmTargetClub,
            child: const Text('目標を確定'),
          ),
        ],
      ])),
    ];
  }

  void _browseLeague(String league, int tier) {
    setState(() {
      _browsedTier = tier;
      _browsedLeague = league;
      _expandedStandingClub = null;
    });
    _save();
  }

  Future<void> _pickLeague(Career career) async {
    final choice = await _chooseCompetition(career, title: '他のリーグ', selected: (_browsedLeague, _browsedTier));
    if (!mounted || choice == null) return;
    _browseLeague(choice.$1, choice.$2);
  }

  Future<(String, int)?> _chooseCompetition(Career career, {required String title, required (String, int)? selected}) {
    final countries = <String, List<int>>{};
    for (final (league, tier) in career.competitions) {
      (countries[league] ??= []).add(tier);
    }
    return showDialog<(String, int)>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(title),
        children: [
          for (final entry in countries.entries)
            ExpansionTile(
              title: Text(career.balance.nationalities[
                entry.key == 'japan' ? career.balance.japan?.country : career.balance.internationalLeagues[entry.key]?.country
              ] ?? entry.key),
              children: [
                for (final tier in entry.value)
                  ListTile(
                    title: Text(career.divisionName(tier, entry.key)),
                    selected: selected == (entry.key, tier),
                    onTap: () => Navigator.pop(dialogContext, (entry.key, tier)),
                  ),
              ],
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('閉じる')),
          ),
        ],
      ),
    );
  }

  Widget _leagueHeading(Career career, String title, {bool showDivision = false}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(child: _Heading(title)),
          if (career.hasWorld)
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
              onPressed: () => _pickLeague(career),
              child: const Text('他のリーグ'),
            ),
        ],
      ),
      if (showDivision && career.hasWorld) _Hint(career.divisionName(_browsedTier, _browsedLeague)),
      if (career.hasWorld && (_browsedLeague != career.leagueCode || _browsedTier != career.tier))
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _browseLeague(career.leagueCode, career.tier),
            child: const Text('所属リーグに戻る'),
          ),
        ),
    ],
  );

  Widget _leagueMovement(LeagueMovement movement) => _Box(child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      const _Section('昇格・降格'),
      _Hint('1部へ昇格　${movement.promoted.join('、')}'),
      _Hint('2部へ降格　${movement.relegated.join('、')}'),
      ExpansionTile(title: const Text('昇格プレーオフの結果'), children: [
        for (final (index, score) in movement.playoff.indexed)
          _Hint('${index == 2 ? '決勝' : '準決勝'} · ${score.club} ${score.goals}–${score.opponentGoals} ${score.opponent}'
            ' · ${LeagueMovement.playoffWinner(score)}${score.goals == score.opponentGoals ? '（リーグ上位）' : ''}'),
      ]),
    ],
  ));

  Widget _leagueTabs() => Row(children: [
    for (final (stage, label) in [(_Stage.league, '順位表'), (_Stage.leaders, '選手スタッツ'), (_Stage.teamStats, 'チームスタッツ')])
      Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: OutlinedButton(
        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 2),
          foregroundColor: _stage == stage ? (_hotStreakActive ? _gold : _lime) : _ink),
        onPressed: () {
          if (stage == _Stage.leaders) _leaderStat = null;
          if (stage == _Stage.teamStats) _teamStat = null;
          _show(stage);
        }, child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))))),
  ]);

  Widget _clubName(Career career, String club) => Row(children: [
    if (career.clubColor(club) case final color?) ...[
      Icon(Icons.circle, size: 8, color: Color(int.parse('ff${color.substring(1)}', radix: 16))),
      const SizedBox(width: 5),
    ],
    Expanded(child: Text(club, style: const TextStyle(fontSize: 12))),
  ]);

  Widget _leagueForm(LeagueStanding row) => row.form.isEmpty ? const _Hint('―') : Wrap(spacing: 3, runSpacing: 3, children: [
    for (final result in row.form)
      Tooltip(message: '第${result.week}節 対 ${result.opponentOf(row.club)} ${result.scoredBy(row.club)}–${result.scoredBy(result.opponentOf(row.club))}',
        child: _formBadge(result.scoredBy(row.club).compareTo(result.scoredBy(result.opponentOf(row.club))))),
  ]);

  Widget _formBadge(int outcome) {
    final (label, color) = switch (outcome) {
      > 0 => ('勝', const Color(0xff197451)),
      < 0 => ('負', const Color(0xffa63e46)),
      _ => ('分', const Color(0xff52606b)),
    };
    return Container(width: 18, height: 18, alignment: Alignment.center,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
      child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)));
  }

  Widget _standingDetails(Career career, LeagueStanding row, {required bool showRecord}) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 0, 10, 9),
    child: DecoratedBox(
      decoration: BoxDecoration(color: _background, borderRadius: BorderRadius.circular(9)),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Metrics(values: {
            '試合': '${row.played}',
            if (!showRecord) ...{'勝': '${row.wins}', '分': '${row.draws}', '負': '${row.losses}'},
            '得点': '${row.scored}',
            '失点': '${row.conceded}',
          }),
          const SizedBox(height: 8),
          const _Hint('直近5試合'),
          const SizedBox(height: 4),
          _leagueForm(row),
          if (career.nextLeagueOpponent(row.club) case final next?) ...[
            const SizedBox(height: 6),
            _Hint('次節 $next'),
          ],
        ]),
      ),
    ),
  );

  List<Widget> _league(Career career) {
    final standings = career.standingsFor(_browsedTier, _browsedLeague);
    const promotion = (label: '自動昇格圏', color: Color(0xff42d58e));
    const playoff = (label: 'プレーオフ圏', color: Color(0xfff4ce55));
    const relegation = (label: '降格圏', color: Color(0xfff56d73));
    final legend = _browsedLeague != 'japan' ? const <({String label, Color color})>[] :
      _browsedTier == 1 ? const [relegation] : const [promotion, playoff];
    ({String label, Color color})? zone(int rank) {
      if (_browsedLeague != 'japan') return null;
      if (_browsedTier == 1) return rank >= 18 && rank <= 20 ? relegation : null;
      if (rank <= 2) return promotion;
      return rank <= 6 ? playoff : null;
    }
    Widget cell(String label, {bool points = false}) => Text(label, textAlign: TextAlign.center,
      style: TextStyle(fontSize: 12, fontWeight: points ? FontWeight.w800 : null));
    Widget rankCell(int rank) {
      final marker = zone(rank);
      if (marker == null) return cell('$rank');
      return Stack(alignment: Alignment.centerLeft,
        children: [
          Container(width: 3, height: 18,
            decoration: BoxDecoration(color: marker.color, borderRadius: BorderRadius.circular(2))),
          Center(child: Semantics(label: marker.label, child: cell('$rank'))),
        ],
      );
    }
    return [
      _leagueHeading(career, career.divisionName(_browsedTier, _browsedLeague)),
      _Hint('シーズン${career.season} · ${standings.length}クラブ · 全${career.scheduledRoundsFor(_browsedTier, _browsedLeague)}節'
        ' · ${career.completedRoundsFor(_browsedTier, _browsedLeague)}節終了'),
      const SizedBox(height: 12),
      _leagueTabs(),
      const SizedBox(height: 8),
      if (legend.isNotEmpty) ...[
        Wrap(spacing: 16, runSpacing: 6, children: [
          for (final marker in legend)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 3, height: 12,
                decoration: BoxDecoration(color: marker.color, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 6),
              _Hint(marker.label),
            ]),
        ]),
        const SizedBox(height: 8),
      ],
      _Box(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: LayoutBuilder(builder: (context, constraints) {
          final showRecord = constraints.maxWidth >= 310;
          final columns = [('勝点', 34.0), if (showRecord) ...[('勝', 22.0), ('分', 22.0), ('負', 22.0)], ('得失差', 40.0)];
          Widget line(Widget rank, Widget club, List<String> values, {Widget? action}) => Row(children: [
            SizedBox(width: 24, child: rank),
            Expanded(child: club),
            for (var index = 0; index < columns.length; index++)
              SizedBox(width: columns[index].$2, child: cell(values[index], points: index == 0 && action != null)),
            SizedBox(width: 44, child: action),
          ]);
          return Column(key: const ValueKey('league-standings'), children: [
            Padding(padding: const EdgeInsets.symmetric(vertical: 6),
              child: line(cell('位'), const Padding(padding: EdgeInsets.only(left: 4),
                child: Text('クラブ', style: TextStyle(fontSize: 12))), [for (final column in columns) column.$1])),
            for (final (index, row) in standings.indexed)
              Container(
                key: ValueKey('standing-${row.club}'),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: _frameColor(context))),
                  color: row.club == career.club
                    ? (_hotStreakActive ? const Color(0xff3a2e21) : const Color(0xff213c30)) : null,
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  line(rankCell(index + 1), TextButton(
                    style: TextButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                      foregroundColor: row.club == career.club ? Theme.of(context).colorScheme.primary : _ink,
                    ),
                    onPressed: () => _openClub(row.club),
                    child: _clubName(career, row.club),
                  ), [
                    '${row.points}',
                    if (showRecord) ...['${row.wins}', '${row.draws}', '${row.losses}'],
                    '${row.goalDifference > 0 ? '+' : ''}${row.goalDifference}',
                  ], action: IconButton(
                    tooltip: '${row.club}の成績を${_expandedStandingClub == row.club ? '閉じる' : '開く'}',
                    icon: Icon(_expandedStandingClub == row.club ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down),
                    color: _muted,
                    onPressed: () => setState(() {
                      _expandedStandingClub = _expandedStandingClub == row.club ? null : row.club;
                    }),
                  )),
                  if (_expandedStandingClub == row.club) _standingDetails(career, row, showRecord: showRecord),
                ]),
              ),
          ]);
        })),
      if (_browsedLeague == 'japan' && career.leagueMovement != null) ...[const SizedBox(height: 12), _leagueMovement(career.leagueMovement!)],
      if (career.usesJapan) ...[const SizedBox(height: 12), OutlinedButton(onPressed: () => _show(_Stage.cup), child: Text(career.cupName))],
    ];
  }

  List<Widget> _cup(Career career) => [
    _Heading(career.cupName),
    if (career.cupChampion case final champion?) _Hint('優勝　$champion'),
    const SizedBox(height: 12),
    for (var round = 0; round < cupStages.length; round++)
      Card(
        child: ExpansionTile(
          key: ValueKey(round),
          initiallyExpanded: round == career.completedCupRounds.clamp(0, cupStages.length - 1),
          title: Text('${cupStages[round]} · 第${career.balance.japan!.cupWeeks[round]}週 水曜'),
          children: [
            if (career.cupFixtures(round).isEmpty) const _Hint('対戦カード未定')
            else if (career.cupResults(round).isEmpty)
              for (final pair in career.cupFixtures(round))
                ListTile(title: Text('${pair.club} 対 ${pair.opponent}'), trailing: const Text('予定'))
            else
              for (final result in career.cupResults(round))
                ListTile(title: Text('${result.club} 対 ${result.opponent}'),
                  trailing: Text('${result.goals}–${result.opponentGoals}${_pk(result.pk)}')),
          ],
        ),
      ),
    const SizedBox(height: 8),
    OutlinedButton(onPressed: _openLeague, child: const Text('リーグ順位表へ戻る')),
  ];

  static const _playerStatLabels = {'goals': '得点王', 'assists': 'アシスト', 'contributions': 'G+A', 'rating': '平均レーティング'};
  static const _teamStatLabels = {'scored': '平均得点', 'conceded': '平均失点', 'rating': '平均レーティング', 'cleanSheets': 'クリーンシート'};
  static const _partialStatsNote = _Hint('旧セーブで記録のない選手は、この版で消化した試合から集計しています。');

  List<Widget> _leaders(Career career) {
    _StatEntry playerEntry(String club, SquadPlayer player) {
      final stats = career.leaguePlayerStats(player);
      final rating = stats.played >= 5 ? (stats.ratingTenths * 10 / stats.played).round() / 100 : null;
      return (name: player.name, club: club, own: player.isUser, played: stats.played, player: player, values: {
        'goals': stats.goals, 'assists': stats.assists, 'contributions': stats.goals + stats.assists, 'rating': rating,
      });
    }

    return _statsScreen(career, team: false, entries: [
      for (final club in career.divisionClubs(_browsedTier, _browsedLeague))
        for (final player in career.clubRoster(club)) playerEntry(club, player),
    ]);
  }

  List<Widget> _teamStats(Career career) {
    _StatEntry teamEntry(LeagueStanding standing) {
      final totals = career.clubRoster(standing.club).map(career.leaguePlayerStats);
      final appearances = totals.fold(0, (sum, stats) => sum + stats.played);
      final rating = totals.fold(0, (sum, stats) => sum + stats.ratingTenths);
      double? perMatch(int count) => standing.played == 0 ? null : (count * 100 / standing.played).round() / 100;
      return (name: standing.club, club: standing.club, own: standing.club == career.club, played: standing.played, player: null, values: {
        'scored': perMatch(standing.scored), 'conceded': perMatch(standing.conceded),
        'rating': appearances == 0 ? null : (rating * 10 / appearances).round() / 100,
        'cleanSheets': standing.cleanSheets,
      });
    }

    return _statsScreen(career, team: true, entries: [for (final standing in career.standingsFor(_browsedTier, _browsedLeague)) teamEntry(standing)]);
  }

  List<_RankedStat> _rankStats(List<_StatEntry> entries, String key) {
    final direction = key == 'conceded' ? 1 : -1;
    final ordered = entries.where((entry) => entry.played > 0 && entry.values[key] != null).toList()
      ..sort((a, b) {
        final comparison = direction * a.values[key]!.compareTo(b.values[key]!);
        return comparison == 0 ? a.name.compareTo(b.name) : comparison;
      });
    var rank = 0;
    final decimal = const {'rating', 'scored', 'conceded'}.contains(key);
    return ordered.indexed.map((pair) {
      final (index, entry) = pair;
      final value = entry.values[key]!;
      if (index == 0 || ordered[index - 1].values[key] != value) rank = index + 1;
      return (entry: entry, rank: rank, amount: decimal ? value.toStringAsFixed(2) : value.toString());
    }).toList();
  }

  void _openRankedPlayer(Career career, String club, SquadPlayer player) {
    final position = player.position == 'GK' ? 'ゴールキーパー' :
      career.balance.positions[player.position]?.label ?? player.position;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 540),
      builder: (sheetContext) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheetContext).height * .85),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Expanded(child: _Section('${player.name}${player.isUser ? '（あなた）' : ''}')),
                TextButton(onPressed: () => Navigator.pop(sheetContext), child: const Text('閉じる')),
              ]),
              _Hint('$club · $position'),
              const SizedBox(height: 12),
              if (player.position == 'GK')
                Row(children: [
                  Text('セーブ力 ${player.save}'),
                  const SizedBox(width: 5),
                  _AbilityRankLabel(career.balance.abilityRank(player.save)),
                ])
              else if (player.isUser)
                _professionalAbilityMetrics(career, '能力値')
              else
                _AbilityMetrics(title: '能力値', balance: career.balance, values: player.values),
            ]),
          ),
        ),
      ),
    );
  }

  List<Widget> _statsScreen(Career career, {required bool team, required List<_StatEntry> entries}) {
    final labels = team ? _teamStatLabels : _playerStatLabels;
    final stat = team ? _teamStat : _leaderStat;
    final label = labels[stat];
    final title = team ? 'チームスタッツ' : '選手スタッツ';
    final accent = _hotStreakActive ? _gold : _lime;
    void openStat(String? next) {
      if (team) {
        _teamStat = next;
      } else {
        _leaderStat = next;
      }
      _show(team ? _Stage.teamStats : _Stage.leaders);
    }

    Widget row(_RankedStat result) {
      final entry = result.entry;
      final labelColor = entry.own ? accent : _ink;
      return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [
        SizedBox(width: 22, child: Text('${result.rank}', style: const TextStyle(fontSize: 12))),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (team) _clubName(career, entry.club)
          else Text('${entry.name}${entry.own ? '（あなた）' : ''}', style: TextStyle(color: labelColor)),
          if (team) _Hint('${entry.played}試合') else _clubName(career, entry.club),
        ])),
        DecoratedBox(
          decoration: BoxDecoration(color: result.rank == 1 ? accent : Colors.transparent, borderRadius: BorderRadius.circular(5)),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            child: Text(result.amount, style: TextStyle(color: result.rank == 1 ? _background : labelColor, fontWeight: FontWeight.w800))),
        ),
      ]));
    }

    if (label == null) {
      return [
        _leagueHeading(career, title, showDivision: true),
        const SizedBox(height: 12),
        _leagueTabs(),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, constraints) {
          const spacing = 10.0;
          final width = constraints.maxWidth >= 500 ? (constraints.maxWidth - spacing) / 2 : constraints.maxWidth;
          return Wrap(spacing: spacing, runSpacing: spacing, children: [
            for (final option in labels.entries)
              SizedBox(width: width, child: OutlinedButton(
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(12), alignment: Alignment.centerLeft),
                onPressed: () => openStat(option.key),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [Expanded(child: _Section(option.value)), const Icon(Icons.chevron_right, size: 17)]),
                  const SizedBox(height: 4),
                  ..._rankStats(entries, option.key).take(3).map(row),
                  if (!entries.any((entry) => entry.played > 0 && entry.values[option.key] != null))
                    const _Hint('まだ記録がありません'),
                ]),
              )),
          ]);
        }),
        if (career.partialLeagueStats) _partialStatsNote,
      ];
    }

    final ranked = _rankStats(entries, stat!);
    final own = ranked.indexWhere((result) => result.entry.own);
    return [
      _leagueHeading(career, label, showDivision: true),
      const SizedBox(height: 12),
      _leagueTabs(),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: () => openStat(null), child: Text('${title}へ戻る')),
      if (!team && stat == 'rating') const _Hint('リーグ戦5試合以上に出場'),
      if (career.partialLeagueStats) _partialStatsNote,
      const SizedBox(height: 8),
      _Box(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (own >= 0) ...[
          Text('${team ? career.club : 'あなた'}　${ranked[own].rank}位 · ${ranked[own].amount}', style: TextStyle(color: accent)),
          const Divider(),
        ] else const _Hint('集計条件を満たすと順位が表示されます。'),
        if (ranked.isNotEmpty)
          SizedBox(height: 400, child: ListView.builder(primary: false, itemCount: ranked.length, itemBuilder: (context, index) {
            final result = ranked[index];
            final entry = result.entry;
            return TextButton(
              onPressed: team ? () => _openClub(entry.club) : () => _openRankedPlayer(career, entry.club, entry.player!),
              child: row(result),
            );
          })),
      ])),
    ];
  }

  List<Widget> _club(Career career, String club) {
    final standings = career.standingsFor(career.clubTier(club), career.leagueForClub(club));
    final place = standings.indexWhere((row) => row.club == club);
    final row = standings[place];
    final players = career.clubRoster(club);
    final ratings = career.clubRatings(players);
    final displayedDefense = max(0, ratings.defense - career.balance.clubDefenseDisplayOffset);
    final matches = career.clubResults(club);
    return [
      _Heading(club),
      const SizedBox(height: 10),
      _Box(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Section(career.hasWorld ? career.leagueNameForClub(club) : 'リーグ成績'),
        _Hint('${place + 1}位 · 勝点${row.points} · ${row.wins}勝 ${row.draws}分 ${row.losses}敗'),
        _Hint('${row.scored}得点 · ${row.conceded}失点'),
        const SizedBox(height: 8),
        _Metrics(values: {'攻撃力': '${ratings.attack}', '守備力': '$displayedDefense'}),
      ])),
      const SizedBox(height: 10),
      OutlinedButton(
        onPressed: () => _show(_clubReturn),
        child: Text(_clubReturn == _Stage.transfers ? '移籍へ戻る' : _clubReturn == _Stage.teamStats ? 'チームスタッツへ戻る' : '順位表へ戻る'),
      ),
      const SizedBox(height: 12),
      _Box(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Section('所属選手（${players.length}人）'),
        for (final (slot, player) in players.indexed)
          ExpansionTile(
            key: ValueKey((club, slot)),
            tilePadding: EdgeInsets.zero,
            title: Text('${player.position}　${player.name}'),
            subtitle: player.isUser ? Text(slot < career.startersCount ? 'あなた（先発枠）' : 'あなた（控え枠）')
                : slot >= career.startersCount ? const Text('控え') : null,
            childrenPadding: const EdgeInsets.only(bottom: 10),
            children: [
              if (player.position == 'GK') Row(children: [
                _Hint('セーブ ${player.save}'), const SizedBox(width: 5),
                _AbilityRankLabel(career.balance.abilityRank(player.save)),
              ])
              else _AbilityMetrics(title: '能力値', balance: career.balance, values: player.values),
              _Hint('${player.goals}ゴール · ${player.assists}アシスト'),
            ],
          ),
      ])),
      const SizedBox(height: 12),
      _Box(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const _Section('リーグ戦の試合結果'),
        if (matches.isEmpty) const _Hint('試合結果はまだありません'),
        for (final match in matches)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              Expanded(child: Text('第${match.week}節 · ${match.opponentOf(club)}')),
              Text('${match.scoredBy(club)}–${match.scoredBy(match.opponentOf(club))}'),
            ]),
          ),
      ])),
    ];
  }

  String _profileDetails(Career career) =>
      '${career.age}歳 · ${career.position.code} · ${career.balance.nationalities[career.nationality]} · '
      '${career.preferredFoot.label} · ${career.birthday.label}生まれ';

  Widget _score(Career career, String opponent, int home, int away, String status) => _PitchPanel(
    child: Column(children: [
      Text(status, style: const TextStyle(color: _lime, fontWeight: FontWeight.w800)),
      const SizedBox(height: 11),
      Row(children: [
        Expanded(child: Text(career.club, textAlign: TextAlign.center)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text('$home – $away', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
        ),
        Expanded(child: Text(opponent, textAlign: TextAlign.center)),
      ]),
    ]),
  );

  Widget _record(Career career) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _Section('通算成績'),
      const SizedBox(height: 8),
      _Metrics(values: {
        '出場試合': '${career.careerAppearances}', 'ゴール': '${career.careerGoals}',
        'アシスト': '${career.careerAssists}', '平均評価': career.averageRating?.toStringAsFixed(1) ?? '―',
      }),
      if (career.pastSeasons.isNotEmpty) ...[
        const SizedBox(height: 12),
        const _Section('過去のシーズン'),
        for (final (index, year) in career.pastSeasons.indexed)
          _Hint('シーズン${index + 1} · ${year.club}${year.tier == null ? '' : ' · ${career.divisionName(year.tier!, year.league ?? 'japan')}'} · ${year.place}位 · 勝点${year.points}${year.cupWinner == year.club ? ' · カップ優勝' : ''} · ${year.goals}G ${year.assists}A'),
      ],
    ],
  );
}

class _ProfileSelect<T> extends StatelessWidget {
  const _ProfileSelect({required this.label, required this.value, required this.options, required this.onChanged});

  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: InputDecoration(labelText: label, contentPadding: const EdgeInsets.symmetric(horizontal: 12)),
    child: DropdownButton<T>(
      value: value,
      isExpanded: true,
      underline: const SizedBox.shrink(),
      items: [
        for (final option in options.entries)
          DropdownMenuItem(value: option.key, child: Text(option.value, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
    ),
  );
}

String _signedAbility(int value) => value < 0 ? '−${value.abs()}' : '+$value';

class _AbilityRankLabel extends StatelessWidget {
  const _AbilityRankLabel(this.rank);

  final String rank;

  @override
  Widget build(BuildContext context) {
    final (color, frame) = switch (rank) {
      'S' => (_gold, _goldFrame),
      'A' => (const Color(0xffff8e96), const Color(0xffb84e59)),
      'B' => (const Color(0xff8fc2ff), const Color(0xff497cb5)),
      'C' => (const Color(0xffa4e6b0), const Color(0xff577e60)),
      'D' => (const Color(0xffffffff), const Color(0xff74879a)),
      'E' => (const Color(0xffacb7c4), _line),
      _ => (_ink, _line),
    };
    return Container(
      alignment: Alignment.center,
      constraints: const BoxConstraints(minWidth: 22),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(border: Border.all(color: frame), borderRadius: BorderRadius.circular(5)),
      child: Text(rank, semanticsLabel: 'ランク $rank', style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
    );
  }
}

class _AbilityMetrics extends StatelessWidget {
  const _AbilityMetrics({
    required this.title, required this.balance, required this.values, this.notes = const {},
    this.baseValues = const {}, this.percents = const {},
  });

  final String title;
  final GameBalance balance;
  final Map<Ability, int> values;
  final Map<Ability, String> notes;
  final Map<Ability, int> baseValues, percents;

  Widget _row(Ability ability) {
    final current = values[ability]!;
    final base = baseValues[ability] ?? current;
    final percent = percents[ability] ?? 0;
    final color = percent < 0 ? _loss : _gold;
    final low = (min(base, current) / balance.maxAbility).clamp(0.0, 1.0).toDouble();
    final high = (max(base, current) / balance.maxAbility).clamp(0.0, 1.0).toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(ability.label, style: const TextStyle(fontWeight: FontWeight.w700))),
          Expanded(
            flex: 2,
            child: Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, spacing: 5, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text(percent == 0 ? '$current' : '$base → $current'),
                const SizedBox(width: 5),
                _AbilityRankLabel(balance.abilityRank(current)),
              ]),
            ]),
          ),
        ]),
        if (notes[ability] case final note?) _Hint(note),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(height: 8, child: LayoutBuilder(builder: (context, box) => Stack(children: [
            const Positioned.fill(child: ColoredBox(color: _line)),
            Positioned(left: 0, top: 0, bottom: 0, width: low * box.maxWidth, child: const ColoredBox(color: _lime)),
            if (high > low) Positioned(left: low * box.maxWidth, top: 0, bottom: 0,
              width: (high - low) * box.maxWidth, child: ColoredBox(color: color)),
          ]))),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Section(title),
      const SizedBox(height: 8),
      for (final ability in Ability.values) if (values.containsKey(ability)) _row(ability),
    ],
  );
}

Widget _growthReveal(Widget child, int delay) {
  final duration = delay + _growthPop;
  return TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: 0, end: 1),
    duration: Duration(milliseconds: duration),
    curve: Interval(delay / duration, 1, curve: Curves.easeOutCubic),
    builder: (_, progress, child) => Opacity(
      opacity: progress,
      child: Transform.scale(scale: .65 + .35 * progress, child: child),
    ),
    child: child,
  );
}

class _GrowthTiles extends StatelessWidget {
  const _GrowthTiles({required this.changes, required this.highlight, required this.style, required this.animated});

  final List<_GrowthTile> changes;
  final Ability? highlight;
  final String style;
  final bool animated;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final columns = changes.length == 4 ? 4 : changes.length.clamp(1, 3);
    final width = (constraints.maxWidth - (columns - 1) * 6) / columns;
    return Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
      for (final (index, change) in changes.indexed)
        SizedBox(width: width, child: _tile(context, change, index)),
    ]);
  });

  Widget _tile(BuildContext context, _GrowthTile change, int index) {
    final color = change.gain < 0 ? _loss : change.ability == highlight && style != 'normal' ? _gold : _lime;
    final sign = change.gain < 0 ? '−' : '+';
    final values = Column(mainAxisSize: MainAxisSize.min, children: [
      FittedBox(fit: BoxFit.scaleDown, child: Text('$sign${change.gain.abs()}',
        style: TextStyle(color: color, fontSize: 30, fontWeight: FontWeight.w900))),
      if (change.detail case final detail?)
        FittedBox(fit: BoxFit.scaleDown, child: Text(detail, style: const TextStyle(color: _muted, fontSize: 10))),
    ]);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _frameColor(context, change.ability == highlight || change.gain < 0 ? color : _line)),
      ),
      child: Column(children: [
        FittedBox(fit: BoxFit.scaleDown,
          child: Text(change.ability.label, style: const TextStyle(color: _muted, fontSize: 11))),
        animated ? _growthReveal(values, _growthDelay(index)) : values,
      ]),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: const TextStyle(fontSize: 30, height: 1.2, fontWeight: FontWeight.w900));
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800));
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: const TextStyle(color: _muted, height: 1.45));
}

class _WeekProgress extends StatelessWidget {
  const _WeekProgress({required this.season, required this.week, required this.total, this.weekday = 6});
  final int season;
  final int week;
  final int total;
  final int weekday;

  static const _weekdays = ['月', '火', '水', '木', '金', '土', '日'];

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text('シーズン$season · 第$week週 ${_weekdays[weekday]}曜 / 全$total週', style: const TextStyle(color: _lime, fontWeight: FontWeight.w800)),
    const SizedBox(height: 7),
    LinearProgressIndicator(value: week / total, backgroundColor: _frameColor(context), borderRadius: BorderRadius.circular(4)),
  ]);
}

class _Metrics extends StatelessWidget {
  const _Metrics({required this.values, this.notes = const {}});
  final Map<String, String> values;
  final Map<String, String> notes;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    for (final entry in values.entries)
      Expanded(
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(entry.value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800))),
          Text(entry.key, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: _muted)),
          if (notes[entry.key] case final String note)
            Text(note, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, color: _muted)),
        ]),
      ),
  ]);
}

class _Box extends StatelessWidget {
  const _Box({required this.child, this.padding = const EdgeInsets.all(15)});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(13), border: Border.all(color: _frameColor(context))),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class _PitchPanel extends StatelessWidget {
  const _PitchPanel({required this.child, this.border = _line});
  final Widget child;
  final Color border;

  @override
  Widget build(BuildContext context) {
    final frame = _frameColor(context, border);
    final isHot = frame == _goldFrame;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: isHot ? const LinearGradient(colors: [Color(0xff322a22), Color(0xff211b17)]) :
          const LinearGradient(colors: [Color(0xff192c33), Color(0xff112920)]),
        border: Border.all(color: frame),
        borderRadius: BorderRadius.circular(16),
      ),
      child: CustomPaint(
        painter: _PitchLines(isHot ? const Color(0x55b79051) : const Color(0x405a916a)),
        child: Padding(padding: const EdgeInsets.all(24), child: child),
      ),
    );
  }
}

class _PitchLines extends CustomPainter {
  _PitchLines(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final middle = Offset(size.width * 0.84, size.height / 2);
    canvas.drawLine(Offset(middle.dx, 0), Offset(middle.dx, size.height), line);
    canvas.drawCircle(middle, size.height * 0.31, line);
    canvas.drawRect(Rect.fromLTWH(size.width * 0.45, 11, size.width * 0.63, size.height - 22), line);
  }

  @override
  bool shouldRepaint(_PitchLines oldDelegate) => oldDelegate.color != color;
}
