part of 'career.dart';

const _formation = ['GK', 'LB', 'CB', 'CB', 'RB', 'DM', 'CM', 'AM', 'LW', 'RW', 'CF'];
const _squadPositions = [..._formation, 'GK', 'CB', 'CM', 'CF'];
const _attackRoles = {'CM', 'AM', 'LW', 'RW', 'CF'};
const _defenseRoles = {'LB', 'CB', 'RB', 'DM'};
const _backgroundMinutes = [12, 26, 41, 54, 68, 87];
const _expandedBackgroundMinutes = [7, 12, 26, 41, 54, 68, 73, 87];
const _momentsByCount = [[78], [44, 79], [34, 58, 82]];

enum MatchRole {
  starter('先発'),
  substitute('途中出場'),
  unused('出番なし'),
  injured('ケガのため欠場');

  const MatchRole(this.label);
  final String label;
}

class MatchFixture {
  const MatchFixture(this.opponent, this.role, {this.isHome = true, this.cupRound,
    this.coachStart = false, this.knockAbsence = false});

  final int? cupRound;
  final bool isHome;
  final String opponent;
  final MatchRole role;
  final bool coachStart;
  final bool knockAbsence;
}

class MatchRoll {
  const MatchRoll(this.label, this.base, this.draw);

  final String label;
  final int base;
  final int draw;
  int get total => base + draw;
  bool get success => total >= 100;

  static String display(int value) => (value / 10).toStringAsFixed(1);
}

class MatchLogEntry {
  const MatchLogEntry(this.minute, this.text, [this.rolls = const [], this.kind]);

  final int minute;
  final String text;
  final List<MatchRoll> rolls;
  final String? kind;
}

class _PitchStint {
  _PitchStint(this.slot, this.from, {this.to = 91, this.sentOff = false, this.conceded = 0});
  final int slot, from;
  int to, conceded;
  bool sentOff;
  int get minutes => min(90, to) - from;
  bool active(int minute) => from <= minute && minute < to;
  List<Object> toSave() => [slot, from, to, sentOff, conceded];
  static _PitchStint restore(List row) =>
      _PitchStint(row[0] as int, row[1] as int, to: row[2] as int, sentOff: row[3] == true, conceded: row[4] as int);
}

class MatchMoment {
  const MatchMoment(this.minute, this.scene, this.teammateName, this.defenderName, {this.special});

  final int minute;
  final Scene scene;
  final String teammateName;
  final String defenderName;
  final String? special;
}

class SquadPlayer {
  SquadPlayer(this.position, this.name, {
    this.values = const {}, this.save = 0, this.isUser = false, int goals = 0, int assists = 0,
  }) : _goals = goals, _assists = assists;

  final String position;
  final String name;
  final Map<Ability, int> values;
  final int save;
  final bool isUser;
  int _goals;
  int _assists;
  int get goals => _goals;
  int get assists => _assists;
}

String _leaguePlayerKey(SquadPlayer player) => player.isUser ? '_career' : player.name;

T _choose<T>(List<T> entries, Random random) => entries[random.nextInt(entries.length)];

Map<String, List<SquadPlayer>> _generateSquads(GameBalance balance, Map<String, int> clubs, Random random,
    {Set<String> usedNames = const {}, InternationalLeague? league}) {
  final names = [
    for (final family in league?.familyNames ?? balance.familyNames)
      for (final given in league?.givenNames ?? balance.givenNames)
        if (!usedNames.contains(league == null ? '$family $given' : '$given $family'))
          league == null ? '$family $given' : '$given $family',
  ]..shuffle(random);
  SquadPlayer createPlayer(String code, int level, int index) {
    final name = names[index];
    final levelWithVariation = level + random.nextInt(91) - 45;
    if (code == 'GK') return SquadPlayer(code, name, save: levelWithVariation.clamp(0, balance.maxAbility).toInt());
    final position = balance.positions[code]!;
    final strong = _choose(Ability.values, random);
    final weak = _choose(Ability.values.where((ability) => ability != strong).toList(), random);
    final attributes = {
      for (final ability in Ability.values)
        ability: (levelWithVariation + balance.positionModifier(position, ability) + random.nextInt(51) - 25 +
            (ability == strong ? 30 : ability == weak ? -25 : 0)).clamp(0, balance.maxAbility).toInt(),
    };
    return SquadPlayer(code, name, values: Map.unmodifiable(attributes));
  }

  return {
    for (final (clubIndex, entry) in clubs.entries.indexed)
      entry.key: [
        for (final (slot, code) in _squadPositions.indexed)
          createPlayer(code, entry.value, clubIndex * _squadPositions.length + slot),
      ],
  };
}

typedef _TeamRatings = ({double attack, double defense});

_TeamRatings _teamRatings(List<SquadPlayer> lineup) {
  final attack = [
    for (final player in lineup.where((player) => _attackRoles.contains(player.position)))
      (player.values[Ability.shoot]! + player.values[Ability.pass]! + player.values[Ability.dribble]!) / 3,
  ];
  final defense = [
    for (final player in lineup.where((player) => _defenseRoles.contains(player.position)))
      (player.values[Ability.defense]! + player.values[Ability.physical]!) / 2,
    lineup.first.save.toDouble(),
  ];
  return (
    attack: attack.isEmpty ? 0 : attack.reduce((a, b) => a + b) / attack.length,
    defense: defense.reduce((a, b) => a + b) / defense.length,
  );
}

class _MatchSession {
  _MatchSession({
    required this.balance,
    required this.random,
    required this.week,
    required this.club,
    required this.opponent,
    this.minutes = 0,
    this.role = MatchRole.starter,
    this.cupRound,
    this.isHome = true,
    this.entry = 0,
    this.playerSlot,
    this.fatigue = 0,
    bool hotStreak = false,
    int chancesLost = 0,
    this.partner,
    this.coachStart = false,
    this.knockAbsence = false,
    this.injury,
    this.hadHotStreak = false,
    this.skillBonuses = const {},
    this.equipped = const {},
    this.crowded = false,
    this.playoff = false,
    this.expandedScoring = true,
    required this.backgroundStrengthInfluence,
    this.pacePenalty = 0,
    SquadPlayer? player,
    required this.homeSquad,
    required this.awaySquad,
    List<int>? savedPrompts,
  }) : _player = player {
    home = homeSquad.take(_formation.length).toList();
    away = awaySquad.take(_formation.length).toList();
    lineup = [...home];
    if (minutes > 0) lineup[playerSlot ?? _formation.indexOf(this.player.position)] = this.player;
    homeRatings = _teamRatings(home);
    awayRatings = _teamRatings(away);
    if (savedPrompts != null) {
      prompts = savedPrompts;
      return;
    }
    pitchLogs.add(const MatchLogEntry(0, 'キックオフ。'));
    _planSide(true);
    _planSide(false);
    for (final stint in homeStints.where((stint) => stint.slot == -1)) {
      this.minutes = stint.minutes;
      if (stint.sentOff) this.injury = null;
    }
    final ticket = minutes > 0 ? random.nextInt(100) : 0;
    prompts = minutes == 0 ? [] : _momentsByCount[ticket < 40 ? 0 : ticket < 82 ? 1 : 2]
        .map((minute) => minute + random.nextInt(5) - 2).where(_playingAt).toList();
    final fallback = entry + (this.minutes * .75).round();
    if (this.minutes > 0 && prompts.isEmpty && _playingAt(fallback)) prompts.add(fallback);
    for (var lost = 0; lost < chancesLost && prompts.isNotEmpty; lost++) {
      prompts.removeAt(random.nextInt(prompts.length));
    }
    if (minutes > 0) {
      final chance = balance.positionHighlights[this.player.position]!.first;
      defensiveMinutes.addAll(prompts.where((_) => random.nextInt(100) < chance));
    }
    final halves = [_backgroundMinutes.sublist(0, 3), _backgroundMinutes.sublist(3)]..shuffle(random);
    for (final half in halves.take(1 + random.nextInt(2))) {
      highlightMinutes.add(_choose(half, random));
    }
    if (minutes > 0 && hotStreak) {
      final available = [
        for (var minute = entry + 1; minute <= entry + minutes; minute++)
          if (_playingAt(minute) && !prompts.contains(minute) && !_backgroundMinutes.contains(minute)) minute,
      ];
      final count = min(available.length, (balance.hotStreak.extraChances * this.minutes / 90).ceil());
      for (var index = 0; index < count; index++) {
        prompts.add(available.removeAt(random.nextInt(available.length)));
      }
      prompts.sort();
    }
    if (minutes > 0) _planSkillPrompts();
    final available = _backgroundMinutes.where((m) => !highlightMinutes.contains(m)).toList();
    for (final minute in prompts.where((m) => defensiveMinutes.contains(m) && !specialPrompts.containsKey(m))) {
      if (available.isEmpty) break;
      available.sort((first, second) => (first - minute).abs().compareTo((second - minute).abs()));
      coveredMinutes.add(available.removeAt(0));
    }
    advance();
  }

  final GameBalance balance;
  final Random random;
  final int week;
  final String club;
  final String opponent;
  int minutes;
  final MatchRole role;
  final int entry;
  final int? cupRound;
  final bool isHome;
  final int? playerSlot;
  final double fatigue;
  final String? partner;
  final bool coachStart;
  final bool knockAbsence;
  MatchInjury? injury;
  final bool hadHotStreak;
  final Map<Ability, int> skillBonuses;
  final Set<String> equipped;
  final bool crowded;
  final bool playoff;
  final bool expandedScoring;
  final double backgroundStrengthInfluence;
  final defensiveMinutes = <int>{}, highlightMinutes = <int>{};
  final coveredMinutes = <int>{};
  int stops = 0;
  final regularPrompts = <int>{};
  final specialPrompts = <int, String>{};
  final skillUsed = <String>{};
  bool? _shadowReady;
  final double pacePenalty;
  final SquadPlayer? _player;
  SquadPlayer get player => _player!;
  final List<SquadPlayer> homeSquad, awaySquad;
  late final List<SquadPlayer> home, away;
  final homeStints = <_PitchStint>[], awayStints = <_PitchStint>[];
  final pitchLogs = <MatchLogEntry>[];
  late final List<SquadPlayer> lineup;
  late final _TeamRatings homeRatings;
  late final _TeamRatings awayRatings;
  late final List<int> prompts;
  final assistedTeammates = <String>[];
  final _contributions = <String, List<int>>{};
  int concededOnPitch = 0;
  final List<MatchLogEntry> logs = [];
  int homeGoals = 0;
  int awayGoals = 0;
  int _nextPrompt = 0;
  int _nextBackground = 0;
  late MatchMoment moment;
  late SquadPlayer _teammate;
  late SquadPlayer _defender;

  bool get finished => _nextPrompt == prompts.length;

  EquipSkill _skill(String code) => balance.traits.skills[code]!;

  SquadPlayer _pitchPlayer(bool own, int slot) => slot == -1 ? player : (own ? homeSquad : awaySquad)[slot];

  void _planSide(bool own) {
    final team = own ? club : opponent;
    final squad = own ? homeSquad : awaySquad;
    final stints = own ? homeStints : awayStints;
    final hasUser = own && minutes > 0;
    for (var slot = 0; slot < _formation.length; slot++) {
      stints.add(_PitchStint(hasUser && entry == 0 && slot == playerSlot ? -1 : slot, 0));
    }
    final skills = equipped.map(_skill);
    final ownYellow = skills.fold<double>(1, (weight, skill) => weight * skill.yellowRisk);
    final secondYellow = skills.fold<double>(1, (weight, skill) => weight * skill.secondYellowRisk);
    final rivalYellow = skills.fold<double>(1, (weight, skill) => weight * skill.opponentYellowRisk);
    final maxYellow = hasUser ? max(1.0, max(ownYellow, ownYellow * secondYellow)) : own ? 1.0 : max(1.0, rivalYellow);
    final events = <({int minute, String type, bool red, double? draw})>[
      (minute: 56 + random.nextInt(23), type: 'sub', red: false, draw: null),
      if (hasUser && entry > 0) (minute: entry, type: 'in', red: false, draw: null),
      if (hasUser && (entry + minutes < 90 || injury != null)) (minute: entry + minutes, type: 'out', red: false, draw: null),
    ];
    for (final center in [16, 36, 59, 80]) {
      final draw = random.nextDouble();
      if (draw < balance.directRedChance + balance.yellowChance * maxYellow) {
        events.add((minute: center + random.nextInt(13) - 6, type: 'card', red: draw < balance.directRedChance, draw: draw));
      }
    }
    const priority = ['sub', 'in', 'out', 'card'];
    events.sort((a, b) => a.minute == b.minute ? priority.indexOf(a.type).compareTo(priority.indexOf(b.type)) :
        a.minute.compareTo(b.minute));
    final warned = <int>{};
    for (final event in events) {
      final minute = event.minute, type = event.type;
      final active = stints.where((s) => s.to == 91 && s.slot != 0).toList();
      final others = active.where((s) => s.slot != -1).toList();
      String name(int slot) => _pitchPlayer(own, slot).name;
      void log(String kind, String message) => pitchLogs.add(MatchLogEntry(minute, '$team　$message', const [], kind));
      if (type == 'card') {
        if (active.isEmpty) continue;
        final offender = _choose(active, random);
        final second = !event.red && warned.contains(offender.slot);
        if (!event.red) {
          var weight = offender.slot == -1 ? ownYellow * (second ? secondYellow : 1) : 1.0;
          if (!own && rivalYellow != 1 && homeStints.any((stint) => stint.slot == -1 && stint.active(minute))) {
            final opposite = balance.oppositePositions[player.position];
            for (final candidate in active) {
              if (_pitchPlayer(false, candidate.slot).position != opposite) continue;
              if (candidate == offender) weight = rivalYellow;
              break;
            }
          }
          if (event.draw! >= balance.directRedChance + balance.yellowChance * weight) continue;
        }
        if (event.red || second) {
          offender.to = minute;
          offender.sentOff = true;
          log('red', name(offender.slot) + (second ? 'に2枚目のイエローカード。レッドカードで退場。' : 'にレッドカード。一発退場。'));
        } else {
          warned.add(offender.slot);
          log('yellow', '${name(offender.slot)}にイエローカード。');
        }
        continue;
      }
      final _PitchStint outgoing;
      if (type == 'out') {
        final current = active.where((s) => s.slot == -1);
        if (current.isEmpty) continue;
        outgoing = current.first;
      } else if (type == 'in') {
        outgoing = others.firstWhere((s) => s.slot == playerSlot, orElse: () => _choose(others, random));
      } else {
        outgoing = _choose(others, random);
      }
      var incoming = -1;
      if (type != 'in') {
        final unused = [for (var i = 0; i < squad.length; i++)
          if (squad[i].position != 'GK' && !stints.any((s) => s.slot == i)) i];
        if (unused.isEmpty) {
          if (type == 'out') {
            outgoing.to = minute;
            log('sub', name(outgoing.slot) + (injury != null ? 'が負傷でピッチを退いた。' : 'がピッチを退いた。'));
          }
          continue;
        }
        final preferred = unused.where((i) => squad[i].position == _pitchPlayer(own, outgoing.slot).position).toList();
        incoming = _choose(preferred.isEmpty ? unused : preferred, random);
      }
      outgoing.to = minute;
      stints.add(_PitchStint(incoming, minute));
      final label = type == 'out' && injury != null ? '負傷交代' : '選手交代';
      log('sub', '$label　OUT ${name(outgoing.slot)} → IN ${name(incoming)}');
    }
  }

  List<SquadPlayer> _activeLineup(bool own, int minute) {
    final stints = own ? homeStints : awayStints;
    if (stints.isEmpty) return own ? (_playingAt(minute) ? lineup : home) : away;
    return [for (final s in stints) if (s.active(minute)) _pitchPlayer(own, s.slot)];
  }

  List<SquadPlayer> _outfield(List<SquadPlayer> active, Set<String> roles, {int minimum = 1}) {
    final options = active.where((p) => !p.isUser && p.position != 'GK').toList();
    final preferred = options.where((p) => roles.contains(p.position)).toList();
    return preferred.length >= minimum ? preferred : options;
  }

  List<MatchLogEntry> visibleLogs(int minute, {bool fullTime = false}) {
    final entries = [
      ...pitchLogs.where((log) => log.minute <= minute), ...logs,
      if (fullTime && homeStints.isEmpty && injury != null) MatchLogEntry(injury!.minute, '${player.name}が負傷交代。'),
      if (fullTime) const MatchLogEntry(90, '試合終了。'),
    ].indexed.toList();
    entries.sort((a, b) => a.$2.minute == b.$2.minute ? a.$1.compareTo(b.$1) : a.$2.minute.compareTo(b.$2.minute));
    return [for (final entry in entries) entry.$2];
  }

  void _planSkillPrompts() {
    regularPrompts.addAll(prompts);
    final available = [
      for (var minute = entry + 1; minute <= entry + minutes; minute++)
        if (_playingAt(minute) && !prompts.contains(minute) && !_backgroundMinutes.contains(minute)) minute,
    ];
    void reserve(String code, int minute) {
      if (!_playingAt(minute)) return;
      specialPrompts[minute] = code;
      if (!prompts.contains(minute)) prompts.add(minute);
      available.remove(minute);
    }
    if (equipped.contains('comeback')) {
      reserve('comeback', 85);
      reserve('comeback', 90);
    }
    if (equipped.contains('lineBreaker') && random.nextDouble() < _skill('lineBreaker').chance) {
      final late = available.where((minute) => minute >= 72).toList();
      if (late.isNotEmpty) reserve('lineBreaker', _choose(late, random));
    }
    final stronger = awayRatings.attack + awayRatings.defense > homeRatings.attack + homeRatings.defense + 50;
    for (final code in ['playmaker', 'giant', 'setPiece']) {
      if (!equipped.contains(code) || (code == 'giant' && !stronger)) continue;
      if (available.isNotEmpty && random.nextDouble() < _skill(code).chance) reserve(code, _choose(available, random));
    }
    prompts.sort();
  }

  void advance() {
    final minute = finished ? 91 : prompts[_nextPrompt];
    final background = expandedScoring ? _expandedBackgroundMinutes : _backgroundMinutes;
    while (_nextBackground < background.length && background[_nextBackground] < minute) {
      _playBackground(background[_nextBackground++]);
    }
    if (finished) return;
    var special = specialPrompts[minute];
    if (special == 'comeback' &&
        (minute == 85 ? awayGoals - homeGoals != 1 : !skillUsed.contains('comeback') || homeGoals != awayGoals)) special = null;
    if (special == 'lineBreaker' && homeGoals != awayGoals) special = null;
    if (specialPrompts.containsKey(minute) && special == null && !regularPrompts.contains(minute)) {
      _nextPrompt++;
      advance();
      return;
    }
    if (special == null && defensiveMinutes.contains(minute)) {
      _playDefensiveMoment(minute);
      _nextPrompt++;
      advance();
      return;
    }
    final weights = balance.positionHighlights[player.position]!;
    final teammates = _outfield(_activeLineup(true, minute), _attackRoles);
    final partnerIndex = teammates.indexWhere((entry) => entry.name == partner);
    _teammate = partnerIndex >= 0 && random.nextDouble() < .65 ? teammates[partnerIndex] : _choose(teammates, random);
    _defender = _choose(_outfield(_activeLineup(false, minute), _defenseRoles), random);
    final scene = switch (special) {
      'comeback' || 'setPiece' => balance.scenes[0],
      'playmaker' || 'lineBreaker' => balance.scenes[1],
      _ => _drawWeighted(balance.scenes, (scene) => weights[1 + balance.scenes.indexOf(scene)], random),
    };
    moment = MatchMoment(minute, scene, _teammate.name, _defender.name, special: special);
  }

  List<int> _contribution(SquadPlayer player) => _contributions.putIfAbsent(_leaguePlayerKey(player), () => [0, 0, 0, 0]);

  double _performanceRating(SquadPlayer player, int minutes, int against, {bool won = false}) {
    final stats = _contribution(player);
    var variation = week;
    for (final character in player.name.codeUnits) {
      variation = (31 * variation + character) % 5;
    }
    final defender = player.position == 'GK' || _defenseRoles.contains(player.position);
    final defense = defender ? (.42 - .17 * against).clamp(-.3, .42) * minutes / 90 : 0;
    final goals = player.isUser ? player.goals : stats[0];
    final assists = player.isUser ? player.assists : stats[1];
    final contribution = player.isUser ? .45 * stops : balance.npcRatingOffset +
        (won ? balance.npcWinBonus * minutes / 90 : 0) + min(2, stats[3]) * balance.npcChanceBonus;
    final rating = 5.7 + minutes / 300 + goals * 1.4 + assists * 1.05 + variation / 10 + defense + contribution + min(.6, stats[2] * .12);
    return (rating.clamp(1, 10) * 10).round() / 10;
  }

  void _scoreGoal(SquadPlayer scorer, {required bool homeSide, required int minute, SquadPlayer? assister}) {
    for (final stint in homeSide ? awayStints : homeStints) {
      if (stint.active(minute)) stint.conceded++;
    }
    if (homeSide) {
      homeGoals++;
    } else {
      awayGoals++;
      if (_playingAt(minute)) concededOnPitch++;
    }
    if (!playoff) scorer._goals++;
    _contribution(scorer)[0]++;
    if (assister != null) {
      if (!playoff) assister._assists++;
      _contribution(assister)[1]++;
      if (assister.isUser) assistedTeammates.add(scorer.name);
    }
  }

  bool _playingAt(int minute) => homeStints.isEmpty ? minute > entry && minute <= entry + minutes :
      homeStints.any((s) => s.slot == -1 && s.active(minute));

  void _finishHighlight(int minute, bool homeSide, SquadPlayer striker, SquadPlayer? provider,
      {String opening = '', List<MatchRoll> preceding = const []}) {
    final keeper = homeSide ? away.first : home.first;
    final base = (35 + (striker.values[Ability.shoot]! - keeper.save) / 10).clamp(5, 95).round();
    final shot = MatchRoll('${striker.name}のシュート', base, random.nextInt(100) + 1);
    final stoppedBySkill = shot.success && !homeSide && _playingAt(minute) && _stopOpposingGoal(minute);
    if (provider != null && !provider.isUser && (!shot.success || stoppedBySkill)) {
      _contribution(provider)[3]++;
    }
    if (stoppedBySkill) {
      final stopped = logs.removeLast();
      logs.add(MatchLogEntry(minute,
        '$opening${opponent}の決定機。${striker.name}のシュートをスキルで阻止。 ${stopped.text}',
        [...preceding, shot, ...stopped.rolls], stopped.kind));
      return;
    }
    if (shot.success) {
      _scoreGoal(striker, homeSide: homeSide, minute: minute, assister: provider);
    } else {
      _contribution(keeper)[2]++;
    }
    final result = shot.success ? 'ゴール！ $homeGoals–$awayGoals' : '${keeper.name}がセーブ。';
    logs.add(MatchLogEntry(minute, '$opening${homeSide ? club : opponent}の決定機。${striker.name}がシュート、$result', [...preceding, shot]));
  }

  void _playDefensiveMoment(int minute) {
    final visitors = _activeLineup(false, minute);
    final attacker = _choose(_outfield(visitors, _attackRoles), random);
    final flank = const {'LB', 'RB', 'LW', 'RW'}.contains(player.position);
    final intercept = const {'DM', 'CM', 'AM'}.contains(player.position);
    final label = flank ? '突破阻止' : intercept ? 'パスカット' : 'シュートブロック';
    final counter = attacker.values[flank ? Ability.dribble : intercept ? Ability.pass : Ability.shoot]!;
    final action = flank ? 'flank' : intercept ? 'intercept' : 'block';
    final bonus = equipped.map(_skill).fold<int>(0, (best, skill) =>
      skill.defenseAction == null || skill.defenseAction == action ? max(best, skill.defenseBonus) : best);
    final base = (50 + (player.values[Ability.defense]! - counter) / 10 - fatigue / 10 + bonus).clamp(5, 95).round();
    final roll = MatchRoll('${player.name}の$label', base, random.nextInt(100) + 1);
    if (roll.success) {
      stops++;
      logs.add(MatchLogEntry(minute, '${player.name}が${attacker.name}の決定機を阻止！（$label）', [roll], 'stop'));
      return;
    }
    final shooter = intercept ? _choose(_outfield(visitors.where((p) => p != attacker).toList(), _attackRoles), random) : attacker;
    _finishHighlight(minute, false, shooter, intercept ? attacker : null,
        opening: '${player.name}の$labelを${attacker.name}がかわす。 ', preceding: [roll]);
  }

  void _playAttackingHighlight(int minute, bool homeSide, List<SquadPlayer> attackers) {
    final striker = _drawWeighted(attackers, (player) => player.values[Ability.shoot]! + 1, random);
    final providers = attackers.where((player) => player != striker).toList();
    final provider = _drawWeighted(providers, (player) => player.values[Ability.pass]! + 1, random);
    _finishHighlight(minute, homeSide, striker, provider);
  }

  void _playBackground(int minute) {
    final playerOnPitch = _playingAt(minute);
    final hosts = _activeLineup(true, minute), visitors = _activeLineup(false, minute);
    final homeTeam = _teamRatings(hosts), awayTeam = _teamRatings(visitors);
    final advantage = (hosts.length - visitors.length) * balance.goalChancePerMissingPlayer;
    final neutralAdjustment = (backgroundStrengthInfluence - 1) * balance.backgroundDefenseOffset / 850;
    final baseChance = (expandedScoring ? balance.backgroundGoalChance : 0.18) + neutralAdjustment;
    final maxChance = expandedScoring ? balance.backgroundGoalChanceCap : 0.42;
    final homeChance = (baseChance + (homeTeam.attack - awayTeam.defense) * backgroundStrengthInfluence / 850 + advantage).clamp(0.06, maxChance);
    final awayChance = (baseChance + (awayTeam.attack - homeTeam.defense) * backgroundStrengthInfluence / 850 - advantage).clamp(0.06, maxChance);
    if (highlightMinutes.contains(minute)) {
      final homeSide = random.nextDouble() < homeChance / (homeChance + awayChance);
      final attackers = _outfield(homeSide ? hosts : visitors, _attackRoles, minimum: 2);
      _playAttackingHighlight(minute, homeSide, attackers);
      return;
    }
    final draw = random.nextDouble();
    if (draw >= homeChance + awayChance) {
      final remaining = (draw - homeChance - awayChance) / (1 - homeChance - awayChance);
      if (remaining < .22) {
        _contribution(away.first)[2]++;
      } else if (remaining < .44) {
        _contribution(home.first)[2]++;
      }
      return;
    }
    final homeSide = draw < homeChance;
    if (!homeSide && coveredMinutes.contains(minute)) return;
    if (!homeSide && playerOnPitch && _stopOpposingGoal(minute)) return;
    final candidates = _outfield(homeSide ? hosts : visitors, _attackRoles, minimum: 2);
    final scorer = _drawWeighted(candidates, (entry) => entry.values[Ability.shoot]! + 1, random);
    final providers = candidates.where((entry) => entry != scorer).toList();
    final assister = _drawWeighted(providers, (entry) => entry.values[Ability.pass]! + 1, random);
    _scoreGoal(scorer, homeSide: homeSide, minute: minute, assister: assister);
    logs.add(MatchLogEntry(minute, '${homeSide ? club : opponent}　${scorer.name}がゴール。$homeGoals–$awayGoals'));
  }

  bool _stopOpposingGoal(int minute) {
    if (equipped.contains('shadow') && !skillUsed.contains('shadow') &&
        (_shadowReady ??= random.nextDouble() < _skill('shadow').chance) == true) {
      skillUsed.add('shadow');
      final base = (50 + (player.values[Ability.shoot]! - away.first.save) / 10 + _skill('shadow').bonus).clamp(5, 97).round();
      final roll = MatchRoll('反撃のシュート', base, random.nextInt(100) + 1);
      if (roll.success) {
        _scoreGoal(player, homeSide: true, minute: minute);
      } else {
        _contribution(away.first)[2]++;
      }
      final outcome = roll.success ? 'ゴール寸前で奪い、そのまま反撃でゴール！ $homeGoals–$awayGoals' :
        'ゴール寸前で奪い、反撃のシュートはGKがセーブ。';
      logs.add(MatchLogEntry(minute, '${_skill('shadow').label} 発動 · $outcome', [roll]));
      return true;
    }
    final difference = homeGoals - awayGoals;
    for (final code in ['lastStand', 'closer', 'press', 'stopper']) {
      if (!equipped.contains(code)) continue;
      final eligible = switch (code) {
        'lastStand' => !skillUsed.contains(code) && minute >= 75 && (difference == 0 || difference == 1),
        'closer' => minute >= (_skill(code).fromMinute ?? 75) && difference > 0,
        'press' => minute <= 45,
        _ => true,
      };
      if (!eligible) continue;
      final defense = (.7 + player.values[Ability.defense]! / 700).clamp(.5, 1.4);
      if (random.nextDouble() >= _skill(code).stopChance * defense) return false;
      skillUsed.add(code);
      logs.add(MatchLogEntry(minute, '${_skill(code).label} 発動 · 相手の攻撃を止めた。'));
      return true;
    }
    return false;
  }

  String? _activeBonus(Skill action, {bool followUp = false}) {
    final special = moment.special;
    if (special != null && !followUp && const ['comeback', 'setPiece', 'lineBreaker'].contains(special)) return special;
    if (special == 'playmaker' && followUp && action == Skill.pass) return special;
    final scene = ['front', 'run', 'wing'][balance.scenes.indexOf(moment.scene)];
    String? best;
    final behind = awayGoals - homeGoals;
    for (final code in equipped) {
      final item = _skill(code);
      if (item.fromMinute != null && moment.minute < item.fromMinute!) continue;
      final badBoy = code == 'badBoy' && !followUp && (behind == 0 || behind == 1) &&
        (action == Skill.shoot || action == Skill.dribble);
      final validAction = followUp && action == Skill.dribble ? Ability.shoot : action.ability;
      final validStep = item.followUp ? followUp : !followUp || (item.scene == null && action == Skill.dribble);
      final sub = code == 'superSub' && role == MatchRole.substitute && !skillUsed.contains(code) && !followUp;
      final fits = validStep && item.ability == validAction && (item.scene == null || item.scene == scene);
      if ((sub || badBoy || fits) && (best == null || item.bonus > _skill(best).bonus)) best = code;
    }
    return best;
  }

  int _base(Skill skill, {bool followUp = false}) {
    final shooting = skill == Skill.shoot || followUp;
    final attacker = followUp && skill == Skill.pass ? _teammate : player;
    final attack = attacker.values[shooting ? Ability.shoot : skill.ability]!;
    final defense = shooting ? away.first.save : _defender.values[Ability.defense]!;
    final position = followUp ? 12 : moment.scene.modifiers[skill]! * 100;
    final linkup = skill == Skill.pass && _teammate.name == partner ? 18 : 0;
    final action = shooting ? Ability.shoot : skill.ability;
    final active = _activeBonus(skill, followUp: followUp);
    final bonus = active == null ? (attacker.isUser ? skillBonuses[action] ?? 0 : 0) : _skill(active).bonus;
    final pace = attacker.isUser && action == Ability.dribble ? pacePenalty : 0;
    final fatigueScale = crowded && equipped.contains('schedule') ? 1 - _skill('schedule').fatigueRelief : 1;
    final mental = balance.mentalMatch;
    final focus = attacker.isUser && moment.minute >= mental.pressureMinute && (homeGoals - awayGoals).abs() <= 1
      ? ((attacker.values[Ability.concentration]! - balance.baseAbility(Ability.concentration)) / mental.pressureScale)
          .clamp(-mental.pressureLimit, mental.pressureLimit) : 0;
    final base = attacker.isUser && skill == Skill.shoot && !followUp ? 42 : 50;
    return (base + (attack - defense) / 10 + position + linkup + bonus + pace + focus -
      (attacker.isUser ? fatigue / 10 * fatigueScale : 0)).clamp(5, 95).round();
  }

  void playSimulatedMoment() {
    final minute = moment.minute;
    final plan = balance.attackAllocation[player.position];
    if (plan != null && moment.special == null && (!plan.frontOnly || moment.scene == balance.scenes[0])) {
      // The position weights are defined out of 60.
      final allocation = random.nextInt(60);
      if (allocation < plan.pass) {
        moment = MatchMoment(minute, balance.scenes[1], _teammate.name, _defender.name);
        applyAction(Skill.pass, rollAction(Skill.pass));
        return;
      }
      if (allocation < plan.pass + plan.teammates) {
        final attackers = _outfield(_activeLineup(true, minute), _attackRoles, minimum: 2);
        if (attackers.length >= 2) {
          _playAttackingHighlight(minute, true, attackers);
          _nextPrompt++;
          advance();
          return;
        }
      }
    }
    final skill = _simulatedAction();
    applyAction(skill, rollAction(skill));
  }

  Skill _simulatedAction() {
    if (moment.special == 'playmaker') return Skill.pass;
    if (moment.special == 'comeback' || moment.special == 'lineBreaker') return Skill.shoot;
    if (moment.special == 'setPiece') return random.nextDouble() < .65 ? Skill.shoot : Skill.pass;
    final mental = balance.mentalMatch;
    num tendency(Ability ability) => (1 + (player.values[ability]! - balance.baseAbility(ability)) / mental.selectionScale)
        .clamp(mental.selectionMin, mental.selectionMax);
    num preference(Skill skill) => skill == Skill.pass
      ? (moment.scene == balance.scenes.first ? 1 : tendency(Ability.creativity)) : tendency(Ability.aggression);
    int odds(Skill skill) => ((_base(skill) + 1) * (skill == Skill.shoot ? 100 : _base(skill, followUp: true) + 1) *
        (skill == Skill.pass && _teammate.name == partner ? 2 : 1) * preference(skill)).round();
    return _drawWeighted(Skill.values, odds, random);
  }

  List<MatchRoll> rollAction(Skill skill) {
    final first = MatchRoll(skill.ability.label, moment.special == 'playmaker' ? 99 : _base(skill), random.nextInt(100) + 1);
    final rolls = [first];
    if (first.success && skill != Skill.shoot) {
      final label = skill == Skill.pass ? '${_teammate.name}のシュート' : '突破後のシュート';
      rolls.add(MatchRoll(label, _base(skill, followUp: true), random.nextInt(100) + 1));
    }
    return List.unmodifiable(rolls);
  }

  String actionCommentary(Skill skill, List<MatchRoll> rolls) {
    if (rolls.last.success) {
      final scorer = skill == Skill.pass ? _teammate : player;
      return '${scorer.name}がゴール！ ${homeGoals + 1}–$awayGoals';
    }
    if (rolls.length > 1) {
      final move = skill == Skill.pass ? '${_teammate.name}に通った' : 'DFを抜いた';
      return '$move。シュートはGKがセーブ。';
    }
    return skill.failure;
  }

  void applyAction(Skill skill, List<MatchRoll> rolls) {
    final commentary = actionCommentary(skill, rolls);
    final first = _activeBonus(skill);
    final second = rolls.length > 1 ? _activeBonus(skill, followUp: true) : null;
    final activations = {moment.special, first, second}.whereType<String>().where((code) =>
      const ['rare', 'legend'].contains(_skill(code).rarity)).map((code) => _skill(code).label).join('・');
    if (role == MatchRole.substitute && equipped.contains('superSub')) skillUsed.add('superSub');
    if (moment.special == 'comeback' && moment.minute == 85 && rolls.last.success) skillUsed.add('comeback');
    if (rolls.last.success) {
      final scorer = skill == Skill.pass ? _teammate : player;
      _scoreGoal(scorer, homeSide: true, minute: moment.minute, assister: skill == Skill.pass ? player : null);
    } else if (skill == Skill.shoot || rolls.length > 1) {
      _contribution(away.first)[2]++;
    }
    logs.add(MatchLogEntry(moment.minute, activations.isEmpty ? commentary : '$activations 発動 · $commentary', rolls));
    _nextPrompt++;
    advance();
  }

  double? rollRating() => minutes == 0 ? null : _performanceRating(player, minutes, concededOnPitch);

  MatchResult result({required double? rating, bool? hotStreakContinues, required List<String> eventNotes}) => MatchResult(
    week: week,
    opponent: opponent,
    minutes: minutes,
    role: role,
    homeGoals: homeGoals,
    awayGoals: awayGoals,
    goals: player.goals,
    assists: player.assists,
    stops: stops,
    rating: rating,
    commentary: knockAbsence ? '足の違和感で欠場' : minutes == 0 ? role.label : '試合終了',
    logs: visibleLogs(90, fullTime: true),
    cupRound: cupRound,
    isHome: isHome,
    hotStreakContinues: hotStreakContinues,
    injury: injury,
    eventNotes: List.unmodifiable(eventNotes),
    assistedTeammates: List.unmodifiable(assistedTeammates),
    pk: cupRound != null && homeGoals == awayGoals ? _shootout(random) : null,
  );
}
