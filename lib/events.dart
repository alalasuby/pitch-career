part of 'career.dart';

enum CareerEventKind {
  hot, coach, scout, partner, knock, slump, overeating, care, nutrition,
  foodCheck, foodRecovery, fragileRecovery, slumpRecovery;

  bool get isDailyCondition => this == foodCheck || this == foodRecovery || this == fragileRecovery;
  bool get isCondition => isDailyCondition || this == slumpRecovery;
}

enum _EventGrade { good, neutral, bad }

class CareerEventInfo {
  CareerEventInfo(Map<String, dynamic> json)
    : title = json['title'] as String,
      hint = json['hint'] as String,
      goodFrom = json['goodFrom'] as int? ?? 0,
      badThrough = json['badThrough'] as int? ?? 0,
      _messages = {
        for (final grade in _EventGrade.values)
          if (json[grade.name] case final String message) grade: message,
      };

  final String title;
  final String hint;
  final int goodFrom;
  final int badThrough;
  final Map<_EventGrade, String> _messages;
}

class CareerEventSettings {
  CareerEventSettings(Map<String, dynamic> json)
    : chance = (json['chance'] as num).toDouble(),
      cooldownDays = json['cooldownDays'] as int,
      fatigueMin = json['fatigueMin'] as int,
      scoutRating = (json['scoutRating'] as num).toDouble(),
      slumpRating = (json['slumpRating'] as num).toDouble(),
      types = {
        for (final kind in CareerEventKind.values)
          kind: CareerEventInfo(json['types'][kind.name] as Map<String, dynamic>),
      };

  final double chance;
  final int cooldownDays;
  final int fatigueMin;
  final double scoutRating;
  final double slumpRating;
  final Map<CareerEventKind, CareerEventInfo> types;
}

class _CareerEventEffects {
  int nextDay = 0;
  bool coach = false;
  String? scout;
  final scoutBonuses = <String, double>{};
  String? partner;
  int partnerMatches = 0;
  int slump = 0;
  bool severeSlump = false, slumpExtended = false, slumpRecovery = false;
  bool missNext = false;

  Map<String, Object?> toSave() => {
    'nextDay': nextDay, 'coach': coach, 'scout': scout, 'scoutBonuses': scoutBonuses,
    'partner': partner, 'partnerMatches': partnerMatches, 'slump': slump, 'missNext': missNext,
    'severeSlump': severeSlump, 'slumpExtended': slumpExtended, 'slumpRecovery': slumpRecovery,
  };

  void restore(Map<String, dynamic> data) {
    nextDay = data['nextDay'] as int? ?? 0;
    coach = data['coach'] == true;
    scout = data['scout'] as String?;
    final bonuses = data['scoutBonuses'] as Map<String, dynamic>? ?? const {};
    scoutBonuses.addAll(bonuses.map((club, bonus) => MapEntry(club, (bonus as num).toDouble())));
    partner = data['partner'] as String?;
    partnerMatches = data['partnerMatches'] as int? ?? 0;
    slump = data['slump'] as int? ?? 0;
    severeSlump = data['severeSlump'] == true;
    slumpExtended = data['slumpExtended'] == true;
    slumpRecovery = data['slumpRecovery'] == true;
    missNext = data['missNext'] == true;
  }
}

typedef _CareerEventSelection = ({CareerEventKind kind, String? subject});

extension CareerEvents on Career {
  CareerEventInfo get formEventInfo => balance.careerEvents.types[_formKind]!;
  bool get formIsCondition => _formKind.isCondition;
  bool get matchSlumpRecoveryPending => _eventEffects.slumpRecovery;
  int get formGoodFrom => _formKind == CareerEventKind.hot ? balance.hotStreak.jackpotFrom : formEventInfo.goodFrom;
  String get formHint => _withEventSubject(formEventInfo.hint);
  bool get formRollWon => _formRoll != null && _formRoll! >= formGoodFrom;
  bool get formRollLost => _formRoll != null && _formRoll! <= formEventInfo.badThrough;
  String get formMessage => _withEventSubject(formEventInfo._messages[_eventGrade(_formRoll!)]!);

  CareerEventKind? _nextDailyConditionEvent() {
    final now = absoluteDay;
    for (final (condition, event, extended) in [
      ('overeating', CareerEventKind.foodRecovery, _foodExtended),
      ('fragile', CareerEventKind.fragileRecovery, _fragileExtended),
    ]) {
      final until = _conditions[condition];
      if (until == null || until > now) continue;
      if (!extended && now < until + balance.conditions[condition]!.extendDays) return event;
      _conditions.remove(condition);
    }
    if (_conditionActive('overeating') && _foodCheckDay != null && _foodCheckDay! <= now) {
      return CareerEventKind.foodCheck;
    }
    return null;
  }

  bool resumeAfterDailyCondition() {
    if (!_formKind.isDailyCondition || _formRoll == null) return false;
    _formKind = CareerEventKind.hot;
    _formRoll = null;
    return true;
  }

  bool takeMatchSlumpRecovery() {
    if (!_eventEffects.slumpRecovery) return false;
    _eventEffects.slumpRecovery = false;
    _beginFormEvent(CareerEventKind.slumpRecovery);
    return true;
  }

  String _withEventSubject(String text) => text.replaceFirst('{name}', _formSubject ?? '');

  _EventGrade _eventGrade(int roll) {
    if (roll >= formGoodFrom) return _EventGrade.good;
    return roll <= formEventInfo.badThrough ? _EventGrade.bad : _EventGrade.neutral;
  }

  _CareerEventSelection? _chooseCareerEvent() {
    final settings = balance.careerEvents;
    final effects = _eventEffects;
    if (_day < effects.nextDay || _random.nextDouble() >= settings.chance) return null;
    final candidates = <_CareerEventSelection>[];
    final lastTwo = _results.reversed.take(2).toList();
    if (!effects.coach && lastTwo.length == 2 &&
        lastTwo.every((result) => result.role == MatchRole.substitute || result.role == MatchRole.unused)) {
      candidates.add((kind: CareerEventKind.coach, subject: null));
    }
    if (effects.scout == null && _formRatings.length >= 2 && _mean(_formRatings) >= settings.scoutRating) {
      final clubs = transferClubs.where((club) => (effects.scoutBonuses[club] ?? 0) < .30).toList();
      if (clubs.isNotEmpty) {
        final target = clubs.contains(_targetClub) ? _targetClub : _choose(clubs, _random);
        candidates.add((kind: CareerEventKind.scout, subject: target));
      }
    }
    if (effects.partner == null) {
      final seen = <String>{};
      final assists = _results.reversed.where((result) => result.minutes > 0).take(10)
          .expand((result) => result.assistedTeammates);
      for (final teammate in assists) {
        if (seen.add(teammate)) continue;
        candidates.add((kind: CareerEventKind.partner, subject: teammate));
        break;
      }
    }
    if (!effects.missNext && fatigue >= settings.fatigueMin) {
      candidates.add((kind: CareerEventKind.knock, subject: null));
    }
    if (_conditionActive('fragile') || _conditionActive('rehab')) {
      candidates.add((kind: CareerEventKind.care, subject: null));
    }
    if (_conditionActive('overeating')) {
      candidates.add((kind: CareerEventKind.nutrition, subject: null));
    } else if (_random.nextDouble() < .20) {
      candidates.add((kind: CareerEventKind.overeating, subject: null));
    }
    if (!isOnHotStreak && effects.slump == 0 && _formRatings.length == 3 &&
        _formRatings.every((rating) => rating < settings.slumpRating)) {
      candidates.add((kind: CareerEventKind.slump, subject: null));
    }
    return candidates.isEmpty ? null : _choose(candidates, _random);
  }

  void _beginFormEvent(CareerEventKind kind, [String? subject]) {
    _formKind = kind;
    _formSubject = subject;
    _formRoll = null;
    _formEventPending = true;
  }

  void _applyFormRoll(int roll) {
    final effects = _eventEffects;
    final grade = _eventGrade(roll);
    if (_formKind.isCondition) {
      _applyConditionRoll(grade);
      return;
    }
    effects.nextDay = _day + balance.careerEvents.cooldownDays;
    if (grade == _EventGrade.bad) {
      if (_formKind == CareerEventKind.knock) effects.missNext = true;
      if (_formKind == CareerEventKind.slump) {
        final relief = _hasSkill('bounceBack') ? balance.traits.skills['bounceBack']!.slumpRelief : 0;
        effects
          ..slump = max(1, balance.conditions['slump']!.matches - relief)
          ..severeSlump = false
          ..slumpExtended = false
          ..slumpRecovery = false;
      }
      if (_formKind == CareerEventKind.overeating) {
        final rule = balance.conditions['overeating']!;
        _conditions['overeating'] = absoluteDay + rule.days;
        _foodCheckDay = absoluteDay + rule.checkAfter;
        _severeFood = false;
        _foodExtended = false;
      }
    }
    if (grade != _EventGrade.good) return;
    switch (_formKind) {
      case CareerEventKind.hot:
        _hotStreakAppearances = 0;
        effects
          ..slump = 0
          ..severeSlump = false
          ..slumpExtended = false
          ..slumpRecovery = false;
      case CareerEventKind.slump:
        _changeFatigue(-10);
      case CareerEventKind.overeating:
        _changeFatigue(-5);
      case CareerEventKind.care:
        _conditions.remove('fragile');
        _conditions.remove('rehab');
      case CareerEventKind.nutrition:
        _conditions.remove('overeating');
        _foodCheckDay = null;
      case CareerEventKind.coach:
        effects.coach = true;
      case CareerEventKind.scout:
        effects.scout = _formSubject;
      case CareerEventKind.partner:
        effects.partner = _formSubject;
        effects.partnerMatches = 3;
      case CareerEventKind.knock:
        _changeFatigue(-10);
      case CareerEventKind.foodCheck || CareerEventKind.foodRecovery ||
          CareerEventKind.fragileRecovery || CareerEventKind.slumpRecovery:
        break;
    }
  }

  void _applyConditionRoll(_EventGrade grade) {
    switch (_formKind) {
      case CareerEventKind.foodCheck:
        _foodCheckDay = null;
        if (grade == _EventGrade.bad) {
          _severeFood = true;
          _conditions['overeating'] = _conditions['overeating']! + balance.conditions['severeFood']!.extraDays;
        }
      case CareerEventKind.foodRecovery || CareerEventKind.fragileRecovery:
        final food = _formKind == CareerEventKind.foodRecovery;
        final key = food ? 'overeating' : 'fragile';
        if (grade == _EventGrade.bad) {
          _conditions[key] = _conditions[key]! + balance.conditions[key]!.extendDays;
          if (food) {
            _foodExtended = true;
          } else {
            _fragileExtended = true;
          }
        } else {
          _conditions.remove(key);
        }
      case CareerEventKind.slumpRecovery:
        _eventEffects
          ..slumpRecovery = false
          ..severeSlump = grade == _EventGrade.bad
          ..slumpExtended = grade == _EventGrade.neutral
          ..slump = switch (grade) {
            _EventGrade.bad => balance.conditions['severeSlump']!.matches,
            _EventGrade.neutral => balance.conditions['slump']!.extendMatches,
            _ => 0,
          };
      default:
        break;
    }
  }

  List<String> _settleMatchEvents(_MatchSession match, double? rating) {
    final effects = _eventEffects;
    final notes = <String>[];
    if (match.coachStart) notes.add('監督からのチャンス · 先発起用');
    if (effects.scout case final club?) {
      effects.scout = null;
      if (rating != null && rating >= 7) {
        effects.scoutBonuses[club] = min(.30, (effects.scoutBonuses[club] ?? 0) + .20);
        notes.add('${club}のスカウトが高評価 · オファー率アップ');
      } else {
        notes.add('${club}の視察 · ${match.minutes > 0 ? '評価は見送り' : '出場なし'}');
      }
    }
    if (match.minutes == 0) return notes;
    if (effects.partner case final partner?) {
      final remaining = --effects.partnerMatches;
      notes.add('名コンビ · $partner ${remaining > 0 ? '残り${remaining}試合' : '終了'}');
      if (remaining == 0) effects.partner = null;
    }
    if (effects.slump > 0) {
      effects.slump--;
      effects.slumpRecovery = effects.slump == 0 && !effects.severeSlump && !effects.slumpExtended;
      final label = _slumpCondition.label;
      notes.add(effects.slump > 0 ? '$label · 残り${effects.slump}出場' :
        effects.slumpRecovery ? '不調 · 回復判定へ' : '$label 終了');
    }
    return notes;
  }
}
