import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/local_event_store.dart';
import '../../domain/match_summary.dart';
import '../../domain/models.dart';
import '../../domain/roster_sync_planner.dart';
import '../../domain/team_profile.dart';
import '../../domain/tournament_engine.dart';
import '../../domain/user_profile.dart';
import '../../theme/crease_theme.dart';
import '../../widgets/crease_ui.dart';
import '../../widgets/glass_surface.dart';
import '../auth/auth_sheet.dart';
import '../live/live_tab_view.dart';
import '../profile/profile_screen.dart';
import '../quick_match/quick_match_sheet.dart';
import '../scorecard/match_schedule_poster.dart';
import '../scorecard/scorecard_screen.dart';
import '../scoring/scorer_handover_sheets.dart';
import '../scoring/scoring_screen.dart';
import '../search/search_screen.dart';
import '../teams/teams_tab_view.dart';
import '../tournaments/create_tournament_sheet.dart';
import '../tournaments/tournament_detail_screen.dart';
import 'widgets/home_match_cards.dart';
import 'widgets/home_matches_widgets.dart';
import 'widgets/home_shell_widgets.dart';
import 'widgets/home_tournaments_slivers.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const int _filterRailThreshold = 5;
  static const int _allUpcomingCap = 4;
  static const int _allCompletedCap = 10;
  static const int _completedPageSize = 20;

  final _resumeThrottle = ResumeSyncThrottle();
  final _liveCountThrottle =
      ResumeSyncThrottle(cooldown: const Duration(seconds: 30));
  final ScrollController _matchesScrollCtrl = ScrollController();
  final ScrollController _teamsScrollCtrl = ScrollController();
  final ScrollController _tournamentsScrollCtrl = ScrollController();
  bool _liveTabMounted = false;
  MatchStatusCounts _statusCounts = const MatchStatusCounts();
  List<MatchSummaryEntry> _liveSummaries = [];
  List<MatchSummaryEntry> _upcomingSummaries = [];
  List<MatchSummaryEntry> _completedSummaries = [];
  bool _hasMoreUpcoming = false;
  bool _hasMoreCompleted = false;
  MatchSummaryCursor? _completedCursor;
  bool _loadingMoreCompleted = false;
  List<MatchSummaryEntry>? _allSummariesCache;
  bool _loadingAllSummaries = false;
  List<DerivedMatchState>? _tournamentDerivedMatches;
  bool _loadingTournamentMatches = false;
  List<Tournament> _tournaments = [];
  List<TeamProfile> _teams = [];
  Map<String, List<String>> _knownRosters = {};
  UserProfile _profile = const UserProfile();
  bool _loading = true;
  bool _loadingMatches = false;
  bool _reloadMatchesQueued = false;
  bool _fetchingPublicLiveCount = false;
  int _navIndex = 0;
  int _publicLiveCount = 0;
  bool _refreshingRostersOnResume = false;
  HomeMatchFilter _matchFilter = HomeMatchFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    LocalEventStore.instance.directoryNotifier.addListener(_onDirectoryChanged);
    _loadMatches();
  }

  @override
  void dispose() {
    _matchesScrollCtrl.dispose();
    _teamsScrollCtrl.dispose();
    _tournamentsScrollCtrl.dispose();
    WidgetsBinding.instance.removeObserver(this);
    LocalEventStore.instance.directoryNotifier
        .removeListener(_onDirectoryChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    if (!_resumeThrottle.shouldSync()) return;
    unawaited(_refreshRostersOnResume());
  }

  Future<void> _refreshRostersOnResume() async {
    if (_refreshingRostersOnResume) return;
    _refreshingRostersOnResume = true;
    try {
      await LocalEventStore.instance.pullRostersForLocalTeams();
      _resumeThrottle.markSynced();
    } finally {
      _refreshingRostersOnResume = false;
    }
  }

  void _onDirectoryChanged() {
    if (!mounted || _loading) return;
    _loadMatches(refreshDirectory: false, refreshLiveCount: false);
  }

  Map<String, List<String>> _deriveKnownRosters(
    List<TeamProfile> teams,
    List<Tournament> tournaments,
    Iterable<MatchConfig> matchConfigs,
  ) {
    final rosters = <String, List<String>>{};
    void merge(String teamName, List<String> players) {
      final key = teamName.trim();
      if (key.isEmpty) return;
      final list = rosters.putIfAbsent(key, () => <String>[]);
      for (final p in players) {
        final trimmed = p.trim();
        if (trimmed.isEmpty ||
            LocalEventStore.isPlaceholderPlayerName(trimmed)) {
          continue;
        }
        if (!list.any((e) => e.toLowerCase() == trimmed.toLowerCase())) {
          list.add(trimmed);
        }
      }
    }

    for (final t in teams) {
      merge(t.name, t.players);
    }
    final savedNameById = {for (final t in teams) t.id: t.name};
    final dir = LocalEventStore.instance.directory;
    for (final cfg in matchConfigs) {
      final aNames = cfg.teamAPlayerIds
          .map((id) => dir.resolvePlayerName(id, adHocPlayers: cfg.adHocPlayers))
          .where((n) => n.isNotEmpty)
          .toList();
      final bNames = cfg.teamBPlayerIds
          .map((id) => dir.resolvePlayerName(id, adHocPlayers: cfg.adHocPlayers))
          .where((n) => n.isNotEmpty)
          .toList();
      if (cfg.teamAId == null) {
        if (!cfg.teamA.trim().endsWith('(2)')) {
          merge(cfg.teamA, aNames);
        }
      } else if (savedNameById.containsKey(cfg.teamAId)) {
        merge(savedNameById[cfg.teamAId]!, aNames);
      }
      if (cfg.teamBId == null) {
        if (!cfg.teamB.trim().endsWith('(2)')) {
          merge(cfg.teamB, bNames);
        }
      } else if (savedNameById.containsKey(cfg.teamBId)) {
        merge(savedNameById[cfg.teamBId]!, bNames);
      }
    }
    return rosters;
  }

  Future<List<MatchSummaryEntry>> _ensureAllSummariesLoaded({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _allSummariesCache != null) {
      return _allSummariesCache!;
    }
    if (_loadingAllSummaries) return _allSummariesCache ?? const [];
    _loadingAllSummaries = true;
    try {
      final summaries =
          await LocalEventStore.instance.loadAllSummariesLightweight();
      if (!mounted) return summaries;
      setState(() {
        _allSummariesCache = summaries;
      });
      return summaries;
    } finally {
      _loadingAllSummaries = false;
    }
  }

  Future<void> _ensureTournamentMatchesLoaded({
    bool forceRefresh = false,
  }) async {
    if (_loadingTournamentMatches) return;
    if (!forceRefresh && _tournamentDerivedMatches != null) return;
    _loadingTournamentMatches = true;
    try {
      final tMatches =
          await LocalEventStore.instance.getTournamentDerivedMatchesBatched();
      if (!mounted) return;
      setState(() {
        _tournamentDerivedMatches = tMatches;
      });
    } finally {
      _loadingTournamentMatches = false;
    }
  }

  Future<void> _loadMatches({
    bool refreshDirectory = true,
    bool refreshLiveCount = true,
  }) async {
    if (_loadingMatches) {
      _reloadMatchesQueued = true;
      return;
    }
    _loadingMatches = true;
    try {
      final store = LocalEventStore.instance;
      if (refreshDirectory) {
        await store.refreshDirectory();
      }
      final metaResults = await Future.wait<Object?>([
        store.getMatchStatusCounts(),
        store.listTournaments(),
        store.listTeams(),
        store.getUserProfile(),
        store.listRecentMatchConfigs(limit: 30),
      ]);
      final counts = metaResults[0]! as MatchStatusCounts;
      final tournaments = metaResults[1]! as List<Tournament>;
      final teams = metaResults[2]! as List<TeamProfile>;
      final profile = metaResults[3]! as UserProfile;
      final recentConfigs = metaResults[4]! as List<MatchConfig>;

      final effectiveFilter = counts.total > _filterRailThreshold
          ? _matchFilter
          : HomeMatchFilter.all;

      var live = <MatchSummaryEntry>[];
      var upcoming = <MatchSummaryEntry>[];
      var completed = <MatchSummaryEntry>[];
      var hasMoreUpcoming = false;
      var hasMoreCompleted = false;
      MatchSummaryCursor? completedCursor;

      switch (effectiveFilter) {
        case HomeMatchFilter.all:
          final slice = await store.loadHomeSummaryAllSlice(
            upcomingLimit: _allUpcomingCap,
            completedLimit: _allCompletedCap,
          );
          live = slice.live;
          upcoming = slice.upcoming;
          completed = slice.completed;
          hasMoreUpcoming = slice.hasMoreUpcoming;
          hasMoreCompleted = slice.hasMoreCompleted;
          break;
        case HomeMatchFilter.live:
          live = await store.loadLiveSummaries();
          break;
        case HomeMatchFilter.upcoming:
          upcoming = await store.loadUpcomingSummaries();
          break;
        case HomeMatchFilter.completed:
          final pageSize = _completedSummaries.length > _completedPageSize
              ? _completedSummaries.length
              : _completedPageSize;
          final page = await store.loadCompletedSummariesPage(limit: pageSize);
          completed = page.items;
          hasMoreCompleted = page.hasMore;
          completedCursor = page.nextCursor;
          break;
      }

      final knownRosters = _deriveKnownRosters(teams, tournaments, recentConfigs);
      if (!mounted) return;
      setState(() {
        _statusCounts = counts;
        _matchFilter = effectiveFilter;
        _liveSummaries = live;
        _upcomingSummaries = upcoming;
        _completedSummaries = completed;
        _hasMoreUpcoming = hasMoreUpcoming;
        _hasMoreCompleted = hasMoreCompleted;
        _completedCursor = completedCursor;
        _allSummariesCache = null;
        _tournamentDerivedMatches = null;
        _tournaments = tournaments;
        _teams = teams;
        _knownRosters = knownRosters;
        _profile = profile;
        _loading = false;
      });
      if (_navIndex == 2) {
        unawaited(_ensureAllSummariesLoaded(forceRefresh: true));
      } else if (_navIndex == 3) {
        unawaited(_ensureTournamentMatchesLoaded(forceRefresh: true));
      }
      if (refreshLiveCount) {
        unawaited(_refreshPublicLiveCount());
      }
    } finally {
      _loadingMatches = false;
      if (_reloadMatchesQueued && mounted) {
        _reloadMatchesQueued = false;
        unawaited(
          _loadMatches(refreshDirectory: false, refreshLiveCount: false),
        );
      }
    }
  }

  Future<void> _refreshPublicLiveCount({bool force = false}) async {
    if (_fetchingPublicLiveCount) return;
    if (!force && !_liveCountThrottle.shouldSync()) return;
    _fetchingPublicLiveCount = true;
    try {
      final count = await LocalEventStore.instance.fetchPublicLiveCount();
      _liveCountThrottle.markSynced();
      if (!mounted) return;
      if (count != _publicLiveCount) {
        setState(() => _publicLiveCount = count);
      }
    } finally {
      _fetchingPublicLiveCount = false;
    }
  }

  Future<void> _toggleMatchVisibility(MatchSummaryEntry match) async {
    final goPublic = !match.config.isPublicLive;
    if (goPublic && !isSignedInAccount()) {
      final ok = await requireSignedInAccount(
        context,
        title: 'Sign in to broadcast live',
        subtitle:
            'Public matches sync live to the Crease Live tab under your account.',
      );
      if (!ok || !mounted) return;
    }
    final nextVis = goPublic
        ? BroadcastVisibility.public
        : BroadcastVisibility.unlisted;
    await LocalEventStore.instance.setMatchVisibility(
      match.config.id,
      nextVis,
    );
    await _refreshSingleMatch(match.config.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            goPublic
                ? 'Match is now public on the Live tab.'
                : 'Match switched to Unlisted (link only).',
          ),
        ),
      );
    unawaited(_refreshPublicLiveCount(force: true));
  }

  Future<void> _refreshProfileOnly() async {
    final profile = await LocalEventStore.instance.getUserProfile();
    if (!mounted) return;
    setState(() => _profile = profile);
  }

  Future<void> _refreshTeamsOnly() async {
    final teams = await LocalEventStore.instance.listTeams();
    final recentConfigs =
        await LocalEventStore.instance.listRecentMatchConfigs(limit: 30);
    if (!mounted) return;
    setState(() {
      _teams = teams;
      _knownRosters = _deriveKnownRosters(teams, _tournaments, recentConfigs);
    });
  }

  Future<void> _refreshSingleMatch(String matchId) async {
    _allSummariesCache = null;
    _tournamentDerivedMatches = null;
    await _loadMatches(refreshDirectory: false, refreshLiveCount: false);
  }

  Future<void> _refreshTournament(String tournamentId) async {
    _allSummariesCache = null;
    _tournamentDerivedMatches = null;
    await _loadMatches(refreshDirectory: false, refreshLiveCount: false);
    if (mounted) {
      await _ensureTournamentMatchesLoaded(forceRefresh: true);
    }
  }

  Future<void> _createTeam() async {
    final team = await showCreateTeamSheet(
      context,
      existingTeamNames: _teams.map((t) => t.name).toList(),
    );
    if (team == null) return;
    await LocalEventStore.instance.saveTeam(team);
    LocalEventStore.instance.syncTeamToSupabase(team.id);
    final summaries = await _ensureAllSummariesLoaded();
    if (!mounted) return;
    await Navigator.of(context).push(
      CreasePageRoute(
        builder: (_) => TeamDetailScreen(
          teamName: team.name,
          savedProfile: team,
          initialRoster: team.players,
          matchSummaries: summaries,
        ),
      ),
    );
    _refreshTeamsOnly();
  }

  Future<void> _createTournament() async {
    final ok = await requireSignedInAccount(
      context,
      title: 'Sign in to create a tournament',
      subtitle:
          'Tournaments sync standings, NRR, and fixtures across participating teams.',
    );
    if (!ok || !mounted) return;
    final tournament = await showCreateTournamentSheet(context);
    if (tournament == null || !mounted) return;
    setState(() {
      _tournaments = [
        tournament,
        ..._tournaments.where((t) => t.id != tournament.id),
      ];
    });
    await Navigator.of(context).push(
      CreasePageRoute(
        builder: (_) => TournamentDetailScreen(tournamentId: tournament.id),
      ),
    );
    _refreshTournament(tournament.id);
  }

  Future<void> _createQuickMatch({bool scheduleMode = false}) async {
    final myTeam = _teams.where((t) => t.isMyTeam).firstOrNull?.name;
    final config = await showQuickMatchSheet(
      context,
      initialKnownTeams: _knownRosters,
      defaultMyTeamName: myTeam,
      initialScheduleMode: scheduleMode,
    );
    if (config == null) return;
    await LocalEventStore.instance.saveMatch(config);
    if (config.isScheduled && LocalEventStore.instance.isSignedInAccount) {
      try {
        await LocalEventStore.instance.ensureMatchSyncedToSupabase(config.id);
      } catch (_) {}
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      CreasePageRoute(
        builder: (_) => config.isScheduled
            ? ScorecardScreen(matchId: config.id)
            : ScoringScreen(matchId: config.id),
      ),
    );
    _refreshSingleMatch(config.id);
  }

  Future<void> _openMatch(String matchId) async {
    await Navigator.of(context).push(
      CreasePageRoute(builder: (_) => ScoringScreen(matchId: matchId)),
    );
    _refreshSingleMatch(matchId);
  }

  Future<void> _openScorecard(String matchId) async {
    await Navigator.of(context).push(
      CreasePageRoute(builder: (_) => ScorecardScreen(matchId: matchId)),
    );
    _refreshSingleMatch(matchId);
  }

  Future<void> _confirmDeleteMatch(MatchSummaryEntry match) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${match.config.title}?'),
        content: const Text(
          'This removes the match and its ball-by-ball scorecard from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.crease.wicketRed,
              foregroundColor: context.crease.onWicketRed,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await LocalEventStore.instance.deleteMatch(match.config.id);
    _refreshSingleMatch(match.config.id);
  }

  Future<void> _joinAsScorer() async {
    final ok = await requireSignedInAccount(
      context,
      title: 'Sign in to join as a scorer',
      subtitle: 'Co-scoring syncs live balls across devices under your account.',
    );
    if (!ok || !mounted) return;
    final matchId = await showJoinAsScorerSheet(context);
    if (matchId == null || !mounted) return;
    await _openMatch(matchId);
  }

  Future<void> _openSearch() async {
    await Navigator.of(context).push(
      CreasePageRoute(
        builder: (_) => SearchScreen(
          localMatchSummaries: _allSummariesCache,
          onSummariesLoaded: (summaries) {
            if (!mounted) return;
            _allSummariesCache = summaries;
          },
          localTeams: _teams,
          localTournaments: _tournaments,
        ),
      ),
    );
    if (!mounted) return;
    _loadMatches();
  }

  Future<void> _openProfile() async {
    final versionBefore = LocalEventStore.accountDataVersion.value;
    String? uidBefore;
    try {
      uidBefore = Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {}

    await Navigator.of(context).push(
      CreasePageRoute(builder: (_) => const ProfileScreen()),
    );
    if (!mounted) return;

    String? uidAfter;
    try {
      uidAfter = Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {}

    if (LocalEventStore.accountDataVersion.value != versionBefore ||
        uidAfter != uidBefore) {
      await _loadMatches();
    } else {
      await _refreshProfileOnly();
    }
  }

  bool get _isGuestAccount => !isSignedInAccount();

  Future<void> _refreshAndSync() async {
    await LocalEventStore.instance.syncAllPendingToSupabase();
    await LocalEventStore.instance.pullLatestForMyTeams();
    await _loadMatches();
  }

  String _headingForTab(int tabIndex) => switch (tabIndex) {
        1 => 'Live',
        2 => 'My Teams',
        3 => 'My Tournaments',
        _ => 'Crease',
      };

  Widget _headerSliver(int tabIndex) {
    return HomeHeaderSliver(
      navIndex: tabIndex,
      heading: _headingForTab(tabIndex),
      profile: _profile,
      isGuestAccount: _isGuestAccount,
      onOpenSearch: _openSearch,
      onOpenProfile: _openProfile,
    );
  }

  ScrollController? _scrollControllerForTab(int tabIndex) => switch (tabIndex) {
        0 => _matchesScrollCtrl,
        2 => _teamsScrollCtrl,
        3 => _tournamentsScrollCtrl,
        _ => null,
      };

  int _filterLoadSeq = 0;

  Future<void> _selectMatchFilter(
    HomeMatchFilter filter, {
    bool scrollToTop = false,
  }) async {
    final seq = ++_filterLoadSeq;
    setState(() {
      _matchFilter = filter;
    });
    if (scrollToTop && _matchesScrollCtrl.hasClients) {
      final disableAnim = MediaQuery.disableAnimationsOf(context);
      if (disableAnim) {
        _matchesScrollCtrl.jumpTo(0);
      } else {
        unawaited(
          _matchesScrollCtrl.animateTo(
            0,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
          ),
        );
      }
    }

    final store = LocalEventStore.instance;
    switch (filter) {
      case HomeMatchFilter.all:
        final slice = await store.loadHomeSummaryAllSlice(
          upcomingLimit: _allUpcomingCap,
          completedLimit: _allCompletedCap,
        );
        if (!mounted || seq != _filterLoadSeq) return;
        setState(() {
          _liveSummaries = slice.live;
          _upcomingSummaries = slice.upcoming;
          _completedSummaries = slice.completed;
          _hasMoreUpcoming = slice.hasMoreUpcoming;
          _hasMoreCompleted = slice.hasMoreCompleted;
          _completedCursor = null;
        });
        break;
      case HomeMatchFilter.live:
        final live = await store.loadLiveSummaries();
        if (!mounted || seq != _filterLoadSeq) return;
        setState(() {
          _liveSummaries = live;
        });
        break;
      case HomeMatchFilter.upcoming:
        final upcoming = await store.loadUpcomingSummaries();
        if (!mounted || seq != _filterLoadSeq) return;
        setState(() {
          _upcomingSummaries = upcoming;
          _hasMoreUpcoming = false;
        });
        break;
      case HomeMatchFilter.completed:
        final page = await store.loadCompletedSummariesPage(
          limit: _completedPageSize,
        );
        if (!mounted || seq != _filterLoadSeq) return;
        setState(() {
          _completedSummaries = page.items;
          _hasMoreCompleted = page.hasMore;
          _completedCursor = page.nextCursor;
        });
        break;
    }
  }

  Future<void> _loadMoreCompleted() async {
    if (_loadingMoreCompleted ||
        !_hasMoreCompleted ||
        _completedCursor == null) {
      return;
    }
    setState(() => _loadingMoreCompleted = true);
    try {
      final page = await LocalEventStore.instance.loadCompletedSummariesPage(
        limit: _completedPageSize,
        cursor: _completedCursor,
      );
      if (!mounted) return;
      final existingIds = {for (final m in _completedSummaries) m.config.id};
      final nextItems = [
        ..._completedSummaries,
        for (final item in page.items)
          if (!existingIds.contains(item.config.id)) item,
      ];
      setState(() {
        _completedSummaries = nextItems;
        _hasMoreCompleted = page.hasMore;
        _completedCursor = page.nextCursor;
      });
    } finally {
      if (mounted) {
        setState(() => _loadingMoreCompleted = false);
      }
    }
  }

  Widget _buildSectionHeader(
    BuildContext context, {
    required String title,
    String? trailingCount,
    bool showJoinScorer = false,
  }) {
    final c = context.crease;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 2, 12, 8),
        child: Row(
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (trailingCount != null) ...[
              const SizedBox(width: 6),
              Text(
                trailingCount,
                style: creaseNumeralStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: c.inkSecondary,
                ),
              ),
            ],
            const Spacer(),
            if (showJoinScorer)
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: _joinAsScorer,
                icon: const Icon(
                  Icons.swap_horiz_rounded,
                  size: 17,
                ),
                label: const Text('Join scorer'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterEmptyState(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
    String? secondaryLabel,
    VoidCallback? onSecondary,
  }) {
    final c = context.crease;
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 8, 28, 16),
          child: GlassSurface(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: c.pitchGreenSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 22, color: c.pitchGreen),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onAction,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(actionLabel),
                  ),
                ),
                if (secondaryLabel != null && onSecondary != null) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: onSecondary,
                      icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                      label: Text(secondaryLabel),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildCompletedArchiveSlivers(
    BuildContext context, {
    required List<MatchSummaryEntry> visibleMatches,
    required String? footerLabel,
    required VoidCallback? onFooterPressed,
  }) {
    final groups = groupCompletedMatchesByMonth(visibleMatches);
    final hasFooter = footerLabel != null;
    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, hasFooter ? 12 : 0),
        sliver: SliverList.separated(
          itemCount: groups.length,
          separatorBuilder: (_, _) => const SizedBox(height: 16),
          itemBuilder: (context, index) {
            final g = groups[index];
            return CompletedMonthGroupCard(
              monthLabel: g.label,
              matches: g.matches,
              onOpenScorecard: (m) => _openScorecard(m.config.id),
              onOpenScoring: (m) => _openMatch(m.config.id),
              onDelete: _confirmDeleteMatch,
            );
          },
        ),
      ),
      if (hasFooter)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onFooterPressed,
                child: Text(footerLabel),
              ),
            ),
          ),
        ),
    ];
  }

  List<Widget> _buildMatchesTabSlivers(BuildContext context) {
    final showFilterRail = _statusCounts.total > _filterRailThreshold;
    final effectiveFilter =
        showFilterRail ? _matchFilter : HomeMatchFilter.all;
    final slivers = <Widget>[];

    if (showFilterRail) {
      slivers.add(
        SliverToBoxAdapter(
          child: HomeMatchFilterRail(
            selected: effectiveFilter,
            liveCount: _statusCounts.liveCount,
            upcomingCount: _statusCounts.upcomingCount,
            completedCount: _statusCounts.completedCount,
            onSelected: _selectMatchFilter,
          ),
        ),
      );
    }

    final activeLive = <MatchSummaryEntry>[];
    final pausedLive = <MatchSummaryEntry>[];
    for (final m in _liveSummaries) {
      if (m.summary.isStaleLive(m.config)) {
        pausedLive.add(m);
      } else {
        activeLive.add(m);
      }
    }

    void addLiveSection(
      String title,
      List<MatchSummaryEntry> items, {
      required bool showJoinScorer,
      required bool hasBelow,
    }) {
      if (items.isEmpty) return;
      slivers.add(
        _buildSectionHeader(
          context,
          title: title,
          showJoinScorer: showJoinScorer,
        ),
      );
      slivers.add(
        SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, hasBelow ? 18 : 0),
          sliver: SliverList.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) => CreaseStaggerItem(
              index: index,
              child: HomeMatchScoreCard(
                match: items[index],
                onTap: () => _openMatch(items[index].config.id),
                onOpenScoring: () => _openMatch(items[index].config.id),
                onOpenScorecard: () => _openScorecard(items[index].config.id),
                onToggleVisibility: () => _toggleMatchVisibility(items[index]),
                onDelete: () => _confirmDeleteMatch(items[index]),
              ),
            ),
          ),
        ),
      );
    }

    switch (effectiveFilter) {
      case HomeMatchFilter.all:
        final hasBelowActive = pausedLive.isNotEmpty ||
            _upcomingSummaries.isNotEmpty ||
            _completedSummaries.isNotEmpty;
        final hasBelowPaused =
            _upcomingSummaries.isNotEmpty || _completedSummaries.isNotEmpty;
        addLiveSection(
          'In progress',
          activeLive,
          showJoinScorer: true,
          hasBelow: hasBelowActive,
        );
        addLiveSection(
          'Paused',
          pausedLive,
          showJoinScorer: activeLive.isEmpty,
          hasBelow: hasBelowPaused,
        );

        if (_upcomingSummaries.isNotEmpty) {
          final totalUpcoming = _statusCounts.upcomingCount;
          final isCapped =
              _hasMoreUpcoming && totalUpcoming > _upcomingSummaries.length;
          final hasBelow = _completedSummaries.isNotEmpty;
          slivers.add(
            _buildSectionHeader(
              context,
              title: 'Upcoming',
              trailingCount: isCapped
                  ? '· ${_upcomingSummaries.length} of $totalUpcoming'
                  : null,
              showJoinScorer: _liveSummaries.isEmpty,
            ),
          );
          slivers.add(
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                20,
                0,
                20,
                isCapped ? 10 : (hasBelow ? 18 : 0),
              ),
              sliver: SliverList.separated(
                itemCount: _upcomingSummaries.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) => HomeUpcomingMatchCard(
                  match: _upcomingSummaries[index],
                  onTap: () => _openScorecard(
                    _upcomingSummaries[index].config.id,
                  ),
                  onShare: () => MatchSchedulePoster.shareSchedule(
                    _upcomingSummaries[index].config,
                  ),
                  onToggleVisibility: () =>
                      _toggleMatchVisibility(_upcomingSummaries[index]),
                  onDelete: () =>
                      _confirmDeleteMatch(_upcomingSummaries[index]),
                ),
              ),
            ),
          );
          if (isCapped) {
            slivers.add(
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    0,
                    20,
                    hasBelow ? 18 : 0,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => _selectMatchFilter(
                        HomeMatchFilter.upcoming,
                        scrollToTop: true,
                      ),
                      child: Text(
                        'View all upcoming ($totalUpcoming)',
                      ),
                    ),
                  ),
                ),
              ),
            );
          }
        }

        if (_completedSummaries.isNotEmpty) {
          final totalCompleted = _statusCounts.completedCount;
          final isCapped = _hasMoreCompleted &&
              totalCompleted > _completedSummaries.length;
          slivers.add(
            _buildSectionHeader(
              context,
              title: 'Completed',
              showJoinScorer:
                  _liveSummaries.isEmpty && _upcomingSummaries.isEmpty,
            ),
          );
          slivers.addAll(
            _buildCompletedArchiveSlivers(
              context,
              visibleMatches: _completedSummaries,
              footerLabel:
                  isCapped ? 'View all completed ($totalCompleted)' : null,
              onFooterPressed: isCapped
                  ? () => _selectMatchFilter(
                        HomeMatchFilter.completed,
                        scrollToTop: true,
                      )
                  : null,
            ),
          );
        }
        break;

      case HomeMatchFilter.live:
        if (_liveSummaries.isEmpty) {
          slivers.add(
            _buildFilterEmptyState(
              context,
              icon: Icons.sports_cricket_outlined,
              title: 'No matches in progress',
              subtitle:
                  'Start a new match or join an active game with a scorer code.',
              actionLabel: 'Start match',
              onAction: _createQuickMatch,
              secondaryLabel: 'Join with scorer code',
              onSecondary: _joinAsScorer,
            ),
          );
        } else {
          addLiveSection(
            'In progress',
            activeLive,
            showJoinScorer: true,
            hasBelow: pausedLive.isNotEmpty,
          );
          addLiveSection(
            'Paused',
            pausedLive,
            showJoinScorer: activeLive.isEmpty,
            hasBelow: false,
          );
        }
        break;

      case HomeMatchFilter.upcoming:
        if (_upcomingSummaries.isEmpty) {
          slivers.add(
            _buildFilterEmptyState(
              context,
              icon: Icons.event_outlined,
              title: 'No upcoming matches',
              subtitle:
                  'Schedule a fixture in advance so players can view the countdown and share the match poster.',
              actionLabel: 'Schedule match',
              onAction: () => _createQuickMatch(scheduleMode: true),
            ),
          );
        } else {
          slivers.add(
            _buildSectionHeader(
              context,
              title: 'Upcoming',
              trailingCount: '· ${_upcomingSummaries.length}',
              showJoinScorer: true,
            ),
          );
          slivers.add(
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
              sliver: SliverList.separated(
                itemCount: _upcomingSummaries.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) => HomeUpcomingMatchCard(
                  match: _upcomingSummaries[index],
                  onTap: () => _openScorecard(
                    _upcomingSummaries[index].config.id,
                  ),
                  onShare: () => MatchSchedulePoster.shareSchedule(
                    _upcomingSummaries[index].config,
                  ),
                  onToggleVisibility: () =>
                      _toggleMatchVisibility(_upcomingSummaries[index]),
                  onDelete: () =>
                      _confirmDeleteMatch(_upcomingSummaries[index]),
                ),
              ),
            ),
          );
        }
        break;

      case HomeMatchFilter.completed:
        if (_completedSummaries.isEmpty) {
          slivers.add(
            _buildFilterEmptyState(
              context,
              icon: Icons.history_rounded,
              title: 'No completed matches yet',
              subtitle:
                  'Finished matches will appear here grouped by month for quick review.',
              actionLabel: 'Start match',
              onAction: _createQuickMatch,
            ),
          );
        } else {
          final totalCompleted = _statusCounts.completedCount;
          final remaining = totalCompleted - _completedSummaries.length;
          slivers.add(
            _buildSectionHeader(
              context,
              title: 'Completed',
              trailingCount: '· $totalCompleted',
            ),
          );
          slivers.addAll(
            _buildCompletedArchiveSlivers(
              context,
              visibleMatches: _completedSummaries,
              footerLabel: _hasMoreCompleted
                  ? (_loadingMoreCompleted
                      ? 'Loading more...'
                      : remaining > 0
                          ? 'Load more ($remaining remaining)'
                          : 'Load more')
                  : null,
              onFooterPressed:
                  (_hasMoreCompleted && !_loadingMoreCompleted)
                      ? _loadMoreCompleted
                      : null,
            ),
          );
        }
        break;
    }

    return slivers;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final hasAnyMatches = _statusCounts.total > 0;
    final tournamentMatches =
        _tournamentDerivedMatches ?? const <DerivedMatchState>[];

    final disableAnim = MediaQuery.disableAnimationsOf(context);

    final showDockAction = !_loading &&
        ((_navIndex == 0 && hasAnyMatches) ||
            (_navIndex == 2 && _teams.isNotEmpty) ||
            (_navIndex == 3 && _tournaments.isNotEmpty));

    final activeLocalLive = _navIndex != 0
        ? _liveSummaries
            .where((m) => !m.summary.isStaleLive(m.config))
            .firstOrNull
        : null;

    final bottomClearance = MediaQuery.paddingOf(context).bottom +
        (showDockAction
            ? CreaseBottomNav.scrollClearanceWithFab
            : CreaseBottomNav.scrollClearance) +
        (activeLocalLive != null ? 52 : 0);

    return PopScope(
      canPop: _navIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _navIndex != 0) {
          HapticFeedback.selectionClick();
          setState(() => _navIndex = 0);
        }
      },
      child: Scaffold(
      backgroundColor: c.ground,
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _navIndex,
          children: [
            // Tab 0: Matches
            RefreshIndicator(
              color: c.pitchGreen,
              backgroundColor: c.surfaceGlass,
              onRefresh: _refreshAndSync,
              child: CustomScrollView(
                controller: _matchesScrollCtrl,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  _headerSliver(0),
                  if (_loading)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                      sliver: SliverList.separated(
                        itemCount: 3,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, _) =>
                            const CreaseSkeletonBox(height: 132),
                      ),
                    )
                  else if (!hasAnyMatches)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            28,
                            0,
                            28,
                            bottomClearance * 0.75,
                          ),
                          child: GlassSurface(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CreaseMark(size: 40),
                                const SizedBox(height: 16),
                                Text(
                                  'No matches yet',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Start a quick match or join an active game with a scorer code.',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 18),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    onPressed: _createQuickMatch,
                                    icon:
                                        const Icon(Icons.add_rounded, size: 18),
                                    label: const Text('Start match'),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: _joinAsScorer,
                                    icon: const Icon(
                                      Icons.swap_horiz_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Join with scorer code'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  else ...[
                    ..._buildMatchesTabSlivers(context),
                    SliverToBoxAdapter(child: SizedBox(height: bottomClearance)),
                  ],
                ],
              ),
            ),

            // Tab 1: Live (lazy-mounted on first visit, kept alive thereafter)
            if (_liveTabMounted || _navIndex == 1)
              LiveTabView(
                headerSliver: _headerSliver(1),
                bottomClearance: bottomClearance,
                onLiveCountChanged: (count) {
                  if (!mounted || count == _publicLiveCount) return;
                  setState(() => _publicLiveCount = count);
                },
                onStartMatch: () {
                  setState(() => _navIndex = 0);
                  _createQuickMatch();
                },
              )
            else
              const SizedBox.shrink(),

            // Tab 2: My Teams
            RefreshIndicator(
              color: c.pitchGreen,
              backgroundColor: c.surfaceGlass,
              onRefresh: _refreshAndSync,
              child: CustomScrollView(
                controller: _teamsScrollCtrl,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  _headerSliver(2),
                  TeamsTabView(
                    savedTeams: _teams,
                    knownRosters: _knownRosters,
                    matchSummaries: _allSummariesCache ?? const [],
                    onChanged: _loadMatches,
                  ),
                  SliverToBoxAdapter(child: SizedBox(height: bottomClearance)),
                ],
              ),
            ),

            // Tab 3: My Tournaments
            RefreshIndicator(
              color: c.pitchGreen,
              backgroundColor: c.surfaceGlass,
              onRefresh: _refreshAndSync,
              child: CustomScrollView(
                controller: _tournamentsScrollCtrl,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  _headerSliver(3),
                  ...buildHomeTournamentsSlivers(
                    context,
                    tournaments: _tournaments,
                    tournamentMatches: tournamentMatches,
                    onCreateTournament: _createTournament,
                    onOpenTournament: (t) async {
                      await Navigator.of(context).push(
                        CreasePageRoute(
                          builder: (_) =>
                              TournamentDetailScreen(tournamentId: t.id),
                        ),
                      );
                      _refreshTournament(t.id);
                    },
                  ),
                  SliverToBoxAdapter(child: SizedBox(height: bottomClearance)),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButtonLocation: const CreaseDockFabLocation(),
      floatingActionButton: AnimatedSwitcher(
        duration:
            disableAnim ? Duration.zero : const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          if (disableAnim) return child;
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.92, end: 1.0).animate(animation),
              child: child,
            ),
          );
        },
        child: showDockAction
            ? CreaseDockFab(
                key: ValueKey('dock-fab-$_navIndex'),
                label: _navIndex == 2
                    ? 'Team'
                    : _navIndex == 3
                        ? 'Tournament'
                        : 'Match',
                semanticLabel: _navIndex == 2
                    ? 'New team'
                    : _navIndex == 3
                        ? 'New tournament'
                        : 'New match',
                onTap: _navIndex == 2
                    ? _createTeam
                    : _navIndex == 3
                        ? _createTournament
                        : _createQuickMatch,
              )
            : const SizedBox.shrink(key: ValueKey('dock-fab-empty')),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSwitcher(
            duration: disableAnim
                ? Duration.zero
                : const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) {
              if (disableAnim) return child;
              return FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.25),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              );
            },
            child: activeLocalLive != null
                ? CreaseNowScoringPill(
                    key: ValueKey('now-scoring-${activeLocalLive.config.id}'),
                    teamName: activeLocalLive.teamNameForSide(
                      activeLocalLive.summary.activeBattingSide,
                    ),
                    scoreText: activeLocalLive.summary.inn2Started &&
                            activeLocalLive.summary.inn2ScoreText != null
                        ? activeLocalLive.summary.inn2ScoreText!
                        : activeLocalLive.summary.inn1ScoreText,
                    oversText: activeLocalLive.summary.inn2Started &&
                            activeLocalLive.summary.inn2OversText != null
                        ? activeLocalLive.summary.inn2OversText!
                        : activeLocalLive.summary.inn1OversText,
                    onResume: () => _openMatch(activeLocalLive.config.id),
                  )
                : const SizedBox.shrink(key: ValueKey('now-scoring-none')),
          ),
          CreaseBottomNav(
            selectedIndex: _navIndex,
            hasActiveLive: _publicLiveCount > 0,
            onSelect: (i) {
              if (i == _navIndex) {
                final ctrl = _scrollControllerForTab(i);
                if (ctrl != null && ctrl.hasClients && ctrl.offset > 0) {
                  HapticFeedback.selectionClick();
                  if (disableAnim) {
                    ctrl.jumpTo(0);
                  } else {
                    ctrl.animateTo(
                      0,
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                    );
                  }
                }
                return;
              }
              HapticFeedback.selectionClick();
              setState(() {
                _navIndex = i;
                if (i == 1) _liveTabMounted = true;
              });
              if (i == 2) {
                unawaited(_ensureAllSummariesLoaded());
              } else if (i == 3) {
                unawaited(_ensureTournamentMatchesLoaded());
              }
            },
          ),
        ],
      ),
      ),
    );
  }
}
