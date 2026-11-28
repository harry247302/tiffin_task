double _num(dynamic v) => v is num ? v.toDouble() : double.parse(v.toString());

const dayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const mealTypes = ['breakfast', 'lunch', 'dinner'];
const planTypes = ['veg', 'non_veg', 'jain', 'mixed'];
const subscriptionStatuses = ['pending', 'active', 'paused', 'cancelled', 'expired'];
const deliveryStatuses = ['scheduled', 'out_for_delivery', 'delivered', 'missed', 'cancelled'];

String label(String s) =>
    s.split('_').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');

class Plan {
  final int id;
  final int providerId;
  final String name;
  final String? description;
  final String planType;
  final int mealsPerDay;
  final int durationDays;
  final double price;
  final bool isActive;
  final DateTime createdAt;

  Plan.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        providerId = j['provider_id'],
        name = j['name'],
        description = j['description'],
        planType = j['plan_type'],
        mealsPerDay = j['meals_per_day'],
        durationDays = j['duration_days'],
        price = _num(j['price']),
        isActive = j['is_active'],
        createdAt = DateTime.parse(j['created_at']).toLocal();
}

class MenuItem {
  final int id;
  final int planId;
  final int dayOfWeek;
  final String mealType;
  final String itemName;
  final String? description;

  MenuItem.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        planId = j['plan_id'],
        dayOfWeek = j['day_of_week'],
        mealType = j['meal_type'],
        itemName = j['item_name'],
        description = j['description'];
}

class Subscription {
  final int id;
  final int planId;
  final int userId;
  final String status;
  final DateTime startDate;
  final DateTime endDate;
  final String deliveryAddress;
  final double totalAmount;
  final DateTime? pausedAt;
  final DateTime? cancelledAt;
  final String? cancelReason;
  final int? renewedFromId;
  final DateTime createdAt;
  final Plan plan;

  Subscription.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        planId = j['plan_id'],
        userId = j['user_id'],
        status = j['status'],
        startDate = DateTime.parse(j['start_date']),
        endDate = DateTime.parse(j['end_date']),
        deliveryAddress = j['delivery_address'],
        totalAmount = _num(j['total_amount']),
        pausedAt = j['paused_at'] == null ? null : DateTime.parse(j['paused_at']).toLocal(),
        cancelledAt = j['cancelled_at'] == null ? null : DateTime.parse(j['cancelled_at']).toLocal(),
        cancelReason = j['cancel_reason'],
        renewedFromId = j['renewed_from_id'],
        createdAt = DateTime.parse(j['created_at']).toLocal(),
        plan = Plan.fromJson(j['plan']);
}

class Delivery {
  final int id;
  final int subscriptionId;
  final DateTime deliveryDate;
  final String mealType;
  final String status;
  final DateTime? deliveredAt;
  final String? notes;

  Delivery.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        subscriptionId = j['subscription_id'],
        deliveryDate = DateTime.parse(j['delivery_date']),
        mealType = j['meal_type'],
        status = j['status'],
        deliveredAt = j['delivered_at'] == null ? null : DateTime.parse(j['delivered_at']).toLocal(),
        notes = j['notes'];
}

/// A delivery together with the subscription it belongs to (for cross-subscription views).
class DeliveryRow {
  final Delivery delivery;
  final Subscription subscription;
  const DeliveryRow(this.delivery, this.subscription);
}

class Customer {
  final int id;
  final String name;
  final String email;
  final bool isAdmin;
  Customer.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        name = j['name'],
        email = j['email'],
        isAdmin = j['is_admin'] == true;
}

class AdminStats {
  final int users, plans, subscriptions, deliveries;
  final double activeRevenue;
  final Map<String, int> byStatus;
  AdminStats.fromJson(Map<String, dynamic> j)
      : users = j['users'],
        plans = j['plans'],
        subscriptions = j['subscriptions'],
        deliveries = j['deliveries'],
        activeRevenue = _num(j['active_revenue']),
        byStatus = {
          for (final e in Map<String, dynamic>.from(j['subscriptions_by_status'] ?? {}).entries)
            e.key: (e.value as num).toInt()
        };
}
