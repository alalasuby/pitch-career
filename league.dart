part of 'career.dart';

class SeasonRecord {
  const SeasonRecord(this.place, this.points, this.appearances, this.goals, this.assists, this.ratingTotal, this.club, {this.cupWinner, this.tier, this.league});

  final int place;
  final int points;
  final int appearances;
  final int goals;
  final int assists;
  final double ratingTotal;
  final String club;
  final String? cupWinner;
  final int? tier;
  final String? league;
}

typedef LeaguePairing = ({String club, String opponent});
typedef ScheduledMatch = ({String opponent, bool isHome, int? cupRound});
typedef LeaguePlayerStats = ({int played, int goals, int assists, int ratingTenths});
const emptyLeaguePlayerStats = (played: 0, goals: 0, assists: 0, ratingTenths: 0);

class MarketValuation {
  const MarketValuation({required this.season, required this.round, required this.value, this.restored = false, this.totalRounds});

  final int season;
  final int round;
  final int value;
  final bool restored;
  final int? totalRounds;

  String label(int totalRounds) {
    if (restored) return 'シーズン$season · 引継ぎ時';
    if (round == 0) return 'プロデビュー';
    return 'シーズン$season · ${round == (this.totalRounds ?? totalRounds) ? '終了時' : '折り返し'}';
  }
}
const cupStages = ['予備ラウンド', '2回戦', '準々決勝', '準決勝', '決勝'];

class JapanLeague {
  JapanLeague(Map<String, dynamic> data)
    : name = data['name'] as String,
      country = data['country'] as String,
      startClub = data['startClub'] as String,
      divisionTwoStartClub = data['divisionTwoStartClub'] as String,
      divisionTwoName = data['divisionTwoName'] as String,
      cupName = data['cupName'] as String,
      cupWeeks = List<int>.from(data['cupWeeks'] as List),
      clubs = (data['clubs'] as Map<String, dynamic>).map((key, value) => MapEntry(key, value['base'] as int)),
      divisionTwo = (data['divisionTwo'] as Map<String, dynamic>).map((key, value) => MapEntry(key, value['base'] as int)),
      colors = {
        for (final table in ['clubs', 'divisionTwo'])
          for (final entry in (data[table] as Map<String, dynamic>).entries) entry.key: entry.value['color'] as String,
      };

  final String name;
  final String country, startClub, divisionTwoStartClub, divisionTwoName;
  final String cupName;
  final List<int> cupWeeks;
  final Map<String, int> clubs, divisionTwo;
  late final Map<String, int> allClubs = {...clubs, ...divisionTwo};
  final Map<String, String> colors;
}

class InternationalLeague {
  InternationalLeague(Map<String, dynamic> data)
    : name = data['name'] as String,
      country = data['country'] as String,
      clubs = (data['clubs'] as Map<String, dynamic>).map((key, value) => MapEntry(key, value['base'] as int)),
      colors = (data['clubs'] as Map<String, dynamic>).map((key, value) => MapEntry(key, value['color'] as String)),
      familyNames = List<String>.from(data['playerNames']['family'] as List),
      givenNames = List<String>.from(data['playerNames']['given'] as List);

  final String name, country;
  final Map<String, int> clubs;
  final Map<String, String> colors;
  final List<String> familyNames, givenNames;
}

class DebutOfferSettings {
  DebutOfferSettings(Map<String, dynamic> data)
    : count = data['count'] as int,
      domesticPriority = data['domesticPriority'] as int,
      foreignChance = (data['foreignChance'] as num).toDouble(),
      targetGap = data['targetGap'] as int,
      fitScale = data['fitScale'] as int;

  final int count, domesticPriority, targetGap, fitScale;
  final double foreignChance;
}

class LeagueMovement {
  const LeagueMovement(this.promoted, this.relegated, this.playoff);

  final List<String> promoted, relegated;
  final List<LeagueResult> playoff;

  static String playoffWinner(LeagueResult result) =>
      result.goals >= result.opponentGoals ? result.club : result.opponent;
}

class CupResult extends LeagueResult {
  const CupResult(super.week, super.club, super.opponent, super.goals, super.opponentGoals, this.pk);

  final List<int>? pk;
  String get winner => goals == opponentGoals
      ? (pk![0] > pk![1] ? club : opponent)
      : (goals > opponentGoals ? club : opponent);
}

List<int> _shootout(Random random) {
  final high = 4 + random.nextInt(2);
  return random.nextBool() ? [high, high - 1] : [high - 1, high];
}

List<List<LeaguePairing>> _makeLeagueSchedule(String ownClub, Iterable<String> clubs, {bool doubleRound = false}) {
  final rotation = doubleRound ? <String?>[...clubs] : <String?>[ownClub, ...clubs.where((club) => club != ownClub)];
  final hasBye = rotation.length.isOdd;
  if (hasBye) rotation.add(null);
  final rounds = <List<LeaguePairing>>[];
  for (var index = 0; index < rotation.length - 1; index++) {
    final fixtures = <LeaguePairing>[];
    for (var slot = 0; slot < rotation.length ~/ 2; slot++) {
      final club = rotation[slot];
      final opponent = rotation[rotation.length - 1 - slot];
      if (club != null && opponent != null) {
        fixtures.add(doubleRound && index.isOdd ? (club: opponent, opponent: club) : (club: club, opponent: opponent));
      }
    }
    rounds.add(List.unmodifiable(fixtures));
    rotation.insert(1, rotation.removeLast());
  }
  if (hasBye) {
    final bye = rounds.removeAt(0);
    rounds.insert((rounds.length + 1) ~/ 2, bye);
  }
  return List.unmodifiable([
    ...rounds,
    if (doubleRound)
      for (final fixtures in rounds)
        List<LeaguePairing>.unmodifiable(fixtures.map((pair) => (club: pair.opponent, opponent: pair.club))),
  ]);
}

class LeagueResult {
  const LeagueResult(this.week, this.club, this.opponent, this.goals, this.opponentGoals);

  final int week;
  final String club;
  final String opponent;
  final int goals;
  final int opponentGoals;

  bool includes(String name) => club == name || opponent == name;
  String opponentOf(String name) => name == club ? opponent : club;
  int scoredBy(String name) => name == club ? goals : opponentGoals;
}

class LeagueStanding {
  LeagueStanding(this.club);

  final String club;
  int _wins = 0;
  int _draws = 0;
  int _losses = 0;
  int _scored = 0;
  int _conceded = 0;
  int _cleanSheets = 0;
  final _form = <LeagueResult>[];

  int get wins => _wins;
  int get draws => _draws;
  int get losses => _losses;
  int get scored => _scored;
  int get conceded => _conceded;
  int get played => wins + draws + losses;
  int get points => 3 * wins + draws;
  int get goalDifference => scored - conceded;
  int get cleanSheets => _cleanSheets;
  List<LeagueResult> get form => List.unmodifiable(_form);

  void _record(LeagueResult match) {
    final scored = match.scoredBy(club);
    final conceded = match.scoredBy(match.opponentOf(club));
    _scored += scored;
    _conceded += conceded;
    if (conceded == 0) _cleanSheets++;
    _form.add(match);
    if (_form.length > 5) _form.removeAt(0);
    if (scored > conceded) {
      _wins++;
    } else if (scored == conceded) {
      _draws++;
    } else {
      _losses++;
    }
  }
}
