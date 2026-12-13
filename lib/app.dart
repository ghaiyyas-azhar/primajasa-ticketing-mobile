import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'data/models/booking.dart';
import 'data/models/schedule.dart';
import 'data/models/seat.dart';
import 'data/repositories/booking_repository.dart';
import 'data/repositories/home_repository.dart';
import 'data/repositories/loyalty_repository.dart';
import 'data/repositories/payment_repository.dart';
import 'data/repositories/profile_repository.dart';
import 'data/repositories/schedule_repository.dart';
import 'data/repositories/seat_repository.dart';
import 'data/repositories/ticket_repository.dart';
import 'data/repositories/voucher_repository.dart';
import 'presentation/screens/auth/forgot_password_screen.dart';
import 'presentation/screens/auth/login_screen.dart';
import 'presentation/screens/auth/reset_password_screen.dart';
import 'presentation/screens/auth/register_screen.dart';
import 'presentation/screens/auth/splash_screen.dart';
import 'presentation/screens/booking/booking_detail_screen.dart';
import 'presentation/screens/booking/booking_form_screen.dart';
import 'presentation/screens/booking/booking_history_screen.dart';
import 'presentation/screens/booking/rating_screen.dart';
import 'presentation/screens/home/home_screen.dart';
import 'presentation/screens/home/home_shell.dart';
import 'presentation/screens/notifications/notification_preferences_screen.dart';
import 'presentation/screens/notifications/notification_screen.dart';
import 'presentation/screens/payment/payment_screen.dart';
import 'presentation/screens/profile/change_password_screen.dart';
import 'presentation/screens/profile/edit_profile_screen.dart';
import 'presentation/screens/profile/profile_screen.dart';
import 'presentation/screens/settings/settings_screen.dart';
import 'presentation/screens/faq/faq_screen.dart';
import 'presentation/screens/loyalty/loyalty_screen.dart';
import 'presentation/screens/schedule/schedule_detail_screen.dart';
import 'presentation/screens/schedule/schedule_result_screen.dart';
import 'presentation/screens/schedule/search_schedule_screen.dart';
import 'presentation/screens/schedule/seat_map_screen.dart';
import 'presentation/screens/customer_support/customer_support_screen.dart';
import 'presentation/screens/content/about_screen.dart';
import 'presentation/screens/content/contact_screen.dart';
import 'presentation/screens/content/legal_screen.dart';
import 'presentation/screens/onboarding/onboarding_screen.dart';
import 'presentation/screens/ticket/my_tickets_screen.dart';
import 'presentation/screens/ticket/qr_ticket_screen.dart';
import 'presentation/screens/ticket/ticket_detail_screen.dart';
import 'services/auth_controller.dart';

/// Route names used with `context.pushNamed` / `context.goNamed`.
abstract class Routes {
  static const splash = 'splash';

  static const onboarding = 'onboarding';

  static const login = 'login';

  static const register = 'register';

  static const forgotPassword = 'forgot-password';

  static const resetPassword = 'reset-password';

  static const home = 'home';

  static const tickets = 'tickets';

  static const history = 'history';

  static const profile = 'profile';

  static const search = 'search';

  static const scheduleResult = 'schedule-result';

  static const scheduleDetail = 'schedule-detail';

  static const seatMap = 'seat-map';

  static const bookingForm = 'booking-form';

  static const payment = 'payment';

  static const bookingDetail = 'booking-detail';
  static const rating = 'rating';

  static const ticketDetail = 'ticket-detail';

  static const qrTicket = 'qr-ticket';

  static const changePassword = 'change-password';

  static const editProfile = 'edit-profile';

  static const loyalty = 'loyalty';

  static const faq = 'faq';

  static const customerSupport = 'customer-support';

  static const contact = 'contact';

  static const about = 'about';

  static const privacy = 'privacy';

  static const terms = 'terms';

  static const notifications = 'notifications';

  static const notificationPreferences = 'notification-preferences';

  static const settings = 'settings';
}

/// Builds the application router with auth-aware redirects.
///
/// `refreshListenable` re-runs the redirect whenever the auth state changes
/// (login, logout, session expiry), so navigation guards stay in sync.
GoRouter buildRouter(AuthController auth) {
  final rootNavigatorKey = GlobalKey<NavigatorState>();

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: auth,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final loggedIn = auth.isAuthenticated;
      final booting = auth.status == AuthStatus.unknown ||
          auth.status == AuthStatus.authenticating;

      if (booting) return null;

      final isAuthPage = location == '/login' ||
          location == '/register' ||
          location == '/onboarding' ||
          location == '/forgot-password' ||
          location == '/reset-password';

      if (location == '/splash') return loggedIn ? '/' : '/login';
      if (!loggedIn && !isAuthPage) return '/login';
      if (loggedIn && isAuthPage) return '/';
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        name: Routes.splash,
        builder: (_, _) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        name: Routes.onboarding,
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        name: Routes.login,
        builder: (_, _) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        name: Routes.register,
        builder: (_, _) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        name: Routes.forgotPassword,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        name: Routes.resetPassword,
        builder: (_, state) {
          final email = state.uri.queryParameters['email'] ?? '';
          final token = state.uri.queryParameters['token'] ?? '';
          return ResetPasswordScreen(email: email, token: token);
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            HomeShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                name: Routes.home,
                builder: (_, _) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/tickets',
                name: Routes.tickets,
                builder: (_, _) => const MyTicketsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/history',
                name: Routes.history,
                builder: (_, _) => const BookingHistoryScreen(),
              ),
            ],
          ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/notifications',
            name: Routes.notifications,
            builder: (_, _) => const NotificationScreen(),
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/profile',
            name: Routes.profile,
            builder: (_, _) => const ProfileScreen(),
          ),
        ],
      ),
        ],
      ),
      GoRoute(
        path: '/search',
        name: Routes.search,
        builder: (_, _) => const SearchScheduleScreen(),
      ),
      GoRoute(
        path: '/schedule-result',
        name: Routes.scheduleResult,
        builder: (_, state) {
          final extra = state.extra;
          if (extra is ScheduleSearchQuery) {
            return ScheduleResultScreen(query: extra);
          }
          return const ScheduleResultScreen(query: ScheduleSearchQuery());
        },
      ),
      GoRoute(
        path: '/schedule/:id',
        name: Routes.scheduleDetail,
        builder: (_, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          final preloaded = state.extra;
          return ScheduleDetailScreen(
            scheduleId: id,
            schedule: preloaded is Schedule ? preloaded : null,
          );
        },
      ),
      GoRoute(
        path: '/schedule/:id/seat-map',
        name: Routes.seatMap,
        builder: (_, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          final schedule = state.extra;
          return SeatMapScreen(
            scheduleId: id,
            schedule: schedule is Schedule ? schedule : null,
          );
        },
      ),
      GoRoute(
        path: '/booking',
        name: Routes.bookingForm,
        builder: (_, state) {
          final extra = state.extra;
          if (extra is BookingDraft) {
            return BookingFormScreen(draft: extra);
          }
          return const BookingFormScreen(draft: BookingDraft.empty);
        },
      ),
      GoRoute(
        path: '/booking/:id/payment',
        name: Routes.payment,
        builder: (_, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          final booking = state.extra;
          return PaymentScreen(
            bookingId: id,
            booking: booking is Booking ? booking : null,
          );
        },
      ),
      GoRoute(
        path: '/booking/:id',
        name: Routes.bookingDetail,
        builder: (_, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          return BookingDetailScreen(bookingId: id);
        },
      ),
      GoRoute(
        path: '/booking/:id/rate',
        name: Routes.rating,
        builder: (_, state) {
          final booking = state.extra;
          final bookingCode = booking is Booking ? booking.bookingCode : null;
          if (bookingCode == null || bookingCode.isEmpty) {
            return const Scaffold(
              body: Center(child: Text('Data booking tidak tersedia.')),
            );
          }
          return RatingScreen(bookingCode: bookingCode);
        },
      ),
      GoRoute(
        path: '/loyalty',
        name: Routes.loyalty,
        builder: (_, _) => const LoyaltyScreen(),
      ),
      GoRoute(
        path: '/ticket/:id',
        name: Routes.ticketDetail,
        builder: (_, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          return TicketDetailScreen(bookingId: id);
        },
      ),
      GoRoute(
        path: '/ticket/:id/qr',
        name: Routes.qrTicket,
        builder: (_, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          return QrTicketScreen(bookingId: id);
        },
      ),
      GoRoute(
        path: '/faq',
        name: Routes.faq,
        builder: (_, _) => const FaqScreen(),
      ),
      GoRoute(
        path: '/contact',
        name: Routes.contact,
        builder: (_, _) => const ContactScreen(),
      ),
      GoRoute(
        path: '/about',
        name: Routes.about,
        builder: (_, _) => const AboutScreen(),
      ),
      GoRoute(
        path: '/privacy',
        name: Routes.privacy,
        builder: (_, _) =>
            const LegalScreen(title: 'Kebijakan Privasi', sections: privacySections),
      ),
      GoRoute(
        path: '/terms',
        name: Routes.terms,
        builder: (_, _) =>
            const LegalScreen(title: 'Syarat & Ketentuan', sections: termsSections),
      ),
      GoRoute(
        path: '/customer-support',
        name: Routes.customerSupport,
        builder: (_, _) => const CustomerSupportScreen(),
      ),
      GoRoute(
        path: '/notification-preferences',
        name: Routes.notificationPreferences,
        builder: (_, _) => const NotificationPreferencesScreen(),
      ),
      GoRoute(
        path: '/settings',
        name: Routes.settings,
        builder: (_, _) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/change-password',
        name: Routes.changePassword,
        builder: (_, _) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: '/edit-profile',
        name: Routes.editProfile,
        builder: (_, _) => const EditProfileScreen(),
      ),
    ],
  );
}

/// Value object shared between Search → Schedule Result.
class ScheduleSearchQuery {
  const ScheduleSearchQuery({
    this.originId,
    this.originName,
    this.destinationId,
    this.destinationName,
    this.departureDate,
    this.passengerCount = 1,
  });

  final int? originId;

  final String? originName;

  final int? destinationId;

  final String? destinationName;

  final DateTime? departureDate;

  final int passengerCount;

  String? get departureDateYmd => departureDate == null
      ? null
      : '${departureDate!.year.toString().padLeft(4, '0')}-'
          '${departureDate!.month.toString().padLeft(2, '0')}-'
          '${departureDate!.day.toString().padLeft(2, '0')}';

  ScheduleSearchQuery copyWith({
    int? originId,
    String? originName,
    int? destinationId,
    String? destinationName,
    DateTime? departureDate,
    int? passengerCount,
  }) {
    return ScheduleSearchQuery(
      originId: originId ?? this.originId,
      originName: originName ?? this.originName,
      destinationId: destinationId ?? this.destinationId,
      destinationName: destinationName ?? this.destinationName,
      departureDate: departureDate ?? this.departureDate,
      passengerCount: passengerCount ?? this.passengerCount,
    );
  }
}

/// Sentinel marking "use current value" in [BookingDraft.copyWith].
class _Unset {
  const _Unset();
}

const Object _unset = _Unset();

/// Value object shared between Seat Map → Booking form.
class BookingDraft {
  const BookingDraft({
    required this.schedule,
    required this.selectedSeats,
    this.voucherId,
    this.voucherCode,
    this.discount = 0,
  });

  final Schedule schedule;

  final List<Seat> selectedSeats;

  final int? voucherId;

  final String? voucherCode;

  final double discount;

  static const BookingDraft empty = BookingDraft(
    schedule: Schedule(
      scheduleId: 0,
      routeId: 0,
      armadaId: 0,
      departureTime: null,
      arrivalTime: null,
      ticketPrice: 0,
      totalSeats: 0,
      availableSeats: 0,
      status: '',
    ),
    selectedSeats: [],
  );

  double get subtotal => schedule.ticketPrice * selectedSeats.length;

  double get total => subtotal - discount;

  BookingDraft copyWith({
    Object? voucherId = _unset,
    Object? voucherCode = _unset,
    double? discount,
  }) {
    return BookingDraft(
      schedule: schedule,
      selectedSeats: selectedSeats,
      voucherId: identical(voucherId, _unset)
          ? this.voucherId
          : (voucherId as int?),
      voucherCode: identical(voucherCode, _unset)
          ? this.voucherCode
          : (voucherCode as String?),
      discount: discount ?? this.discount,
    );
  }
}

/// Shared repository container so screens resolve dependencies without
/// re-instantiating them per widget.
class AppRepositories {
  AppRepositories({
    required this.home,
    required this.schedules,
    required this.seats,
    required this.vouchers,
    required this.bookings,
    required this.payments,
    required this.tickets,
    required this.profile,
    required this.loyalty,
  });

  final HomeRepository home;

  final ScheduleRepository schedules;

  final SeatRepository seats;

  final VoucherRepository vouchers;

  final BookingRepository bookings;

  final PaymentRepository payments;

  final TicketRepository tickets;

  final ProfileRepository profile;

  final LoyaltyRepository loyalty;
}
