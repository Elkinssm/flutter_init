import 'package:coach_app/presentation/screens/weekly_planning_screen.dart';
import 'package:coach_app/presentation/helpers/globals.dart';
import 'package:coach_app/presentation/helpers/loading_observer.dart';
import 'package:coach_app/presentation/screens/screens.dart';
import 'package:go_router/go_router.dart';
import 'transitions_config/custom_transition.dart';

// Estado de rol devuelto por backend
String? currentUserRole;

/// Asigna [currentUserRole] según el rol devuelto por la API o mock.
/// Acepta roles del backend (ADMIN, ENTRENADOR, JUGADOR) y mock (COACH, PLAYER).
void setUserRoleFromBackend(String role) {
  final r = role.toUpperCase();
  if (r == 'ADMIN' || r == 'ENTRENADOR' || r == 'COACH') {
    currentUserRole = 'coach';
  } else if (r == 'JUGADOR' || r == 'PLAYER') {
    currentUserRole = 'player';
  } else {
    currentUserRole = 'player';
  }
}

void clearUserRole() {
  currentUserRole = null;
}

int? _extraAsInt(Object? extra) {
  if (extra is int) return extra;
  if (extra is String) return int.tryParse(extra);
  return null;
}

Map<String, dynamic> _extraAsMap(Object? extra) {
  if (extra is Map<String, dynamic>) return extra;
  if (extra is Map) return Map<String, dynamic>.from(extra);
  return <String, dynamic>{};
}

final appRouter = GoRouter(
  navigatorKey: rootNavKey,
  observers: [LoadingNavObserver()],
  initialLocation: '/loading_screen',
  debugLogDiagnostics: false,
  redirect: (context, state) {
    // Pantallas públicas
    final publicRoutes = [
      '/loading_screen',
      '/welcome_screen',
      '/login_screen',
      '/forgot_password_screen',
      '/register_screen',
      '/health_check',
    ];

    if (publicRoutes.contains(state.uri.path)) {
      return null;
    }

    if (currentUserRole == null) {
      return '/login_screen';
    }

    // El coach puede acceder a TODAS las pantallas
    if (currentUserRole == 'coach') {
      return null; // Permitir acceso total
    }

    // El player solo puede acceder a sus pantallas específicas
    final playerAllowedRoutes = [
      '/player_screen',
      '/weekly_planning',
      '/assistance_screen',
      '/history_screen',
      '/performance_screen',
      '/physical_metrics_screen',
      '/category_screen',
      '/selected_category_screen',
      '/new_player_screen', // Completar perfil de jugador
    ];

    if (!playerAllowedRoutes.contains(state.uri.path)) {
      return '/player_screen'; // Redirigir a su pantalla principal
    }

    return null;
  },
  routes: [
    GoRoute(path: '/weekly_planning', builder: (context, state) => const WeeklyPlanningScreen()),
    GoRoute(
      path: '/loading_screen',
      name: LoadingScreen.name,
      builder: (context, state) => const LoadingScreen(),
    ),
    GoRoute(
      path: '/welcome_screen',
      name: WelcomeScreen.name,
      pageBuilder:
          (context, state) => CustomTransition.slideLeft(const WelcomeScreen()),
    ),
    GoRoute(
      path: '/login_screen',
      name: LoginScreen.name,
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/forgot_password_screen',
      name: ForgotPasswordScreen.name,
      pageBuilder: (context, state) {
        final data = _extraAsMap(state.extra);
        return CustomTransition.slideLeft(
          ForgotPasswordScreen(initialEmail: data['email']?.toString()),
        );
      },
    ),
    GoRoute(
      path: '/register_screen',
      name: RegisterScreen.name,
      pageBuilder:
          (context, state) =>
              CustomTransition.slideLeft(const RegisterScreen()),
    ),
    GoRoute(
      path: '/player_screen',
      name: PlayerScreen.name,
      pageBuilder:
          (context, state) => CustomTransition.slideLeft(const PlayerScreen()),
    ),
    GoRoute(
      path: '/assistance_screen',
      name: AssistanceScreen.name,
      pageBuilder:
          (context, state) =>
              CustomTransition.slideLeft(const AssistanceScreen()),
    ),
    GoRoute(
      path: '/history_screen',
      name: HistoryScreen.name,
      pageBuilder:
          (context, state) => CustomTransition.slideLeft(const HistoryScreen()),
    ),
    GoRoute(
      path: '/performance_screen',
      name: PerformanceScreen.name,
      pageBuilder:
          (context, state) =>
              CustomTransition.slideLeft(const PerformanceScreen()),
    ),
    GoRoute(
      path: '/physical_metrics_screen',
      name: PhysicalMetricsScreen.name,
      pageBuilder:
          (context, state) =>
              CustomTransition.slideLeft(const PhysicalMetricsScreen()),
    ),
    GoRoute(
      path: '/coach_screen',
      name: CoachScreen.name,
      pageBuilder:
          (context, state) => CustomTransition.slideLeft(const CoachScreen()),
    ),
    GoRoute(
      path: '/category_screen',
      name: CategoryScreen.name,
      pageBuilder:
          (context, state) =>
              CustomTransition.slideLeft(const CategoryScreen()),
    ),
    GoRoute(
      path: '/selected_category_screen',
      name: SelectedCategoryScreen.name,
      pageBuilder: (context, state) {
        final year = _extraAsInt(state.extra) ?? DateTime.now().year;
        return CustomTransition.slideLeft(SelectedCategoryScreen(year: year));
      },
    ),
    GoRoute(
      path: '/daily_attendance_screen',
      name: DailyAttendanceScreen.name,
      pageBuilder: (context, state) {
        final equipoId = _extraAsInt(state.extra);
        return CustomTransition.slideLeft(
          DailyAttendanceScreen(equipoId: equipoId),
        );
      },
    ),
    GoRoute(
      path: '/new_player_screen',
      name: NewPlayerScreen.name,
      pageBuilder: (context, state) {
        final equipoId = _extraAsInt(state.extra);
        return CustomTransition.slideLeft(NewPlayerScreen(equipoId: equipoId));
      },
    ),
    GoRoute(
      path: '/new_match_screen',
      name: NewMatchScreen.name,
      pageBuilder: (context, state) {
        final equipoId = _extraAsInt(state.extra);
        return CustomTransition.slideLeft(NewMatchScreen(equipoId: equipoId));
      },
    ),
    GoRoute(
      path: '/live_match_screen',
      name: LiveMatchScreen.name,
      pageBuilder: (context, state) {
        final partidoId = _extraAsInt(state.extra);
        return CustomTransition.slideLeft(
          LiveMatchScreen(partidoId: partidoId),
        );
      },
    ),
    GoRoute(
      path: '/player_status_screen',
      name: PlayerStatusScreen.name,
      pageBuilder: (context, state) {
        final data = _extraAsMap(state.extra);
        final name = data['name'] ?? '';
        final image = data['image'] ?? '';
        final jugadorId = _extraAsInt(data['jugador_id']);

        return CustomTransition.slideLeft(
          PlayerStatusScreen(names: name, image: image, jugadorId: jugadorId),
        );
      },
    ),
    GoRoute(
      path: '/my_teams_screen',
      name: MyTeamsScreen.name,
      pageBuilder:
          (context, state) => CustomTransition.slideLeft(const MyTeamsScreen()),
    ),
    GoRoute(
      path: '/create_team_screen',
      name: CreateTeamScreen.name,
      pageBuilder:
          (context, state) =>
              CustomTransition.slideLeft(const CreateTeamScreen()),
    ),
    GoRoute(
      path: '/selected_team_screen',
      name: SelectedTeamScreen.name,
      pageBuilder: (context, state) {
        final extra = state.extra;
        String teamName = 'Equipo';
        int? equipoId;
        if (extra is Map) {
          final map = _extraAsMap(extra);
          teamName = map['teamName']?.toString() ?? 'Equipo';
          equipoId = _extraAsInt(map['equipoId']);
        } else if (extra is String) {
          final parsedId = int.tryParse(extra);
          if (parsedId != null) {
            equipoId = parsedId;
          } else {
            teamName = extra;
          }
        }
        return CustomTransition.slideLeft(
          SelectedTeamScreen(teamName: teamName, equipoId: equipoId),
        );
      },
    ),
    GoRoute(
      path: '/test_screen',
      name: TestScreen.name,
      builder: (context, state) => const TestScreen(),
    ),
    GoRoute(
      path: '/health_check',
      name: HealthCheckScreen.name,
      builder: (context, state) => const HealthCheckScreen(),
    ),
  ],
);
