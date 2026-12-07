import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

class GarageItem {
  const GarageItem(this.id, this.name, this.price);
  final String id;
  final String name;
  final int price;
}

// Each item costs 100 tokens more than the one before it.
const truckPaints = [
  GarageItem('original', 'Original Red', 0),
  GarageItem('midnight', 'Midnight Blue', 100),
  GarageItem('forest', 'Forest Green', 200),
  GarageItem('safety', 'Safety Orange', 300),
  GarageItem('sunshine', 'Sunshine Yellow', 400),
  GarageItem('candy', 'Candy Pink', 500),
  GarageItem('royal', 'Royal Purple', 600),
  GarageItem('arctic', 'Arctic White', 700),
  GarageItem('stealth', 'Stealth Black', 800),
];
const warehouses = [
  GarageItem('original', 'Original Warehouse', 0),
  GarageItem('night', 'Night Shift', 100),
  GarageItem('mountain', 'Mountain Depot', 200),
  GarageItem('riverside', 'Riverside Loading Dock', 300),
  GarageItem('desert', 'Desert Outpost', 400),
  GarageItem('snowy', 'Snowy Depot', 500),
  GarageItem('pine', 'Pine Forest Yard', 600),
  GarageItem('sunset', 'Sunset Harbor', 700),
  GarageItem('city', 'City Skyline Hub', 800),
];
const endlessMilestones = [500, 1000, 2500, 5000];

class GarageState {
  GarageState({
    required this.balance,
    required this.claims,
    required this.ownedPaint,
    required this.ownedWarehouse,
    required this.equippedPaint,
    required this.equippedWarehouse,
  });
  int balance;
  Set<String> claims;
  Set<String> ownedPaint;
  Set<String> ownedWarehouse;
  String equippedPaint;
  String equippedWarehouse;

  factory GarageState.initial() => GarageState(
    balance: 0,
    claims: {},
    ownedPaint: {'original'},
    ownedWarehouse: {'original'},
    equippedPaint: 'original',
    equippedWarehouse: 'original',
  );

  factory GarageState.fromJson(Map<String, dynamic> json) => GarageState(
    balance: json['balance'] as int,
    claims: Set<String>.from(json['claims'] as List),
    ownedPaint: Set<String>.from(json['ownedPaint'] as List),
    ownedWarehouse: Set<String>.from(json['ownedWarehouse'] as List),
    equippedPaint: json['equippedPaint'] as String,
    equippedWarehouse: json['equippedWarehouse'] as String,
  );

  GarageState copy() => GarageState.fromJson(toJson());
  Map<String, Object> toJson() => {
    'balance': balance,
    'claims': claims.toList()..sort(),
    'ownedPaint': ownedPaint.toList()..sort(),
    'ownedWarehouse': ownedWarehouse.toList()..sort(),
    'equippedPaint': equippedPaint,
    'equippedWarehouse': equippedWarehouse,
  };
}

enum GaragePurchaseResult { bought, alreadyOwned, insufficientFunds, busy }

class GarageStore {
  GarageStore._(this.preferences);
  static final Expando<GarageStore> _stores = Expando<GarageStore>();
  static GarageStore forPreferences(SharedPreferences preferences) =>
      _stores[preferences] ??= GarageStore._(preferences);

  static const storageKey = 'garage_state_v1';
  final SharedPreferences preferences;
  Future<void> _pending = Future.value();
  bool _purchaseBusy = false;

  GarageState get state {
    final raw = preferences.getString(storageKey);
    if (raw == null) return GarageState.initial();
    try {
      return GarageState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return GarageState.initial();
    }
  }

  Future<void> ensureMigrated() => _update((state) {
    if (preferences.containsKey(storageKey)) return;
    for (final number in preferences.getStringList('completed') ?? <String>[]) {
      if (int.tryParse(number) case final int n when n >= 1 && n <= 30) {
        _award(state, 'campaign:$n', 20);
      }
    }
    for (final number
        in preferences.getStringList('special_completed') ?? <String>[]) {
      if (int.tryParse(number) case final int n when n >= 1 && n <= 15) {
        _award(state, 'special:$n', 30);
      }
    }
    for (final number
        in preferences.getStringList('fragile_completed') ?? <String>[]) {
      if (int.tryParse(number) case final int n when n >= 1 && n <= 15) {
        _award(state, 'fragile:$n', 30);
      }
    }
    for (final date
        in preferences.getStringList('daily_completed') ?? <String>[]) {
      _award(state, 'daily:$date', 25);
    }
    final best = preferences.getInt('endless_best') ?? 0;
    for (final milestone in endlessMilestones) {
      if (best >= milestone) _award(state, 'endless:$milestone', 40);
    }
  });

  Future<T> _update<T>(T Function(GarageState) change) {
    final completer = _pending.then((_) async {
      final current = state;
      final draft = current.copy();
      final value = change(draft);
      if (jsonEncode(draft.toJson()) != jsonEncode(current.toJson()) ||
          !preferences.containsKey(storageKey)) {
        final saved = await preferences.setString(
          storageKey,
          jsonEncode(draft.toJson()),
        );
        if (!saved) throw StateError('Garage save failed');
      }
      return value;
    });
    _pending = completer.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return completer;
  }

  static int _award(GarageState state, String claim, int amount) {
    if (!state.claims.add(claim)) return 0;
    state.balance += amount;
    return amount;
  }

  Future<int> awardCampaign(int number) async {
    await ensureMigrated();
    return _update((state) => _award(state, 'campaign:$number', 20));
  }

  Future<int> awardSpecial(int number) async {
    await ensureMigrated();
    return _update((state) => _award(state, 'special:$number', 30));
  }

  Future<int> awardFragile(int number) async {
    await ensureMigrated();
    return _update((state) => _award(state, 'fragile:$number', 30));
  }

  Future<int> awardDaily(String date) async {
    await ensureMigrated();
    return _update((state) => _award(state, 'daily:$date', 25));
  }

  Future<int> awardEndless(int score) async {
    await ensureMigrated();
    return _update((state) {
      var earned = 0;
      for (final milestone in endlessMilestones) {
        if (score >= milestone) {
          earned += _award(state, 'endless:$milestone', 40);
        }
      }
      return earned;
    });
  }

  /// Tokens granted for one watched rewarded ad.
  static const adReward = 15;

  /// Rewarded ads that pay out per calendar day.
  static const adsPerDay = 5;

  static String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// How many more rewarded ads pay out today.
  int adsLeftToday([DateTime? now]) {
    final day = _dayKey(now ?? DateTime.now());
    final used = state.claims.where((c) => c.startsWith('ad:$day:')).length;
    return max(0, adsPerDay - used);
  }

  /// Credits one rewarded ad. Returns the tokens added (0 if today's cap is hit).
  Future<int> awardRewardedAd([DateTime? now]) async {
    await ensureMigrated();
    final day = _dayKey(now ?? DateTime.now());
    return _update((state) {
      for (var i = 0; i < adsPerDay; i++) {
        if (!state.claims.contains('ad:$day:$i')) {
          return _award(state, 'ad:$day:$i', adReward);
        }
      }
      return 0;
    });
  }

  /// Token prices for in-game helpers.
  static const hintCost = 10;
  static const rotateCost = 2;
  static const undoCost = 5;

  /// Takes [amount] tokens if the balance covers it. Returns whether it did.
  Future<bool> spend(int amount) async {
    await ensureMigrated();
    return _update((state) {
      if (state.balance < amount) return false;
      state.balance -= amount;
      return true;
    });
  }

  /// Gives back tokens taken by [spend] for an action that did not happen.
  Future<void> refund(int amount) async {
    await ensureMigrated();
    await _update((state) => state.balance += amount);
  }

  bool owns(GarageItem item, {required bool paint}) =>
      (paint ? state.ownedPaint : state.ownedWarehouse).contains(item.id);

  Future<GaragePurchaseResult> buy(
    GarageItem item, {
    required bool paint,
  }) async {
    if (_purchaseBusy) return GaragePurchaseResult.busy;
    _purchaseBusy = true;
    try {
      await ensureMigrated();
      return await _update((state) {
        final owned = paint ? state.ownedPaint : state.ownedWarehouse;
        if (owned.contains(item.id)) return GaragePurchaseResult.alreadyOwned;
        if (item.price > state.balance) {
          return GaragePurchaseResult.insufficientFunds;
        }
        state.balance -= item.price;
        owned.add(item.id);
        if (paint) {
          state.equippedPaint = item.id;
        } else {
          state.equippedWarehouse = item.id;
        }
        return GaragePurchaseResult.bought;
      });
    } finally {
      _purchaseBusy = false;
    }
  }

  Future<void> equip(GarageItem item, {required bool paint}) async {
    await ensureMigrated();
    await _update((state) {
      if (!(paint ? state.ownedPaint : state.ownedWarehouse).contains(
        item.id,
      )) {
        throw StateError('Item is not owned');
      }
      if (paint) {
        state.equippedPaint = item.id;
      } else {
        state.equippedWarehouse = item.id;
      }
    });
  }
}
