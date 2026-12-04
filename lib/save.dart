part of 'career.dart';

extension CareerSave on Career {
  Map<String, Object?> toSave() {
    final fixture = _fixture;
    final match = _match;
    final action = _pendingMatchAction;
    return {
      'name': name,
      'foot': preferredFoot.name,
      'nationality': nationality,
      'month': birthday.month,
      'birthDay': birthday.day,
      'youthFocus': _youthFocus?.name,
      'youthBase': _encodeAbilities(_youthBase),
      if (_legacyPositionBonus) 'legacyPositionBonus': true,
      'youthBonuses': _encodeAbilities(_youthBonuses),
      'youthResults': [
        for (final result in _youthResults) {
          'age': result.year.age,
          'mainAbility': result.mainAbility?.name,
          'points': result.points,
          'bonuses': _encodeAbilities(result.bonuses),
          'style': result.style,
        },
      ],
      'position': _position?.code,
      'abilities': _encodeAbilities(_abilities),
      'fatigue': _fatigue,
      'day': _day,
      'returnDay': _returnDay,
      'dayResolved': _dayResolved,
      'intensity': _intensityCode,
      'pendingTraining': _pendingTraining == null ? null : _trainingCode(balance, _pendingTraining!),
      'trainingChoices': _trainingChoices,
      'riskyTraining': _riskyTraining,
      'formEventPending': _formEventPending,
      'formRoll': _formRoll,
      'formKind': _formKind.name,
      'formSubject': _formSubject,
      'eventEffects': _eventEffects.toSave(),
      'hotStreakAppearances': _hotStreakAppearances,
      'matchHotEventPending': _matchHotEventPending,
      'innate': _innateCode,
      'retiredTalents': _retiredTalentCodes.toList(),
      'unlockedTalents': _unlockedTalents.toList(),
      'skillSlots': [for (final slot in _skillSlots) [slot.code, slot.unlockDay]],
      'learnedSkills': _learnedSkills.toList(),
      'skillDraw': _skillDraw?.toSave(),
      'lastSkillSeason': _lastSkillSeason,
      'seasonalSkillUsed': _seasonalSkillUsed,
      'matchSkillPending': _matchSkillPending,
      'trainingRun': _trainingRun == null ? null : [_trainingRun!.code, _trainingRun!.count],
      'lastMatchDay': _lastMatchDay,
      'conditions': _conditions,
      'conditionProgress': {
        'foodCheckDay': _foodCheckDay,
        'severeFood': _severeFood,
        'foodExtended': _foodExtended,
        'fragileExtended': _fragileExtended,
      },
      'injuryLabel': _injuryLabel,
      'camp': _camp == null ? null : _encodeCamp(_camp!),
      'campChoices': _campChoices,
      'results': _results.map(_encodeResult).toList(),
      'formRatings': _formRatings,
      if (_pendingDebut case final draft?) 'debutOffers': {'position': draft.position.code, 'clubs': draft.clubs},
      'squads': _position == null && _pendingDebut == null ? null : {
        for (final entry in _squads.entries) entry.key: entry.value.map(_encodePlayer).toList(),
      },
      'completedRounds': _completedRounds,
      'japan': hasWorld,
      if (hasWorld) 'divisions': _divisions,
      if (hasWorld) 'worldLeagueResults': {
        for (final entry in _worldLeagueResults.entries) entry.key: entry.value.map(_encodeLeagueScore).toList(),
      },
      if (_leagueMovement case final movement?) 'leagueMovement': {
        'promoted': movement.promoted, 'relegated': movement.relegated,
        'playoff': movement.playoff.map(_encodeLeagueScore).toList(),
      },
      'cupSeeds': _cupSeeds,
      'cupRounds': [
        for (final round in _cupRounds)
          [for (final result in round) [result.week, result.club, result.opponent, result.goals, result.opponentGoals, result.pk]],
      ],
      'club': _club,
      'acceptedClub': _acceptedClub,
      'retired': _retired,
      'targetClub': _targetClub,
      'transferOffers': _transferOffers,
      'leagueResults': _leagueResults.map(_encodeLeagueScore).toList(),
      'leaguePlayerStats': {
        for (final entry in _leaguePlayerStats.entries)
          entry.key: [entry.value.played, entry.value.goals, entry.value.assists, entry.value.ratingTenths],
      },
      'partialLeagueStats': _partialLeagueStats,
      'marketHistory': [for (final point in _marketHistory) [point.season, point.round, point.value, point.restored, point.totalRounds]],
      'pastSeasons': [
        for (final year in _pastSeasons)
          [year.place, year.points, year.appearances, year.goals, year.assists, year.ratingTotal, year.club, year.cupWinner, year.tier, year.league],
      ],
      'fixture': fixture == null ? null : [fixture.opponent, fixture.role.name, fixture.isHome, fixture.cupRound,
        fixture.coachStart, fixture.knockAbsence],
      'match': match == null ? null : _encodeMatch(match),
      'action': action == null ? null : {'skill': action.skill.name, 'rolls': _encodeRolls(action.rolls)},
    };
  }
}

List<Object> _encodeLeagueScore(LeagueResult result) =>
    [result.week, result.club, result.opponent, result.goals, result.opponentGoals];

LeagueResult _decodeLeagueScore(List row) =>
    LeagueResult(row[0] as int, row[1] as String, row[2] as String, row[3] as int, row[4] as int);

Map<String, Object?> _encodeCamp(CampResult camp) => {
  'focus': camp.focus,
  'bonus': [for (final change in camp.bonus) [change.ability.name, change.before, change.after]],
  'rolls': [
    for (final roll in camp.rolls) {
      'style': roll.style,
      'changes': [for (final change in roll.changes) [change.ability.name, change.before, change.after]],
    },
  ],
};

CampResult? _decodeCamp(Map<String, dynamic>? camp) {
  if (camp == null) return null;
  return CampResult(camp['focus'] as String?, List.unmodifiable([
    for (final roll in (camp['rolls'] as List).cast<Map<String, dynamic>>())
      CampRound(roll['style'] as String, List.unmodifiable([
        for (final row in (roll['changes'] as List).cast<List>())
          TrainingChange(Ability.values.byName(row[0] as String), row[1] as int, row[2] as int),
      ])),
  ]), bonus: [
    for (final row in (camp['bonus'] as List? ?? const []).cast<List>())
      TrainingChange(Ability.values.byName(row[0] as String), row[1] as int, row[2] as int),
  ]);
}

Career restoreCareer(GameBalance balance, Map<String, dynamic> data, {Iterable<String> unlockedTalents = const []}) {
  final youthBase = data['youthBase'] as Map<String, dynamic>?;
  final career = Career(
    balance, data['name'] as String,
    legacy: data['japan'] != true,
    preferredFoot: PreferredFoot.values.byName(data['foot'] as String),
    nationality: data['nationality'] as String,
    birthday: Birthday(data['month'] as int, data['birthDay'] as int),
    unlockedTalents: [...unlockedTalents, ...(data['unlockedTalents'] as List? ?? const []).whereType<String>()],
  )
    .._youthBase = youthBase == null ? {for (final ability in Ability.values) ability: balance.baseAbility(ability)} : _decodeAbilities(youthBase)
    .._legacyPositionBonus = data['legacyPositionBonus'] == true || (youthBase == null && data['position'] != null)
    .._youthFocus = _decodeAbility(data['youthFocus'] as String?)
    .._youthBonuses.addAll(_decodeAbilities(data['youthBonuses'] as Map<String, dynamic>))
    .._position = balance.positions[data['position']]
    .._abilities.addAll(_decodeAbilities(data['abilities'] as Map<String, dynamic>))
    .._fatigue = (data['fatigue'] as num).toDouble()
    .._day = data['day'] as int
    .._returnDay = data['returnDay'] as int
    .._dayResolved = data['dayResolved'] as bool
    .._intensityCode = data['intensity'] as String
    .._pendingTraining = balance.training[data['pendingTraining']]
    .._trainingChoices = (data['trainingChoices'] as List?)?.cast<String>().toList(growable: false)
    .._campChoices = (data['campChoices'] as List?)?.cast<String>().toList(growable: false)
    .._riskyTraining = data['riskyTraining'] as String?
    .._formEventPending = data['formEventPending'] == true
    .._formRoll = data['formRoll'] as int?
    .._formKind = CareerEventKind.values.byName(data['formKind'] as String? ?? 'hot')
    .._formSubject = data['formSubject'] as String?
    .._eventEffects.restore(data['eventEffects'] as Map<String, dynamic>? ?? const {})
    .._hotStreakAppearances = data['hotStreakAppearances'] as int?
    .._matchHotEventPending = data['matchHotEventPending'] == true
    .._innateCode = data.containsKey('innate') ? data['innate'] as String? : 'balanced'
    .._retiredTalentCodes.addAll((data['retiredTalents'] as List? ?? [data['retiredTalent']])
        .whereType<String>().where((code) => balance.traits.innate[code]?.unlockable == true))
    .._skillDraw = SkillDraw.restore(data['skillDraw'] as List?)
    .._lastSkillSeason = data['lastSkillSeason'] as int? ?? 0
    .._seasonalSkillUsed = data['seasonalSkillUsed'] == true
    .._matchSkillPending = data['matchSkillPending'] == true
    .._lastMatchDay = data['lastMatchDay'] as int?
    .._conditions.addAll((data['conditions'] as Map<String, dynamic>?)?.cast<String, int>() ?? const {})
    .._injuryLabel = data['injuryLabel'] as String?
    .._camp = _decodeCamp(data['camp'] as Map<String, dynamic>?)
    .._completedRounds = data['completedRounds'] as int
    .._club = (data['club'] as String?) ?? balance.club
    .._acceptedClub = data['acceptedClub'] as String?
    .._retired = (data['retired'] as bool?) ?? false
    .._targetClub = data['targetClub'] as String?
    .._transferOffers = data['transferOffers'] == null
        ? null
        : List<String>.unmodifiable((data['transferOffers'] as List).cast<String>());

  if (career._skillDraw?.source == 'innate') career._skillDraw = null;
  final pendingDraw = career._skillDraw;
  if (pendingDraw != null && pendingDraw.source == 'retirement' && pendingDraw.cards != null) {
    final unclaimed = career._unclaimedTalents;
    final cards = pendingDraw.cards!.where(unclaimed.contains).toList();
    pendingDraw.cards = cards;
    pendingDraw._selected.removeWhere((code) => !cards.contains(code));
  }
  final savedSlots = (data['skillSlots'] as List? ?? const []).cast<List>();
  final learned = (data['learnedSkills'] as List?)?.cast<String>() ??
    (career._position == null ? const <String>[] : _legacySkills);
  career._learnedSkills.addAll(learned.where(balance.traits.skills.containsKey));
  if (data['trainingRun'] case final List run) {
    career._trainingRun = (code: run[0] as String, count: run[1] as int);
  }
  for (var index = 0; index < min(savedSlots.length, career._skillSlots.length); index++) {
    final slot = savedSlots[index];
    career._skillSlots[index] = (code: slot[0] as String?, unlockDay: slot[1] as int);
  }

  for (final result in (data['youthResults'] as List).cast<Map<String, dynamic>>()) {
    career._youthResults.add(YouthResult(
      balance.youthYears.firstWhere((year) => year.age == result['age']),
      _decodeAbility(result['mainAbility'] as String?),
      result['points'] as int,
      _decodeAbilities(result['bonuses'] as Map<String, dynamic>),
      result['style'] as String,
    ));
  }
  career._results.addAll((data['results'] as List).cast<Map<String, dynamic>>().map(_decodeResult));
  final formRatings = data['formRatings'] as List?;
  career._formRatings.addAll(formRatings == null
      ? career._results.reversed.map((result) => result.rating).whereType<double>().take(3).toList().reversed
      : formRatings.cast<num>().map((rating) => rating.toDouble()));
  career._leagueResults.addAll((data['leagueResults'] as List).cast<List>().map(_decodeLeagueScore));
  if (career.hasWorld) {
    final divisions = data['divisions'] as List?;
    if (divisions != null) {
      career._divisions = divisions.cast<List>().map((row) => List<String>.from(row)).toList();
    }
    final world = data['worldLeagueResults'] as Map<String, dynamic>?;
    if (world != null) {
      career._worldLeagueResults.addAll(world.map((key, rows) =>
        MapEntry(key, (rows as List).cast<List>().map(_decodeLeagueScore).toList())));
    } else {
      final other = (data['otherLeagueResults'] as List?) ?? const [];
      career._worldLeagueResults['japan-${career.tier == 1 ? 2 : 1}'] = other.cast<List>().map(_decodeLeagueScore).toList();
    }
    if (data['leagueMovement'] case final Map<String, dynamic> movement) {
      career._leagueMovement = LeagueMovement(List<String>.from(movement['promoted'] as List),
        List<String>.from(movement['relegated'] as List), (movement['playoff'] as List).cast<List>().map(_decodeLeagueScore).toList());
    }
  }
  final playerStats = data['leaguePlayerStats'] as Map<String, dynamic>?;
  if (playerStats == null) {
    career._partialLeagueStats = career._leagueResults.isNotEmpty || data['match'] != null;
    for (final result in career._results) {
      if (result.cupRound == null && result.rating != null) {
        career._addLeaguePerformance('_career', result.goals, result.assists, result.rating!);
      }
    }
  } else {
    career._partialLeagueStats = data['partialLeagueStats'] == true;
    for (final entry in playerStats.entries) {
      final row = (entry.value as List).cast<int>();
      career._leaguePlayerStats[entry.key] = (played: row[0], goals: row[1], assists: row[2], ratingTenths: row[3]);
    }
  }
  for (final row in (data['pastSeasons'] as List).cast<List>()) {
    career._pastSeasons.add(SeasonRecord(
      row[0] as int, row[1] as int, row[2] as int, row[3] as int, row[4] as int, (row[5] as num).toDouble(),
      row.length > 6 ? row[6] as String : balance.club,
      cupWinner: row.length > 7 ? row[7] as String? : null,
      tier: row.length > 8 ? row[8] as int? : null,
      league: row.length > 9 ? row[9] as String? : null,
    ));
  }
  final conditionProgress = data['conditionProgress'] as Map<String, dynamic>?;
  if (conditionProgress == null) {
    final until = career._conditions['overeating'];
    if (until != null && until > career.absoluteDay) career._foodCheckDay = max(career.absoluteDay, until - 4);
  } else {
    career
      .._foodCheckDay = conditionProgress['foodCheckDay'] as int?
      .._severeFood = conditionProgress['severeFood'] == true
      .._foodExtended = conditionProgress['foodExtended'] == true
      .._fragileExtended = conditionProgress['fragileExtended'] == true;
  }
  if (career._position != null) {
    final starting = career.professionalStartingAbilities;
    for (final ability in _mentalAbilities) {
      career._abilities.putIfAbsent(ability, () => starting[ability]!);
    }
  }
  if (career._pendingTraining != null && career._trainingChoices == null) {
    career._trainingChoices = career._chooseTrainingOptions(preferred: [career._riskyTraining, career._trainingRun?.code]);
    if (!career.trainingChoices.contains(career._riskyTraining)) career._riskyTraining = null;
  }
  if (data['debutOffers'] case final Map<String, dynamic> draft) {
    career._pendingDebut = (
      position: balance.positions[draft['position']]!,
      clubs: List<String>.unmodifiable((draft['clubs'] as List).cast<String>()),
    );
  }
  final squads = data['squads'] as Map<String, dynamic>?;
  if (squads != null) {
    career._squads = squads.map((club, players) =>
      MapEntry(club, (players as List).cast<Map<String, dynamic>>().map(_decodePlayer).toList()));
    if (career.hasWorld) {
      final missing = {for (final entry in career.clubs.entries)
        if (!career._squads.containsKey(entry.key)) entry.key: entry.value};
      if (missing.isNotEmpty) {
        final usedNames = career._squads.values.expand((players) => players).map((player) => player.name).toSet();
        career._squads.addAll(career._generateCareerSquads(missing, usedNames: usedNames));
      }
      career._syncOtherLeagues();
      career._settleLeagueMovement();
    }
  }
  career._cupSeeds = List<String>.from((data['cupSeeds'] as List?) ?? []);
  for (final round in ((data['cupRounds'] as List?) ?? []).cast<List>()) {
    career._cupRounds.add([
      for (final row in round.cast<List>())
        CupResult(row[0] as int, row[1] as String, row[2] as String, row[3] as int, row[4] as int,
          (row[5] as List?)?.cast<int>()),
    ]);
  }
  final fixture = data['fixture'] as List?;
  if (fixture != null) {
    final savedRole = fixture[1];
    final role = savedRole is bool ? (savedRole ? MatchRole.injured : MatchRole.starter) :
        MatchRole.values.byName(savedRole as String);
    career._fixture = MatchFixture(fixture[0] as String, role,
      isHome: fixture.length < 3 || fixture[2] == true, cupRound: fixture.length > 3 ? fixture[3] as int? : null,
      coachStart: fixture.length > 4 && fixture[4] == true, knockAbsence: fixture.length > 5 && fixture[5] == true);
  }
  final match = data['match'] as Map<String, dynamic>?;
  if (match != null) career._match = _decodeMatch(career, match);
  final action = data['action'] as Map<String, dynamic>?;
  if (action != null) {
    career._pendingMatchAction = (
      skill: Skill.values.byName(action['skill'] as String),
      rolls: _decodeRolls(action['rolls'] as List),
    );
  }
  for (final point in (data['marketHistory'] as List? ?? const []).cast<List>()) {
    career._marketHistory.add(MarketValuation(season: point[0] as int, round: point[1] as int, value: point[2] as int,
      restored: point.length > 3 && point[3] == true, totalRounds: point.length > 4 ? point[4] as int? : (career.hasWorld ? 38 : null)));
  }
  if (career._position != null && career._marketHistory.isEmpty) {
    career._recordMarketValuation(career.completedRounds, restored: career.completedRounds > 0 || career._pastSeasons.isNotEmpty);
  }
  career._settleTransferOffers();
  return career;
}

Map<String, Object?> _encodeMatch(_MatchSession match) => {
  'week': match.week,
  'club': match.club,
  'opponent': match.opponent,
  'minutes': match.minutes,
  'role': match.role.name,
  'entry': match.entry,
  'playerSlot': match.playerSlot,
  'cupRound': match.cupRound,
  'isHome': match.isHome,
  'expandedScoring': match.expandedScoring,
  'backgroundStrengthInfluence': match.backgroundStrengthInfluence,
  'fatigue': match.fatigue,
  'contributions': match._contributions,
  'concededOnPitch': match.concededOnPitch,
  'partner': match.partner,
  'coachStart': match.coachStart,
  'knockAbsence': match.knockAbsence,
  'injury': match.injury?.toSave(),
  'hadHotStreak': match.hadHotStreak,
  'skillBonuses': _encodeAbilities(match.skillBonuses),
  'equipped': match.equipped.toList(),
  'crowded': match.crowded,
  'defensiveMinutes': match.defensiveMinutes.toList(),
  'highlightMinutes': match.highlightMinutes.toList(),
  'coveredMinutes': match.coveredMinutes.toList(),
  'stops': match.stops,
  'regularPrompts': match.regularPrompts.toList(),
  'specialPrompts': match.specialPrompts.map((minute, code) => MapEntry('$minute', code)),
  'skillUsed': match.skillUsed.toList(),
  'shadowReady': match._shadowReady,
  'pacePenalty': match.pacePenalty,
  'assistedTeammates': match.assistedTeammates,
  'prompts': match.prompts,
  'nextPrompt': match._nextPrompt,
  'nextBackground': match._nextBackground,
  'homeGoals': match.homeGoals,
  'awayGoals': match.awayGoals,
  'playerGoals': match.player.goals,
  'playerAssists': match.player.assists,
  'logs': _encodeLogs(match.logs),
  'pitchLogs': _encodeLogs(match.pitchLogs),
  'homeStints': match.homeStints.map((s) => s.toSave()).toList(),
  'awayStints': match.awayStints.map((s) => s.toSave()).toList(),
  'scene': match.balance.scenes.indexOf(match.moment.scene),
  'special': match.moment.special,
  'teammate': match.homeSquad.indexOf(match._teammate),
  'defender': match.awaySquad.indexOf(match._defender),
};

_MatchSession _decodeMatch(Career career, Map<String, dynamic> data) {
  final club = data['club'] as String;
  final opponent = data['opponent'] as String;
  final minutes = data['minutes'] as int;
  final match = _MatchSession(
    balance: career.balance, random: career._random,
    week: data['week'] as int, club: club, opponent: opponent,
    minutes: minutes, fatigue: (data['fatigue'] as num).toDouble(),
    role: MatchRole.values.byName((data['role'] as String?) ?? 'starter'),
    entry: (data['entry'] as int?) ?? (90 - minutes),
    playerSlot: data['playerSlot'] as int?,
    partner: data['partner'] as String?,
    coachStart: data['coachStart'] == true,
    knockAbsence: data['knockAbsence'] == true,
    injury: MatchInjury.restore(data['injury'] as List?),
    hadHotStreak: data['hadHotStreak'] as bool? ?? career.isOnHotStreak,
    skillBonuses: _decodeAbilities(data['skillBonuses'] as Map<String, dynamic>? ?? const {}),
    equipped: ((data['equipped'] as List?)?.cast<String>() ?? const <String>[]).toSet(),
    crowded: data['crowded'] == true,
    pacePenalty: (data['pacePenalty'] as num?)?.toDouble() ?? 0,
    cupRound: data['cupRound'] as int?,
    isHome: data['isHome'] != false,
    expandedScoring: data['expandedScoring'] == true,
    backgroundStrengthInfluence: (data['backgroundStrengthInfluence'] as num?)?.toDouble() ?? 1,
    player: SquadPlayer(career.position.code, career.name, values: Map.unmodifiable(career._effectiveAbilities),
      isUser: true, goals: data['playerGoals'] as int, assists: data['playerAssists'] as int),
    homeSquad: career._squads[club]!, awaySquad: career._squads[opponent]!,
    savedPrompts: (data['prompts'] as List).cast<int>(),
  )
    ..coveredMinutes.addAll((data['coveredMinutes'] as List?)?.cast<int>() ?? const [])
    ..stops = data['stops'] as int? ?? 0
    ..defensiveMinutes.addAll((data['defensiveMinutes'] as List?)?.cast<int>() ?? const [])
    ..highlightMinutes.addAll((data['highlightMinutes'] as List?)?.cast<int>() ?? const [])
    ..regularPrompts.addAll((data['regularPrompts'] as List?)?.cast<int>() ?? const [])
    ..specialPrompts.addAll(((data['specialPrompts'] as Map<String, dynamic>?) ?? {}).map(
      (minute, code) => MapEntry(int.parse(minute), code as String)))
    ..skillUsed.addAll((data['skillUsed'] as List?)?.cast<String>() ?? const [])
    .._shadowReady = data['shadowReady'] as bool?
    .._nextPrompt = data['nextPrompt'] as int
    .._nextBackground = data['nextBackground'] as int
    ..homeGoals = data['homeGoals'] as int
    ..awayGoals = data['awayGoals'] as int
    ..concededOnPitch = data['concededOnPitch'] as int? ?? 0
    .._contributions.addAll(((data['contributions'] as Map<String, dynamic>?) ?? {}).map((key, value) {
      final stats = (value as List).cast<int>();
      return MapEntry(key, [...stats, if (stats.length == 3) 0]);
    }))
    ..logs.addAll(_decodeLogs(data['logs'] as List))
    ..pitchLogs.addAll(_decodeLogs(data['pitchLogs'] as List? ?? const []))
    ..homeStints.addAll((data['homeStints'] as List? ?? const []).cast<List>().map(_PitchStint.restore))
    ..awayStints.addAll((data['awayStints'] as List? ?? const []).cast<List>().map(_PitchStint.restore))
    ..assistedTeammates.addAll((data['assistedTeammates'] as List?)?.cast<String>() ?? const []);
  match._teammate = match.homeSquad[data['teammate'] as int];
  match._defender = match.awaySquad[data['defender'] as int];
  match.moment = MatchMoment(
    match.prompts[match._nextPrompt], career.balance.scenes[data['scene'] as int],
    match._teammate.name, match._defender.name, special: data['special'] as String?,
  );
  return match;
}

Map<String, Object?> _encodeResult(MatchResult result) => {
  'week': result.week, 'opponent': result.opponent, 'minutes': result.minutes, 'role': result.role.name,
  'homeGoals': result.homeGoals, 'awayGoals': result.awayGoals, 'goals': result.goals,
  'assists': result.assists, 'stops': result.stops, 'rating': result.rating, 'commentary': result.commentary,
  'logs': _encodeLogs(result.logs),
  'cupRound': result.cupRound, 'isHome': result.isHome, 'pk': result.pk,
  'hotStreakContinues': result.hotStreakContinues,
  'assistedTeammates': result.assistedTeammates,
  'eventNotes': result.eventNotes,
  'injury': result.injury?.toSave(),
};

MatchResult _decodeResult(Map<String, dynamic> data) => MatchResult(
  week: data['week'] as int, opponent: data['opponent'] as String, minutes: data['minutes'] as int,
  role: MatchRole.values.byName((data['role'] as String?) ?? (data['minutes'] == 0 ? 'injured' : 'starter')),
  homeGoals: data['homeGoals'] as int, awayGoals: data['awayGoals'] as int, goals: data['goals'] as int,
  assists: data['assists'] as int, stops: data['stops'] as int?, rating: (data['rating'] as num?)?.toDouble(),
  commentary: data['commentary'] as String, logs: _decodeLogs(data['logs'] as List),
  cupRound: data['cupRound'] as int?, isHome: data['isHome'] != false, pk: (data['pk'] as List?)?.cast<int>(),
  hotStreakContinues: data['hotStreakContinues'] as bool?,
  assistedTeammates: (data['assistedTeammates'] as List?)?.cast<String>() ?? const [],
  eventNotes: (data['eventNotes'] as List?)?.cast<String>() ?? const [],
  injury: MatchInjury.restore(data['injury'] as List?),
);

Map<String, Object> _encodePlayer(SquadPlayer player) => {
  'position': player.position, 'name': player.name, 'values': _encodeAbilities(player.values),
  'save': player.save, 'goals': player.goals, 'assists': player.assists,
};

SquadPlayer _decodePlayer(Map<String, dynamic> data) {
  final values = _decodeAbilities(data['values'] as Map<String, dynamic>);
  if (values.isNotEmpty && _mentalAbilities.any((ability) => !values.containsKey(ability))) {
    final legacy = values.entries.where((entry) => !_mentalAbilities.contains(entry.key)).map((entry) => entry.value).toList();
    final baseline = legacy.isEmpty ? 0 : (legacy.reduce((a, b) => a + b) / legacy.length).round();
    for (final ability in _mentalAbilities) {
      values.putIfAbsent(ability, () => baseline);
    }
  }
  return SquadPlayer(data['position'] as String, data['name'] as String, values: values, save: data['save'] as int,
    goals: data['goals'] as int, assists: data['assists'] as int);
}

String _trainingCode(GameBalance balance, TrainingIntensity intensity) =>
    balance.training.entries.firstWhere((entry) => entry.value == intensity).key;

Ability? _decodeAbility(String? code) => code == null ? null : Ability.values.byName(code);

Map<String, int> _encodeAbilities(Map<Ability, int> values) =>
    values.map((ability, value) => MapEntry(ability.name, value));

Map<Ability, int> _decodeAbilities(Map<String, dynamic> data) =>
    data.map((code, value) => MapEntry(Ability.values.byName(code), value as int));

List<Object> _encodeRolls(List<MatchRoll> rolls) => [
  for (final roll in rolls) [roll.label, roll.base, roll.draw],
];

List<MatchRoll> _decodeRolls(List<dynamic> data) => [
  for (final row in data.cast<List>()) MatchRoll(row[0] as String, row[1] as int, row[2] as int),
];

List<Object> _encodeLogs(List<MatchLogEntry> logs) => [
  for (final log in logs) [log.minute, log.text, _encodeRolls(log.rolls), if (log.kind != null) log.kind],
];

List<MatchLogEntry> _decodeLogs(List<dynamic> data) => [
  for (final row in data.cast<List>()) MatchLogEntry(row[0] as int, row[1] as String, _decodeRolls(row[2] as List),
      row.length > 3 ? row[3] as String? : null),
];
