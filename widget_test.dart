import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pitch_career/career.dart';
import 'package:pitch_career/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('能力ランクは境界値から連続して割り当てる', () {
    final balance = GameBalance(jsonDecode(File('assets/game_balance.json').readAsStringSync()));
    expect([0, 300, 399, 400, 499, 500, 599, 600, 699, 700, 799, 800, 899, 900, 999].map(balance.abilityRank),
      ['F', 'F', 'F', 'E', 'E', 'D', 'D', 'C', 'C', 'B', 'B', 'A', 'A', 'S', 'S']);
  });

  testWidgets('タイトルから新規キャリアを作り直し、確定まで前のセーブを保つ', (tester) async {
    const saveKey = 'pitch-career.save.v1';
    final balance = GameBalance(jsonDecode(File('assets/game_balance.json').readAsStringSync()));
    final previous = Career(balance, '前の選手');
    SharedPreferences.setMockInitialValues({
      saveKey: jsonEncode({'career': previous.toSave(), 'stage': 'innate', 'position': balance.defaultPosition.code}),
    });
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(PitchCareerApp(balance: balance, preferences: preferences));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('タイトルに戻る'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新しいキャリア'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '次の選手');
    final start = find.text('キャリアを始める');
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    await tester.tap(find.text('選手設定に戻る'));
    await tester.pumpAndSettle();
    expect(find.text('次の選手'), findsOneWidget);
    expect(jsonDecode(preferences.getString(saveKey)!)['career']['name'], '前の選手');
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    await tester.tap(find.text('新しく始める'));
    await tester.pumpAndSettle();
    expect(find.text(balance.youthYears.first.prompt), findsOneWidget);
    expect(jsonDecode(preferences.getString(saveKey)!)['career']['name'], '次の選手');
  });

  testWidgets('スマホ幅でリーグ順位表を表示し、クラブの成績を開閉できる', (tester) async {
    const width = 320.0;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(width, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final balance = GameBalance(jsonDecode(File('assets/game_balance.json').readAsStringSync()));
    final career = Career(balance, 'テスト選手');
    while (!career.youthComplete) {
      if (career.canChooseYouthFocus) career.chooseYouthFocus(Ability.shoot);
      career.playYouthYear();
    }
    career.choosePosition(balance.defaultPosition);
    SharedPreferences.setMockInitialValues({
      'pitch-career.save.v1': jsonEncode({
        'career': career.toSave(),
        'stage': 'day',
        'position': balance.defaultPosition.code,
      }),
    });
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(PitchCareerApp(balance: balance, preferences: preferences));
    await tester.pumpAndSettle();
    await tester.tap(find.text('リーグ'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final table = find.byKey(const ValueKey('league-standings'));
    expect(table, findsOneWidget);
    expect(find.descendant(of: table, matching: find.byType(IconButton)), findsNWidgets(career.standings.length));
    expect(tester.getRect(table).right, lessThanOrEqualTo(width));
    expect(find.text('勝点'), findsOneWidget);
    expect(find.text('直近5試合'), findsNothing);
    expect(find.text('勝'), findsNothing);

    final first = career.standings[0].club;
    final second = career.standings[1].club;
    await tester.tap(find.byTooltip('$firstの成績を開く'));
    await tester.pumpAndSettle();
    expect(find.text('直近5試合'), findsOneWidget);
    expect(find.text('勝'), findsOneWidget);
    await tester.tap(find.byTooltip('$secondの成績を開く'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('$firstの成績を開く'), findsOneWidget);
    expect(find.text('直近5試合'), findsOneWidget);
    await tester.tap(find.byTooltip('$secondの成績を閉じる'));
    await tester.pumpAndSettle();
    expect(find.text('直近5試合'), findsNothing);

    tester.view.physicalSize = const Size(411, 800);
    await tester.pumpAndSettle();
    expect(tester.getRect(table).right, lessThanOrEqualTo(411));
    expect(find.text('勝'), findsOneWidget);

    await tester.tap(find.text('他のリーグ'));
    await tester.pumpAndSettle();
    expect(find.byType(SimpleDialog), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('選手スタッツ'));
    await tester.pumpAndSettle();
    expect(find.text('他のリーグ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('28歳以上の引退で解放した特性は次の選手作成で使える', () {
    final balance = GameBalance(jsonDecode(File('assets/game_balance.json').readAsStringSync()));
    final initial = Career(balance, 'テスト選手');
    expect(initial.selectableTalents, ['early', 'late', 'juniorGenius', 'balanced']);
    expect(initial.selectInnate('iron'), isFalse);
    expect(initial.selectInnate('late'), isTrue);
    while (!initial.youthComplete) {
      if (initial.canChooseYouthFocus) initial.chooseYouthFocus(Ability.shoot);
      initial.playYouthYear();
    }
    initial.choosePosition(balance.defaultPosition);
    Career atAge(int age) => restoreCareer(balance, {
      ...initial.toSave(),
      'pastSeasons': List.generate(age - balance.age, (_) => [8, 45, 0, 0, 0, 0, initial.club, null]),
    });

    final young = atAge(27)..retire();
    expect(young.retired, isTrue);
    expect(young.skillDraw, isNull);
    final eligible = atAge(28)..retire();
    expect(eligible.skillDraw?.source, 'retirement');
    expect(eligible.revealSkillDraw(), isTrue);
    final firstCards = eligible.skillDraw!.cards!;
    expect(firstCards.toSet(), hasLength(3));
    expect(firstCards, everyElement(isNot(isIn(initial.selectableTalents))));

    final resumed = restoreCareer(balance, eligible.toSave());
    expect(resumed.skillDraw!.cards, firstCards);
    final chosen = firstCards.first;
    expect(resumed.selectSkillDraw(chosen), isTrue);
    expect(resumed.innate?.label, '晩成');
    final saved = restoreCareer(balance, resumed.toSave());
    expect(saved.unlockedTalents, {chosen});
    final next = Career(balance, '次の選手', unlockedTalents: saved.unlockedTalents);
    expect(next.selectInnate(chosen), isTrue);

    expect(atAge(33).retirementChoiceCount, 1);
    final veteran = atAge(34)..retire();
    expect(veteran.retirementChoiceCount, 2);
    expect(veteran.revealSkillDraw(), isTrue);
    final cards = veteran.skillDraw!.cards!;
    expect(veteran.selectSkillDraw(cards.first), isTrue);
    expect(veteran.unlockedTalents, isEmpty);
    final partial = restoreCareer(balance, veteran.toSave());
    expect(partial.skillDraw?.selected, [cards.first]);
    expect(partial.revealSkillDraw(reroll: true), isFalse);
    expect(partial.selectSkillDraw(cards.first), isFalse);
    expect(partial.selectSkillDraw(cards[1]), isTrue);
    expect(partial.skillDraw, isNull);
    expect(restoreCareer(balance, partial.toSave()).unlockedTalents, {cards.first, cards[1]});
  });

  test('成長は25歳から鈍り、通常は30歳、老兵は35歳にオフシーズンが減少に切り替わる', () {
    final config = jsonDecode(File('assets/game_balance.json').readAsStringSync()) as Map<String, dynamic>;
    config['aging']['offseasonPrizes'] = [{'gain': -4, 'weight': 1, 'style': 'loss'}];
    final balance = GameBalance(config);
    final initial = Career(balance, 'テスト選手');
    while (!initial.youthComplete) {
      if (initial.canChooseYouthFocus) initial.chooseYouthFocus(Ability.shoot);
      initial.playYouthYear();
    }
    initial.choosePosition(balance.defaultPosition);
    Career atAge(int age, {String trait = 'balanced'}) => restoreCareer(balance, {
      ...initial.toSave(),
      'innate': trait,
      'completedRounds': initial.totalWeeks,
      'pastSeasons': List.generate(age - balance.age, (_) => [8, 45, 0, 0, 0, 0, initial.club, null]),
    });

    expect([24, 25, 26, 30, 35, 40].map((age) => atAge(age).growthPoints(100)), [100, 95, 90, 70, 45, 20]);
    expect(atAge(25, trait: 'late').growthPoints(100), 138);
    expect(atAge(30).growthPoints(-6), -6);
    expect(atAge(29).trainingDeclineChance, 0);
    expect(atAge(30).trainingDeclineChance, .08);
    expect(atAge(34, trait: 'veteran').agingOffseason, isFalse);
    expect(atAge(34, trait: 'veteran').trainingDeclineChance, 0);
    expect(atAge(35, trait: 'veteran').trainingDeclineChance, .08);
    final oldest = atAge(35, trait: 'veteran');
    final camp = oldest.rollCamp(null);
    expect(camp.rolls, hasLength(5));
    expect(camp.total, -20);
    final restored = restoreCareer(balance, oldest.toSave());
    expect(restored.camp?.focus, isNull);
    expect(restored.camp?.total, -20);
  });

  test('旧セーブに能力値を補い、食事の判定を保存して同じ日の試合に戻れる', () {
    final config = jsonDecode(File('assets/game_balance.json').readAsStringSync()) as Map<String, dynamic>;
    config['careerEvents']['types']['foodCheck'].addAll({'goodFrom': 101, 'badThrough': 100});
    final balance = GameBalance(config);
    final career = Career(balance, 'テスト選手');
    while (!career.youthComplete) {
      if (career.canChooseYouthFocus) career.chooseYouthFocus(Ability.shoot);
      career.playYouthYear();
    }
    career.choosePosition(balance.defaultPosition);
    final legacy = jsonDecode(jsonEncode(career.toSave())) as Map<String, dynamic>;
    legacy.remove('youthBase');
    for (final ability in Ability.values.skip(6)) {
      legacy['abilities'].remove(ability.name);
      legacy['youthBonuses'].remove(ability.name);
    }
    legacy['abilities']['speed'] = 450;
    legacy['abilities']['physical'] = 450;
    legacy['day'] = 6;
    legacy['conditions'] = {'overeating': 17, 'rehab': 41};
    legacy['conditionProgress'] = {'foodCheckDay': 6};
    final restored = restoreCareer(balance, legacy);
    expect(restored.ability(Ability.concentration), balance.baseAbility(Ability.concentration));
    expect(restored.ability(Ability.speed), 450);
    expect(restored.processDay(), ScheduleStep.formEvent);
    restored.rollFormEvent();
    expect(restored.effectiveAbilities[Ability.speed], 378);
    expect(restored.effectiveAbilities[Ability.physical], 396);
    final savedRoll = restored.formRoll;
    final resumed = restoreCareer(balance, jsonDecode(jsonEncode(restored.toSave())));
    expect(resumed.formRoll, savedRoll);
    expect(resumed.resumeAfterDailyCondition(), isTrue);
    expect(resumed.processDay(), ScheduleStep.match);
    expect(resumed.weekday, 6);
  });

  test('日本1部リーグとカップを完走できる', () {
    final source = File('assets/game_balance.json').readAsStringSync();
    final config = jsonDecode(source) as Map<String, dynamic>;
    config['trainingEventChance'] = 0.0;
    config['hotStreak']['eventChance'] = 0.0;
    config['careerEvents']['chance'] = 0.0;
    config['injuryChance'] = {'min': 0, 'max': 0};
    config['matchInjury'].addAll({'min': 0, 'max': 0, 'serious': 0});
    final balance = GameBalance(config);
    final career = Career(balance, 'テスト選手');
    while (!career.youthComplete) {
      if (career.canChooseYouthFocus) career.chooseYouthFocus(Ability.shoot);
      career.playYouthYear();
    }
    career.choosePosition(balance.defaultPosition);
    expect(career.clubs.length, 154);
    expect(career.divisionClubs(1, 'spain').length, 20);
    expect(career.divisionClubs(1, 'germany').length, 18);
    expect(career.divisionClubs(1, 'italy').length, 20);
    expect(career.divisionClubs(1, 'france').length, 18);
    expect(career.divisionClubs(1, 'england').length, 20);
    expect(career.divisionClubs(1, 'belgium').length, 18);
    expect(career.divisionClubs(1).length, 20);
    expect(career.divisionClubs(2).length, 20);
    expect(career.totalWeeks, 38);
    while (!career.finished) {
      if (career.processDay() == ScheduleStep.match) {
        career.startFixture(simulated: true);
        if (!career.finished) career.advanceDay();
      }
    }
    expect(career.standings.every((row) => row.played == 38), isTrue);
    expect(career.standingsFor(2).every((row) => row.played == 38), isTrue);
    expect(career.standingsFor(1, 'england').every((row) => row.played == 38), isTrue);
    expect(career.standingsFor(1, 'belgium').every((row) => row.played == 34), isTrue);
    for (final league in ['spain', 'italy']) {
      expect(career.standingsFor(1, league).every((row) => row.played == 38), isTrue);
    }
    for (final league in ['germany', 'france']) {
      expect(career.standingsFor(1, league).every((row) => row.played == 34), isTrue);
    }
    final movement = career.leagueMovement!;
    expect(movement.relegated, career.standings.skip(17).map((row) => row.club));
    expect(movement.promoted.take(2), career.standingsFor(2).take(2).map((row) => row.club));
    expect(movement.playoff.length, 3);
    expect([for (var round = 0; round < 5; round++) career.cupResults(round).length], [4, 8, 4, 2, 1]);
    final save = jsonDecode(jsonEncode(career.toSave())) as Map<String, dynamic>;
    final restored = restoreCareer(balance, save);
    expect(restored.cupChampion, career.cupChampion);
    expect(restored.leagueMovement?.promoted, movement.promoted);
    expect(restored.standings.map((row) => row.points), career.standings.map((row) => row.points));
  });

  test('起用を保存し、途中出場と出番なしを区別する', () {
    final source = File('assets/game_balance.json').readAsStringSync();
    final config = jsonDecode(source) as Map<String, dynamic>;
    config['trainingEventChance'] = 0.0;
    config['hotStreak']['eventChance'] = 0.0;
    config['careerEvents']['chance'] = 0.0;
    config.remove('japan');
    config['injuryChance'] = {'min': 0, 'max': 0};
    config['matchInjury'].addAll({'min': 0, 'max': 0, 'serious': 0});
    config['lineup']['swing'] = 0;
    for (final profile in config['positionHighlights'].values) profile[0] = 0;
    config['matchDiscipline'].addAll({'yellowChance': 0.0, 'directRedChance': 0.0});
    final balance = GameBalance(config);
    final career = Career(balance, 'テスト選手');
    while (!career.youthComplete) {
      if (career.canChooseYouthFocus) career.chooseYouthFocus(Ability.shoot);
      career.playYouthYear();
    }
    career.choosePosition(balance.defaultPosition);
    Career atFixture(int opponentLevel) {
      final data = jsonDecode(jsonEncode(career.toSave())) as Map<String, dynamic>;
      for (final ability in Ability.values) data['abilities'][ability.name] = 450;
      for (final player in data['squads'][balance.club] as List) {
        if (player['position'] == career.position.code) {
          for (final ability in Ability.values) player['values'][ability.name] = opponentLevel;
        }
      }
      final seed = restoreCareer(balance, data);
      for (var day = 0; day < 6; day++) {
        expect(seed.processDay(), ScheduleStep.day);
      }
      expect(seed.processDay(), ScheduleStep.match);
      return restoreCareer(balance, jsonDecode(jsonEncode(seed.toSave())) as Map<String, dynamic>);
    }
    final substitute = atFixture(500);
    expect(substitute.fixture.role, MatchRole.substitute);
    expect(substitute.startFixture(), isNull);
    expect(substitute.pendingMatch.minute, greaterThan(60));
    final unused = atFixture(590);
    expect(unused.fixture.role, MatchRole.unused);
    final result = unused.startFixture()!;
    expect(result.minutes, 0);
    expect(result.rating, isNull);
    expect(result.commentary, '出番なし');
    expect(unused.completedRounds, 1);
  });

  test('練習の重点能力が伸び、保存した限界メニューでは複数の能力が下がる', () {
    final source = File('assets/game_balance.json').readAsStringSync();
    final config = jsonDecode(source) as Map<String, dynamic>;
    config['trainingEventChance'] = 1.0;
    config['hotStreak']['eventChance'] = 0.0;
    config['careerEvents']['chance'] = 0.0;
    config['injuryChance'] = {'min': 0, 'max': 0};
    config['matchInjury'].addAll({'min': 0, 'max': 0, 'serious': 0});
    config['riskTraining'] = {
      'chance': 1.0,
      'prizes': [{'gain': -8, 'weight': 1, 'style': 'loss'}],
    };
    final balance = GameBalance(config);
    final career = Career(balance, 'テスト選手');
    while (!career.youthComplete) {
      if (career.canChooseYouthFocus) career.chooseYouthFocus(Ability.dribble);
      career.playYouthYear();
    }
    career.choosePosition(balance.defaultPosition);
    expect(career.processDay(), ScheduleStep.training);
    expect(career.trainingChoices.toSet(), hasLength(4));
    expect(career.trainingChoices, contains(career.riskyTraining));
    final ordinaryCode = career.trainingChoices.firstWhere((code) => code != career.riskyTraining);
    final ordinary = career.rollTraining(ordinaryCode);
    expect(ordinary.changes.map((change) => change.ability), containsAll(balance.trainingFocus[ordinaryCode]!.abilities));
    expect(ordinary.changes.every((change) => change.gain > 0), isTrue);
    career.advanceDay();
    expect(career.processDay(), ScheduleStep.training);
    expect(career.trainingChoices, contains(ordinaryCode));
    final data = jsonDecode(jsonEncode(career.toSave())) as Map<String, dynamic>;
    final restored = restoreCareer(balance, data);
    expect(restored.trainingChoices, career.trainingChoices);
    expect(restored.riskyTraining, career.riskyTraining);
    expect(() => restored.rollTraining(restored.riskyTraining!), throwsStateError);
    final risky = restored.rollTraining(restored.riskyTraining!, risky: true);
    expect(risky.changes.length, 4);
    expect(risky.changes.fold(0, (sum, change) => sum + change.gain), -8);
    expect(risky.changes.every((change) => restored.ability(change.ability) == change.after), isTrue);
  });

  test('ケガで欠場する試合は結果まで進み、再開しても試合が加算されない', () {
    final config = jsonDecode(File('assets/game_balance.json').readAsStringSync()) as Map<String, dynamic>;
    final balance = GameBalance(config);
    final career = Career(balance, 'テスト選手');
    while (!career.youthComplete) {
      if (career.canChooseYouthFocus) career.chooseYouthFocus(Ability.shoot);
      career.playYouthYear();
    }
    career.choosePosition(balance.defaultPosition);
    final data = jsonDecode(jsonEncode(career.toSave())) as Map<String, dynamic>;
    data['day'] = 6;
    data['returnDay'] = 11;
    data['injuryLabel'] = 'ケガ';
    final injured = restoreCareer(balance, data);
    expect(injured.processDay(), ScheduleStep.matchResult);
    expect(injured.latestResult!.role, MatchRole.injured);
    expect(injured.latestResult!.minutes, 0);
    expect(injured.completedRounds, 1);
    final resumed = restoreCareer(balance, jsonDecode(jsonEncode(injured.toSave())));
    expect(resumed.finishInjuredFixture(), isFalse);
    expect(resumed.completedRounds, 1);
    expect(resumed.latestResult!.opponent, injured.latestResult!.opponent);
  });

  test('絶好調を保存し、出場2試合の後に終了できる', () {
    final config = jsonDecode(File('assets/game_balance.json').readAsStringSync()) as Map<String, dynamic>;
    config['trainingEventChance'] = 0.0;
    config['injuryChance'] = {'min': 0, 'max': 0};
    config['matchInjury'].addAll({'min': 0, 'max': 0, 'serious': 0});
    config['lineup']['starterGap'] = -1000;
    config['hotStreak']['eventChance'] = 1.0;
    config['hotStreak']['ratingMin'] = 0.0;
    config['careerEvents']['chance'] = 0.0;
    config['hotStreak']['jackpotFrom'] = 1;
    config['hotStreak']['continueChance'] = 0.0;
    final balance = GameBalance(config);
    final career = Career(balance, 'テスト選手');
    while (!career.youthComplete) {
      if (career.canChooseYouthFocus) career.chooseYouthFocus(Ability.shoot);
      career.playYouthYear();
    }
    career.choosePosition(balance.defaultPosition);
    ScheduleStep step;
    do {
      step = career.processDay();
    } while (step == ScheduleStep.day);
    expect(step, ScheduleStep.match);
    career.startFixture(simulated: true);
    expect(career.takeMatchHotEvent(), isTrue);
    final pending = restoreCareer(balance, jsonDecode(jsonEncode(career.toSave())));
    pending.rollFormEvent();
    final restored = restoreCareer(balance, jsonDecode(jsonEncode(pending.toSave())));
    expect(restored.formRoll, pending.formRoll);
    expect(restored.isOnHotStreak, isTrue);
    restored.advanceDay();
    for (var index = 0; index < 2; index++) {
      var step = restored.processDay();
      while (step == ScheduleStep.day) {
        step = restored.processDay();
      }
      expect(step, ScheduleStep.match);
      final result = restored.startFixture(simulated: true)!;
      expect(result.minutes, greaterThan(0));
      expect(result.logs.where((entry) => entry.rolls.isNotEmpty).length, greaterThanOrEqualTo(3));
      expect(result.hotStreakContinues, index == 0);
      restored.advanceDay();
    }
    expect(restored.isOnHotStreak, isFalse);
  });

  testWidgets('選手設定と能力値を引き継ぎ、自動で最後の試合履歴まで進める', (tester) async {
    final source = File('assets/game_balance.json').readAsStringSync();
    final config = jsonDecode(source) as Map<String, dynamic>;
    config['trainingEventChance'] = 0.0;
    config['hotStreak']['eventChance'] = 0.0;
    config['careerEvents']['chance'] = 0.0;
    config.remove('japan');
    config['lineup']['starterGap'] = -1000;
    config['targetOfferBonus'] = 1.0;
    config['injuryChance'] = {'min': 0, 'max': 0};
    config['matchInjury'].addAll({'min': 0, 'max': 0, 'serious': 0});
    config['traits']['skillDraw']['seasonMatchChance'] = 0.0;
    final balance = GameBalance(config);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final app = PitchCareerApp(balance: balance, preferences: preferences);
    await tester.pumpWidget(app);

    Future<void> reopen() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
    }

    Future<void> tap(String label) async {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Finder drawOptions() => find.byWidgetPredicate((widget) {
      final key = widget.key;
      return key is ValueKey<String> && key.value.startsWith('draw-option-');
    });

    Future<void> selectDraw({bool reroll = false}) async {
      await tap('候補を見る');
      await tester.pump(const Duration(milliseconds: 900));
      expect(drawOptions(), findsNWidgets(3));
      if (reroll) {
        await tap('もう一度引く（1回まで）');
        await tester.pump(const Duration(milliseconds: 900));
        await reopen();
        expect(find.text('引き直し済み'), findsOneWidget);
        expect(find.text('もう一度引く（1回まで）'), findsNothing);
      }
      await tester.ensureVisible(drawOptions().first);
      await tester.tap(drawOptions().first);
      await tester.pumpAndSettle();
    }

    await tap('新しいキャリア');
    await tap('右足');
    await tap('左足');
    await tap('日本');
    await tap('韓国');
    await tap('1月');
    await tap('2月');
    await tap('1日');
    await tap('4日');
    await tap('早熟');
    await tap('晩成');
    expect(find.text('ポジション'), findsNothing);
    await tap('キャリアを始める');
    final rollButton = find.widgetWithText(FilledButton, 'この年の成長を見る');
    for (final year in balance.youthYears) {
      expect(find.text(year.prompt), findsOneWidget);
      expect(find.text('ポジション選択へ'), findsNothing);
      if (year.age == balance.youthFocusAge) {
        expect(tester.widget<FilledButton>(rollButton).onPressed, isNull);
        expect(find.byType(ChoiceChip), findsNWidgets(Ability.values.length));
        final focusChip = find.widgetWithText(ChoiceChip, Ability.shoot.label);
        await tester.ensureVisible(focusChip);
        await tester.tap(focusChip);
        await tester.pumpAndSettle();
      } else {
        expect(find.byType(ChoiceChip), findsNothing);
        if (year.age > balance.youthFocusAge) expect(find.text('育成方針　シュート'), findsOneWidget);
      }
      expect(tester.widget<FilledButton>(rollButton).onPressed, isNotNull);
      await tester.ensureVisible(rollButton);
      await tester.tap(rollButton);
      await tester.pump();
      expect(rollButton, findsNothing);
      expect(find.text('${year.age}歳の成長'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2500));
      await tester.pumpAndSettle();
    }
    expect(find.text('${balance.age}歳、プロへ。'), findsOneWidget);
    await tap('ポジション選択へ');
    await tap(balance.defaultPosition.optionLabel);
    await tap(balance.positions['CB']!.optionLabel);
    expect(find.text('初期能力値'), findsOneWidget);
    expect(find.text('+150'), findsNothing);
    expect(find.textContaining('好きなポジションを選ぶこともできます'), findsOneWidget);
    await tap('このポジションでオファーを見る');
    expect(find.text('プロ契約オファー'), findsOneWidget);
    final firstOffer = find.byKey(const ValueKey('debut-offer-0'));
    final offerLabel = (tester.widget<FilledButton>(firstOffer).child as Text).data!;
    final debutClub = offerLabel.replaceFirst(RegExp(r'に入団する$'), '');
    await reopen();
    expect((tester.widget<FilledButton>(firstOffer).child as Text).data, offerLabel);
    await tap(offerLabel);
    await selectDraw(reroll: true);
    await tap('選手');
    expect(find.textContaining('CB · 韓国 · 左足 · 2月4日生まれ'), findsOneWidget);
    await tap('日程');
    expect(find.text('休節'), findsOneWidget);
    await reopen();
    expect(find.text('休節'), findsOneWidget);
    await tap('ホーム');
    expect(find.text('疲労値 15 / 100'), findsOneWidget);
    await tap('移籍');
    expect(find.text('推定市場価値'), findsOneWidget);
    expect(find.text('オファーはシーズン終了時に決まります'), findsOneWidget);
    await tap('クラブを選ぶ');
    final target = balance.squadBases.keys.firstWhere((club) => club != debutClub);
    await tap(target);
    await tap('目標を確定');
    await reopen();
    expect(find.text('今季の目標クラブに設定済み'), findsOneWidget);
    expect(find.text('目標を確定'), findsNothing);
    await tap(target);
    await tap('移籍へ戻る');
    await tap('リーグ');
    expect(find.text('シーズン1 · 7クラブ · 全7節 · 0節終了'), findsOneWidget);
    final clubInStandings = find.descendant(
      of: find.byKey(const ValueKey('league-standings')),
      matching: find.widgetWithText(TextButton, debutClub),
    );
    await tester.ensureVisible(clubInStandings);
    await tester.tap(clubInStandings);
    await tester.pumpAndSettle();
    expect(find.text('所属選手（16人）'), findsOneWidget);
    await tap('順位表へ戻る');
    await tap('選手スタッツ');
    expect(find.text('得点王'), findsOneWidget);
    await tap('ホーム');
    await tap('軽め');
    await tap('日程を進める');
    final schedule = balance.leagueScheduleFor(debutClub);
    for (var index = 0; index < schedule.length; index++) {
      for (var day = 0; day < 7; day++) {
        await tester.pump(const Duration(milliseconds: 550));
      }
      final hasFixture = schedule[index].any((pair) => pair.club == debutClub || pair.opponent == debutClub);
      if (!hasFixture) {
        expect(find.text('試合開始'), findsNothing);
        continue;
      }
      expect(find.text('試合開始'), findsOneWidget);
      expect(find.text('試合終了'), findsNothing);
      if (index == 0) {
        expect(find.text('試合ログ'), findsOneWidget);
        expect(find.text('キックオフ前です。'), findsOneWidget);
        expect(find.text('練習方針'), findsNothing);
        final help = find.byTooltip('試合の判定の説明');
        await tester.ensureVisible(help);
        await tester.tap(help);
        await tester.pumpAndSettle();
        expect(find.textContaining('5.6 ＋ 4.4 ＝ 10.0'), findsOneWidget);
        await tap('閉じる');
        await reopen();
        expect(find.text('試合開始'), findsOneWidget);
      }
      await tap('試合開始');
      expect(find.text('試合終了'), findsOneWidget);
      if (index == 0) {
        expect(find.text('試合ログ'), findsOneWidget);
        expect(find.textContaining('選手交代'), findsWidgets);
        expect(find.text('練習方針'), findsNothing);
        await reopen();
        expect(find.text('試合終了'), findsOneWidget);
      }
      await tap(index == balance.totalWeeks - 1 ? '最終成績を見る' : '次の日へ');
    }

    expect(find.text('シーズン1終了'), findsOneWidget);
    expect(find.text('最終能力値'), findsOneWidget);
    final lastPairing = schedule.last.firstWhere((pair) => pair.club == debutClub || pair.opponent == debutClub);
    final lastOpponent = lastPairing.club == debutClub ? lastPairing.opponent : lastPairing.club;
    expect(find.textContaining(lastOpponent), findsOneWidget);
    await tap('リーグ順位表');
    expect(find.text('シーズン1 · 7クラブ · 全7節 · 7節終了'), findsOneWidget);
    await tap('ホーム');
    await reopen();
    expect(find.text('シーズン1終了'), findsOneWidget);
    await tap('翌シーズンへ');
    expect(find.text('オフシーズン合宿'), findsOneWidget);
    expect(find.text('翌シーズンへ'), findsNothing);
    await tap('シーズン成績へ');
    final transfers = find.textContaining('移籍（オファー');
    await tester.ensureVisible(transfers);
    await tester.tap(transfers);
    await tester.pumpAndSettle();
    final accept = find.byKey(ValueKey('offer-$target'));
    await tester.ensureVisible(accept);
    await tester.tap(accept);
    await tester.pumpAndSettle();
    await reopen();
    expect(find.text('受諾済み'), findsOneWidget);
    await tap('${target}で翌シーズンへ');
    await reopen();
    expect(find.text('オフシーズン合宿'), findsOneWidget);
    expect(find.text('${target}で翌シーズンへ'), findsNothing);
    final campChoices = find.byWidgetPredicate((widget) => widget is OutlinedButton &&
        widget.key is ValueKey<String> && (widget.key as ValueKey<String>).value.startsWith('camp-focus-'));
    expect(campChoices, findsNWidgets(4));
    await tester.ensureVisible(campChoices.first);
    await tester.tap(campChoices.first);
    await tester.pumpAndSettle();
    await reopen();
    expect(find.text('1回目'), findsOneWidget);
    expect(find.text('5回目'), findsOneWidget);
    expect(find.textContaining('合計 '), findsOneWidget);
    await tap('スキル候補へ');
    await selectDraw();
    await tap('${target}で翌シーズンへ');
    await reopen();
    expect(find.textContaining(target), findsWidgets);
    await tap('選手');
    expect(find.textContaining('シーズン1 · $debutClub ·'), findsOneWidget);
    expect(find.textContaining('18歳 · CB'), findsOneWidget);
    expect(find.text('過去のシーズン'), findsOneWidget);
    await tap('ホーム');
    expect(find.text('日程を進める'), findsOneWidget);
    await tap('リーグ');
    expect(find.text('シーズン2 · 7クラブ · 全7節 · 0節終了'), findsOneWidget);
    await tap('移籍');
    expect(find.text('クラブを選ぶ'), findsOneWidget);
  });
}
