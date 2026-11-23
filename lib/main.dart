import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/api_client.dart';
import 'core/theme.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/booking_repository.dart';
import 'data/repositories/home_repository.dart';
import 'data/repositories/loyalty_repository.dart';
import 'data/repositories/notification_repository.dart';
import 'data/repositories/payment_repository.dart';
import 'data/repositories/profile_repository.dart';
import 'data/repositories/schedule_repository.dart';
import 'data/repositories/seat_repository.dart';
import 'data/repositories/ticket_repository.dart';
import 'data/repositories/voucher_repository.dart';
import 'services/auth_controller.dart';
import 'services/payment_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  initializeDateFormatting('id_ID');

  final apiClient = ApiClient();
  final authController = AuthController(
    apiClient,
    AuthRepository(apiClient),
    notifications: NotificationRepository(apiClient),
  );
  final repositories = AppRepositories(
    home: HomeRepository(apiClient),
    loyalty: LoyaltyRepository(apiClient),
    schedules: ScheduleRepository(apiClient),
    seats: SeatRepository(apiClient),
    vouchers: VoucherRepository(apiClient),
    bookings: BookingRepository(apiClient),
    payments: PaymentRepository(apiClient),
    tickets: TicketRepository(apiClient),
    profile: ProfileRepository(apiClient),
  );
  final paymentService = PaymentService(repositories.payments);

  runApp(
    PrimajasaApp(
      apiClient: apiClient,
      authController: authController,
      repositories: repositories,
      paymentService: paymentService,
    ),
  );
}

class PrimajasaApp extends StatelessWidget {
  const PrimajasaApp({
    super.key,
    required this.apiClient,
    required this.authController,
    required this.repositories,
    required this.paymentService,
  });

  final ApiClient apiClient;

  final AuthController authController;

  final AppRepositories repositories;

  final PaymentService paymentService;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: apiClient),
        ChangeNotifierProvider.value(value: authController),
        Provider<AppRepositories>.value(value: repositories),
        ChangeNotifierProvider.value(value: paymentService),
      ],
      child: MaterialApp.router(
        title: 'Primajasa',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        routerConfig: buildRouter(authController),
      ),
    );
  }
}
