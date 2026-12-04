import 'dart:math';

part 'match.dart';
part 'league.dart';
part 'save.dart';
part 'events.dart';
part 'traits.dart';

enum Ability {
  shoot('シュート'),
  pass('パス'),
  dribble('ドリブル'),
  defense('守備'),
  speed('スピード'),
  physical('フィジカル'),
  aggression('積極性'),
  concentration('集中力'),
  creativity('創造性');

  const Ability(this.label);

  final String label;
}

enum Skill {
  shoot(Ability.shoot, 'ミドルシュートを狙う', 'シュートはGKがセーブ。'),
  pass(Ability.pass, '味方にパスを出す', 'パスはDFにカットされた。'),
  dribble(Ability.dribble, 'ドリブルで突破する', 'DFに体を入れられ、ボールを失った。');

  const Skill(this.ability, this.action, this.failure);

  final Ability ability;
  final String action;
  final String failure;

}

enum PreferredFoot {
  right('右足'),
  left('左足');

  const PreferredFoot(this.label);

  final String label;
}

class Position {
  Position(this.code, Map<String, dynamic> json)
    : label = json['label'] as String,
      modifiers = Map<String, int>.from(json['modifiers'] as Map);

  final String code;
  final String label;
  final Map<String, int> modifiers;

  String get optionLabel => '$code  $label';
}

class Birthday {
  const Birthday(this.month, this.day);

  final int month;
  final int day;

  // A birthday stores only the month and day, so February 29 is selectable.
  static int daysInMonth(int month) => DateTime.utc(2000, month + 1, 0).day;

  String get label => '$month月$day日';
}

class GrowthPrize {
  GrowthPrize(Map<String, dynamic> json)
    : gain = json['gain'] as int,
      weight = json['weight'] as int,
      style = json['style'] as String;

  final int gain;
  final int weight;
  final String style;
}

class AgingSettings {
  AgingSettings(Map<String, dynamic> json)
    : slowGrowthFrom = json['slowGrowthFrom'] as int,
      yearlyGrowthLoss = json['yearlyGrowthLoss'] as int,
      minimumGrowthPercent = json['minimumGrowthPercent'] as int,
      declineFrom = json['declineFrom'] as int,
      trainingLossChance = (json['trainingLossChance'] as num).toDouble(),
      trainingLossChancePerYear = (json['trainingLossChancePerYear'] as num).toDouble(),
      maximumTrainingLossChance = (json['maximumTrainingLossChance'] as num).toDouble(),
      trainingLoss = GrowthPrize(json['trainingLoss']),
      offseasonPrizes = (json['offseasonPrizes'] as List).map((value) => GrowthPrize(value)).toList();

  final int slowGrowthFrom, yearlyGrowthLoss, minimumGrowthPercent, declineFrom;
  final double trainingLossChance, trainingLossChancePerYear, maximumTrainingLossChance;
  final GrowthPrize trainingLoss;
  final List<GrowthPrize> offseasonPrizes;
}

T _drawWeighted<T>(List<T> entries, int Function(T) weight, Random random) {
  final totalWeight = entries.fold(0, (total, entry) => total + weight(entry));
  var ticket = random.nextInt(totalWeight);
  for (final entry in entries) {
    ticket -= weight(entry);
    if (ticket < 0) return entry;
  }
  throw StateError('Weights do not cover the draw.');
}

String _percentLabel(int weight, int total) =>
    '${(100 * weight / total).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}%';

class TrainingIntensity {
  TrainingIntensity(Map<String, dynamic> json)
    : label = json['label'] as String,
      fatigue = (json['fatigue'] as num).toDouble(),
      prizes = (json['prizes'] as List).map((value) => GrowthPrize(value)).toList();

  final String label;
  final double fatigue;
  final List<GrowthPrize> prizes;

  GrowthPrize draw(Random random) => _drawWeighted(prizes, (prize) => prize.weight, random);

  String oddsLabel(int Function(int) growthPoints) {
    final total = prizes.fold(0, (sum, prize) => sum + prize.weight);
    return prizes.map((prize) {
      final gain = growthPoints(prize.gain);
      return '${gain == 0 ? '0' : '+$gain'} ${_percentLabel(prize.weight, total)}';
    }).join(' · ');
  }
}

class TrainingFocus {
  TrainingFocus(Map<String, dynamic> json)
    : label = json['label'] as String,
      abilities = (json['abilities'] as List).cast<String>().map(Ability.values.byName).toList();

  final String label;
  final List<Ability> abilities;
}

class TrainingChange {
  const TrainingChange(this.ability, this.before, this.after);

  final Ability ability;
  final int before;
  final int after;
  int get gain => after - before;
}

class TrainingResult {
  const TrainingResult(this.intensity, this.label, this.changes, this.style, {this.skillNote});

  final TrainingIntensity intensity;
  final String label;
  final List<TrainingChange> changes;
  final String style;
  final String? skillNote;
}

class CampRound {
  const CampRound(this.style, this.changes);

  final String style;
  final List<TrainingChange> changes;
  int get total => changes.fold(0, (sum, change) => sum + change.gain);
}

class CampResult {
  const CampResult(this.focus, this.rolls, {this.bonus = const []});

  final String? focus;
  final List<CampRound> rolls;
  final List<TrainingChange> bonus;
  int get total => rolls.fold(bonus.fold(0, (sum, change) => sum + change.gain), (sum, round) => sum + round.total);

  List<TrainingChange> get changes {
    final net = <Ability, TrainingChange>{};
    for (final roll in rolls) {
      for (final change in roll.changes) {
        final key = change.ability;
        net[key] = TrainingChange(key, net[key]?.before ?? change.before, change.after);
      }
    }
    for (final change in bonus) {
      final key = change.ability;
      net[key] = TrainingChange(key, net[key]?.before ?? change.before, change.after);
    }
    return net.values.where((change) => change.gain != 0).toList()
      ..sort((a, b) => a.gain.abs().compareTo(b.gain.abs()));
  }
}

enum ScheduleStep { day, injury, training, formEvent, match, matchResult }

const _mentalAbilities = {Ability.aggression, Ability.concentration, Ability.creativity};

class YouthYear {
  YouthYear(Map<String, dynamic> json)
    : age = json['age'] as int,
      prompt = json['prompt'] as String;

  final int age;
  final String prompt;
}

class YouthResult {
  const YouthResult(this.year, this.mainAbility, this.points, this.bonuses, this.style);

  final YouthYear year;
  final Ability? mainAbility;
  final int points;
  final Map<Ability, int> bonuses;
  final String style;
}

class Scene {
  Scene(Map<String, dynamic> json)
    : title = json['title'] as String,
      description = json['description'] as String,
      modifiers = {
        for (final skill in Skill.values)
          skill: (json['modifiers'][skill.name] as num).toDouble(),
      };

  final String title;
  final String description;
  final Map<Skill, double> modifiers;
}

class HotStreakSettings {
  HotStreakSettings(Map<String, dynamic> json)
    : ratingMin = (json['ratingMin'] as num).toDouble(),
      eventChance = (json['eventChance'] as num).toDouble(),
      jackpotFrom = json['jackpotFrom'] as int,
      guaranteedMatches = json['guaranteedMatches'] as int,
      continueChance = (json['continueChance'] as num).toDouble(),
      extraChances = json['extraChances'] as int;

  final double ratingMin;
  final double eventChance;
  final int jackpotFrom;
  final int guaranteedMatches;
  final double continueChance;
  final int extraChances;
}

class GameBalance {
  GameBalance(Map<String, dynamic> json)
    : club = json['club'] as String,
      defaultName = json['defaultName'] as String,
      age = json['age'] as int,
      initialFatigue = json['initialFatigue'] as int,
      abilityScale = json['abilityScale'] as int,
      marketCurrencies = (json['marketCurrencies'] as Map<String, dynamic>).map((code, data) => MapEntry(code, (
        label: data['label'] as String, symbol: data['symbol'] as String?, perEuro: (data['perEuro'] as num).toDouble(),
      ))),
      maxAbility = json['maxAbility'] as int,
      _abilityRanks = (json['abilityRanks'] as List).map((rank) =>
        (min: rank['min'] as int, label: rank['label'] as String)).toList(growable: false),
      _initialAbilities = {
        for (final ability in Ability.values)
          ability: json['initialAbilities'][ability.name] as int,
      },
      positions = {
        for (final entry in (json['positions'] as Map<String, dynamic>).entries)
          entry.key: Position(entry.key, entry.value as Map<String, dynamic>),
      },
      nationalities = Map<String, String>.from(json['nationalities'] as Map),
      _defaultPositionCode = json['defaultProfile']['position'] as String,
      defaultNationality = json['defaultProfile']['nationality'] as String,
      defaultBirthday = Birthday(json['defaultProfile']['month'] as int, json['defaultProfile']['day'] as int),
      youthInitialMin = json['youthInitialAbility']['min'] as int,
      youthInitialMax = json['youthInitialAbility']['max'] as int,
      youthFocusAge = json['youthFocus']['age'] as int,
      _youthPreferredWeight = json['youthFocus']['preferredWeight'] as int,
      _youthOtherWeight = json['youthFocus']['otherWeight'] as int,
      youthPrizes = (json['youthPrizes'] as List).map((value) => GrowthPrize(value)).toList(),
      youthYears = (json['youthYears'] as List).map((value) => YouthYear(value)).toList(),
      training = (json['training'] as Map<String, dynamic>).map(
        (key, value) => MapEntry(key, TrainingIntensity(value)),
      ),
      trainingFocus = (json['trainingFocus'] as Map<String, dynamic>).map(
        (key, value) => MapEntry(key, TrainingFocus(value)),
      ),
      trainingChoiceCount = json['trainingChoiceCount'] as int,
      riskTrainingChance = (json['riskTraining']['chance'] as num).toDouble(),
      riskTrainingPrizes = (json['riskTraining']['prizes'] as List).map((value) => GrowthPrize(value)).toList(),
      campRollCount = json['offseasonCamp']['rolls'] as int,
      campPrizes = (json['offseasonCamp']['prizes'] as List).map((value) => GrowthPrize(value)).toList(),
      aging = AgingSettings(json['aging'] as Map<String, dynamic>),
      _minInjuryDays = json['injuryDays']['min'] as int,
      _maxInjuryDays = json['injuryDays']['max'] as int,
      _minInjuryChance = (json['injuryChance']['min'] as num).toDouble(),
      _maxInjuryChance = (json['injuryChance']['max'] as num).toDouble(),
      trainingEventChance = (json['trainingEventChance'] as num).toDouble(),
      hotStreak = HotStreakSettings(json['hotStreak'] as Map<String, dynamic>),
      traits = TraitSettings(json['traits'] as Map<String, dynamic>),
      conditions = (json['conditions'] as Map<String, dynamic>).map((key, value) => MapEntry(key, ConditionRule(value))),
      mentalMatch = MentalMatchSettings(json['mentalMatch'] as Map<String, dynamic>),
      matchInjury = MatchInjurySettings(json['matchInjury'] as Map<String, dynamic>),
      yellowChance = (json['matchDiscipline']['yellowChance'] as num).toDouble(),
      oppositePositions = ((json['matchDiscipline']['oppositePositions'] as Map<String, dynamic>?) ?? const {}).cast<String, String>(),
      directRedChance = (json['matchDiscipline']['directRedChance'] as num).toDouble(),
      positionHighlights = (json['positionHighlights'] as Map<String, dynamic>).map((key, row) => MapEntry(key, (row as List).cast<int>())),
      attackAllocation = (json['attackAllocation'] as Map<String, dynamic>).map((key, value) {
        final row = value as Map<String, dynamic>;
        return MapEntry(key, (pass: row['pass'] as int, teammates: row['teammates'] as int, frontOnly: row['frontOnly'] == true));
      }),
      goalChancePerMissingPlayer = (json['matchDiscipline']['goalChancePerMissingPlayer'] as num).toDouble(),
      backgroundGoalChance = (json['matchTuning']?['backgroundGoalChance'] as num? ?? .235).toDouble(),
      backgroundGoalChanceCap = (json['matchTuning']?['backgroundGoalChanceCap'] as num? ?? .30).toDouble(),
      backgroundDefenseOffset = json['matchTuning']?['backgroundDefenseOffset'] as int? ?? 62,
      backgroundStrengthInfluence = (json['matchTuning']?['backgroundStrengthInfluence'] as num? ?? .70).toDouble(),
      backgroundStrengthByLeague = ((json['matchTuning']?['backgroundStrengthByLeague'] as Map<String, dynamic>?) ?? const {})
        .map((key, value) => MapEntry(key, (value as num).toDouble())),
      npcRatingOffset = (json['matchTuning']?['npcRatingOffset'] as num? ?? .40).toDouble(),
      npcWinBonus = (json['matchTuning']?['npcWinBonus'] as num? ?? .40).toDouble(),
      npcChanceBonus = (json['matchTuning']?['npcChanceBonus'] as num? ?? .25).toDouble(),
      careerEvents = CareerEventSettings(json['careerEvents'] as Map<String, dynamic>),
      debutOfferSettings = DebutOfferSettings(json['debutOffers'] as Map<String, dynamic>),
      targetOfferBonus = (json['targetOfferBonus'] as num).toDouble(),
      starterGap = json['lineup']['starterGap'] as int,
      benchGap = json['lineup']['benchGap'] as int,
      lineupSwing = json['lineup']['swing'] as int,
      formWeight = json['lineup']['formWeight'] as int,
      lineupKeys = (json['lineup']['positionKeys'] as Map<String, dynamic>).map(
        (code, keys) => MapEntry(code, (keys as List).cast<String>().map(Ability.values.byName).toList()),
      ),
      matchFatigue = (json['matchFatigue'] as num).toDouble(),
      recoveryFatigue = (json['recoveryFatigue'] as num).toDouble(),
      squadBases = Map<String, int>.from(json['squadBases'] as Map),
      clubDefenseDisplayOffset = json['clubDefenseDisplayOffset'] as int? ?? 62,
      japan = json['japan'] == null ? null : JapanLeague(json['japan'] as Map<String, dynamic>),
      internationalLeagues = (json['internationalLeagues'] as Map<String, dynamic>? ?? const {})
        .map((code, data) => MapEntry(code, InternationalLeague(data as Map<String, dynamic>))),
      familyNames = List<String>.from(json['playerNames']['family'] as List),
      givenNames = List<String>.from(json['playerNames']['given'] as List),
      scenes = (json['scenes'] as List).map((value) => Scene(value)).toList();

  final String club;
  final String defaultName;
  final int age;
  final int initialFatigue;
  final int abilityScale;
  final Map<String, ({String label, String? symbol, double perEuro})> marketCurrencies;
  final int maxAbility;
  final List<({int min, String label})> _abilityRanks;
  final Map<Ability, int> _initialAbilities;
  final Map<String, Position> positions;
  final Map<String, String> nationalities;
  final String _defaultPositionCode;
  final String defaultNationality;
  final Birthday defaultBirthday;
  final int youthInitialMin, youthInitialMax;
  final int youthFocusAge;
  final int _youthPreferredWeight;
  final int _youthOtherWeight;
  final List<GrowthPrize> youthPrizes;
  final List<YouthYear> youthYears;
  final Map<String, TrainingIntensity> training;
  final Map<String, TrainingFocus> trainingFocus;
  final int trainingChoiceCount;
  final double riskTrainingChance;
  final List<GrowthPrize> riskTrainingPrizes;
  final int campRollCount;
  final List<GrowthPrize> campPrizes;
  final AgingSettings aging;
  final int _minInjuryDays;
  final int _maxInjuryDays;
  final double _minInjuryChance;
  final double _maxInjuryChance;
  final double trainingEventChance;
  final HotStreakSettings hotStreak;
  final TraitSettings traits;
  final Map<String, ConditionRule> conditions;
  final MentalMatchSettings mentalMatch;
  final MatchInjurySettings matchInjury;
  final Map<String, List<int>> positionHighlights;
  final Map<String, ({int pass, int teammates, bool frontOnly})> attackAllocation;
  final double yellowChance, directRedChance, goalChancePerMissingPlayer;
  final Map<String, String> oppositePositions;
  final double backgroundGoalChance, backgroundGoalChanceCap, npcRatingOffset, npcWinBonus, npcChanceBonus;
  final int backgroundDefenseOffset;
  final double backgroundStrengthInfluence;
  final Map<String, double> backgroundStrengthByLeague;
  final CareerEventSettings careerEvents;
  final DebutOfferSettings debutOfferSettings;
  final double targetOfferBonus;
  final int starterGap;
  final int benchGap;
  final int lineupSwing;
  final int formWeight;
  final Map<String, List<Ability>> lineupKeys;
  final double matchFatigue;
  final double recoveryFatigue;
  final Map<String, int> squadBases;
  final int clubDefenseDisplayOffset;
  final JapanLeague? japan;
  final Map<String, InternationalLeague> internationalLeagues;
  late final Map<String, String> clubCountries = {
    for (final entry in internationalLeagues.entries)
      for (final club in entry.value.clubs.keys) club: entry.key,
  };
  late final Map<String, int> worldClubs = {
    ...japan!.allClubs,
    for (final league in internationalLeagues.values) ...league.clubs,
  };
  final List<String> familyNames;
  final List<String> givenNames;
  final List<Scene> scenes;

  final _leagueSchedules = <String, List<List<LeaguePairing>>>{};
  List<List<LeaguePairing>> leagueScheduleFor(String ownClub) =>
      _leagueSchedules.putIfAbsent(ownClub, () => _makeLeagueSchedule(ownClub, squadBases.keys));
  late final japanSchedule = japan == null ? null : _makeLeagueSchedule(japan!.startClub, japan!.clubs.keys, doubleRound: true);
  List<List<LeaguePairing>> get leagueSchedule => japanSchedule ?? leagueScheduleFor(club);
  int get totalWeeks => leagueSchedule.length;
  Position get defaultPosition => positions[_defaultPositionCode]!;
  double backgroundStrengthFor(String league) => backgroundStrengthByLeague[league] ?? backgroundStrengthInfluence;

  int baseAbility(Ability ability) => _initialAbilities[ability]! * abilityScale;
  String abilityRank(int value) => _abilityRanks.firstWhere((rank) => value >= rank.min,
    orElse: () => _abilityRanks.last).label;

  int positionModifier(Position position, Ability ability) =>
      (position.modifiers[ability.name] ?? 0) * abilityScale;

  String get youthFocusOdds {
    final total = _youthPreferredWeight + (Ability.values.length - 1) * _youthOtherWeight;
    return '${youthYears.last.age}歳まで、主な伸び先の抽選は選んだ能力が${_percentLabel(_youthPreferredWeight, total)}。'
        'ほかは各${_percentLabel(_youthOtherWeight, total)}。';
  }

  String get youthPrizeOdds {
    final total = youthPrizes.fold(0, (sum, prize) => sum + prize.weight);
    return youthPrizes.map((prize) => '+${prize.gain}（${_percentLabel(prize.weight, total)}）').join('　');
  }

  Map<Ability, int> rollYouthBase(Random random, {int initialAbilityBonus = 0}) => {
    for (final ability in Ability.values)
      ability: youthInitialMin + random.nextInt(youthInitialMax - youthInitialMin + 1) + initialAbilityBonus,
  };

  GrowthPrize drawYouthPrize(Random random) => _drawWeighted(youthPrizes, (prize) => prize.weight, random);

  Ability drawYouthGrowthAbility(Ability? preferred, Random random) => _drawWeighted(
    Ability.values,
    (ability) => ability == preferred ? _youthPreferredWeight : _youthOtherWeight,
    random,
  );

  Map<Ability, int> drawYouthBonuses(int points, Ability? mainAbility, Random random) {
    if (mainAbility == null) return {for (final ability in Ability.values) ability: 0};
    // Reserve half the gain for the drawn ability and randomly distribute the rest.
    final focused = (points + 1) ~/ 2;
    final bonuses = List.filled(Ability.values.length, 0);
    bonuses[mainAbility.index] = focused;
    final weights = <int>[
      for (final _ in Ability.values) pow(1 + random.nextInt(100), 3).toInt(),
    ];
    final totalWeight = weights.reduce((sum, weight) => sum + weight);
    for (var point = focused; point < points; point++) {
      var ticket = random.nextInt(totalWeight);
      for (var index = 0; index < weights.length; index++) {
        ticket -= weights[index];
        if (ticket < 0) {
          bonuses[index]++;
          break;
        }
      }
    }
    return {for (final ability in Ability.values) ability: bonuses[ability.index]};
  }

  int rollInjuryDays(Random random) => _minInjuryDays + random.nextInt(_maxInjuryDays - _minInjuryDays + 1);

  double injuryChance(double fatigue) {
    final fraction = fatigue / 100;
    return _minInjuryChance + (_maxInjuryChance - _minInjuryChance) * fraction * fraction * fraction;
  }
}

class MatchResult {
  const MatchResult({
    required this.week,
    required this.opponent,
    required this.minutes,
    required this.role,
    required this.homeGoals,
    required this.awayGoals,
    required this.goals,
    required this.assists,
    required this.rating,
    required this.commentary,
    required this.logs,
    this.cupRound,
    this.isHome = true,
    this.pk,
    this.hotStreakContinues,
    this.assistedTeammates = const [],
    this.eventNotes = const [],
    this.injury,
    this.stops,
  });

  final int? stops;
  final int? cupRound;
  final bool isHome;
  final List<int>? pk;
  final bool? hotStreakContinues;
  final List<String> assistedTeammates;
  final List<String> eventNotes;
  final MatchInjury? injury;
  final int week;
  final String opponent;
  final int minutes;
  final MatchRole role;
  final int homeGoals;
  final int awayGoals;
  final int goals;
  final int assists;
  final double? rating;
  final String commentary;
  final List<MatchLogEntry> logs;

  MatchLogEntry? get lastStop {
    for (final event in logs.reversed) {
      if (event.kind == 'stop') return event;
    }
    return null;
  }

  String get outcome => pk != null ? (pk![0] > pk![1] ? '勝利' : '敗戦') : homeGoals == awayGoals
      ? '引き分け'
      : homeGoals > awayGoals
      ? '勝利'
      : '敗戦';
}

class Career {
  Career(
    GameBalance balance,
    String enteredName, {
    this.preferredFoot = PreferredFoot.right,
    String? nationality,
    Birthday? birthday,
    Random? random,
    bool legacy = false,
    int startingTier = 1,
    Iterable<String> unlockedTalents = const [],
  })
    : balance = balance,
      hasWorld = !legacy && balance.japan != null,
      name = enteredName.trim().isEmpty ? balance.defaultName : enteredName.trim(),
      nationality = nationality ?? balance.defaultNationality,
      birthday = birthday ?? balance.defaultBirthday,
      _random = random ?? Random(),
      _club = !legacy && balance.japan != null
        ? (startingTier == 2 ? balance.japan!.divisionTwoStartClub : balance.japan!.startClub) : balance.club,
      _fatigue = balance.initialFatigue.toDouble() {
    _unlockedTalents.addAll(unlockedTalents.where((code) => balance.traits.innate[code]?.unlockable == true));
  }

  final GameBalance balance;
  final String name;
  final PreferredFoot preferredFoot;
  final String nationality;
  final Birthday birthday;
  final Random _random;
  final Map<Ability, int> _abilities = {};
  late Map<Ability, int> _youthBase = balance.rollYouthBase(_random);
  bool _legacyPositionBonus = false;
  final Map<Ability, int> _youthBonuses = {for (final ability in Ability.values) ability: 0};
  final List<YouthResult> _youthResults = [];
  final List<MatchResult> _results = [];
  final List<double> _formRatings = [];
  final List<SeasonRecord> _pastSeasons = [];
  String _club;
  String? _acceptedClub;
  ({Position position, List<String> clubs})? _pendingDebut;
  Position? get debutPosition => _pendingDebut?.position;
  List<String> get debutOffers => _pendingDebut?.clubs ?? const [];
  bool _retired = false;
  Ability? _youthFocus;
  Position? _position;
  double _fatigue;
  int _day = 0;
  int _returnDay = 0;
  bool _dayResolved = false;
  String _intensityCode = 'normal';
  TrainingIntensity? _pendingTraining;
  List<String>? _trainingChoices, _campChoices;
  String? _riskyTraining;
  bool _formEventPending = false;
  int? _formRoll;
  CareerEventKind _formKind = CareerEventKind.hot;
  String? _formSubject;
  var _eventEffects = _CareerEventEffects();
  int? _hotStreakAppearances;
  bool _matchHotEventPending = false;
  String? _innateCode;
  final _retiredTalentCodes = <String>[];
  final _unlockedTalents = <String>{};
  String? _injuryLabel;
  final _conditions = <String, int>{};
  int? _foodCheckDay;
  bool _severeFood = false;
  bool _foodExtended = false;
  bool _fragileExtended = false;
  late final List<SkillSlot> _skillSlots = List.generate(balance.traits.slots, (_) => (code: null, unlockDay: 0));
  final Set<String> _learnedSkills = {};
  SkillDraw? _skillDraw;
  int _lastSkillSeason = 0;
  bool _seasonalSkillUsed = false;
  bool _matchSkillPending = false;
  ({String code, int count})? _trainingRun;
  int? _lastMatchDay;
  CampResult? _camp;
  late final Map<String, List<SquadPlayer>> _squads;
  final List<LeagueResult> _leagueResults = [];
  final _worldLeagueResults = <String, List<LeagueResult>>{};
  late List<List<String>> _divisions = [
    balance.japan!.clubs.keys.toList(),
    balance.japan!.divisionTwo.keys.toList(),
  ];
  final _divisionSchedules = <String, List<List<LeaguePairing>>>{};
  LeagueMovement? _leagueMovement;
  LeagueMovement? get leagueMovement => _leagueMovement;
  final _marketHistory = <MarketValuation>[];
  final _leaguePlayerStats = <String, LeaguePlayerStats>{};
  bool _partialLeagueStats = false;
  bool get partialLeagueStats => _partialLeagueStats;
  final bool hasWorld;
  bool get usesJapan => leagueCode == 'japan';
  String leagueForClub(String club) => hasWorld ? balance.clubCountries[club] ?? 'japan' : 'legacy';
  String get leagueCode => leagueForClub(club);
  List<(String, int)> get competitions => hasWorld
    ? [('japan', 1), ('japan', 2), for (final code in balance.internationalLeagues.keys) (code, 1)] : [('legacy', 1)];
  List<String> _cupSeeds = [];
  final List<List<CupResult>> _cupRounds = [];
  Map<String, int> get clubs => hasWorld ? balance.worldClubs : balance.squadBases;
  int clubTier(String club) => leagueForClub(club) == 'japan' && _divisions[1].contains(club) ? 2 : 1;
  int get tier => clubTier(club);

  Iterable<String> divisionClubs(int tier, [String? league]) {
    final code = league ?? leagueCode;
    if (code == 'japan') return _divisions[tier - 1];
    return balance.internationalLeagues[code]?.clubs.keys ?? clubs.keys;
  }

  String countryForClub(String club) =>
    balance.internationalLeagues[leagueForClub(club)]?.country ?? balance.japan?.country ?? balance.defaultNationality;

  String? clubColor(String club) =>
    balance.internationalLeagues[leagueForClub(club)]?.colors[club] ?? balance.japan?.colors[club];
  int nextClubTier(String club) {
    if (_leagueMovement?.promoted.contains(club) == true) return 1;
    if (_leagueMovement?.relegated.contains(club) == true) return 2;
    return clubTier(club);
  }
  String divisionName(int tier, [String? league]) {
    final code = league ?? leagueCode;
    if (code == 'japan') return tier == 2 ? balance.japan!.divisionTwoName : balance.japan!.name;
    return balance.internationalLeagues[code]?.name ?? 'リーグ順位表';
  }

  String leagueNameForClub(String club, {bool nextSeason = false}) =>
    divisionName(nextSeason ? nextClubTier(club) : clubTier(club), leagueForClub(club));
  String get leagueName => divisionName(tier);
  String get cupName => balance.japan!.cupName;
  int _completedRounds = 0;
  String? _targetClub;
  List<String>? _transferOffers;
  MatchFixture? _fixture;
  _MatchSession? _match;
  ({Skill skill, List<MatchRoll> rolls})? _pendingMatchAction;

  List<YouthResult> get youthResults => List.unmodifiable(_youthResults);
  bool get youthComplete => _youthResults.length == balance.youthYears.length;
  bool get canRerollYouth => youthComplete && _position == null && _pendingDebut == null;
  YouthYear get currentYouthYear => balance.youthYears[_youthResults.length];
  Ability? get youthFocus => _youthFocus;
  bool get canChooseYouthFocus => !youthComplete && currentYouthYear.age == balance.youthFocusAge;
  bool get canRollYouth => !youthComplete && (!canChooseYouthFocus || _youthFocus != null);
  Position get position => _position!;
  double get fatigue => _fatigue;
  double get injuryChance => _injuryRate(balance._minInjuryChance, balance._maxInjuryChance);
  String? get injuryLabel => _injuryLabel;
  bool get matchHotEventPending => _matchHotEventPending;
  String get intensityCode => _intensityCode;
  TrainingIntensity get pendingTraining => _pendingTraining!;
  List<String> get trainingChoices => _trainingChoices ?? const [];
  List<String> get campChoices => _campChoices ?? const [];
  String? get riskyTraining => _riskyTraining;
  bool get isOnHotStreak => _hotStreakAppearances != null;
  int? get formRoll => _formRoll;
  CampResult? get camp => _camp;
  MatchFixture get fixture => _fixture!;
  MatchMoment get pendingMatch => _match!.moment;
  String get liveOpponent => _match!.opponent;
  String? get cupChampion => _cupRounds.length == cupStages.length ? _cupRounds.last.single.winner : null;
  int matchActionBase(Skill skill) => _match!._base(skill);
  int get liveHomeGoals => _match!.homeGoals;
  int get liveAwayGoals => _match!.awayGoals;
  List<MatchLogEntry> get liveLogs => _match!.visibleLogs(_match!.moment.minute);
  List<MatchResult> get results => List.unmodifiable(_results);
  MatchResult? get latestResult => _results.isEmpty ? null : _results.last;
  List<SeasonRecord> get pastSeasons => List.unmodifiable(_pastSeasons);
  int get season => _pastSeasons.length + 1;
  int get age => balance.age + _pastSeasons.length;
  String get club => _club;
  String? get acceptedClub => _acceptedClub;
  bool get retired => _retired;
  List<List<LeaguePairing>> _scheduleFor(int division, [String? league]) {
    if (!hasWorld) return balance.leagueScheduleFor(club);
    final code = league ?? leagueCode;
    return _divisionSchedules.putIfAbsent('$code-$division',
      () => _makeLeagueSchedule(club, divisionClubs(division, code), doubleRound: true));
  }

  int scheduledRoundsFor(int division, String league) => _scheduleFor(division, league).length;
  int completedRoundsFor(int division, String league) =>
    _resultsFor(division, league).length ~/ _scheduleFor(division, league).first.length;
  List<List<LeaguePairing>> get _schedule => _scheduleFor(tier);
  int get totalWeeks => _schedule.length;
  List<LeaguePairing> get _currentFixtures => _schedule[week - 1];
  List<MatchRoll> get pendingMatchRolls => _pendingMatchAction?.rolls ?? const [];
  int get week => _day ~/ 7 + 1;
  int get weekday => _day % 7;
  int get daysToMatch => 6 - weekday;
  String? get currentOpponent => leagueFixture(week)?.opponent;
  ScheduledMatch? leagueFixture(int round) => _ownFixture(_schedule[round - 1]);
  ScheduledMatch? _ownFixture(List<LeaguePairing> fixtures, [int? cupRound]) {
    for (final fixture in fixtures) {
      if (fixture.club == club) return (opponent: fixture.opponent, isHome: true, cupRound: cupRound);
      if (fixture.opponent == club) return (opponent: fixture.club, isHome: false, cupRound: cupRound);
    }
    return null;
  }

  int cupRoundInWeek(int week) => usesJapan ? balance.japan!.cupWeeks.indexOf(week) : -1;
  int get completedCupRounds => _cupRounds.length;
  List<CupResult> cupResults(int round) => round < completedCupRounds ? List.unmodifiable(_cupRounds[round]) : const [];
  ScheduledMatch? cupFixture(int round) => _ownFixture(cupFixtures(round), round);

  List<LeaguePairing> cupFixtures(int round) {
    if (!usesJapan || round < 0 || round > completedCupRounds || _cupSeeds.isEmpty) return [];
    final winners = round == 0 ? <String>[] : _cupRounds[round - 1].map((result) => result.winner).toList();
    final entries = switch (round) {
      0 => _cupSeeds.sublist(12),
      1 => [
        for (var i = 0; i < 4; i++) ...[_cupSeeds[i], winners[i]],
        ..._cupSeeds.sublist(4, 12),
      ],
      _ => winners,
    };
    return [
      for (var index = 0; index < entries.length; index += 2)
        (club: entries[index], opponent: entries[index + 1]),
    ];
  }

  ({ScheduledMatch fixture, int remaining})? get upcomingFixture {
    final round = cupRoundInWeek(week);
    final cup = weekday <= 2 && round == completedCupRounds ? cupFixture(round) : null;
    if (cup != null) return (fixture: cup, remaining: 2 - weekday);
    final league = leagueFixture(week);
    return league == null ? null : (fixture: league, remaining: daysToMatch);
  }
  int get completedRounds => _completedRounds;
  int get injuryDaysRemaining => max(0, _returnDay - _day);
  bool get finished => _completedRounds == totalWeeks;
  int get appearances => _results.where((result) => result.minutes > 0).length;
  int get goals => _results.fold(0, (sum, result) => sum + result.goals);
  int get assists => _results.fold(0, (sum, result) => sum + result.assists);
  int get minutes => _results.fold(0, (sum, result) => sum + result.minutes);
  double get _ratingTotal => _results.fold(0.0, (sum, result) => sum + (result.rating ?? 0));
  double? get seasonAverageRating => appearances == 0 ? null : _ratingTotal / appearances;
  int get careerAppearances => _pastSeasons.fold(appearances, (sum, year) => sum + year.appearances);
  int get careerGoals => _pastSeasons.fold(goals, (sum, year) => sum + year.goals);
  int get careerAssists => _pastSeasons.fold(assists, (sum, year) => sum + year.assists);
  double? get averageRating {
    final played = careerAppearances;
    if (played == 0) return null;
    return _pastSeasons.fold(_ratingTotal, (sum, year) => sum + year.ratingTotal) / played;
  }

  String? get targetClub => _targetClub;
  List<String>? get transferOffers => _transferOffers;
  Iterable<String> get transferClubs => clubs.keys.where((other) => other != club);

  List<MarketValuation> get marketHistory => List.unmodifiable(_marketHistory);
  int get marketValue => _marketHistory.isEmpty ? 0 : _marketHistory.last.value;

  int _estimateMarketValue() {
    final level = _mean(_abilities.values);
    final form = averageRating ?? 6.5;
    final multiplier = 1 + min(careerAppearances, 10) * .03 + max(0, form - 6.5) * .06;
    return ((100 + 6 * level) * multiplier / 10).round() * 10;
  }

  void _recordMarketValuation(int round, {bool restored = false}) {
    if (_marketHistory.isNotEmpty && _marketHistory.last.season == season && _marketHistory.last.round == round) return;
    _marketHistory.add(MarketValuation(season: season, round: round, totalRounds: totalWeeks, value: _estimateMarketValue(), restored: restored));
  }

  void _assessMarketValue() {
    final round = completedRounds;
    if (round == (totalWeeks + 1) ~/ 2 || round == totalWeeks) _recordMarketValuation(round);
  }

  void chooseTargetClub(String club) {
    if (_position == null || finished || _targetClub != null || !transferClubs.contains(club)) {
      throw StateError('The transfer target cannot be selected.');
    }
    _targetClub = club;
  }

  double _positionFit(Map<Ability, int> values, [Position? target]) => _mean([
    for (final key in Ability.values) values[key]!,
    for (final key in balance.lineupKeys[(target ?? position).code]!) values[key]!,
  ]);

  int _rivalSlot(String club, [Position? target]) {
    final role = target ?? position;
    final players = _squads[club]!;
    var slot = _formation.indexOf(role.code);
    for (var index = slot + 1; index < _formation.length; index++) {
      if (_formation[index] == role.code && _positionFit(players[index].values, role) < _positionFit(players[slot].values, role)) {
        slot = index;
      }
    }
    return slot;
  }

  SquadPlayer lineupRival(String club) => _squads[club]![_rivalSlot(club)];

  MatchRole lineupRole(String club, {bool draw = false}) {
    if (club == this.club && _eventEffects.coach) return MatchRole.starter;
    final form = _formRatings.isEmpty ? 0 : (_mean(_formRatings) - 6.2) * balance.formWeight;
    final gap = _positionFit(_effectiveAbilities) - _positionFit(lineupRival(club).values) + form;
    final swing = balance.lineupSwing;
    return _roleForGap(gap + (draw ? _random.nextInt(swing * 2 + 1) - swing : 0));
  }

  MatchRole _roleForGap(double gap) {
    if (gap >= balance.starterGap) return MatchRole.starter;
    return gap >= balance.benchGap ? MatchRole.substitute : MatchRole.unused;
  }

  double _transferOfferChance(String club) {
    final overseas = leagueForClub(club) != leagueCode;
    if (overseas && lineupRole(club) == MatchRole.unused) return 0;
    final rivals = _squads[club]!.where((player) => player.position == position.code);
    final rivalLevel = _mean(rivals.map((player) => _mean(player.values.values)));
    final form = appearances == 0 ? 6.5 : _ratingTotal / appearances;
    final chance = (.20 + (_mean(_abilities.values) - rivalLevel) / 550 + (form - 6.5) * .035).clamp(.04, .48);
    return chance.toDouble() * (overseas ? .65 : 1) + (club == _targetClub ? balance.targetOfferBonus : 0) + (_eventEffects.scoutBonuses[club] ?? 0);
  }

  double _mean(Iterable<num> values) => values.fold<num>(0, (sum, value) => sum + value) / values.length;

  void _settleTransferOffers() {
    if (!finished || _transferOffers != null) return;
    _transferOffers = List.unmodifiable(transferClubs.where((club) => _random.nextDouble() < _transferOfferChance(club)));
  }

  void chooseTransfer(String? destination) {
    if (!finished || retired || (destination != null && !(_transferOffers?.contains(destination) ?? false))) {
      throw StateError('The transfer offer is unavailable.');
    }
    _acceptedClub = destination;
  }

  void retire() {
    if (_position == null || retired || _match != null) throw StateError('Retirement is unavailable.');
    _retired = true;
    _acceptedClub = null;
    if (this.retirementChoiceCount > 0) this.beginSkillDraw('retirement');
  }

  void startNextSeason() {
    if (!finished || retired || _camp == null) throw StateError('The next season is unavailable.');
    final table = standings;
    final index = table.indexWhere((row) => row.club == club);
    _pastSeasons.add(SeasonRecord(index + 1, table[index].points, appearances, goals, assists, _ratingTotal, club,
      cupWinner: cupChampion, tier: hasWorld ? tier : null, league: hasWorld ? leagueCode : null));
    if (hasWorld) {
      _settleLeagueMovement();
      _divisions = [
        for (final division in [1, 2]) clubs.keys.where((club) => leagueForClub(club) == 'japan' && nextClubTier(club) == division).toList(),
      ];
      _divisionSchedules.clear();
      _leagueMovement = null;
    }
    _club = _acceptedClub ?? club;
    _acceptedClub = null;
    for (final player in _squads.values.expand((players) => players)) {
      player._goals = 0;
      player._assists = 0;
    }
    _day = 0;
    _seasonalSkillUsed = false;
    _matchSkillPending = false;
    _trainingRun = null;
    _returnDay = max(0, _returnDay - balance.traits.yearDays);
    _fatigue = balance.initialFatigue.toDouble();
    _dayResolved = false;
    _completedRounds = 0;
    _targetClub = null;
    _transferOffers = null;
    _camp = null;
    _campChoices = null;
    _formRatings.clear();
    _formKind = CareerEventKind.hot;
    _formSubject = null;
    _matchHotEventPending = false;
    _eventEffects = _CareerEventEffects()
      ..slump = _eventEffects.slump
      ..severeSlump = _eventEffects.severeSlump
      ..slumpExtended = _eventEffects.slumpExtended;
    _results.clear();
    _leagueResults.clear();
    _worldLeagueResults.clear();
    _leaguePlayerStats.clear();
    _partialLeagueStats = false;
    _cupRounds.clear();
    _cupSeeds = [];
    if (usesJapan) _seedCup();
  }

  int ability(Ability ability) => _abilities[ability]!;

  int youthBonus(Ability ability) => _youthBonuses[ability]!;
  int youthAbility(Ability ability) => (_youthBase[ability] ?? balance.baseAbility(ability)) + youthBonus(ability);

  void rerollYouth() {
    if (!canRerollYouth) throw StateError('Youth reroll is unavailable.');
    _youthBase = balance.rollYouthBase(_random, initialAbilityBonus: innate?.initialAbilityBonus ?? 0);
    for (final ability in Ability.values) {
      _youthBonuses[ability] = 0;
    }
    _youthFocus = null;
    _youthResults.clear();
  }

  void chooseYouthFocus(Ability ability) {
    if (!canChooseYouthFocus) throw StateError('Youth focus selection is unavailable.');
    _youthFocus = ability;
  }

  YouthResult playYouthYear() {
    if (!canRollYouth) throw StateError('Youth roulette is unavailable.');
    _innateCode ??= this.selectableTalents.first;
    final prize = balance.drawYouthPrize(_random);
    final points = this.growthPoints(prize.gain, atAge: currentYouthYear.age);
    final mainAbility = points == 0 ? null : balance.drawYouthGrowthAbility(_youthFocus, _random);
    final bonuses = balance.drawYouthBonuses(points, mainAbility, _random);
    for (final entry in bonuses.entries) {
      _youthBonuses[entry.key] = youthBonus(entry.key) + entry.value;
    }
    final result = YouthResult(currentYouthYear, mainAbility, points, Map.unmodifiable(bonuses), prize.style);
    _youthResults.add(result);
    return result;
  }

  Map<Ability, int> get youthAbilities => {for (final ability in Ability.values) ability: youthAbility(ability)};

  Map<Ability, int> get professionalStartingAbilities => {
    for (final ability in Ability.values) ability:
      youthAbility(ability) + (_legacyPositionBonus ? balance.positionModifier(position, ability) : 0),
  };

  void _seedCup() {
    final entrants = <String>[club];
    for (final members in _divisions) {
      final candidates = members.where((other) => other != club).toList()..shuffle(_random);
      entrants.addAll(candidates.take(members.contains(club) ? 9 : 10));
    }
    _cupSeeds = entrants..shuffle(_random);
  }

  double _debutGap(String club, Position position, double fit) =>
      fit - _positionFit(_squads[club]![_rivalSlot(club, position)].values, position);

  MatchRole debutRole(String club) {
    final position = _pendingDebut!.position;
    return _roleForGap(_debutGap(club, position, _positionFit(youthAbilities, position)));
  }

  Map<String, List<SquadPlayer>> _generateCareerSquads(Map<String, int> members, {Set<String> usedNames = const {}}) {
    final groups = <String, Map<String, int>>{};
    for (final entry in members.entries) {
      (groups[leagueForClub(entry.key)] ??= {})[entry.key] = entry.value;
    }
    final names = {...usedNames};
    final squads = <String, List<SquadPlayer>>{};
    for (final entry in groups.entries) {
      final generated = _generateSquads(balance, entry.value, _random, usedNames: names,
        league: balance.internationalLeagues[entry.key]);
      names.addAll(generated.values.expand((players) => players).map((player) => player.name));
      squads.addAll(generated);
    }
    return squads;
  }

  void prepareDebutOffers(Position position) {
    if (!youthComplete || _position != null) throw StateError('Debut offers are unavailable.');
    if (_pendingDebut != null) return;
    _squads = _generateCareerSquads(clubs);
    final settings = balance.debutOfferSettings;
    final fit = _positionFit(youthAbilities, position);
    final candidates = [
      for (final club in clubs.keys) (club: club, country: countryForClub(club), gap: _debutGap(club, position, fit)),
    ]..sort((first, second) => second.gap.compareTo(first.gap));
    final remaining = candidates.where((candidate) => candidate.gap >= balance.benchGap).toList();
    final localCount = remaining.where((candidate) => candidate.country == nationality).length;
    final localFallback = candidates.where((candidate) => candidate.country == nationality && !remaining.contains(candidate));
    remaining.addAll(localFallback.take(max(0, settings.domesticPriority - localCount)).toList());
    final missing = settings.count - remaining.length;
    if (missing > 0) remaining.addAll(candidates.where((candidate) => !remaining.contains(candidate)).take(missing).toList());
    final selected = <String>[];
    while (selected.length < settings.count && remaining.isNotEmpty) {
      final domestic = remaining.where((candidate) => candidate.country == nationality).toList();
      final foreign = remaining.where((candidate) => candidate.country != nationality).toList();
      final choices = domestic.isEmpty || foreign.isEmpty ? remaining :
        (selected.length >= settings.domesticPriority && _random.nextDouble() < settings.foreignChance ? foreign : domestic);
      final offer = _drawWeighted(choices, (candidate) =>
        (120 / (1 + (candidate.gap - settings.targetGap).abs() / settings.fitScale)).round() + 1, _random);
      selected.add(offer.club);
      remaining.remove(offer);
    }
    _pendingDebut = (position: position, clubs: List.unmodifiable(selected));
  }

  void acceptDebutOffer(String club) {
    final draft = _pendingDebut;
    if (_position != null || draft == null || !draft.clubs.contains(club)) throw StateError('Debut offer is unavailable.');
    _club = club;
    _pendingDebut = null;
    _startProfessional(draft.position);
  }

  void choosePosition(Position position) {
    if (!youthComplete || _position != null || _pendingDebut != null) throw StateError('Position selection is unavailable.');
    _squads = _generateCareerSquads(clubs);
    _startProfessional(position);
  }

  void _startProfessional(Position position) {
    _abilities.addAll(youthAbilities);
    _position = position;
    _recordMarketValuation(0);
    if (usesJapan) _seedCup();
  }

  void selectIntensity(String code) {
    if (!balance.training.containsKey(code)) throw ArgumentError.value(code, 'code');
    _intensityCode = code;
  }

  ScheduleStep processDay() {
    if (_position == null || finished || _dayResolved || _formEventPending || _pendingTraining != null ||
        _fixture != null || _match != null) {
      throw StateError('The current day is unavailable.');
    }
    if (_nextDailyConditionEvent() case final event?) {
      _beginFormEvent(event);
      return ScheduleStep.formEvent;
    }
    final round = weekday == 2 ? cupRoundInWeek(week) : -1;
    final cupRound = round >= 0 ? round : null;
    final pairs = cupRound != null ? cupFixtures(cupRound) : daysToMatch == 0 ? _currentFixtures : null;
    if (pairs != null) {
      final fixture = _ownFixture(pairs, cupRound);
      if (fixture != null) {
        final knockAbsence = _eventEffects.missNext;
        final injured = knockAbsence || injuryDaysRemaining > 0;
        final role = injured ? MatchRole.injured : lineupRole(club, draw: true);
        final coachStart = !injured && _eventEffects.coach;
        _eventEffects.missNext = false;
        if (coachStart) _eventEffects.coach = false;
        _fixture = MatchFixture(fixture.opponent, role, isHome: fixture.isHome, cupRound: cupRound,
          coachStart: coachStart, knockAbsence: knockAbsence);
        return finishInjuredFixture() ? ScheduleStep.matchResult : ScheduleStep.match;
      }
      _finishRound(pairs, cupRound);
      if (cupRound == null) {
        _assessMarketValue();
        if (finished) {
          _settleTransferOffers();
          return ScheduleStep.day;
        }
        if (injuryDaysRemaining > 0) _recover();
        _day++;
        return ScheduleStep.day;
      }
    }
    if (injuryDaysRemaining > 0) {
      _recover();
      _day++;
      return ScheduleStep.day;
    }
    final intensity = balance.training[_intensityCode]!;
    final lightBonus = _intensityCode == 'light' && _hasSkill('lightRecovery')
      ? balance.traits.skills['lightRecovery']!.lightRecoveryBonus : 0.0;
    _changeFatigue(intensity.fatigue - lightBonus);
    if (_rollInjury()) {
      _day++;
      return ScheduleStep.injury;
    }
    if (_chooseCareerEvent() case final event?) {
      _beginFormEvent(event.kind, event.subject);
      return ScheduleStep.formEvent;
    }
    if (intensity.prizes.isNotEmpty && Ability.values.any((key) => ability(key) < balance.maxAbility) &&
        _random.nextDouble() < balance.trainingEventChance) {
      _pendingTraining = intensity;
      _trainingChoices = _chooseTrainingOptions(preferred: [_trainingRun?.code]);
      _riskyTraining = null;
      if (_random.nextDouble() < balance.riskTrainingChance) {
        final focusCodes = trainingChoices.where(canTrainFocus).toList();
        _riskyTraining = _choose(focusCodes, _random);
      }
      return ScheduleStep.training;
    }
    _day++;
    return ScheduleStep.day;
  }

  void rollFormEvent() {
    if (!_formEventPending) throw StateError('The form roulette is unavailable.');
    final roll = _random.nextInt(100) + 1;
    _formRoll = roll;
    _formEventPending = false;
    _dayResolved = !_formKind.isDailyCondition;
    _applyFormRoll(roll);
  }

  bool canTrainFocus(String code) =>
      balance.trainingFocus[code]?.abilities.any((key) => ability(key) < balance.maxAbility) ?? false;

  List<String> _chooseTrainingOptions({Iterable<String?> preferred = const [], bool camp = false}) {
    final keys = balance.trainingFocus.keys.toList()..shuffle(_random);
    bool eligible(String code) => camp || canTrainFocus(code);
    final first = preferred.whereType<String>().where((code) => keys.contains(code) && eligible(code)).toSet();
    final choices = [
      ...first,
      ...keys.where((code) => eligible(code) && !first.contains(code)),
      ...keys.where((code) => !eligible(code)),
    ].take(balance.trainingChoiceCount).toList()..shuffle(_random);
    return List.unmodifiable(choices);
  }

  void prepareCampChoices() {
    if (finished && !retired && _camp == null && !this.agingOffseason) {
      _campChoices ??= _chooseTrainingOptions(camp: true);
    }
  }

  TrainingResult rollTraining(String code, {bool risky = false}) {
    final intensity = _pendingTraining;
    if (intensity == null || !trainingChoices.contains(code) || !canTrainFocus(code) || risky != (_riskyTraining == code)) {
      throw StateError('The training option is unavailable.');
    }
    final focus = balance.trainingFocus[code]!;
    final decline = this.trainingDeclineChance;
    final fromAge = !risky && decline > 0 && _random.nextDouble() < decline;
    final prize = fromAge ? balance.aging.trainingLoss : risky
        ? _drawWeighted(balance.riskTrainingPrizes, (prize) => prize.weight, _random)
        : intensity.draw(_random);
    final changes = [..._applyTrainingPoints(focus, prize.gain)];
    final previous = _trainingRun;
    final count = previous?.code == code ? previous!.count + 1 : 1;
    _trainingRun = risky ? null : (code: code, count: count);
    final skills = balance.traits.skills;
    final skill = risky || prize.gain <= 0 ? null :
      _hasSkill('trainingFan') && count >= skills['trainingFan']!.streak ? skills['trainingFan'] :
      _hasSkill('practice') && _random.nextDouble() < skills['practice']!.trainingChance ? skills['practice'] : null;
    String? skillNote;
    final skillGain = skill == null ? 0 : (skill.trainingGain * this._ageGrowthPercent(age) / 100).round();
    if (skill != null && skillGain > 0) {
      for (final key in focus.abilities) {
        final before = ability(key);
        final after = min(balance.maxAbility, before + skillGain);
        if (after == before) continue;
        _abilities[key] = after;
        final index = changes.indexWhere((change) => change.ability == key);
        if (index == -1) {
          changes.add(TrainingChange(key, before, after));
        } else {
          changes[index] = TrainingChange(key, changes[index].before, after);
        }
        skillNote = skill.label;
        break;
      }
    }
    _pendingTraining = null;
    _trainingChoices = null;
    _riskyTraining = null;
    _dayResolved = true;
    final note = risky ? ' · 高強度メニュー' : fromAge ? ' · 加齢による減少' : '';
    return TrainingResult(intensity, focus.label + note,
      List.unmodifiable(changes), prize.style, skillNote: skillNote);
  }

  CampResult rollCamp(String? code) {
    final focus = balance.trainingFocus[code];
    final aging = this.agingOffseason;
    final validChoice = aging ? code == null : focus != null && (_campChoices == null || campChoices.contains(code));
    if (!finished || retired || _camp != null || !validChoice) {
      throw StateError('The offseason camp is unavailable.');
    }
    final prizes = aging ? balance.aging.offseasonPrizes : balance.campPrizes;
    final rolls = List.generate(balance.campRollCount, (_) {
      final prize = _drawWeighted(prizes, (prize) => prize.weight, _random);
      return CampRound(prize.style, _applyTrainingPoints(focus, prize.gain));
    });
    final bonus = <TrainingChange>[];
    if (_hasSkill('campGenius')) {
      final direction = aging ? -1 : 1;
      final selected = rolls.reduce((best, roll) =>
        direction * roll.total > direction * best.total ? roll : best);
      for (final change in selected.changes) {
        final before = ability(change.ability);
        final gain = max<int>(0, aging ? -change.gain : change.gain);
        final after = min(balance.maxAbility, before + gain);
        if (after == before) continue;
        _abilities[change.ability] = after;
        bonus.add(TrainingChange(change.ability, before, after));
      }
    }
    return _camp = CampResult(code, List.unmodifiable(rolls), bonus: List.unmodifiable(bonus));
  }

  List<TrainingChange> _applyTrainingPoints(TrainingFocus? focus, int points) {
    final changes = _trainingChanges(focus, this.growthPoints(points));
    for (final change in changes) {
      _abilities[change.ability] = change.after;
    }
    return List.unmodifiable(changes);
  }

  List<TrainingChange> _trainingChanges(TrainingFocus? focus, int points) {
    final emphasis = focus?.abilities ?? const <Ability>[];
    final sign = points.sign;
    final magnitude = points.abs();
    int room(Ability key) => sign > 0 ? balance.maxAbility - ability(key) : ability(key);
    final eligible = Ability.values.where((key) => room(key) > 0).toList();
    final count = [eligible.length, magnitude, 4, max(emphasis.length, magnitude - 2)].reduce(min);
    final chosen = emphasis.where(eligible.contains).take(count).toList();
    final other = eligible.where((key) => !chosen.contains(key)).toList();
    while (chosen.length < count) {
      chosen.add(other.removeAt(_random.nextInt(other.length)));
    }
    final units = {for (final key in chosen) key: 1};
    final primary = emphasis.isEmpty ? null : emphasis.first;
    int weight(Ability key) => key == primary ? 8 : emphasis.contains(key) ? 4 : 1;
    for (var point = count; point < magnitude; point++) {
      final open = chosen.where((key) => units[key]! < room(key)).toList();
      if (open.isEmpty) break;
      final target = _drawWeighted(open, weight, _random);
      units[target] = units[target]! + 1;
    }
    final changes = [
      for (final key in chosen) TrainingChange(key, ability(key), ability(key) + sign * units[key]!),
    ];
    return changes..sort((a, b) {
      final byGain = a.gain.abs().compareTo(b.gain.abs());
      return byGain == 0 ? b.ability.name.compareTo(a.ability.name) : byGain;
    });
  }

  void advanceDay() {
    if (!_dayResolved || finished) throw StateError('The next day is unavailable.');
    _day++;
    _dayResolved = false;
    _formRoll = null;
  }

  void _changeFatigue(double change) => _fatigue = (_fatigue + change).clamp(0, 100).toDouble();
  void _recover() => _changeFatigue(balance.recoveryFatigue);

  bool _rollInjury() {
    if (_random.nextDouble() >= injuryChance) return false;
    _returnDay = _day + balance.rollInjuryDays(_random) + 1;
    _injuryLabel = '練習中のケガ';
    return true;
  }

  bool finishInjuredFixture() {
    if (_fixture?.role != MatchRole.injured || _dayResolved || _match != null) return false;
    startFixture(simulated: true);
    return true;
  }

  MatchResult? startFixture({bool simulated = false}) {
    final fixture = _fixture;
    if (fixture == null) throw StateError('There is no fixture to start.');
    final fatigueBand = _fatigue <= 35 ? 0 : _fatigue <= 65 ? 1 : 2;
    final planned = switch (fixture.role) {
      MatchRole.starter => [90, 75, 60][fatigueBand],
      MatchRole.substitute => [30, 25, 20][fatigueBand],
      MatchRole.unused || MatchRole.injured => 0,
    };
    final entry = fixture.role == MatchRole.substitute ? 90 - planned : 0;
    final injury = _planMatchInjury(entry, planned);
    final minutes = injury == null ? planned : injury.minute - entry;
    final effective = _effectiveAbilities;
    final match = _MatchSession(
      balance: balance,
      random: _random,
      week: week,
      club: club,
      opponent: fixture.opponent,
      backgroundStrengthInfluence: balance.backgroundStrengthFor(leagueCode),
      minutes: minutes,
      role: fixture.role,
      cupRound: fixture.cupRound,
      isHome: fixture.isHome,
      entry: entry,
      playerSlot: _rivalSlot(club),
      fatigue: _fatigue,
      hotStreak: isOnHotStreak,
      chancesLost: _eventEffects.slump > 0 ? _slumpCondition.chancesLost : 0,
      partner: _eventEffects.partner,
      coachStart: fixture.coachStart,
      knockAbsence: fixture.knockAbsence,
      injury: injury,
      hadHotStreak: isOnHotStreak,
      equipped: {for (final slot in _skillSlots) if (slot.code != null) slot.code!},
      crowded: _lastMatchDay != null && absoluteDay - _lastMatchDay! <= 4,
      pacePenalty: (effective[Ability.speed]! - ability(Ability.speed)) / 2,
      player: SquadPlayer(position.code, name, values: Map.unmodifiable(effective), isUser: true),
      homeSquad: _squads[club]!,
      awaySquad: _squads[fixture.opponent]!,
    );
    _fixture = null;
    _match = match;
    if (simulated) {
      while (!match.finished) {
        match.playSimulatedMoment();
      }
    }
    return _finishMatchIfReady(match);
  }

  List<MatchRoll> rollMatchAction(Skill skill) {
    final match = _match;
    if (match == null || _pendingMatchAction != null) throw StateError('No play is available to roll.');
    final rolls = match.rollAction(skill);
    _pendingMatchAction = (skill: skill, rolls: rolls);
    return rolls;
  }

  String get pendingMatchCommentary {
    final action = _pendingMatchAction!;
    return _match!.actionCommentary(action.skill, action.rolls);
  }

  MatchResult? finishMatchAction() {
    final match = _match;
    final action = _pendingMatchAction;
    if (match == null || action == null) throw StateError('No play is available to resolve.');
    _pendingMatchAction = null;
    match.applyAction(action.skill, action.rolls);
    return _finishMatchIfReady(match);
  }

  MatchResult? _finishMatchIfReady(_MatchSession match) {
    if (!match.finished) return null;
    final rating = match.rollRating();
    final result = match.result(rating: rating, hotStreakContinues: _settleHotStreak(match.minutes),
      eventNotes: _settleMatchEvents(match, rating));
    final cupRound = result.cupRound;
    _finishRound(cupRound == null ? _currentFixtures : cupFixtures(cupRound), cupRound, result, match);
    if (result.minutes > 0) {
      final skillScale = match.equipped.fold<double>(1, (scale, code) => scale * balance.traits.skills[code]!.matchFatigue);
      _changeFatigue(balance.matchFatigue * match.minutes / 90 * (innate?.matchFatigue ?? 1) * skillScale);
    } else if (result.role == MatchRole.injured) {
      _recover();
    }
    _results.add(result);
    if (result.minutes > 0) {
      _lastMatchDay = absoluteDay;
      if (!_seasonalSkillUsed && _unlearnedSkills.any((code) => balance.traits.skills[code]!.rarity != 'legend') &&
          _random.nextDouble() < balance.traits.seasonMatchChance) _matchSkillPending = true;
    }
    _matchHotEventPending = !match.hadHotStreak && rating != null && rating >= balance.hotStreak.ratingMin &&
        _random.nextDouble() < balance.hotStreak.eventChance;
    if (cupRound == null) _assessMarketValue();
    if (result.rating case final rating?) {
      _formRatings.add(rating);
      if (_formRatings.length > 3) _formRatings.removeAt(0);
    }
    _settleTransferOffers();
    _match = null;
    _dayResolved = true;
    return result;
  }

  bool takeMatchHotEvent() {
    final injury = latestResult?.injury;
    if (!_matchHotEventPending || (injury != null && injury.label == null)) return false;
    _matchHotEventPending = false;
    _beginFormEvent(CareerEventKind.hot);
    return true;
  }

  bool? _settleHotStreak(int minutes) {
    final appearances = _hotStreakAppearances;
    if (minutes == 0 || appearances == null) return null;
    final played = appearances + 1;
    final settings = balance.hotStreak;
    final continues = played < settings.guaranteedMatches || _random.nextDouble() < settings.continueChance;
    _hotStreakAppearances = continues ? played : null;
    return continues;
  }

  void _finishRound(List<LeaguePairing> pairs, int? cupRound, [MatchResult? result, _MatchSession? playedMatch]) {
    final cupScores = <CupResult>[];
    for (final pair in pairs) {
      final int home;
      final int away;
      List<int>? pk;
      if (pair.club == club || pair.opponent == club) {
        final played = result!;
        final ownHome = pair.club == club;
        home = ownHome ? played.homeGoals : played.awayGoals;
        away = ownHome ? played.awayGoals : played.homeGoals;
        pk = ownHome ? played.pk : played.pk?.reversed.toList();
        if (cupRound == null) _recordLeaguePerformances(playedMatch!, played.rating);
      } else {
        final match = _MatchSession(
          balance: balance, random: _random, week: week, club: pair.club, opponent: pair.opponent,
          backgroundStrengthInfluence: balance.backgroundStrengthFor(leagueForClub(pair.club)),
          homeSquad: _squads[pair.club]!, awaySquad: _squads[pair.opponent]!,
        );
        home = match.homeGoals;
        away = match.awayGoals;
        if (cupRound != null && home == away) pk = _shootout(_random);
        if (cupRound == null) _recordLeaguePerformances(match);
      }
      if (cupRound == null) {
        _leagueResults.add(LeagueResult(week, pair.club, pair.opponent, home, away));
      } else {
        cupScores.add(CupResult(week, pair.club, pair.opponent, home, away, pk));
      }
    }
    if (cupRound == null) {
      _completedRounds++;
      if (hasWorld) {
        _syncOtherLeagues();
        _settleLeagueMovement();
      }
    } else {
      _cupRounds.add(cupScores);
    }
  }

  void _syncOtherLeagues() {
    for (final (league, division) in competitions) {
      if (league == leagueCode && division == tier) continue;
      final schedule = _scheduleFor(division, league);
      final other = _worldLeagueResults.putIfAbsent('$league-$division', () => []);
      final matchesPerRound = schedule.first.length;
      final count = finished ? schedule.length : min(schedule.length, _completedRounds);
      for (var round = other.length ~/ matchesPerRound; round < count; round++) {
        for (final pair in schedule[round]) {
          final match = _MatchSession(balance: balance, random: _random, week: round + 1,
            backgroundStrengthInfluence: balance.backgroundStrengthFor(league),
            club: pair.club, opponent: pair.opponent, homeSquad: _squads[pair.club]!, awaySquad: _squads[pair.opponent]!);
          other.add(LeagueResult(round + 1, pair.club, pair.opponent, match.homeGoals, match.awayGoals));
          _recordLeaguePerformances(match);
        }
      }
    }
  }

  void _settleLeagueMovement() {
    if (!hasWorld || !finished || _leagueMovement != null) return;
    final first = standingsFor(1, 'japan').map((row) => row.club).toList();
    final second = standingsFor(2, 'japan').map((row) => row.club).toList();
    LeagueResult playoff(String club, String opponent) {
      final week = scheduledRoundsFor(2, 'japan') + 1;
      final match = _MatchSession(balance: balance, random: _random, week: week,
        backgroundStrengthInfluence: balance.backgroundStrengthFor('japan'),
        club: club, opponent: opponent, homeSquad: _squads[club]!, awaySquad: _squads[opponent]!, playoff: true);
      return LeagueResult(week, club, opponent, match.homeGoals, match.awayGoals);
    }
    final firstSemi = playoff(second[2], second[5]);
    final secondSemi = playoff(second[3], second[4]);
    final finalists = [LeagueMovement.playoffWinner(firstSemi), LeagueMovement.playoffWinner(secondSemi)]
      ..sort((first, secondClub) => second.indexOf(first).compareTo(second.indexOf(secondClub)));
    final finalMatch = playoff(finalists[0], finalists[1]);
    _leagueMovement = LeagueMovement(
      [...second.take(2), LeagueMovement.playoffWinner(finalMatch)],
      first.sublist(first.length - 3), [firstSemi, secondSemi, finalMatch]);
  }

  List<LeagueResult> _resultsFor(int division, [String? league]) {
    final code = league ?? leagueCode;
    if (code == leagueCode && division == tier) return _leagueResults;
    return _worldLeagueResults['$code-$division'] ?? const [];
  }

  List<LeagueStanding> get standings => standingsFor(tier);

  List<LeagueStanding> standingsFor(int division, [String? league]) {
    final rows = {for (final club in divisionClubs(division, league)) club: LeagueStanding(club)};
    final order = rows.keys.toList();
    for (final result in _resultsFor(division, league)) {
      rows[result.club]!._record(result);
      rows[result.opponent]!._record(result);
    }
    return rows.values.toList()..sort((a, b) {
      final points = b.points.compareTo(a.points);
      if (points != 0) return points;
      final difference = b.goalDifference.compareTo(a.goalDifference);
      if (difference != 0) return difference;
      final goals = b.scored.compareTo(a.scored);
      return goals != 0 ? goals : order.indexOf(a.club).compareTo(order.indexOf(b.club));
    });
  }

  List<LeagueResult> clubResults(String club) => _resultsFor(clubTier(club), leagueForClub(club)).where((result) => result.includes(club)).toList();

  String? nextLeagueOpponent(String club) {
    final league = leagueForClub(club);
    final tier = clubTier(club);
    for (final round in _scheduleFor(tier, league).skip(completedRoundsFor(tier, league))) {
      for (final match in round) {
        if (match.club == club) return match.opponent;
        if (match.opponent == club) return match.club;
      }
    }
    return null;
  }

  LeaguePlayerStats leaguePlayerStats(SquadPlayer player) => _leaguePlayerStats[_leaguePlayerKey(player)] ?? emptyLeaguePlayerStats;

  void _addLeaguePerformance(String key, int goals, int assists, double rating) {
    final stats = _leaguePlayerStats[key] ?? emptyLeaguePlayerStats;
    _leaguePlayerStats[key] = (played: stats.played + 1, goals: stats.goals + goals, assists: stats.assists + assists,
      ratingTenths: stats.ratingTenths + (rating * 10).round());
  }

  void _recordLeaguePerformances(_MatchSession match, [double? playerRating]) {
    void record(SquadPlayer player, int minutes, int against, bool won) {
      final contribution = match._contribution(player);
      _addLeaguePerformance(_leaguePlayerKey(player), contribution[0], contribution[1], match._performanceRating(player, minutes, against, won: won));
    }

    final homeWon = match.homeGoals > match.awayGoals;
    final awayWon = match.awayGoals > match.homeGoals;
    if (match.homeStints.isNotEmpty) {
      for (final own in [true, false]) {
        for (final stint in own ? match.homeStints : match.awayStints) {
          if (stint.slot != -1 && stint.minutes > 0) {
            record(match._pitchPlayer(own, stint.slot), stint.minutes, stint.conceded, own ? homeWon : awayWon);
          }
        }
      }
      if (playerRating != null) _addLeaguePerformance('_career', match.player.goals, match.player.assists, playerRating);
      return;
    }
    final slot = match.minutes > 0 ? match.playerSlot : null;
    for (final (index, player) in match.home.indexed) {
      final minutes = index == slot ? 90 - match.minutes : 90;
      final against = index == slot ? match.awayGoals - match.concededOnPitch : match.awayGoals;
      if (minutes > 0) record(player, minutes, against, homeWon);
    }
    for (final player in match.away) {
      record(player, 90, match.homeGoals, awayWon);
    }
    if (playerRating != null) _addLeaguePerformance('_career', match.player.goals, match.player.assists, playerRating);
  }

  int get startersCount => _formation.length;

  List<SquadPlayer> clubRoster(String club) {
    final players = [..._squads[club]!];
    if (club == this.club) {
      final player = SquadPlayer(position.code, name, values: Map.unmodifiable(_abilities),
        isUser: true, goals: goals, assists: assists);
      if ((_fixture?.role ?? lineupRole(club)) == MatchRole.starter) {
        final slot = _rivalSlot(club);
        final displaced = players[slot];
        players[slot] = player;
        players.insert(startersCount, displaced);
      } else {
        players.insert(startersCount, player);
      }
    }
    return players;
  }

  ({int attack, int defense}) clubRatings(List<SquadPlayer> roster) {
    final ratings = _teamRatings(roster.take(startersCount).toList());
    return (attack: ratings.attack.round(), defense: ratings.defense.round());
  }
}
