import 'package:flutter/foundation.dart';

import '../data/demo_inventory.dart';
import '../models/car_model.dart';
import '../models/car_filters.dart';
import '../auth/supabase_auth_service.dart';

/// One in-memory repository per Home session, shared by all browsing routes.
class CarRepository extends ChangeNotifier {
  CarRepository() : _cars = MilexAuth.configured ? [] : List.of(demoInventory);
  final List<CarModel> _cars;
  Map<String, String> categories = MilexAuth.configured
      ? {}
      : Map.of(demoCategories);
  bool loading = false;
  String? error;
  final Set<String> _saving = {};
  void clearLocalFavorites() {
    for (var i = 0; i < _cars.length; i++) {
      _cars[i] = _cars[i].withFavorite(false);
    }
    notifyListeners();
  }

  Future<void> load() async {
    if (!MilexAuth.configured || loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final client = MilexAuth.client;
      final rows = await client
          .from('cars')
          .select('*, car_categories!inner(name, published)')
          .eq('published', true)
          .eq('car_categories.published', true)
          .order('brand');
      final categoryRows = await client
          .from('car_categories')
          .select()
          .eq('published', true)
          .order('sort_order');
      final favorites = await client.from('favorites').select('car_id');
      final ids = favorites.map((row) => row['car_id']).toSet();
      _cars
        ..clear()
        ..addAll(
          rows.map(
            (row) => CarModel.fromRow(row, favorite: ids.contains(row['id'])),
          ),
        );
      categories = {
        for (final row in categoryRows)
          row['name'] as String: row['image_asset_path'] as String,
      };
    } catch (_) {
      error = 'Could not load cars. Check your connection and retry.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  List<CarModel> get cars => List.unmodifiable(_cars);
  List<CarModel> get favorites =>
      _cars.where((car) => car.isFavorite).toList(growable: false);
  CarModel byId(String id) => _cars.firstWhere((car) => car.id == id);
  double get minPrice => _cars.isEmpty
      ? 0
      : _cars
            .map((car) => car.dailyRentalPrice)
            .reduce((a, b) => a < b ? a : b);
  double get maxPrice => _cars.isEmpty
      ? 1
      : _cars
            .map((car) => car.dailyRentalPrice)
            .reduce((a, b) => a > b ? a : b);
  List<CarModel> search({
    String query = '',
    String? category,
    CarFilters filters = const CarFilters(),
  }) {
    final terms = query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((term) => term.isNotEmpty);
    return _cars
        .where(
          (car) =>
              (category == null || car.category == category) &&
              filters.matches(car) &&
              terms.every(car.name.toLowerCase().contains),
        )
        .toList(growable: false);
  }

  Future<void> toggleFavorite(String id) async {
    final index = _cars.indexWhere((car) => car.id == id);
    if (index < 0 || !_saving.add(id)) return;
    final previous = _cars[index];
    _cars[index] = _cars[index].withFavorite(!_cars[index].isFavorite);
    notifyListeners();
    try {
      if (MilexAuth.configured) {
        final table = MilexAuth.client.from('favorites');
        if (previous.isFavorite) {
          await table
              .delete()
              .eq('car_id', id)
              .eq('owner_id', MilexAuth.client.auth.currentUser!.id);
        } else {
          await table.insert({'car_id': id});
        }
      }
      error = null;
    } catch (_) {
      final current = _cars.indexWhere((car) => car.id == id);
      if (current >= 0) _cars[current] = previous;
      error = 'Could not save favorite. Please try again.';
    } finally {
      _saving.remove(id);
      if (MilexAuth.configured) notifyListeners();
    }
  }
}
