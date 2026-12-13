import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/api_client.dart';
import '../../../core/formatters.dart';
import '../../../core/theme.dart';
import '../../../data/models/schedule.dart';
import '../../../data/models/seat.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../widgets/async_view.dart';

/// Interactive seat map from `GET /schedules/{id}/seat-map`.
///
/// Seat state is always server-authoritative: the map is refetched on entry,
/// on resume, after every hold/release, and while a countdown is running, so a
/// hold that lapses or is taken by another customer never leaves stale UI.
class SeatMapScreen extends StatefulWidget {
  const SeatMapScreen({super.key, required this.scheduleId, this.schedule});

  final int scheduleId;

  final Schedule? schedule;

  @override
  State<SeatMapScreen> createState() => _SeatMapScreenState();
}

class _SeatMapScreenState extends State<SeatMapScreen>
    with WidgetsBindingObserver {
  final Set<int> _selectedIds = {};

  List<Seat> _seats = [];

  /// Backend-authoritative hold duration, surfaced in the countdown banner.
  int? _holdDurationMinutes;

  bool _holding = false;

  bool _releasing = false;

  Timer? _ticker;

  /// Created once so that selection setStates do not recreate the Future,
  /// which would reset the FutureBuilder (and with it the bottom bar) back
  /// to its loading state on every tap. Assigned in initState because
  /// `context.read` is not usable from a State field initializer.
  late Future<SeatMapResult> _seatMapFuture;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _seatMapFuture = _loadSeatMap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Returning to the app can mean minutes passed while backgrounded, so any
    // hold may have lapsed. Re-read the authoritative state instead of
    // trusting what was rendered before.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<SeatMapResult> _loadSeatMap() =>
      context.read<AppRepositories>().schedules.seatMap(widget.scheduleId);

  void _refresh() {
    if (!mounted) return;
    setState(() => _seatMapFuture = _loadSeatMap());
  }

  /// Silently reload the map and drop selections that are no longer valid.
  Future<void> _reloadAndPrune() async {
    try {
      final result = await _loadSeatMap();
      if (!mounted) return;
      setState(() {
        _seats = result.seats;
        _holdDurationMinutes = result.holdDurationMinutes;
        final selectable = result.seats
            .where((s) => s.isAvailable || s.isMyActiveHold)
            .map((s) => s.seatId)
            .toSet();
        _selectedIds.removeWhere((id) => !selectable.contains(id));
      });
    } catch (_) {
      // A background refresh failure must not break the current view.
    }
  }

  /// Ticks once a second while any countdown is visible so the label stays
  /// accurate, and refetches whenever a hold lapses.
  void _syncTicker() {
    final hasCountdown = _seats.any((s) => s.holdSecondsLeft != null);

    if (!hasCountdown) {
      _ticker?.cancel();
      _ticker = null;
      return;
    }

    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted) return;
      final lapsed = _seats.any((s) => s.holdSecondsLeft == 0);
      setState(() {});
      if (lapsed) {
        _ticker?.cancel();
        _ticker = null;
        await _reloadAndPrune();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pilih Kursi')),
      body: AsyncView<SeatMapResult>(
        future: _seatMapFuture,
        onRetry: _refresh,
        builder: (context, result) {
          _seats = result.seats;
          _holdDurationMinutes = result.holdDurationMinutes;
          _syncTicker();
          final schedule = widget.schedule;
          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _reloadAndPrune,
                  child: ListView(
                    padding: const EdgeInsets.all(AppTheme.spaceLG),
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    children: [
                      const _SeatMapLegend(),
                      const SizedBox(height: AppTheme.spaceXL),
                      _HoldBanner(
                        seats: _seats,
                        holdDurationMinutes: _holdDurationMinutes,
                      ),
                      const SizedBox(height: AppTheme.spaceSM),
                         if (_seats.isEmpty)
                           const Padding(
                             padding: EdgeInsets.all(AppTheme.spaceXXL),
                             child: Text(
                               'Data kursi belum tersedia di server. Hubungi admin untuk mengatur kursi jadwal ini.',
                               textAlign: TextAlign.center,
                               style: AppText.subtitle,
                             ),
                           )
                         else
                           _SeatGrid(
                             seats: _seats,
                             selectedIds: _selectedIds,
                             onToggle: _toggle,
                           ),
                      const SizedBox(height: AppTheme.spaceSM),
                      Center(
                        child: Text(
                          'Sentuh kursi yang tersedia untuk memilih.',
                          style: AppText.caption,
                        ),
                      ),
                      const SizedBox(height: AppTheme.spaceXXL),
                    ],
                  ),
                ),
              ),
              _BottomBar(
                selectedCount: _selectedIds.length,
                ticketPrice: schedule?.ticketPrice ?? 0,
                holding: _holding,
                onContinue: _selectedIds.isEmpty || _holding
                    ? null
                    : _continue,
              ),
            ],
          );
        },
      ),
    );
  }

  void _toggle(Seat seat) {
    if (_holding || _releasing) return;

    // Tapping a seat this customer already holds releases it, so a hold is
    // never silently left running until expiry.
    if (seat.isMyActiveHold && !_selectedIds.contains(seat.seatId)) {
      _release(seat);
      return;
    }

    if (!seat.isAvailable && !seat.isMyActiveHold) return;

    setState(() {
      if (_selectedIds.contains(seat.seatId)) {
        _selectedIds.remove(seat.seatId);
      } else {
        _selectedIds.add(seat.seatId);
      }
    });
  }

  Future<void> _release(Seat seat) async {
    final repos = context.read<AppRepositories>();

    setState(() {
      _releasing = true;
      _selectedIds.remove(seat.seatId);
    });

    String message;
    Color background;

    try {
      await repos.seats.release(seat.seatId, scheduleId: widget.scheduleId);
      message = 'Kursi ${seat.seatNumber} dilepas.';
      background = AppTheme.primary;
    } on ApiException catch (e) {
      message = _holdErrorMessage(e, fallback: 'Gagal melepas kursi.');
      background = AppTheme.error;
    } catch (_) {
      message = 'Gagal melepas kursi. Silakan coba lagi.';
      background = AppTheme.error;
    }

    if (!mounted) return;
    setState(() => _releasing = false);

    await _reloadAndPrune();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: background),
    );
  }

  Future<void> _continue() async {
    // Re-entry guard: the button is disabled while holds are in flight, but
    // a second tap can land before that rebuild reaches the render tree.
    if (_holding || _releasing) return;

    final schedule = widget.schedule;
    if (schedule == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Jadwal tidak ditemukan.')),
      );
      return;
    }

    final selected = _seats
        .where((seat) => _selectedIds.contains(seat.seatId))
        .toList();

    if (selected.isEmpty) return;

    setState(() => _holding = true);

    final repos = context.read<AppRepositories>();
    final heldSeats = <Seat>[];
    bool holdFailed = false;
    String holdError = '';

    for (final seat in selected) {
      try {
        final held = await repos.seats.hold(
          seat.seatId,
          scheduleId: widget.scheduleId,
        );
        heldSeats.add(held);
      } on ApiException catch (e) {
        holdFailed = true;
        holdError = _holdErrorMessage(
          e,
          fallback: 'Gagal menahan kursi. Silakan pilih kursi lain.',
        );
        break;
      } catch (_) {
        holdFailed = true;
        holdError =
            'Gagal menahan kursi. Silakan pilih kursi lain.';
        break;
      }
    }

    if (!mounted) return;

    // A partial hold must not be left behind: release what was already taken,
    // then show the authoritative map.
    if (holdFailed) {
      setState(() => _holding = false);
      for (final held in heldSeats) {
        try {
          await repos.seats.release(
            held.seatId,
            scheduleId: widget.scheduleId,
          );
        } catch (_) {
          // Best effort: the hold expires on its own regardless.
        }
      }
      if (!mounted) return;
      await _reloadAndPrune();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(holdError),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    setState(() => _holding = false);
    await context.pushNamed(
      Routes.bookingForm,
      extra: BookingDraft(schedule: schedule, selectedSeats: heldSeats),
    );
    // Returning to this route means the form was left: a seat conflict pops
    // straight back here, and so does backing out after payment. Either way
    // the holds on screen may now be taken, booked or released, so the
    // authoritative map is re-read instead of trusting the stale one.
    if (!mounted) return;
    await _reloadAndPrune();
  }

  /// Maps a backend hold/release failure to a specific, actionable message.
  String _holdErrorMessage(ApiException e, {required String fallback}) {
    if (e.isConflict) {
      return 'Kursi sudah di-hold pelanggan lain. Pilih kursi lain.';
    }

    if (e.isRateLimited) {
      return 'Terlalu banyak permintaan. Tunggu sebentar lalu coba lagi.';
    }

    if (e.isValidation && e.fieldErrors['seat'] != null) {
      return e.fieldErrors['seat']!.first;
    }

    return e.message.isEmpty ? fallback : e.message;
  }
}

/// Shows the remaining time on this customer's active holds using the
/// backend-published duration.
class _HoldBanner extends StatelessWidget {
  const _HoldBanner({required this.seats, this.holdDurationMinutes});

  final List<Seat> seats;

  final int? holdDurationMinutes;

  @override
  Widget build(BuildContext context) {
    final mine = seats.where((s) => s.holdSecondsLeft != null).toList();
    if (mine.isEmpty) return const SizedBox.shrink();

    final soonest = mine
        .map((s) => s.holdSecondsLeft!)
        .reduce((a, b) => a < b ? a : b);
    final mm = (soonest ~/ 60).toString().padLeft(2, '0');
    final ss = (soonest % 60).toString().padLeft(2, '0');

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppTheme.spaceSM),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceLG,
        vertical: AppTheme.spaceSM,
      ),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.timer_outlined, size: 16, color: AppTheme.primary),
          const SizedBox(width: AppTheme.spaceSM),
          Expanded(
            child: Text(
              '${mine.length} kursi Anda di-hold '
              '${holdDurationMinutes == null ? '' : 'untuk $holdDurationMinutes menit'}. '
              'Sisa waktu $mm:$ss. Sentuh kursi untuk melepas.',
              style: AppText.caption,
            ),
          ),
        ],
      ),
    );
  }
}

class _SeatMapLegend extends StatelessWidget {
  const _SeatMapLegend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color color, String label) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: color == Colors.white ? AppTheme.border : color,
                width: 1.5,
              ),
            ),
          ),
          const SizedBox(width: AppTheme.spaceSM),
          Text(label, style: AppText.caption),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceLG,
        vertical: AppTheme.spaceMD,
      ),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        border: Border.all(color: AppTheme.border),
      ),
      child: Wrap(
        spacing: AppTheme.spaceXL,
        runSpacing: AppTheme.spaceSM,
        children: [
          item(Colors.white, 'Tersedia'),
          item(AppTheme.primary, 'Dipilih'),
          item(AppTheme.primary.withValues(alpha: 0.45), 'Hold Anda'),
          item(const Color(0xFF9CA3AF), 'Hold orang lain'),
          item(AppTheme.textSecondary, 'Terisi'),
        ],
      ),
    );
  }
}

class _SeatGrid extends StatelessWidget {
  const _SeatGrid({
    required this.seats,
    required this.selectedIds,
    required this.onToggle,
  });

  final List<Seat> seats;

  final Set<int> selectedIds;

  final ValueChanged<Seat> onToggle;

  @override
  Widget build(BuildContext context) {
    final sorted = [...seats]
      ..sort((a, b) => a.seatNumber.compareTo(b.seatNumber));

    final rows = <String, List<Seat>>{};
    final columns = <String>[];
    for (final seat in sorted) {
      final parsed = _parseSeatNumber(seat.seatNumber);
      final row = parsed.$1;
      final column = parsed.$2;
      if (row == null || column == null) continue;
      rows.putIfAbsent(row, () => []).add(seat);
      if (!columns.contains(column)) columns.add(column);
    }

    final rowKeys = rows.keys.toList()..sort(_compareRowKeys);

    if (rowKeys.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(AppTheme.spaceXXXL),
        child: Center(
          child: Text(
            'Kursi tidak tersedia.',
            style: AppText.subtitle,
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const ClampingScrollPhysics(),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spaceLG),
          child: Column(
            children: [
            // Driver indicator
            Row(
              children: [
                Expanded(child: Container()),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spaceLG,
                    vertical: AppTheme.spaceSM,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.background,
                    borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.person_rounded,
                        size: 14,
                        color: AppTheme.textSecondary.withValues(alpha: 0.7),
                      ),
                      const SizedBox(width: AppTheme.spaceXS),
                      Text(
                        'Supir',
                        style: AppText.caption.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Expanded(child: Container()),
              ],
            ),
            const SizedBox(height: AppTheme.spaceLG),
             for (final row in rowKeys) ...[
               _SeatRow(
                 rowLabel: row,
                 columns: columns,
                 seats: rows[row]!,
                 selectedIds: selectedIds,
                 onToggle: onToggle,
               ),
               const SizedBox(height: AppTheme.spaceSM),
             ],
           ],
          ),
        ),
      ),
    );
  }

  /// Accepts both "A10" and "10A" seat number conventions and returns
  /// (rowNumber, columnLetters). The API/seeders emit digits-first numbers
  /// while some fixtures use letters-first; both describe the same grid.
  (String?, String?) _parseSeatNumber(String seatNumber) {
    final value = seatNumber.trim();
    final lettersFirst =
        RegExp(r'^([A-Z]+)(\d+)$').firstMatch(value);
    if (lettersFirst != null) {
      return (lettersFirst.group(2), lettersFirst.group(1));
    }
    final digitsFirst =
        RegExp(r'^(\d+)([A-Z]+)$').firstMatch(value);
    if (digitsFirst != null) {
      return (digitsFirst.group(1), digitsFirst.group(2));
    }
    return (null, null);
  }

  int _compareRowKeys(String a, String b) {
    final ai = int.tryParse(a) ?? 0;
    final bi = int.tryParse(b) ?? 0;
    return ai.compareTo(bi);
  }
}

class _SeatRow extends StatelessWidget {
  const _SeatRow({
    required this.rowLabel,
    required this.columns,
    required this.seats,
    required this.selectedIds,
    required this.onToggle,
  });

  final String rowLabel;

  final List<String> columns;

  final List<Seat> seats;

  final Set<int> selectedIds;

  final ValueChanged<Seat> onToggle;

  @override
  Widget build(BuildContext context) {
    final byColumn = {for (final seat in seats) _columnOf(seat): seat};

    return Row(
      children: [
        SizedBox(
          width: 24,
          child: Text(
            rowLabel,
            style: AppText.caption.copyWith(fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(width: AppTheme.spaceSM),
        for (var i = 0; i < columns.length; i++) ...[
          if (i == columns.length ~/ 2 && columns.length.isEven) ...[
            const SizedBox(width: AppTheme.spaceLG),
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Icon(
                Icons.directions_bus_rounded,
                size: 14,
                color: AppTheme.textSecondary.withValues(alpha: 0.5),
              ),
            ),
            const SizedBox(width: AppTheme.spaceLG),
          ],
          _SeatBox(
            seat: byColumn[columns[i]],
            selected: byColumn[columns[i]] != null &&
                selectedIds.contains(byColumn[columns[i]]!.seatId),
            onTap: byColumn[columns[i]] == null
                ? null
                : () => onToggle(byColumn[columns[i]]!),
          ),
          const SizedBox(width: AppTheme.spaceSM),
        ],
      ],
    );
  }

  String _columnOf(Seat seat) {
    final match =
        RegExp(r'[A-Z]+').firstMatch(seat.seatNumber.trim());
    return match?.group(0) ?? seat.seatNumber;
  }
}

class _SeatBox extends StatelessWidget {
  const _SeatBox({required this.seat, required this.selected, this.onTap});

  final Seat? seat;

  final bool selected;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (seat == null) {
      return const SizedBox(
        width: 36,
        height: 36,
        child: Icon(
          Icons.event_seat_rounded,
          size: 28,
          color: Colors.transparent,
        ),
      );
    }

    final isAvailable = seat!.isAvailable;
    final isBooked = seat!.isBooked;
    final isMine = seat!.isMyActiveHold;
    final isForeignHold = seat!.isHeld && !isMine;
    final isTappable = isAvailable || isMine;

    final Color color;
    if (selected) {
      color = AppTheme.primary;
    } else if (isBooked) {
      color = AppTheme.textSecondary;
    } else if (isMine) {
      color = AppTheme.primary.withValues(alpha: 0.45);
    } else if (isForeignHold) {
      color = const Color(0xFF9CA3AF);
    } else {
      color = Colors.white;
    }

    return InkWell(
      onTap: isTappable ? onTap : null,
      borderRadius: BorderRadius.circular(AppTheme.radiusSM),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppTheme.radiusSM),
          border: Border.all(
            color: isAvailable && !selected
                ? const Color(0xFFD1D5DB)
                : color,
            width: 1.5,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          seat!.seatNumber.replaceAll(RegExp(r'\d+'), ''),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: (selected || isBooked || !isAvailable)
                ? Colors.white
                : AppTheme.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.selectedCount,
    required this.ticketPrice,
    required this.holding,
    required this.onContinue,
  });

  final int selectedCount;

  final double ticketPrice;

  final bool holding;

  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final total = ticketPrice * selectedCount;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceXL,
        vertical: AppTheme.spaceMD,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(
          top: BorderSide(color: AppTheme.border, width: 0.5),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    selectedCount == 0
                        ? 'Belum ada kursi dipilih'
                        : '$selectedCount kursi dipilih',
                    style: AppText.caption,
                  ),
                  const SizedBox(height: AppTheme.spaceXXS),
                  Text(
                    Fmt.idr(total),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: onContinue,
                child: holding
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('Lanjutkan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
