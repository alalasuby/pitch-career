part of 'career.dart';

class InnateTrait {
  InnateTrait(Map<String, dynamic> json)
    : label = json['label'] as String,
      hint = json['hint'] as String,
      weight = json['weight'] as int,
      starter = json['starter'] == true,
      unlockable = json['unlockable'] == true,
      initialAbilityBonus = json['initialAbilityBonus'] as int? ?? 0,
      youngThrough = json['youngThrough'] as int? ?? 0,
      matureFrom = json['matureFrom'] as int? ?? 999,
      growth = (json['growth'] as num?)?.toDouble() ?? 1,
      injury = (json['injury'] as num?)?.toDouble() ?? 1,
      matchFatigue = (json['matchFatigue'] as num?)?.toDouble() ?? 1,
      declineFrom = json['declineFrom'] as int?;

  final String label;
  final String hint;
  final int weight;
  final bool starter, unlockable;
  final int initialAbilityBonus;
  final int youngThrough;
  final int matureFrom;
  final double growth;
  final double injury;
  final double matchFatigue;
  final int? declineFrom;
}

class EquipSkill {
  EquipSkill(Map<String, dynamic> json)
    : label = json['label'] as String,
      hint = json['hint'] as String,
      ability = json['ability'] == null ? null : Ability.values.byName(json['ability'] as String),
      bonus = json['bonus'] as int? ?? 0,
      rarity = json['rarity'] as String,
      scene = json['scene'] as String?,
      followUp = json['followUp'] == true,
      exclusiveGroup = json['exclusiveGroup'] as String?,
      chance = (json['chance'] as num?)?.toDouble() ?? 1,
      stopChance = (json['stopChance'] as num?)?.toDouble() ?? 0,
      fromMinute = json['fromMinute'] as int?,
      yellowRisk = (json['yellowRisk'] as num?)?.toDouble() ?? 1,
      opponentYellowRisk = (json['opponentYellowRisk'] as num?)?.toDouble() ?? 1,
      secondYellowRisk = (json['secondYellowRisk'] as num?)?.toDouble() ?? 1,
      defenseBonus = json['defenseBonus'] as int? ?? 0,
      defenseAction = json['defenseAction'] as String?,
      matchFatigue = (json['matchFatigue'] as num?)?.toDouble() ?? 1,
      lightRecoveryBonus = (json['lightRecoveryBonus'] as num?)?.toDouble() ?? 0,
      lightInjuryRelief = json['lightInjuryRelief'] as int? ?? 0,
      slumpRelief = json['slumpRelief'] as int? ?? 0,
      fatigueRelief = (json['fatigueRelief'] as num?)?.toDouble() ?? 0,
      trainingChance = (json['trainingChance'] as num?)?.toDouble() ?? 0,
      trainingGain = json['trainingGain'] as int? ?? 0,
      streak = json['streak'] as int? ?? 0,
      rehabDays = json['rehabDays'] as int?,
      fatigueRisk = (json['fatigueRisk'] as num?)?.toDouble() ?? 1,
      matchRisk = (json['matchRisk'] as num?)?.toDouble() ?? 1;

  final String label;
  final String hint;
  final Ability? ability;
  final int bonus;
  final String rarity;
  final String? scene;
  final bool followUp;
  final String? exclusiveGroup;
  final double chance;
  final double stopChance;
  final int? fromMinute;
  final double yellowRisk, opponentYellowRisk, secondYellowRisk;
  final int defenseBonus;
  final String? defenseAction;
  final double matchFatigue, lightRecoveryBonus;
  final int lightInjuryRelief, slumpRelief;
  final double fatigueRelief;
  final double trainingChance;
  final int trainingGain;
  final int streak;
  final int? rehabDays;
  final double fatigueRisk;
  final double matchRisk;
}

class TraitSettings {
  TraitSettings(Map<String, dynamic> json)
    : innate = (json['innate'] as Map<String, dynamic>).map((key, value) => MapEntry(key, InnateTrait(value))),
      skills = (json['skills'] as Map<String, dynamic>).map((key, value) => MapEntry(key, EquipSkill(value))),
      drawWeights = Map<String, int>.from(json['skillDraw']['ordinaryWeights'] as Map),
      legendChance = (json['skillDraw']['legendChance'] as num).toDouble(),
      seasonMatchChance = (json['skillDraw']['seasonMatchChance'] as num).toDouble(),
      slots = json['slots'] as int,
      yearDays = json['yearDays'] as int,
      retirementUnlockAge = json['retirementUnlockAge'] as int,
      retirementBonusAge = json['retirementBonusAge'] as int;

  final Map<String, InnateTrait> innate;
  final Map<String, EquipSkill> skills;
  final Map<String, int> drawWeights;
  final double legendChance;
  final double seasonMatchChance;
  final int slots;
  final int yearDays;
  final int retirementUnlockAge;
  final int retirementBonusAge;
}

class ConditionRule {
  ConditionRule(Map<String, dynamic> json)
    : label = json['label'] as String,
      days = json['days'] as int? ?? 0,
      matches = json['matches'] as int? ?? 0,
      extraDays = json['extraDays'] as int? ?? 0,
      extendDays = json['extendDays'] as int? ?? 0,
      extendMatches = json['extendMatches'] as int? ?? 0,
      checkAfter = json['checkAfter'] as int? ?? 0,
      chancesLost = json['chancesLost'] as int? ?? 0,
      injuryMultiplier = (json['injuryMultiplier'] as num?)?.toDouble() ?? 1,
      stats = ((json['stats'] as Map<String, dynamic>?) ?? const {}).map(
        (key, value) => MapEntry(Ability.values.byName(key), value as int));

  final String label;
  final int days, matches, extraDays, extendDays, extendMatches, checkAfter, chancesLost;
  final double injuryMultiplier;
  final Map<Ability, int> stats;
}

class MentalMatchSettings {
  MentalMatchSettings(Map<String, dynamic> json)
    : selectionScale = json['selectionScale'] as int,
      selectionMin = (json['selectionMin'] as num).toDouble(),
      selectionMax = (json['selectionMax'] as num).toDouble(),
      pressureMinute = json['pressureMinute'] as int,
      pressureScale = json['pressureScale'] as int,
      pressureLimit = json['pressureLimit'] as int;

  final int selectionScale, pressureMinute, pressureScale, pressureLimit;
  final double selectionMin, selectionMax;
}

class MatchInjurySettings {
  MatchInjurySettings(Map<String, dynamic> json)
    : min = (json['min'] as num).toDouble(),
      max = (json['max'] as num).toDouble(),
      serious = (json['serious'] as num).toDouble(),
      permanentFrom = json['permanentFrom'] as int,
      ordinary = _diagnoses(json['ordinary'] as List),
      severe = _diagnoses(json['severe'] as List);

  final double min;
  final double max;
  final double serious;
  final int permanentFrom;
  final List<({String label, int through, int days, bool light})> ordinary;
  final List<({String label, int through, int days, bool light})> severe;

  static List<({String label, int through, int days, bool light})> _diagnoses(List data) => [
    for (final row in data) (
      label: row['label'] as String, through: row['through'] as int, days: row['days'] as int, light: row['light'] == true,
    ),
  ];
}

class MatchInjury {
  MatchInjury(this.minute, this.serious);

  final int minute;
  final bool serious;
  int? roll;
  String? label;
  int? days;
  bool permanentLoss = false;

  String get description => label == null ? '${minute}分 負傷交代 · 診断待ち' :
    '${minute}分 負傷交代 · $label · 復帰まで${days}日${permanentLoss ? ' · スピード −3（永続）' : ''}';

  List<Object?> toSave() => [minute, serious, roll, label, days, permanentLoss];

  static MatchInjury? restore(List? values) {
    if (values == null) return null;
    return MatchInjury(values[0] as int, values[1] == true)
      ..roll = values[2] as int?
      ..label = values[3] as String?
      ..days = values[4] as int?
      ..permanentLoss = values[5] == true;
  }
}

typedef SkillSlot = ({String? code, int unlockDay});

class SkillDraw {
  SkillDraw(this.source, {this.cards, this.rerolled = false, Iterable<String> selected = const []})
      : _selected = selected.toList();

  final String source;
  List<String>? cards;
  bool rerolled;
  final List<String> _selected;
  List<String> get selected => List.unmodifiable(_selected);

  List<Object?> toSave() => [source, cards, rerolled, _selected];

  static SkillDraw? restore(List? row) => row == null ? null :
    SkillDraw(row[0] as String, cards: (row[1] as List?)?.cast<String>(), rerolled: row[2] == true,
      selected: row.length > 3 ? (row[3] as List).cast<String>() : const []);
}

const _legacySkills = ['passer', 'scorer', 'dribbler', 'stretch', 'flexible'];

extension CareerTraits on Career {
  InnateTrait? get innate => balance.traits.innate[_innateCode];
  Set<String> get unlockedTalents => Set.unmodifiable(_unlockedTalents);
  List<String> get selectableTalents => [
    for (final entry in balance.traits.innate.entries)
      if (entry.value.starter || _unlockedTalents.contains(entry.key)) entry.key,
  ];
  List<String> get _unclaimedTalents => [
    for (final entry in balance.traits.innate.entries)
      if (entry.value.unlockable && !_unlockedTalents.contains(entry.key)) entry.key,
  ];
  List<InnateTrait> get retiredTalents => _retiredTalentCodes.map((code) => balance.traits.innate[code]!).toList();
  bool get hasRetirementTalents => _unclaimedTalents.isNotEmpty;
  int get retirementChoiceCount {
    final settings = balance.traits;
    if (age < settings.retirementUnlockAge) return 0;
    final available = _skillDraw?.source == 'retirement' ? _skillDraw!.cards?.length : null;
    return min(age >= settings.retirementBonusAge ? 2 : 1, available ?? _unclaimedTalents.length);
  }
  int get _declineFrom => innate?.declineFrom ?? balance.aging.declineFrom;
  bool get agingOffseason => age >= _declineFrom;
  double get trainingDeclineChance {
    if (!agingOffseason) return 0;
    final settings = balance.aging;
    return min(settings.maximumTrainingLossChance,
        settings.trainingLossChance + (age - _declineFrom) * settings.trainingLossChancePerYear);
  }
  List<SkillSlot> get skillSlots => List.unmodifiable(_skillSlots);
  Set<String> get learnedSkills => Set.unmodifiable(_learnedSkills);
  SkillDraw? get skillDraw => _skillDraw;
  bool get matchSkillPending => _matchSkillPending;
  bool get canDrawOffseasonSkill => _lastSkillSeason != season && _unlearnedSkills.isNotEmpty;
  int get absoluteDay => (season - 1) * balance.traits.yearDays + _day;
  Iterable<EquipSkill> get _equipped => _skillSlots.map((slot) => balance.traits.skills[slot.code]).whereType<EquipSkill>();
  bool _hasSkill(String code) => _skillSlots.any((slot) => slot.code == code);
  List<String> get _unlearnedSkills => balance.traits.skills.keys.where((code) => !_learnedSkills.contains(code)).toList();
  bool _conditionActive(String code) => (_conditions[code] ?? 0) > absoluteDay;

  bool selectInnate(String code) {
    if (_innateCode != null || !selectableTalents.contains(code)) return false;
    _innateCode = code;
    final bonus = balance.traits.innate[code]!.initialAbilityBonus;
    if (bonus != 0) {
      for (final ability in Ability.values) {
        _youthBase[ability] = (_youthBase[ability] ?? balance.baseAbility(ability)) + bonus;
      }
    }
    return true;
  }

  void beginSkillDraw(String source) {
    _skillDraw ??= SkillDraw(source);
  }

  bool revealSkillDraw({bool reroll = false}) {
    final draw = _skillDraw;
    if (draw == null || (reroll ? draw.cards == null || draw.rerolled || draw._selected.isNotEmpty : draw.cards != null)) {
      return false;
    }
    final cards = <String>[];
    final settings = balance.traits;
    if (draw.source == 'retirement') {
      final pool = _unclaimedTalents;
      while (cards.length < 3 && pool.isNotEmpty) {
        final item = _drawWeighted(pool, (code) => settings.innate[code]!.weight, _random);
        cards.add(item);
        pool.remove(item);
      }
    } else {
      final pool = _unlearnedSkills;
      void pull(String rarity) {
        final available = pool.where((code) => settings.skills[code]!.rarity == rarity).toList();
        if (available.isEmpty) return;
        final code = _choose(available, _random);
        cards.add(code);
        pool.remove(code);
      }
      if (_random.nextDouble() < settings.legendChance) pull('legend');
      if (draw.source == 'seasonal') pull('rare');
      while (cards.length < 3) {
        final weights = settings.drawWeights.entries.where((entry) =>
          pool.any((code) => settings.skills[code]!.rarity == entry.key)).toList();
        if (weights.isEmpty) break;
        pull(_drawWeighted(weights, (entry) => entry.value, _random).key);
      }
      cards.shuffle(_random);
    }
    draw.cards = List.unmodifiable(cards);
    draw.rerolled = reroll;
    return true;
  }

  bool selectSkillDraw(String? code) {
    final draw = _skillDraw;
    final cards = draw?.cards;
    if (draw == null || cards == null || (cards.isEmpty ? code != null : !cards.contains(code))) return false;
    if (draw.source == 'retirement') {
      if (draw._selected.contains(code)) return false;
      if (code != null) draw._selected.add(code);
      if (draw._selected.length < retirementChoiceCount) return true;
      _skillDraw = null;
      _retiredTalentCodes.addAll(draw._selected);
      _unlockedTalents.addAll(draw._selected);
      return true;
    }
    _skillDraw = null;
    if (code != null) {
      _learnedSkills.add(code);
      if (draw.source == 'debut') _skillSlots[0] = (code: code, unlockDay: absoluteDay + balance.traits.yearDays);
    }
    if (draw.source == 'offseason') _lastSkillSeason = season;
    return true;
  }

  bool takeMatchSkillDraw() {
    if (!_matchSkillPending || _skillDraw != null) return false;
    _matchSkillPending = false;
    _seasonalSkillUsed = true;
    beginSkillDraw('seasonal');
    return true;
  }

  bool canEquipSkill(int index, String code) {
    if (!_learnedSkills.contains(code)) return false;
    final group = balance.traits.skills[code]!.exclusiveGroup;
    return !_skillSlots.indexed.any((entry) {
      final (other, slot) = entry;
      final equipped = balance.traits.skills[slot.code];
      return other != index && (slot.code == code || (group != null && equipped?.exclusiveGroup == group));
    });
  }

  int _ageGrowthPercent(int age) {
    final settings = balance.aging;
    final years = max(0, age - settings.slowGrowthFrom + 1);
    return max(settings.minimumGrowthPercent, 100 - years * settings.yearlyGrowthLoss);
  }

  int growthPoints(int points, {int? atAge}) {
    if (points <= 0) return points;
    final growthAge = atAge ?? age;
    final trait = innate;
    final multiplier = trait != null && (growthAge <= trait.youngThrough || growthAge >= trait.matureFrom) ? trait.growth : 1;
    return (points * multiplier * _ageGrowthPercent(growthAge) / 100).round();
  }

  bool equipSkill(int index, String? code) {
    if (_position == null || retired || index < 0 || index >= _skillSlots.length) return false;
    final slot = _skillSlots[index];
    if (slot.unlockDay > absoluteDay || slot.code == code) return false;
    if (code != null && !canEquipSkill(index, code)) return false;
    _skillSlots[index] = (code: code, unlockDay: absoluteDay + balance.traits.yearDays);
    return true;
  }

  ConditionRule get _slumpCondition => balance.conditions[_eventEffects.severeSlump ? 'severeSlump' : 'slump']!;
  ConditionRule get _foodCondition => balance.conditions[_severeFood ? 'severeFood' : 'overeating']!;

  List<String> get temporaryTraits => [
    if (isOnHotStreak) '絶好調 · 集中力＋6% · 出場した試合で継続判定',
    if (_eventEffects.slump > 0) '${_slumpCondition.label} · あと${_eventEffects.slump}出場'
    else if (_eventEffects.slumpRecovery) '不調 · 回復判定待ち',
    if (injuryDaysRemaining > 0) '${injuryLabel ?? 'ケガ'} · 復帰まで${injuryDaysRemaining}日'
    else ...[
      if (_conditionActive('fragile')) 'ケガしがち · 軽・中傷率${balance.conditions['fragile']!.injuryMultiplier}倍 · 残り${_conditions['fragile']! - absoluteDay}日',
      if (_conditionActive('rehab')) '復帰直後 · 残り${_conditions['rehab']! - absoluteDay}日',
    ],
    if (_conditionActive('overeating')) '${_foodCondition.label} · 残り${_conditions['overeating']! - absoluteDay}日／栄養指導で解消',
  ];

  Map<Ability, int> get abilityModifiers {
    final rules = [
      if (isOnHotStreak) balance.conditions['hot']!,
      if (_eventEffects.slump > 0) _slumpCondition,
      if (injuryDaysRemaining == 0 && _conditionActive('rehab')) balance.conditions['rehab']!,
      if (_conditionActive('overeating')) _foodCondition,
    ];
    return {
      for (final key in Ability.values) key: rules.fold(0, (sum, rule) => sum + (rule.stats[key] ?? 0)),
    };
  }

  Map<Ability, int> get effectiveAbilities {
    final modifiers = abilityModifiers;
    return {
      for (final key in Ability.values)
        key: (ability(key) * (100 + modifiers[key]!) / 100).round().clamp(0, balance.maxAbility).toInt(),
    };
  }

  Map<Ability, int> get _effectiveAbilities => effectiveAbilities;

  double _injuryRate(double low, double high, {bool inMatch = false}) {
    final fatigueRatio = fatigue / 100;
    final fatigueFactor = _equipped.fold<double>(1, (value, skill) => value * skill.fatigueRisk);
    final matchFactor = inMatch ? _equipped.fold<double>(1, (value, skill) => value * skill.matchRisk) : 1;
    final fragile = injuryDaysRemaining == 0 && _conditionActive('fragile') ? balance.conditions['fragile']!.injuryMultiplier : 1;
    return (low + (high - low) * fatigueRatio * fatigueRatio * fatigueRatio * fatigueFactor) * (innate?.injury ?? 1) * matchFactor * fragile;
  }

  MatchInjury? _planMatchInjury(int entry, int minutes) {
    if (minutes == 0) return null;
    final settings = balance.matchInjury;
    final portion = minutes / 90;
    final draw = _random.nextDouble();
    final severe = settings.serious * portion;
    if (draw >= severe + _injuryRate(settings.min, settings.max, inMatch: true) * portion) return null;
    return MatchInjury(entry + 1 + _random.nextInt(minutes), draw < severe);
  }

  bool diagnoseMatchInjury() {
    final injury = latestResult?.injury;
    if (!_dayResolved || injury == null || injury.label != null) return false;
    final settings = balance.matchInjury;
    final roll = _random.nextInt(100) + 1;
    final diagnosis = (injury.serious ? settings.severe : settings.ordinary).firstWhere((entry) => roll <= entry.through);
    injury.roll = roll;
    injury.label = diagnosis.label;
    final relief = diagnosis.light && _hasSkill('minorCare') ? balance.traits.skills['minorCare']!.lightInjuryRelief : 0;
    final days = max(1, diagnosis.days - relief);
    injury.days = days;
    injury.permanentLoss = injury.serious && roll >= settings.permanentFrom;
    _injuryLabel = diagnosis.label;
    _returnDay = _day + days + 1;
    final recovery = absoluteDay + days + 1;
    _conditions['fragile'] = recovery + balance.conditions['fragile']!.days;
    _fragileExtended = false;
    if (injury.serious) {
      final rehabDays = _hasSkill('recovery') ? balance.traits.skills['recovery']!.rehabDays! : balance.conditions['rehab']!.days;
      _conditions['rehab'] = recovery + rehabDays;
    }
    if (injury.permanentLoss) _abilities[Ability.speed] = max(0, ability(Ability.speed) - 3);
    return true;
  }
}
