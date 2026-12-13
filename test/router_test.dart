import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:primajasa_app/app.dart';
import 'package:primajasa_app/core/api_client.dart';
import 'package:primajasa_app/data/models/user.dart';
import 'package:primajasa_app/data/repositories/auth_repository.dart';
import 'package:primajasa_app/data/repositories/loyalty_repository.dart';
import 'package:primajasa_app/data/repositories/booking_repository.dart';
import 'package:primajasa_app/data/repositories/home_repository.dart';
import 'package:primajasa_app/data/repositories/payment_repository.dart';
import 'package:primajasa_app/data/repositories/profile_repository.dart';
import 'package:primajasa_app/data/repositories/schedule_repository.dart';
import 'package:primajasa_app/data/repositories/seat_repository.dart';
import 'package:primajasa_app/data/repositories/ticket_repository.dart';
import 'package:primajasa_app/data/repositories/voucher_repository.dart';
import 'package:primajasa_app/presentation/screens/auth/forgot_password_screen.dart';
import 'package:primajasa_app/presentation/screens/auth/login_screen.dart';
import 'package:primajasa_app/presentation/screens/auth/reset_password_screen.dart';
import 'package:primajasa_app/presentation/screens/faq/faq_screen.dart';
import 'package:primajasa_app/presentation/screens/notifications/notification_preferences_screen.dart';
import 'package:primajasa_app/presentation/screens/notifications/notification_screen.dart';
import 'package:primajasa_app/presentation/screens/profile/profile_screen.dart';
import 'package:primajasa_app/presentation/screens/settings/settings_screen.dart';
import 'package:primajasa_app/services/auth_controller.dart';
import 'package:provider/provider.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/mock_api_client.dart';

class _AuthenticatedAuthController extends AuthController {
  _AuthenticatedAuthController() : this._(MockApiClient());

  _AuthenticatedAuthController._(MockApiClient mock)
      : super(mock.apiClient, AuthRepository(mock.apiClient));

  @override
  AuthStatus get status => AuthStatus.authenticated;

  @override
  bool get isAuthenticated => true;

  @override
  User? get user => const User(
    userId: 1,
    name: 'Test User',
    email: 'test@primajasa.com',
    phone: '08123456789',
    isActive: true,
  );
}

Future<AppRepositories> _repositories(ApiClient client) async {
  return AppRepositories(
    home: HomeRepository(client),
    schedules: ScheduleRepository(client),
    seats: SeatRepository(client),
    vouchers: VoucherRepository(client),
    bookings: BookingRepository(client),
    payments: PaymentRepository(client),
    tickets: TicketRepository(client),
    profile: ProfileRepository(client),
    loyalty: LoyaltyRepository(client),
  );
}

Future<AuthController> _unauthenticatedAuth() async {
  SharedPreferences.setMockInitialValues({});
  final mock = MockApiClient(responses: {
    'GET /customer/me': {'success': false, 'message': 'Unauthenticated'},
  });
  final auth = AuthController(mock.apiClient, AuthRepository(mock.apiClient));
  await auth.init();
  return auth;
}

Future<GoRouter> _pumpApp(
  WidgetTester tester, {
  required AuthController auth,
}) async {
  final mock = MockApiClient();
  final apiClient = mock.apiClient;
  final repositories = await _repositories(apiClient);
  final router = buildRouter(auth);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: apiClient),
        ChangeNotifierProvider<AuthController>.value(value: auth),
        Provider<AppRepositories>.value(value: repositories),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  return router;
}

Widget _screenWithProviders({
  required Widget child,
  required ApiClient apiClient,
  required AuthController auth,
}) {
  return MultiProvider(
    providers: [
      Provider<ApiClient>.value(value: apiClient),
      ChangeNotifierProvider<AuthController>.value(value: auth),
    ],
    child: MaterialApp(home: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});

  group('Forgot password navigation', () {
    testWidgets('unauthenticated user can open forgot password from login',
        (WidgetTester tester) async {
      final auth = await _unauthenticatedAuth();
      final router = await _pumpApp(tester, auth: auth);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Lupa kata sandi?'), findsOneWidget);

      await tester.tap(find.text('Lupa kata sandi?'));
      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(find.text('Lupa Kata Sandi'), findsOneWidget);

      router.go('/login');
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('unauthenticated user can stay on forgot password route',
        (WidgetTester tester) async {
      final auth = await _unauthenticatedAuth();
      final router = await _pumpApp(tester, auth: auth);

      router.go('/forgot-password');
      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(find.text('Lupa Kata Sandi'), findsOneWidget);

      await tester.tap(find.text('Kembali ke Masuk'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });

  group('Reset password routing', () {
    testWidgets('unauthenticated user can open reset password with valid params',
        (WidgetTester tester) async {
      final auth = await _unauthenticatedAuth();
      final router = await _pumpApp(tester, auth: auth);

      router.go('/reset-password?email=test%40example.com&token=abc123');
      await tester.pumpAndSettle();

      expect(find.byType(ResetPasswordScreen), findsOneWidget);
      expect(find.text('Reset Kata Sandi'), findsOneWidget);
    });

    testWidgets('reset password screen builds safely with missing params',
        (WidgetTester tester) async {
      final auth = await _unauthenticatedAuth();
      final router = await _pumpApp(tester, auth: auth);

      router.go('/reset-password');
      await tester.pumpAndSettle();

      expect(find.byType(ResetPasswordScreen), findsOneWidget);
    });
  });

  group('FAQ from Settings', () {
    testWidgets('tapping FAQ / Bantuan in settings opens FAQ screen',
        (WidgetTester tester) async {
      final auth = _AuthenticatedAuthController();
      final router = await _pumpApp(tester, auth: auth);

      router.go('/settings');
      await tester.pumpAndSettle();

      expect(find.byType(SettingsScreen), findsOneWidget);

      await tester.tap(find.text('FAQ / Bantuan'));
      await tester.pumpAndSettle();

      expect(find.byType(FaqScreen), findsOneWidget);
      expect(find.text('FAQ'), findsOneWidget);
    });
  });

  group('FAQ from Profile', () {
    testWidgets('tapping FAQ / Bantuan in profile opens FAQ screen',
        (WidgetTester tester) async {
      final auth = _AuthenticatedAuthController();
      final router = await _pumpApp(tester, auth: auth);

      router.go('/profile');
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsOneWidget);

      await tester.tap(find.text('FAQ / Bantuan'));
      await tester.pumpAndSettle();

      expect(find.byType(FaqScreen), findsOneWidget);
      expect(find.text('FAQ'), findsOneWidget);
    });
  });

  group('Authentication redirect', () {
    testWidgets('unauthenticated user is redirected to login for protected route',
        (WidgetTester tester) async {
      final auth = await _unauthenticatedAuth();
      final router = await _pumpApp(tester, auth: auth);

      router.go('/tickets');
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('authenticated user is redirected away from login to home',
        (WidgetTester tester) async {
      final auth = _AuthenticatedAuthController();
      final router = await _pumpApp(tester, auth: auth);

      router.go('/login');
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsNothing);
    });
  });

  group('ApiClient provider resolution', () {
    testWidgets('ForgotPasswordScreen builds with ApiClient provider',
        (WidgetTester tester) async {
      final auth = await _unauthenticatedAuth();
      final mock = MockApiClient();
      await tester.pumpWidget(
        _screenWithProviders(
          auth: auth,
          apiClient: mock.apiClient,
          child: const ForgotPasswordScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Lupa Kata Sandi'), findsOneWidget);
    });

    testWidgets('ResetPasswordScreen builds with ApiClient provider',
        (WidgetTester tester) async {
      final auth = await _unauthenticatedAuth();
      final mock = MockApiClient();
      await tester.pumpWidget(
        _screenWithProviders(
          auth: auth,
          apiClient: mock.apiClient,
          child: const ResetPasswordScreen(email: 'a@b.com', token: 't'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Reset Kata Sandi'), findsOneWidget);
    });

    testWidgets('FaqScreen resolves ApiClient and renders',
        (WidgetTester tester) async {
      final auth = await _unauthenticatedAuth();
      final mock = MockApiClient(responses: {
        'GET /customer/faqs': {'success': true, 'data': []},
      });
      await tester.pumpWidget(
        _screenWithProviders(
          auth: auth,
          apiClient: mock.apiClient,
          child: const FaqScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('FAQ'), findsOneWidget);
    });

    testWidgets('NotificationScreen resolves ApiClient and renders',
        (WidgetTester tester) async {
      final auth = await _unauthenticatedAuth();
      final mock = MockApiClient(responses: {
        'GET /customer/notifications?page=1&per_page=20': {
          'success': true,
          'data': {
            'current_page': 1,
            'data': [],
            'last_page': 1,
            'per_page': 20,
            'total': 0,
          }
        },
      });
      await tester.pumpWidget(
        _screenWithProviders(
          auth: auth,
          apiClient: mock.apiClient,
          child: const NotificationScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Notifikasi'), findsOneWidget);
    });

    testWidgets('NotificationPreferencesScreen resolves ApiClient and renders',
        (WidgetTester tester) async {
      final auth = await _unauthenticatedAuth();
      final mock = MockApiClient(responses: {
        'GET /customer/notification-preferences': {
          'success': true,
          'data': {}
        },
      });
      await tester.pumpWidget(
        _screenWithProviders(
          auth: auth,
          apiClient: mock.apiClient,
          child: const NotificationPreferencesScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Preferensi Notifikasi'), findsOneWidget);
    });
  });
}
