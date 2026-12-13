import 'package:flutter/material.dart';

import '../auth/auth_navigation.dart';
import '../auth/supabase_auth_service.dart';
import '../models/onboarding_data.dart';
import '../models/booking_model.dart';
import '../repositories/car_repository.dart';
import '../services/demo_session.dart';
import '../widgets/demo_widgets.dart';

class OwnerHomeScreen extends StatefulWidget {
  const OwnerHomeScreen({super.key, required this.data});
  final OnboardingData data;
  @override
  State<OwnerHomeScreen> createState() => _OwnerHomeScreenState();
}

class _OwnerHomeScreenState extends State<OwnerHomeScreen> {
  late final _session = DemoSession.forCars(CarRepository())
    ..profile = widget.data;
  List<Map<String, dynamic>> _cars = [], _categories = [];
  bool _loading = true, _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    DemoNavigation.useSession(_session);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (await MilexAuth.accountType() != 'owner') {
        throw StateError('Owner required');
      }
      final cars = await MilexAuth.client.from('cars').select().order('brand');
      final categories = await MilexAuth.client
          .from('car_categories')
          .select()
          .order('sort_order');
      await _session.bookings.load();
      if (_session.bookings.error != null) {
        throw StateError('Bookings unavailable');
      }
      if (mounted) {
        setState(() {
          _cars = cars;
          _categories = categories;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not load Owner data. Check the connection and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Action failed. Check availability, price and connection, then retry.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editCar([Map<String, dynamic>? car]) async {
    final form = GlobalKey<FormState>();
    final brand = TextEditingController(text: car?['brand'] as String? ?? '');
    final model = TextEditingController(text: car?['model'] as String? ?? '');
    final year = TextEditingController(
      text: '${car?['model_year'] ?? DateTime.now().year}',
    );
    final price = TextEditingController(
      text: car == null
          ? ''
          : ((car['daily_price_minor'] as num) / 100).toStringAsFixed(2),
    );
    final location = TextEditingController(
      text: car?['location'] as String? ?? 'Cairo',
    );
    String? category =
        car?['category_id'] as String? ??
        (_categories.isEmpty ? null : _categories.first['id'] as String);
    bool published = car?['published'] as bool? ?? true;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(car == null ? 'Add car' : 'Edit car'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Form(
                key: form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: brand,
                      decoration: const InputDecoration(labelText: 'Brand'),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    TextFormField(
                      controller: model,
                      decoration: const InputDecoration(labelText: 'Model'),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    TextFormField(
                      controller: year,
                      decoration: const InputDecoration(labelText: 'Year'),
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        final n = int.tryParse(v ?? '');
                        return n == null ||
                                n < 1950 ||
                                n > DateTime.now().year + 1
                            ? 'Enter a valid year'
                            : null;
                      },
                    ),
                    TextFormField(
                      controller: price,
                      decoration: InputDecoration(
                        labelText: 'Daily price (${car?['currency'] ?? 'USD'})',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (v) {
                        final n = double.tryParse(v ?? '');
                        return n == null || !n.isFinite || n <= 0 || n > 1000000
                            ? 'Enter a positive price up to 1000000'
                            : null;
                      },
                    ),
                    TextFormField(
                      controller: location,
                      decoration: const InputDecoration(
                        labelText: 'Pickup location',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: [
                        for (final row in _categories)
                          DropdownMenuItem(
                            value: row['id'] as String,
                            child: Text(row['name'] as String),
                          ),
                      ],
                      validator: (v) => v == null ? 'Required' : null,
                      onChanged: (v) => category = v,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Published'),
                      value: published,
                      onChanged: (v) => update(() => published = v),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!form.currentState!.validate()) return;
                Navigator.pop(context, <String, dynamic>{
                  'brand': brand.text.trim(),
                  'model': model.text.trim(),
                  'model_year': int.parse(year.text),
                  'daily_price_minor': (double.parse(price.text) * 100).round(),
                  'location': location.text.trim(),
                  'category_id': category,
                  'published': published,
                });
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    // Dialog fields can remain mounted until the closing animation finishes.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    for (final controller in [brand, model, year, price, location]) {
      controller.dispose();
    }
    if (result == null || !mounted) return;
    await _run(() async {
      if (car == null) {
        await MilexAuth.client.from('cars').insert({
          'seed_key': 'owner-${DateTime.now().microsecondsSinceEpoch}',
          'show_year': true,
          'currency': 'USD',
          'rating': 0,
          'trip_count': 0,
          'distance_miles': 0,
          'transmission': 'Automatic',
          'fuel_type': 'Petrol',
          'seat_count': 5,
          'instant_book_eligible': false,
          ...result,
        });
      } else {
        await MilexAuth.client
            .from('cars')
            .update(result)
            .eq('id', car['id'] as String);
      }
    });
  }

  Widget _booking(BookingModel booking) => DemoPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          booking.details.car.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        SelectableText(booking.reference),
        Text('Status: ${booking.serverStatus}'),
        Text(
          '${demoDate(booking.details.pickup)}  -  ${demoDate(booking.details.returnAt)}',
        ),
        Text(
          '${booking.details.pickupLocation} to ${booking.details.dropoffLocation}',
        ),
        Text(demoMoney(booking.totalMinor!, booking.details.car.currency)),
        Wrap(
          spacing: 8,
          children: [
            if (booking.serverStatus == 'pending')
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _run(
                        () =>
                            _session.bookings.transition(booking, 'confirmed'),
                      ),
                child: const Text('Approve'),
              ),
            if (booking.serverStatus == 'pending' ||
                booking.serverStatus == 'confirmed')
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _run(
                        () =>
                            _session.bookings.transition(booking, 'cancelled'),
                      ),
                child: const Text('Cancel request'),
              ),
            if (booking.serverStatus == 'confirmed')
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _run(
                        () =>
                            _session.bookings.transition(booking, 'completed'),
                      ),
                child: const Text('Complete rental'),
              ),
          ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => DemoPage(
    title: 'Owner',
    actions: [
      IconButton(
        onPressed: _loading || _busy ? null : _load,
        tooltip: 'Refresh',
        icon: const Icon(Icons.refresh),
      ),
    ],
    children: [
      const Text(
        'Manage cars and booking requests',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      ),
      if (_loading || _busy) const LinearProgressIndicator(),
      if (_error != null) ...[
        Text(_error!),
        DemoAction('Retry', onPressed: _load),
      ],
      DemoAction(
        'Add car',
        onPressed: _busy || _loading || _categories.isEmpty ? null : _editCar,
      ),
      const Text(
        'Cars',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      for (final car in _cars)
        DemoPanel(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${car['brand']} ${car['model']}'),
            subtitle: Text(
              '${car['published'] == true ? 'Published' : 'Hidden'}  |  ${demoMoney((car['daily_price_minor'] as num).toInt(), car['currency'] as String)} / day',
            ),
            trailing: const Icon(Icons.edit_outlined),
            onTap: _busy ? null : () => _editCar(car),
          ),
        ),
      const Text(
        'Booking requests',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      if (!_loading && _session.bookings.bookings.isEmpty)
        const Text('No requests yet.'),
      for (final booking in _session.bookings.bookings) _booking(booking),
      const DemoNotice(
        'Payments, GPS and vehicle diagnostics are simulated. Refresh to fetch the latest requests.',
      ),
      DemoAction(
        'Logout',
        onPressed: _busy
            ? null
            : () => DemoNavigation.logout(context, _session),
      ),
    ],
  );
}
